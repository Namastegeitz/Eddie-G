import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { normalizeStack, layer } from "@clc/core-audio";
import { SimChamber } from "./simChamber";
import { ChamberClient } from "./client";
import { openSim } from "./links";
import { guardian } from "../safety";
import { chamberTones } from "../studio/DriveOutputs";

const line = (o: object) => JSON.stringify(o);
const level = (c: SimChamber, t: number) => c.output(t).reduce((s, x) => s + x.a, 0);

describe("simulated chamber (mirrors the firmware)", () => {
  it("watchdog: trips 3 s after the last message and is silent 2 s later; a heartbeat alone doesn't bring sound back", () => {
    const c = new SimChamber(12);
    c.handle(line({ v: 1, type: "hello" }), 0);
    c.handle(line({ v: 1, type: "drive", tones: [{ f: 40, a: 0.5 }], ramp_ms: 100 }), 0);
    const events: string[] = [];
    let tripped = -1, midFade = -1, afterFade = -1;
    for (let t = 0; t <= 9000; t += 10) {
      if (t === 1000 || t === 2000) c.handle(line({ v: 1, type: "heartbeat", t }), t);
      for (const e of c.tick(t)) events.push(e.type === "event" ? e.kind : e.type);
      if (tripped < 0 && c.wd === "fading") tripped = t;
      if (t === 1500) expect(level(c, t)).toBeCloseTo(0.5, 5);
      if (tripped >= 0 && t === tripped + 1000) midFade = level(c, t);
      if (tripped >= 0 && t === tripped + 2000) afterFade = level(c, t);
    }
    expect(tripped).toBeGreaterThanOrEqual(5000); // last message at 2000 ms + 3 s
    expect(tripped).toBeLessThanOrEqual(5020);
    expect(events).toContain("watchdog");
    expect(midFade).toBeGreaterThan(0.1); // still fading half way
    expect(midFade).toBeLessThan(0.4);
    expect(afterFade).toBe(0); // silent 2 s after tripping
    expect(c.wd).toBe("idle");
    c.handle(line({ v: 1, type: "heartbeat", t: 1 }), 9100);
    expect(level(c, 9200)).toBe(0);
    c.handle(line({ v: 1, type: "drive", tones: [{ f: 40, a: 0.5 }], ramp_ms: 100 }), 9300);
    expect(level(c, 9500)).toBeCloseTo(0.5, 5);
  });
  it("guards two beating drive tones and reports it", () => {
    const c = new SimChamber();
    const [ack] = c.handle(line({ v: 1, type: "drive", tones: [{ f: 40, a: 0.6 }, { f: 50, a: 0.5 }] }), 0);
    expect(ack).toMatchObject({ type: "ack", of: "drive" });
    expect((ack as { notes: string[] }).notes.join(" ")).toMatch(/limited to 10 %/);
    expect(c.output(2000)[1]!.a).toBeCloseTo(0.06, 6);
  });
  it("answers bad input with protocol errors, never a crash", () => {
    const c = new SimChamber();
    expect(c.handle("nope", 0)[0]).toMatchObject({ type: "error", code: "bad_json" });
    expect(c.handle(line({ v: 1, type: "light", scene: { mode: "strobe" } }), 0)[0]).toMatchObject({ type: "error", code: "bad_mode" });
  });
});

