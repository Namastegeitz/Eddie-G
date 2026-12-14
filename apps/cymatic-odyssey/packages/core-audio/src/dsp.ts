import {
  AUDIO, dbToGain, driveLowFrequencyCap, guardDriveTones, guardRamp, HARD_CEILING_GAIN, MASTER_DEFAULT_GAIN, type DriveTone,
} from "@clc/core-safety";
import { PeakLimiter } from "./limiter";
import { PinkNoise } from "./noise";
import type { GlideCurve, ResolvedLayer, Waveform } from "./types";

/**
 * The oscillator bank (spec 4.1). Sample-accurate and phase-continuous: every oscillator integrates its
 * own frequency sample by sample, so glides and parameter changes never jump. Every level change is a
 * ramp of at least 20 ms. The same class runs inside the AudioWorklet and in the Node tests.
 *
 * Outputs per sample: LISTEN (stereo), DRIVE (mono, for the transducer), SPATIAL (mono, layers that the
 * browser rotates with an HRTF panner when headphones are confirmed). LISTEN and DRIVE each end in a
 * look-ahead limiter and the -1 dBFS hard clip.
 */

const TAU = 2 * Math.PI;
const MAX_MASTER = dbToGain(-6);

export function waveSample(w: Waveform, p: number): number {
  if (w === "triangle") return (2 / Math.PI) * Math.asin(Math.sin(p));
  if (w === "soft-square") return Math.tanh(3 * Math.sin(p)) / Math.tanh(3);
  return Math.sin(p);
}

/** Raised-cosine gate: open for `duty` of the cycle, edges of `edge` (fraction of the cycle) each. */
export function gateEnvelope(u: number, duty: number, edge: number): number {
  if (u < edge) return 0.5 - 0.5 * Math.cos((Math.PI * u) / edge);
  if (u < duty - edge) return 1;
  if (u < duty) return 0.5 - 0.5 * Math.cos((Math.PI * (duty - u)) / edge);
  return 0;
}

/** Gate edge length in seconds: 20 % of the open time, between 5 ms and 30 ms, never more than half the open time. */
export function gateEdgeSeconds(rateHz: number, duty: number): number {
  const open = duty / rateHz;
  return Math.min(open / 2, Math.max(AUDIO.minGateEdgeS, Math.min(0.03, 0.2 * open)));
}

function curveValue(curve: GlideCurve, from: number, to: number, u: number): number {
  if (curve === "linear") return from + (to - from) * u;
  const v = curve === "ease" ? 0.5 - 0.5 * Math.cos(Math.PI * u) : u;
  return from * Math.pow(to / from, v);
}

class Ramp {
  value: number;
  private target: number;
  private step = 0;
  private left = 0;
  constructor(v: number, private readonly samples: number) {
    this.value = v;
    this.target = v;
  }
  set(target: number, samples = this.samples) {
    if (target === this.target && this.left === 0 && this.value === target) return;
    this.target = target;
    this.left = Math.max(1, Math.round(samples));
    this.step = (target - this.value) / this.left;
  }
  next(): number {
    if (this.left > 0) {
      this.value += this.step;
      if (--this.left === 0) this.value = this.target;
    }
    return this.value;
  }
  get settled() {
    return this.left === 0;
  }
  get goal() {
    return this.target;
  }
}

interface GlideSeg {
  from: number;
  to: number;
  start: number;
  len: number;
  curve: GlideCurve;
}

const effGain = (l: ResolvedLayer, anySolo: boolean) => (l.mute || l.gated || (anySolo && !l.solo) ? 0 : l.gain);
const glideKey = (l: ResolvedLayer) => JSON.stringify([l.carrierHz, l.glide ?? null]);
const voiceKey = (l: ResolvedLayer) => `${l.mode}|${l.waveform}|${l.noise ? 1 : 0}`;

class Voice {
  f: number;
  glide: GlideSeg | null = null;
  gKey: string;
  readonly vKey: string;
  readonly beat: Ramp;
  readonly g: Ramp;
  readonly pan: Ramp;
  readonly dScale = [new Ramp(1, 1), new Ramp(1, 1)] as const;
  p0 = 0;
  p1 = 0;
  p2 = 0;
  pg = 0;
  pgD = 0;
  pl = 0;
  pr = 0;
  pb = 0;
  readonly born: number;
  dying = false;
  readonly noise: PinkNoise;

