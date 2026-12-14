import { guardDriveTones } from "@clc/core-safety";
import { encode, HEARTBEAT_EVERY_MS, type FromChamber, type LightScene, type Tone, type ToChamber } from "@clc/core-protocol";
import { guardian } from "../safety";
import type { Link } from "./links";

export type HelloOk = Extract<FromChamber, { type: "hello_ok" }>;
export type ChamberStatus = Extract<FromChamber, { type: "status" }>;
export interface ChamberState {
  link: Link | null;
  info: HelloOk | null;
  status: ChamberStatus | null;
  log: Array<{ dir: "in" | "out"; text: string; t: number }>;
  heartbeat: boolean;
  scene: LightScene | null;
  lastNotes: string[];
  error: string;
}

/**
 * Talks to one chamber: hello handshake, a heartbeat every second (the chamber fades to safe idle 3 s
 * after the last one), status every 2 s, and the app-side guard before every drive command (the
 * firmware checks again: defence in depth). FADE ALL stops the chamber too.
 */
export class ChamberClient {
  state: ChamberState = { link: null, info: null, status: null, log: [], heartbeat: true, scene: null, lastNotes: [], error: "" };
  private subs = new Set<(s: ChamberState) => void>();
  private hb: ReturnType<typeof setInterval> | null = null;
  private poll: ReturnType<typeof setInterval> | null = null;
  /** each returns true once it has its answer (then it's removed) */
  private waiters: Array<(m: FromChamber) => boolean> = [];

  constructor() {
    guardian.onFadeAll(() => {
      if (this.state.link) void this.stop(2000);
    });
  }

  subscribe(fn: (s: ChamberState) => void): () => void {
    this.subs.add(fn);
    fn(this.state);
    return () => this.subs.delete(fn);
  }
  private set(p: Partial<ChamberState>) {
    this.state = { ...this.state, ...p };
    for (const f of this.subs) f(this.state);
  }
  private log(dir: "in" | "out", text: string) {
    this.set({ log: [...this.state.log, { dir, text: text.trim(), t: Date.now() }].slice(-40) });
  }

  async connect(link: Link): Promise<HelloOk> {
    await this.disconnect(false);
    this.set({ link, info: null, status: null, error: "", log: [] });
    link.onLine((l) => this.receive(l));
    link.onClose(() => {
      this.stopTimers();
      this.set({ link: null, error: this.state.link ? "The chamber disconnected. It fades to safe idle by itself." : "" });
    });
    const hello = this.waitFor("hello_ok", 4000);
    await this.send({ v: 1, type: "hello" });
    const info = (await hello) as HelloOk;
    this.set({ info });
    this.hb = setInterval(() => {
      if (this.state.heartbeat) void this.send({ v: 1, type: "heartbeat", t: Date.now() }, false);
    }, HEARTBEAT_EVERY_MS);
    // the watchdog test pauses everything routine: the chamber counts any message as a sign of life
    this.poll = setInterval(() => {
      if (this.state.heartbeat) void this.send({ v: 1, type: "status" }, false);
    }, 2000);
    void this.send({ v: 1, type: "status" }, false);
    return info;
  }

  private waitFor(type: FromChamber["type"], ms: number): Promise<FromChamber> {
    return new Promise((resolve, reject) => {
      const t = setTimeout(() => reject(new Error(`no ${type} reply within ${ms / 1000} s`)), ms);
      this.waiters.push((m) => {
        if (m.type === type) { clearTimeout(t); resolve(m); return true; }
        if (m.type === "error") { clearTimeout(t); reject(new Error(m.message)); return true; }
        return false;
      });
    });
  }

  private receive(line: string) {
    let m: FromChamber;
    try {
      m = JSON.parse(line) as FromChamber;
    } catch {
      return; // boot messages and noise
    }
    if (m.type !== "status") this.log("in", line);
    this.waiters = this.waiters.filter((w) => !w(m));
    if (m.type === "status") this.set({ status: m });
    else if (m.type === "ack") this.set({ lastNotes: m.notes });
    else if (m.type === "error") this.set({ error: m.message });
  }

  async send(m: ToChamber, logIt = true) {
    const link = this.state.link;
    if (!link) return;
    const text = encode(m);
    if (logIt) this.log("out", text);
    try {
      await link.send(text);
    } catch (e) {
      this.set({ error: `Couldn't send: ${(e as Error).message}` });
    }
  }

  /** Drive tones: guarded here first (the chamber guards again). */
  async drive(tones: Tone[], rampMs = 800, lab = false) {
    const g = guardDriveTones(tones.map((t) => ({ f: t.f, a: t.a })), lab ? "lab" : "limit");
    const safe = tones.map((t, i) => ({ ...t, f: g.tones[i]!.f, a: g.tones[i]!.a }));
    await this.send({ v: 1, type: "drive", tones: safe, ramp_ms: rampMs, ...(lab ? { lab: true } : {}) });
  }

  async light(scene: LightScene) {
    this.set({ scene });
    await this.send({ v: 1, type: "light", scene });
  }

  async stop(fadeMs = 2000) {
    this.set({ scene: this.state.scene ? { ...this.state.scene, mode: "off" } : null });
    await this.send({ v: 1, type: "stop", fade_ms: fadeMs });
  }

  /** Watchdog test: stop sending heartbeats and status polls; the chamber must fade to safe idle on its own. */
  setHeartbeat(on: boolean) {
    this.set({ heartbeat: on });
  }

  private stopTimers() {
    if (this.hb) clearInterval(this.hb);
    if (this.poll) clearInterval(this.poll);
    this.hb = this.poll = null;
  }

  async disconnect(sendStop = true) {
    const link = this.state.link;
    if (!link) return;
    if (sendStop) await this.stop(2000);
    this.stopTimers();
    this.set({ link: null });
    await link.close().catch(() => {});
  }
}

export const chamber = new ChamberClient();