describe("chamber client", () => {
  beforeEach(() => vi.useFakeTimers({ toFake: ["setTimeout", "setInterval", "clearInterval", "clearTimeout", "performance", "Date"] }));
  afterEach(() => vi.useRealTimers());

  it("handshakes, sends a heartbeat every second, and the watchdog test makes the chamber fade on its own", async () => {
    const client = new ChamberClient();
    const link = openSim();
    const sent: string[] = [];
    const send = link.send;
    link.send = async (l) => { sent.push(JSON.parse(l).type); return send(l); };
    const p = client.connect(link);
    await vi.advanceTimersByTimeAsync(20);
    const info = await p;
    expect(info.limits.watchdogMs).toBe(3000);
    await client.drive([{ f: 40, a: 0.4, wave: "sine" }], 100);
    await vi.advanceTimersByTimeAsync(3500);
    expect(sent.filter((t) => t === "heartbeat").length).toBeGreaterThanOrEqual(3);
    expect(link.sim.wd).toBe("ok");
    client.setHeartbeat(false); // the Chamber page's watchdog test
    await vi.advanceTimersByTimeAsync(3300);
    expect(link.sim.wd).toBe("fading");
    await vi.advanceTimersByTimeAsync(2100);
    expect(link.sim.wd).toBe("idle");
    expect(link.sim.output(performance.now()).length).toBe(0);
    client.setHeartbeat(true);
    await client.disconnect();
  });

  it("the watchdog trips when the app goes completely quiet", async () => {
    const link = openSim();
    const client = new ChamberClient();
    const p = client.connect(link);
    await vi.advanceTimersByTimeAsync(20);
    await p;
    await client.drive([{ f: 40, a: 0.4, wave: "sine" }], 100);
    link.send = async () => {}; // the app crashed: nothing reaches the chamber any more
    await vi.advanceTimersByTimeAsync(3200);
    expect(link.sim.wd).toBe("fading");
    await vi.advanceTimersByTimeAsync(2100);
    expect(link.sim.wd).toBe("idle");
    expect(link.sim.output(performance.now()).length).toBe(0);
    await link.close();
  });

  it("FADE ALL stops the chamber (2 s fade)", async () => {
    const link = openSim();
    const client = new ChamberClient();
    const p = client.connect(link);
    await vi.advanceTimersByTimeAsync(20);
    await p;
    await client.drive([{ f: 40, a: 0.4, wave: "sine" }], 100);
    await vi.advanceTimersByTimeAsync(500);
    guardian.fadeAll();
    await vi.advanceTimersByTimeAsync(2200);
    expect(level(link.sim, performance.now())).toBe(0);
    await client.disconnect();
  });
});

describe("Studio → chamber tones", () => {
  it("sends pure and monaural drive layers, skips the rest", () => {
    const { layers } = normalizeStack([
      layer("a", { bus: "drive", carrierHz: 40, gain: 0.5 }),
      layer("b", { bus: "drive", mode: "monaural", carrierHz: 60, beatHz: 2, gain: 0.5 }),
      layer("c", { bus: "drive", mode: "isochronic", carrierHz: 40, beatHz: 2 }),
      layer("d", { bus: "listen", carrierHz: 300 }),
    ], { headphonesOk: true });
    const { tones, skipped } = chamberTones(layers);
    expect(tones.map((t) => t.f)).toEqual([40, 59, 61]);
    expect(skipped).toBe(1);
  });
});

describe("drive range (5-1440 Hz)", () => {
  it("is the same in the safety core, the protocol and the simulated chamber", async () => {
    const { AUDIO } = await import("@clc/core-safety");
    const { RANGES, validate } = await import("@clc/core-protocol");
    expect(AUDIO.driveHz).toEqual([5, 1440]);
    expect(RANGES.f).toEqual(AUDIO.driveHz);
    const v = validate({ v: 1, type: "drive", tones: [{ f: 1440, a: 0.2 }, { f: 3000, a: 0.2 }] });
    expect(v.ok && v.msg.type === "drive" && v.msg.tones.map((t) => t.f)).toEqual([1440, 1440]);
    const sim = new SimChamber();
    const hello = sim.handle(JSON.stringify({ v: 1, type: "hello" }), 0)[0] as { limits: { driveHz: number[] } };
    expect(hello.limits.driveHz).toEqual([5, 1440]);
  });
});

