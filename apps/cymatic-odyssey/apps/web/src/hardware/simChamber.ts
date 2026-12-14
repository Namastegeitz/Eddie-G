import { driveLowFrequencyCap, guardDriveTones } from "@clc/core-safety";
import { LightEngine } from "@clc/core-light";
import { RANGES, validate, WATCHDOG_FADE_MS, WATCHDOG_TIMEOUT_MS, type FromChamber, type LightScene, type Tone } from "@clc/core-protocol";

/**
 * A simulated chamber: the firmware's behaviour (firmware/chamber-esp32/lib/chamber_core) in TypeScript,
 * so the Chamber page works without hardware and the tests can check the app's side of the protocol.
 * Same validation, same drive guard and LF cap, same light engine with its flicker guard, same watchdog
 * (3 s without a message → fade to safe idle over 2 s; silent until a new drive command).
 */
export class SimChamber {
  readonly lights: LightEngine;
  wd: "ok" | "fading" | "idle" = "idle";
  private lastBeat = 0;
  private fadeStart = 0;
  private silenced = true;
  private tones: Tone[] = [];
  private mFrom = 1;
  private mTo = 1;
  private mStart = 0;
  private mLen = 1;
  private boot: number | null = null;
  private guardCount = 0;
  private lastGuard = "";
  labAllowed = true;

  constructor(readonly pixels = 24) {
    this.lights = new LightEngine(pixels);
  }

  private master(now: number) {
    const u = Math.min(1, Math.max(0, (now - this.mStart) / this.mLen));
    return this.mFrom + (this.mTo - this.mFrom) * u;
  }
  private fadeMaster(to: number, ms: number, now: number) {
    this.mFrom = this.master(now);
    this.mTo = to;
    this.mStart = now;
    this.mLen = Math.max(20, ms);
  }

  /** What the transducer would get right now (amplitude per tone after guard, LF cap and master fade). */
  output(now: number): Array<{ f: number; a: number }> {
    const m = this.master(now);
    return this.tones.map((t) => ({ f: t.f, a: t.a * driveLowFrequencyCap(t.f) * m }));
  }

  handle(text: string, now: number): FromChamber[] {
    if (this.boot === null) this.boot = now;
    let parsed: unknown;
    try {
      parsed = JSON.parse(text);
    } catch {
      return [{ v: 1, type: "error", code: "bad_json", message: "could not read the message as JSON" }];
    }
    const r = validate(parsed);
    if (!r.ok) return [{ v: 1, type: "error", code: r.code, message: r.message }];
    this.lastBeat = now;
    this.wd = "ok";
    const m = r.msg;
    switch (m.type) {
      case "hello":
        return [{
          v: 1, type: "hello_ok", protocol: "clc-chamber/1", fw: "sim-1.0.0", board: "simulated", leds: this.pixels, rgbw: true, transports: ["sim"],
          limits: { driveHz: [RANGES.f[0], RANGES.f[1]], maxTones: 4, ampCeiling: 0.8, watchdogMs: WATCHDOG_TIMEOUT_MS, watchdogFadeMs: WATCHDOG_FADE_MS, ledFps: 60, minLightFadeMs: 333 },
          labAllowed: this.labAllowed,
        }];
      case "status":
        return [{
          v: 1, type: "status", uptime_ms: now - this.boot, watchdog: this.wd, drive: this.output(now),
          light: { mode: this.lights.current.mode, brightness: this.lights.current.brightness }, temps: { amp: null, transducer: null },
          thermalCut: false, clips: 0, guardEvents: this.guardCount, lastGuard: this.lastGuard,
        }];
      case "heartbeat":
        return [];
      case "stop":
        this.stopAll(m.fade_ms, now);
        return [{ v: 1, type: "ack", of: "stop", notes: [] }];
      case "light":
        this.lights.setScene(m.scene, now);
        return [{ v: 1, type: "ack", of: "light", notes: [] }];
      case "drive": {
        const notes: string[] = [];
        const lab = !!m.lab && this.labAllowed;
        const g = guardDriveTones(m.tones.map((t) => ({ f: t.f, a: t.a })), lab ? "lab" : "limit");
        if (g.findings.length && !lab) {
          const worst = Math.max(...g.findings.map((f) => f.deltaHz));
          const note = `a tone was limited to 10 % (beat ${worst.toFixed(1)} Hz in the 3-60 Hz flicker band)`;
          notes.push(note);
          this.lastGuard = note;
          this.guardCount++;
        } else if (g.findings.length) notes.push("LAB MODE: beats in the flicker band left as they are");
        this.tones = m.tones.map((t, i) => ({ ...t, a: g.tones[i]!.a, f: g.tones[i]!.f }));
        if (this.silenced || this.master(now) < 1) {
          this.fadeMaster(1, m.ramp_ms, now);
          this.silenced = false;
        }
        return [{ v: 1, type: "ack", of: "drive", notes }];
      }
    }
  }

  private stopAll(fadeMs: number, now: number) {
    this.fadeMaster(0, Math.max(2000, fadeMs), now);
    this.silenced = true;
    const off: LightScene = { mode: "off", colors: [], fade_ms: Math.max(2000, fadeMs), brightness: 1, n: 6, hz: 40 };
    this.lights.setScene(off, now);
  }

  tick(now: number): FromChamber[] {
    if (this.wd === "ok" && now - this.lastBeat > WATCHDOG_TIMEOUT_MS) {
      this.wd = "fading";
      this.fadeStart = now;
      this.stopAll(WATCHDOG_FADE_MS, now);
      return [{ v: 1, type: "event", kind: "watchdog", detail: "no heartbeat for 3 s: fading drive and lights to safe idle over 2 s" }];
    }
    if (this.wd === "fading" && now - this.fadeStart >= WATCHDOG_FADE_MS) {
      this.wd = "idle";
      this.tones = [];
    }
    return [];
  }
}