  constructor(public L: ResolvedLayer, public readonly sr: number, n: number, anySolo: boolean, seed: number) {
    const ramp = AUDIO.minParamRampS * sr * 1.5;
    this.f = L.carrierHz;
    this.gKey = glideKey(L);
    this.vKey = voiceKey(L);
    this.beat = new Ramp(L.beatHz, 0.5 * sr);
    this.g = new Ramp(0, ramp);
    this.g.set(effGain(L, anySolo));
    this.pan = new Ramp(L.pan, ramp);
    this.born = n;
    this.noise = new PinkNoise(seed);
    for (const r of this.dScale) r.set(1, 0.02 * sr);
    if (L.glide) this.glide = { from: L.carrierHz, to: L.glide.targetHz, start: n, len: Math.max(1, L.glide.durationS * sr), curve: L.glide.curve ?? "exponential" };
  }

  update(L: ResolvedLayer, n: number, anySolo: boolean) {
    const k = glideKey(L);
    if (k !== this.gKey) {
      this.gKey = k;
      if (L.glide) this.glide = { from: this.f, to: L.glide.targetHz, start: n, len: Math.max(1, L.glide.durationS * this.sr), curve: L.glide.curve ?? "exponential" };
      else if (Math.abs(L.carrierHz - this.f) > 1e-9) this.glide = { from: this.f, to: L.carrierHz, start: n, len: 0.05 * this.sr, curve: "exponential" };
    }
    this.L = L;
    this.beat.set(L.beatHz);
    this.g.set(effGain(L, anySolo));
    this.pan.set(L.pan);
  }

  freqAt(n: number): number {
    const gl = this.glide;
    if (gl) {
      const u = (n - gl.start) / gl.len;
      if (u >= 1) {
        this.f = gl.to;
        this.glide = null;
      } else this.f = curveValue(gl.curve, gl.from, gl.to, Math.max(0, u));
    }
    return this.f;
  }

  /** drive tones this voice puts on the DRIVE bus right now (for the beat guard) */
  driveTones(): DriveTone[] {
    const L = this.L;
    if (L.bus === "listen" || this.dying) return [];
    const a = this.g.goal;
    if (L.mode === "monaural") return [{ f: this.f - this.beat.value / 2, a: a / 2 }, { f: this.f + this.beat.value / 2, a: a / 2 }];
    if (L.mode === "pure" || L.mode === "isochronic") return [{ f: this.f, a }];
    return [];
  }
}

export interface BankStatus {
  t: number;
  running: boolean;
  fading: "in" | "out" | null;
  master: number;
  lab: boolean;
  /** beats on the DRIVE bus the guard found (after its fix), and whether it had to turn a tone down */
  driveBeats: Array<{ deltaHz: number; source: "drive" | "subharmonic" }>;
  driveLimited: boolean;
  listenMinGain: number;
  driveMinGain: number;
  clipped: number;
}

export type BankMessage =
  | { type: "stack"; layers: ResolvedLayer[] }
  | { type: "start"; fadeS?: number }
  | { type: "stop"; fadeS?: number }
  | { type: "fadeAll"; ms?: number }
  | { type: "master"; gain: number }
  | { type: "lab"; on: boolean }
  | { type: "hrtf"; on: boolean }
  | { type: "cue"; side: "L" | "R" };

export class ToneBank {
  private voices: Voice[] = [];
  private n = 0;
  private mFrom = 0;
  private mTo = 0;
  private mStart = 0;
  private mLen = 1;
  private masterTarget = MASTER_DEFAULT_GAIN;
  private running = false;
  private fading: "in" | "out" | null = null;
  private lab = false;
  private hrtf = false;
  private seed = 1;
  private cue: { side: "L" | "R"; start: number; len: number } | null = null;
  private driveBeats: BankStatus["driveBeats"] = [];
  private driveLimited = false;
  private readonly listenLim: PeakLimiter;
  private readonly driveLim: PeakLimiter;
  private readonly monoScratch: Float32Array;

