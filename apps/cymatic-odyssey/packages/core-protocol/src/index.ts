/**
 * @clc/core-protocol - chamber controller protocol, version 1 (spec 3.2).
 * Newline-delimited JSON over USB serial and BLE GATT (Wi-Fi WebSocket later). The firmware
 * (firmware/chamber-esp32) applies exactly the same normalization; both sides are tested against
 * the shared vectors in ../vectors.json.
 */
export const PROTOCOL_VERSION = 1 as const;
export const FIRMWARE_PROTOCOL = "clc-chamber/1";

export type Wave = "sine" | "triangle" | "soft-square";
export const WAVES: readonly Wave[] = ["sine", "triangle", "soft-square"];
export type LightMode = "off" | "palette" | "hue" | "octave" | "pattern" | "bilateral";
export const LIGHT_MODES: readonly LightMode[] = ["off", "palette", "hue", "octave", "pattern", "bilateral"];

export interface Tone {
  f: number;
  a: number;
  wave: Wave;
}
export interface LightScene {
  mode: LightMode;
  colors: string[];
  fade_ms: number;
  brightness: number;
  /** pattern-sync: n-fold groups around the ring */
  n: number;
  /** hue / octave modes: the frequency to colour */
  hz: number;
}

export type ToChamber =
  | { v: 1; type: "hello" }
  | { v: 1; type: "drive"; tones: Tone[]; ramp_ms: number; lab?: boolean }
  | { v: 1; type: "light"; scene: LightScene }
  | { v: 1; type: "heartbeat"; t: number }
  | { v: 1; type: "status" }
  | { v: 1; type: "stop"; fade_ms: number };

export interface Limits {
  driveHz: [number, number];
  maxTones: number;
  ampCeiling: number;
  watchdogMs: number;
  watchdogFadeMs: number;
  ledFps: number;
  minLightFadeMs: number;
}
export type FromChamber =
  | { v: 1; type: "hello_ok"; protocol: string; fw: string; board: string; leds: number; rgbw: boolean; transports: string[]; limits: Limits; labAllowed: boolean }
  | { v: 1; type: "ack"; of: string; notes: string[] }
  | {
      v: 1; type: "status"; uptime_ms: number; watchdog: "ok" | "fading" | "idle";
      drive: Array<{ f: number; a: number }>; light: { mode: LightMode; brightness: number };
      temps: { amp: number | null; transducer: number | null }; thermalCut: boolean; clips: number; guardEvents: number; lastGuard: string;
    }
  | { v: 1; type: "event"; kind: "watchdog" | "thermal" | "guard"; detail: string }
  | { v: 1; type: "error"; code: string; message: string };

/** Firmware watchdog (spec 3.2): no heartbeat for this long -> fade to safe idle over WATCHDOG_FADE_MS. */
export const WATCHDOG_TIMEOUT_MS = 3000;
export const WATCHDOG_FADE_MS = 2000;
/** The app sends a heartbeat this often (three chances before the watchdog trips). */
export const HEARTBEAT_EVERY_MS = 1000;
export const MAX_TONES = 4;
export const MAX_COLORS = 8;

/** BLE GATT (custom 128-bit UUIDs): the app writes to RX, the chamber notifies on TX. */
export const BLE = {
  service: "c1a10001-4a5e-4c1e-9b1d-6c7e0a1d0001",
  rx: "c1a10002-4a5e-4c1e-9b1d-6c7e0a1d0001",
  tx: "c1a10003-4a5e-4c1e-9b1d-6c7e0a1d0001",
  namePrefix: "LightChamber",
  /** bytes per BLE write: below the smallest common ATT MTU payload */
  chunk: 180,
} as const;
export const SERIAL_BAUD = 115200;

/** Value ranges every message is normalized into (the firmware applies the same table). */
export const RANGES = {
  f: [5, 1440], // same as AUDIO.driveHz in core-safety (checked by a test)
  a: [0, 1],
  ramp_ms: [20, 60000],
  light_fade_ms: [333, 60000],
  stop_fade_ms: [2000, 60000],
  brightness: [0, 1],
  n: [2, 12],
  hz: [5, 2000],
} as const;
export const DEFAULTS = { ramp_ms: 800, light_fade_ms: 1500, stop_fade_ms: 2000, brightness: 1, n: 6, hz: 40 } as const;

const TYPES = new Set(["hello", "drive", "light", "heartbeat", "status", "stop"]);

/** Envelope check only: right version and a known type. */
export function isEnvelope(msg: unknown): msg is ToChamber {
  if (typeof msg !== "object" || msg === null) return false;
  const m = msg as { v?: unknown; type?: unknown };
  return m.v === PROTOCOL_VERSION && typeof m.type === "string" && TYPES.has(m.type);
}

export type ValidateResult = { ok: true; msg: ToChamber } | { ok: false; code: string; message: string };