describe("native Bluetooth link (phone app)", () => {
  type Write = { svc: string; ch: string; text: string };
  function fakeBle(opts: { mtu?: number; enabled?: boolean } = {}) {
    const writes: Write[] = [];
    let notify: ((v: DataView) => void) | null = null;
    let dropped: ((id: string) => void) | undefined;
    const calls: string[] = [];
    const ble = {
      initialize: vi.fn(async (o?: { androidNeverForLocation?: boolean }) => { calls.push(`init:${o?.androidNeverForLocation}`); }),
      isEnabled: vi.fn(async () => opts.enabled ?? true),
      requestDevice: vi.fn(async (o: { services?: string[] }) => { calls.push(`request:${o.services?.join(",")}`); return { deviceId: "AA:BB", name: "LightChamber-1A2B" }; }),
      connect: vi.fn(async (_id: string, onDisconnect?: (id: string) => void) => { dropped = onDisconnect; }),
      getMtu: vi.fn(async () => opts.mtu ?? 247),
      startNotifications: vi.fn(async (_id: string, svc: string, ch: string, cb: (v: DataView) => void) => { calls.push(`notify:${svc}:${ch}`); notify = cb; }),
      write: vi.fn(async (_id: string, svc: string, ch: string, v: DataView) => { writes.push({ svc, ch, text: new TextDecoder().decode(v) }); }),
      disconnect: vi.fn(async () => {}),
    };
    const push = (t: string) => notify!(new DataView(new TextEncoder().encode(t).buffer));
    return { ble, writes, calls, push, drop: () => dropped?.("AA:BB") };
  }

  it("uses the chamber's service and characteristics, without asking for location", async () => {
    const { BLE } = await import("@clc/core-protocol");
    const { openNativeBluetooth } = await import("./links");
    const f = fakeBle();
    const link = await openNativeBluetooth(f.ble);
    expect(link.kind).toBe("ble");
    expect(link.label).toBe("Bluetooth (LightChamber-1A2B)");
    expect(f.calls).toEqual(["init:true", `request:${BLE.service}`, `notify:${BLE.service}:${BLE.tx}`]);
    await link.send('{"v":1,"type":"heartbeat","t":1}\n');
    expect(f.writes).toEqual([{ svc: BLE.service, ch: BLE.rx, text: '{"v":1,"type":"heartbeat","t":1}\n' }]);
  });

  it("splits long messages into 180-byte pieces in order, or smaller if the phone's MTU is small", async () => {
    const { openNativeBluetooth } = await import("./links");
    const msg = `${JSON.stringify({ v: 1, type: "light", scene: { mode: "palette", colors: ["#ffd9a8", "#7fd4ff", "#b48cff"], fade_ms: 1500, brightness: 0.8, n: 6, hz: 40 }, pad: "x".repeat(300) })}\n`;
    const big = fakeBle();
    const a = await openNativeBluetooth(big.ble);
    await Promise.all([a.send(msg), a.send("second\n")]);
    expect(big.writes.map((w) => w.text.length)).toEqual([180, 180, msg.length - 360, 7]);
    expect(big.writes.map((w) => w.text).join("")).toBe(`${msg}second\n`);
    const small = fakeBle({ mtu: 23 });
    const b = await openNativeBluetooth(small.ble);
    await b.send(msg);
    expect(Math.max(...small.writes.map((w) => w.text.length))).toBe(20);
    expect(small.writes.map((w) => w.text).join("")).toBe(msg);
  });

  it("joins notification pieces into lines and reports a dropped connection once", async () => {
    const { openNativeBluetooth } = await import("./links");
    const f = fakeBle();
    const link = await openNativeBluetooth(f.ble);
    const lines: string[] = [];
    let closed = 0;
    link.onLine((l) => lines.push(l));
    link.onClose(() => closed++);
    f.push('{"v":1,"type":"hel');
    f.push('lo_ok"}\n{"v":1,"type":"status"');
    f.push("}\n");
    expect(lines).toEqual(['{"v":1,"type":"hello_ok"}', '{"v":1,"type":"status"}']);
    f.drop();
    await link.close();
    expect(closed).toBe(1);
  });

  it("explains when Bluetooth is switched off", async () => {
    const { openNativeBluetooth } = await import("./links");
    await expect(openNativeBluetooth(fakeBle({ enabled: false }).ble)).rejects.toThrow(/turned off/);
  });

  it("only offers native Bluetooth inside the app when the plugin is there", async () => {
    const { canUseNativeBle } = await import("./links");
    const g = globalThis as { Capacitor?: unknown };
    expect(canUseNativeBle()).toBe(false);
    g.Capacitor = { isNativePlatform: () => true, isPluginAvailable: (n: string) => n === "BluetoothLe" };
    expect(canUseNativeBle()).toBe(true);
    g.Capacitor = { isNativePlatform: () => true, isPluginAvailable: () => false };
    expect(canUseNativeBle()).toBe(false);
    delete g.Capacitor;
  });
});