  constructor(readonly sr: number, opts: { hrtf?: boolean } = {}) {
    this.hrtf = !!opts.hrtf;
    this.listenLim = new PeakLimiter(sr);
    this.driveLim = new PeakLimiter(sr);
    this.monoScratch = new Float32Array(4096);
  }

  handle(msg: BankMessage) {
    switch (msg.type) {
      case "stack": return this.setStack(msg.layers);
      case "start": return this.start(msg.fadeS);
      case "stop": return this.stop(msg.fadeS);
      case "fadeAll": return this.fadeAll(msg.ms);
      case "master": return this.setMaster(msg.gain);
      case "lab": this.lab = !!msg.on; return;
      case "hrtf": this.hrtf = !!msg.on; return;
      case "cue": this.cue = { side: msg.side, start: this.n, len: Math.round(0.9 * this.sr) }; return;
    }
  }

  setStack(layers: ResolvedLayer[]) {
    const anySolo = layers.some((l) => l.solo && !l.mute && !l.gated);
    const next: Voice[] = [];
    const used = new Set<Voice>();
    for (const l of layers) {
      const v = this.voices.find((x) => !x.dying && x.L.id === l.id && !used.has(x));
      if (v && v.vKey === voiceKey(l)) {
        v.update(l, this.n, anySolo);
        used.add(v);
        next.push(v);
      } else {
        // new layer, or its mode/waveform changed: fade the old voice out and a fresh one in (no click)
        next.push(new Voice(l, this.sr, this.n, anySolo, this.seed++ * 0x9e3779b1));
      }
    }
    for (const v of this.voices) {
      if (!used.has(v)) {
        v.dying = true;
        v.g.set(0);
        next.push(v);
      }
    }
    this.voices = next;
  }

  private masterAt(n: number): number {
    const u = (n - this.mStart) / this.mLen;
    if (u >= 1) {
      if (this.fading === "out" && this.mTo === 0) this.running = false;
      if (this.fading) this.fading = null;
      return this.mTo;
    }
    return this.mFrom + (this.mTo - this.mFrom) * Math.max(0, u);
  }

  private rampMaster(to: number, seconds: number) {
    this.mFrom = this.masterAt(this.n);
    this.mTo = to;
    this.mStart = this.n;
    this.mLen = Math.max(1, Math.round(seconds * this.sr));
  }

  /** Fade in over at least 2 s (spec 4.1). */
  start(fadeS: number = AUDIO.minFadeInS) {
    this.rampMaster(this.masterTarget, guardRamp({ kind: "in", seconds: fadeS }));
    this.running = true;
    this.fading = "in";
  }

  /** Fade out over at least 3 s. */
  stop(fadeS: number = AUDIO.minFadeOutS) {
    if (!this.running) return;
    this.rampMaster(0, guardRamp({ kind: "out", seconds: fadeS }));
    this.fading = "out";
  }

  /** FADE ALL: emergency fade to silence (2 s, as SafetyGuardian.fadeAll). */
  fadeAll(ms = 2000) {
    if (!this.running) return;
    this.rampMaster(0, Math.max(0.05, ms / 1000));
    this.fading = "out";
  }

  setMaster(gain: number) {
    this.masterTarget = Math.min(MAX_MASTER, Math.max(0, gain));
    if (!this.running || this.fading === "out") return;
    if (this.fading === "in") {
      // keep the fade-in's end time, retarget its level
      const end = this.mStart + this.mLen;
      this.mFrom = this.masterAt(this.n);
      if (this.fading !== "in") return this.rampMaster(this.masterTarget, 0.05);
      this.mTo = this.masterTarget;
      this.mStart = this.n;
      this.mLen = Math.max(1, end - this.n);
    } else this.rampMaster(this.masterTarget, 0.05);
  }

  status(): BankStatus {
    const master = this.masterAt(this.n); // first: it settles a finished fade (running/fading)
    return {
      t: this.n / this.sr,
      running: this.running,
      fading: this.fading,
      master,
      lab: this.lab,
      driveBeats: this.driveBeats,
      driveLimited: this.driveLimited,
      listenMinGain: this.listenLim.minGain,
      driveMinGain: this.driveLim.minGain,
      clipped: this.listenLim.clipped + this.driveLim.clipped,
    };
  }