const num = (v: unknown, lo: number, hi: number, dflt: number): number => {
  const x = typeof v === "number" && Number.isFinite(v) ? v : dflt;
  return Math.min(hi, Math.max(lo, x));
};
const COLOR = /^#[0-9a-fA-F]{6}$/;

/** Validate and normalize a message for the chamber. Out-of-range numbers are clamped; structural problems are errors. */
export function validate(input: unknown): ValidateResult {
  if (typeof input !== "object" || input === null || Array.isArray(input)) return { ok: false, code: "not_object", message: "message must be a JSON object" };
  const m = input as Record<string, unknown>;
  if (m.v !== PROTOCOL_VERSION) return { ok: false, code: "bad_version", message: `protocol version must be ${PROTOCOL_VERSION}` };
  switch (m.type) {
    case "hello":
    case "status":
      return { ok: true, msg: { v: 1, type: m.type } };
    case "heartbeat":
      return { ok: true, msg: { v: 1, type: "heartbeat", t: num(m.t, 0, Number.MAX_SAFE_INTEGER, 0) } };
    case "stop":
      return { ok: true, msg: { v: 1, type: "stop", fade_ms: num(m.fade_ms, RANGES.stop_fade_ms[0], RANGES.stop_fade_ms[1], DEFAULTS.stop_fade_ms) } };
    case "drive": {
      if (!Array.isArray(m.tones)) return { ok: false, code: "bad_tones", message: "tones must be an array" };
      if (m.tones.length > MAX_TONES) return { ok: false, code: "too_many_tones", message: `at most ${MAX_TONES} tones` };
      const tones: Tone[] = [];
      for (const t of m.tones as unknown[]) {
        if (typeof t !== "object" || t === null) return { ok: false, code: "bad_tones", message: "each tone must be an object" };
        const o = t as Record<string, unknown>;
        if (typeof o.f !== "number" || !Number.isFinite(o.f)) return { ok: false, code: "bad_tones", message: "tone frequency must be a number" };
        tones.push({ f: num(o.f, RANGES.f[0], RANGES.f[1], RANGES.f[0]), a: num(o.a, 0, 1, 0), wave: WAVES.includes(o.wave as Wave) ? (o.wave as Wave) : "sine" });
      }
      const out: ToChamber = { v: 1, type: "drive", tones, ramp_ms: num(m.ramp_ms, RANGES.ramp_ms[0], RANGES.ramp_ms[1], DEFAULTS.ramp_ms) };
      if (m.lab === true) out.lab = true;
      return { ok: true, msg: out };
    }
    case "light": {
      const s = m.scene;
      if (typeof s !== "object" || s === null) return { ok: false, code: "bad_scene", message: "scene must be an object" };
      const o = s as Record<string, unknown>;
      if (!LIGHT_MODES.includes(o.mode as LightMode)) return { ok: false, code: "bad_mode", message: `mode must be one of ${LIGHT_MODES.join(", ")}` };
      const colors = o.colors === undefined ? [] : o.colors;
      if (!Array.isArray(colors) || colors.length > MAX_COLORS || !colors.every((c) => typeof c === "string" && COLOR.test(c)))
        return { ok: false, code: "bad_color", message: `colors must be up to ${MAX_COLORS} #rrggbb strings` };
      return {
        ok: true,
        msg: {
          v: 1, type: "light",
          scene: {
            mode: o.mode as LightMode,
            colors: (colors as string[]).map((c) => c.toLowerCase()),
            fade_ms: num(o.fade_ms, RANGES.light_fade_ms[0], RANGES.light_fade_ms[1], DEFAULTS.light_fade_ms),
            brightness: num(o.brightness, 0, 1, DEFAULTS.brightness),
            n: Math.round(num(o.n, RANGES.n[0], RANGES.n[1], DEFAULTS.n)),
            hz: num(o.hz, RANGES.hz[0], RANGES.hz[1], DEFAULTS.hz),
          },
        },
      };
    }
    default:
      return { ok: false, code: "unknown_type", message: "unknown message type" };
  }
}

/** One message per line. */
export const encode = (m: ToChamber | FromChamber): string => JSON.stringify(m) + "\n";

/** Split a byte/text stream into complete lines (keeps the unfinished tail). */
export class LineFramer {
  private buf = "";
  push(chunk: string): string[] {
    this.buf += chunk;
    const out: string[] = [];
    let i: number;
    while ((i = this.buf.indexOf("\n")) >= 0) {
      const line = this.buf.slice(0, i).replace(/\r$/, "");
      this.buf = this.buf.slice(i + 1);
      if (line.trim()) out.push(line);
    }
    if (this.buf.length > 8192) this.buf = ""; // never grow without bound on garbage input
    return out;
  }
}

/** Split an encoded message into BLE-sized pieces. */
export function chunk(text: string, size: number = BLE.chunk): string[] {
  const out: string[] = [];
  for (let i = 0; i < text.length; i += size) out.push(text.slice(i, i + size));
  return out;
}