  /** Live drive-bus beat guard, once per block, on the frequencies playing right now (glides included). */
  private guardDrive() {
    const tones: DriveTone[] = [];
    const owners: Array<[Voice, number]> = [];
    for (const v of this.voices) {
      v.driveTones().forEach((t, i) => {
        tones.push(t);
        owners.push([v, i]);
      });
    }
    if (tones.length < 2) {
      this.driveBeats = [];
      this.driveLimited = false;
      for (const v of this.voices) for (const r of v.dScale) r.set(1);
      return;
    }
    const res = guardDriveTones(tones, this.lab ? "lab" : "limit");
    this.driveBeats = res.findings.map((f) => ({ deltaHz: f.deltaHz, source: f.source }));
    this.driveLimited = !this.lab && res.changed;
    res.tones.forEach((t, k) => {
      const [v, i] = owners[k]!;
      const a0 = tones[k]!.a;
      v.dScale[i]!.set(a0 > 0 ? Math.min(1, t.a / a0) : 1);
    });
  }

  /**
   * Render one block. lL/lR: LISTEN stereo. dL/dR: DRIVE (the same mono signal on both). sp: SPATIAL mono
   * (null when the host has no HRTF panner; rotating layers are then panned in stereo here).
   */
  process(lL: Float32Array, lR: Float32Array, dL: Float32Array, dR: Float32Array, sp: Float32Array | null, frames = lL.length) {
    const sr = this.sr;
    const useSp = this.hrtf && !!sp;
    if (this.monoScratch.length < frames) throw new RangeError("block too large");
    this.guardDrive();
    for (let i = 0; i < frames; i++) {
      const n = this.n + i;
      const m = this.running ? this.masterAt(n) : 0;
      let L = 0, R = 0, D = 0, S = 0;
      for (const v of this.voices) {
        const Ly = v.L;
        const f = v.freqAt(n);
        const beat = v.beat.next();
        const g = v.g.next();
        const pan = v.pan.next();
        const ds0 = v.dScale[0].next(), ds1 = v.dScale[1].next();
        if (g === 0 && v.g.settled) {
          // silent: keep phases moving so a later fade-in stays continuous
          v.p0 = (v.p0 + (TAU * f) / sr) % TAU;
          continue;
        }
        let amp = g;
        if (Ly.slowLFO) {
          v.pl += Ly.slowLFO.hz / sr;
          if (v.pl >= 1) v.pl -= 1;
          amp *= 1 - Ly.slowLFO.depth * (0.5 - 0.5 * Math.cos(TAU * v.pl));
        }
        const toListen = Ly.bus !== "drive";
        const toDrive = Ly.bus !== "listen";
        const lf = toDrive ? driveLowFrequencyCap(f) : 1;
        let mono = 0; // signal to pan (listen) and to drive
        let monoD = 0;
        let stereo = false;
        switch (Ly.mode) {
          case "pure": {
            v.p0 += (TAU * f) / sr;
            if (v.p0 >= TAU) v.p0 -= TAU;
            mono = waveSample(Ly.waveform, v.p0);
            monoD = mono * ds0;
            break;
          }
          case "monaural": {
            v.p1 += (TAU * (f - beat / 2)) / sr;
            v.p2 += (TAU * (f + beat / 2)) / sr;
            if (v.p1 >= TAU) v.p1 -= TAU;
            if (v.p2 >= TAU) v.p2 -= TAU;
            const s1 = waveSample(Ly.waveform, v.p1), s2 = waveSample(Ly.waveform, v.p2);
            mono = 0.5 * (s1 + s2);
            monoD = 0.5 * (s1 * ds0 + s2 * ds1);
            break;
          }
          case "isochronic": {
            v.p0 += (TAU * f) / sr;
            if (v.p0 >= TAU) v.p0 -= TAU;
            const s = waveSample(Ly.waveform, v.p0);
            const duty = Ly.duty ?? 0.5;
            v.pg += beat / sr;
            if (v.pg >= 1) v.pg -= 1;
            mono = s * gateEnvelope(v.pg, duty, gateEdgeSeconds(beat, duty) * beat);
            if (toDrive) {
              const rd = Ly.driveRateHz || beat;
              v.pgD += rd / sr;
              if (v.pgD >= 1) v.pgD -= 1;
              monoD = s * gateEnvelope(v.pgD, duty, gateEdgeSeconds(rd, duty) * rd) * ds0;
            }
            break;
          }
          case "binaural": {
            v.p1 += (TAU * (f - beat / 2)) / sr;
            v.p2 += (TAU * (f + beat / 2)) / sr;
            if (v.p1 >= TAU) v.p1 -= TAU;
            if (v.p2 >= TAU) v.p2 -= TAU;
            const s1 = waveSample(Ly.waveform, v.p1), s2 = waveSample(Ly.waveform, v.p2);
            let th = 0;
            if (Ly.earSwap) {
              const t = (n - v.born) / sr, P = Ly.earSwap.periodS, X = Ly.earSwap.crossfadeS;
              const k = Math.floor(t / P), within = t - k * P;
              const cur = (k % 2) * (Math.PI / 2);
              th = k >= 1 && within < X ? ((k - 1) % 2) * (Math.PI / 2) + (cur - ((k - 1) % 2) * (Math.PI / 2)) * (within / X) : cur;
            }
            const a = Math.cos(th), b = Math.sin(th);
            L += amp * m * (a * s1 + b * s2);
            R += amp * m * (b * s1 + a * s2);
            stereo = true;
            break;
          }
          case "bilateral": {
            v.pb += beat / sr;
            if (v.pb >= 1) v.pb -= 1;
            const half = v.pb < 0.5 ? 0 : 1;
            const u = (v.pb - half * 0.5) / 0.5;
            const env = u < 0.8 ? 0.5 - 0.5 * Math.cos((TAU * u) / 0.8) : 0;
            let s: number;
            if (Ly.noise) s = v.noise.next();
            else {
              v.p0 += (TAU * f) / sr;
              if (v.p0 >= TAU) v.p0 -= TAU;
              s = waveSample(Ly.waveform, v.p0);
            }
            if (half === 0) L += amp * m * env * s;
            else R += amp * m * env * s;
            stereo = true;
            break;
          }
        }
        if (!stereo && toListen) {
          if (Ly.rotateHz) {
            v.pr += Ly.rotateHz / sr;
            if (v.pr >= 1) v.pr -= 1;
            if (useSp) {
              S += amp * m * mono;
            } else {
              const th = ((Math.sin(TAU * v.pr) + 1) * Math.PI) / 4;
              L += amp * m * mono * Math.cos(th);
              R += amp * m * mono * Math.sin(th);
            }
          } else {
            const th = ((pan + 1) * Math.PI) / 4;
            L += amp * m * mono * Math.cos(th);
            R += amp * m * mono * Math.sin(th);
          }
        }
        if (toDrive) D += amp * m * lf * monoD;
      }
      if (this.cue) {
        const k = n - this.cue.start;
        if (k >= this.cue.len) this.cue = null;
        else {
          const t = k / sr, edge = 0.04, dur = this.cue.len / sr;
          const env = t < edge ? 0.5 - 0.5 * Math.cos((Math.PI * t) / edge) : t > dur - edge ? 0.5 - 0.5 * Math.cos((Math.PI * (dur - t)) / edge) : 1;
          const s = 0.1 * env * Math.sin(TAU * 600 * t);
          if (this.cue.side === "L") L += s;
          else R += s;
        }
      }
      lL[i] = L;
      lR[i] = R;
      dL[i] = D;
      if (sp) sp[i] = useSp ? S : 0;
    }
    this.n += frames;
    this.voices = this.voices.filter((v) => !(v.dying && v.g.settled && v.g.value === 0));
    this.listenLim.process(lL, lR, frames);
    const mono = this.monoScratch.subarray(0, frames);
    mono.set(dL.subarray(0, frames));
    this.driveLim.process(mono, mono, frames);
    for (let i = 0; i < frames; i++) {
      const y = Math.max(-HARD_CEILING_GAIN, Math.min(HARD_CEILING_GAIN, mono[i]!));
      dL[i] = y;
      dR[i] = y;
    }
  }
}
