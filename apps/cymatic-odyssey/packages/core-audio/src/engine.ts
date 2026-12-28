import { dbToGain, MASTER_DEFAULT_GAIN } from "@clc/core-safety";
import type { BankMessage, BankStatus } from "./dsp";
import { normalizeStack } from "./stack";
import type { Layer, StackResult } from "./types";

const DEFAULT_MASTER_DB_INTERNAL = Math.round(20 * Math.log10(MASTER_DEFAULT_GAIN));

/**
 * Browser audio engine (spec 4.1). One AudioContext; the oscillator bank runs in an AudioWorklet.
 *
 *   bank.out0 LISTEN (stereo) ───────────────► listenGain ─┐
 *   bank.out2 SPATIAL (mono) ─► HRTF panner ─► listenGain  ├─ routing ─► clc-limiter ─► analysers ─► speakers
 *   bank.out1 DRIVE (stereo, mono content) ──► driveGain ──┘
 *
 * Routing: "listen" (headphones only), "drive" (transducer amp only), "mix" (both on one output),
 * "split" (left channel = drive, right channel = listen mono, for one stereo amp feeding exciter + speaker).
 * Every path ends in the final look-ahead limiter and the -1 dBFS hard clip.
 */
export type Routing = "listen" | "drive" | "mix" | "split";

type Ctx = BaseAudioContext & { setSinkId?: (id: string) => Promise<void> };

export interface EngineState {
  ready: boolean;
  status: BankStatus | null;
  warnings: string[];
}

export class AudioEngine {
  ctx: AudioContext | null = null;
  private node: AudioWorkletNode | null = null;
  private panner: PannerNode | null = null;
  private gains: Record<string, GainNode> = {};
  private rotTimer: ReturnType<typeof setInterval> | null = null;
  private rotateHz = 0;
  private routing: Routing = "listen";
  private headphonesOk = false;
  private lab = false;
  private layers: Layer[] = [];
  private masterDb = DEFAULT_MASTER_DB_INTERNAL;
  /** second engine that plays only the DRIVE bus on its own output device (a USB audio interface) */
  private driveEng: AudioEngine | null = null;
  private listeners = new Set<(s: EngineState) => void>();
  private limiter: AudioWorkletNode | null = null;
  /** screen-off playback: the guarded output goes to a media element instead of straight to the speakers */
  private bg: { dest: MediaStreamAudioDestinationNode; el: HTMLAudioElement } | null = null;
  analyserL: AnalyserNode | null = null;
  analyserR: AnalyserNode | null = null;
  state: EngineState = { ready: false, status: null, warnings: [] };

  constructor(private readonly workletUrl: string) {}

  static supported(): boolean {
    return typeof AudioContext !== "undefined" && typeof AudioWorkletNode !== "undefined";
  }

  /** Must be called from a user gesture (browsers start audio only after a tap). */
  async init(): Promise<void> {
    if (this.ctx) {
      await this.ctx.resume();
      return;
    }
    const ctx = new AudioContext({ latencyHint: "playback" });
    await ctx.audioWorklet.addModule(this.workletUrl);
    this.ctx = ctx;
    this.build(ctx);
    this.push();
    this.setState({ ready: true });
  }

  /** Same graph in an OfflineAudioContext, for the browser accuracy test (spec 4.13). */
  static async renderOffline(workletUrl: string, layers: Layer[], seconds: number, opts: { headphonesOk?: boolean; routing?: Routing; sampleRate?: number; master?: number } = {}): Promise<AudioBuffer> {
    const sr = opts.sampleRate ?? 48000;
    const ctx = new OfflineAudioContext({ numberOfChannels: 2, length: Math.round(seconds * sr), sampleRate: sr });
    await ctx.audioWorklet.addModule(workletUrl);
    const eng = new AudioEngine(workletUrl);
    eng.headphonesOk = opts.headphonesOk ?? true;
    eng.routing = opts.routing ?? "listen";
    eng.layers = layers;
    const res = normalizeStack(layers, { headphonesOk: eng.headphonesOk });
    const init: BankMessage[] = [{ type: "stack", layers: res.layers }];
    if (opts.master !== undefined) init.push({ type: "master", gain: opts.master });
    init.push({ type: "start" });
    eng.build(ctx, init);
    eng.push();
    return ctx.startRendering();
  }

  private build(ctx: BaseAudioContext, init: BankMessage[] = []) {
    const node = new AudioWorkletNode(ctx, "clc-tone-bank", {
      numberOfInputs: 0,
      numberOfOutputs: 3,
      outputChannelCount: [2, 2, 1],
      processorOptions: { hrtf: this.headphonesOk, init },
    });
    node.port.onmessage = (e: MessageEvent<{ type: string; status: BankStatus }>) => {
      if (e.data.type === "status") this.setState({ status: e.data.status });
    };
    const g = (v = 1) => {
      const n = ctx.createGain();
      n.gain.value = v;
      return n;
    };
    const listen = g(), drive = g(), listenMono = g(), driveMono = g();
    for (const m of [listenMono, driveMono]) {
      m.channelCount = 1;
      m.channelCountMode = "explicit";
      m.channelInterpretation = "speakers";
    }
    const panner = new PannerNode(ctx, { panningModel: "HRTF", distanceModel: "inverse", refDistance: 1, positionX: 0, positionY: 0, positionZ: -1 });
    const limiter = new AudioWorkletNode(ctx, "clc-limiter", { numberOfInputs: 1, numberOfOutputs: 1, outputChannelCount: [2] });
    const merger = ctx.createChannelMerger(2);
    const listenOut = g(), driveOut = g(), splitOut = g(0);
    node.connect(listen, 0);
    node.connect(panner, 2);
    panner.connect(listen);
    node.connect(drive, 1);
    listen.connect(listenOut).connect(limiter);
    drive.connect(driveOut).connect(limiter);
    drive.connect(driveMono).connect(merger, 0, 0);
    listen.connect(listenMono).connect(merger, 0, 1);
    merger.connect(splitOut).connect(limiter);
    const split = ctx.createChannelSplitter(2);
    this.analyserL = ctx.createAnalyser();
    this.analyserR = ctx.createAnalyser();
    this.analyserL.fftSize = this.analyserR.fftSize = 2048;
    limiter.connect(ctx.destination);
    limiter.connect(split);
    split.connect(this.analyserL, 0);
    split.connect(this.analyserR, 1);
    this.node = node;
    this.panner = panner;
    this.limiter = limiter;
    this.gains = { listenOut, driveOut, splitOut };
    this.applyRouting(0);
  }

  private post(msg: BankMessage) {
    this.node?.port.postMessage(msg);
  }

  private setState(p: Partial<EngineState>) {
    this.state = { ...this.state, ...p };
    for (const fn of this.listeners) fn(this.state);
  }

  subscribe(fn: (s: EngineState) => void): () => void {
    this.listeners.add(fn);
    fn(this.state);
    return () => this.listeners.delete(fn);
  }

  /** Normalize (ranges, gates, warnings) and send the stack to the oscillator bank. */
  setLayers(layers: Layer[]): StackResult {
    this.layers = layers;
    this.driveEng?.setLayers(layers);
    return this.push();
  }

  private push(): StackResult {
    const res = normalizeStack(this.layers, { headphonesOk: this.headphonesOk });
    this.post({ type: "stack", layers: res.layers });
    const rot = res.layers.find((l) => l.rotateHz && !l.gated && !l.mute);
    this.rotateHz = rot?.rotateHz ?? 0;
    this.scheduleRotation();
    this.setState({ warnings: res.warnings });
    return res;
  }

  setHeadphonesOk(ok: boolean) {
    this.headphonesOk = ok;
    this.driveEng?.setHeadphonesOk(ok);
    this.post({ type: "hrtf", on: ok });
    this.push();
  }

  setLab(on: boolean) {
    this.lab = on;
    this.driveEng?.setLab(on);
    this.post({ type: "lab", on });
  }

  get labOn() {
    return this.lab;
  }

  setMasterDb(db: number) {
    this.masterDb = db;
    this.post({ type: "master", gain: dbToGain(Math.min(-6, db)) });
    this.driveEng?.setMasterDb(db);
  }

  start() {
    this.post({ type: "start" });
    this.driveEng?.start();
  }

  stop() {
    this.post({ type: "stop" });
    this.driveEng?.stop();
  }

  /** FADE ALL from the Safety Guardian: silence within 2 s. */
  fadeAll(ms = 2000) {
    this.post({ type: "fadeAll", ms });
    this.driveEng?.fadeAll(ms);
  }

  /**
   * DRIVE bus on its own output device (spec 4.1, "USB audio device via setSinkId"). This engine then plays
   * only the listen bus; a second engine plays only the drive bus on the chosen device. null = back to one device.
   * Must be called from a user gesture. Feature-detected: see canChooseOutput().
   */
  async setDriveDevice(deviceId: string | null): Promise<void> {
    if (!deviceId) {
      const d = this.driveEng;
      this.driveEng = null;
      this.applyRouting(0.05);
      if (d) {
        d.fadeAll(300);
        setTimeout(() => void d.close(), 600);
      }
      return;
    }
    const d = this.driveEng ?? new AudioEngine(this.workletUrl);
    await d.init();
    await d.setOutputDevice(deviceId);
    d.setRouting("drive");
    d.setHeadphonesOk(this.headphonesOk);
    d.setLab(this.lab);
    d.setMasterDb(this.masterDb);
    d.setLayers(this.layers);
    if (this.state.status?.running) d.start();
    this.driveEng = d;
    this.applyRouting(0.05);
  }

  get hasDriveDevice() {
    return !!this.driveEng;
  }

  cue(side: "L" | "R") {
    this.post({ type: "cue", side });
  }

  setRouting(r: Routing) {
    this.routing = r;
    this.applyRouting(0.05);
  }

  private applyRouting(rampS: number) {
    const ctx = this.node?.context;
    if (!ctx) return;
    const t = ctx.currentTime;
    const r: Routing = this.driveEng ? "listen" : this.routing; // the drive bus has its own device
    const target = {
      listenOut: r === "listen" || r === "mix" ? 1 : 0,
      driveOut: r === "drive" || r === "mix" ? 1 : 0,
      splitOut: r === "split" ? 1 : 0,
    } as Record<string, number>;
    for (const [k, node] of Object.entries(this.gains)) {
      node.gain.cancelScheduledValues(t);
      node.gain.setValueAtTime(node.gain.value, t);
      node.gain.linearRampToValueAtTime(target[k] ?? 0, t + rampS);
    }
  }

  /** Rotating Field on headphones: move the HRTF panner around the head (0.05-0.2 Hz). */
  private scheduleRotation() {
    if (this.rotTimer) clearInterval(this.rotTimer);
    this.rotTimer = null;
    const ctx = this.node?.context, p = this.panner;
    if (!ctx || !p || !this.rotateHz) return;
    if (ctx instanceof OfflineAudioContext) {
      const steps = Math.ceil(ctx.length / ctx.sampleRate / 0.05);
      for (let i = 0; i <= steps; i++) {
        const t = i * 0.05, a = 2 * Math.PI * this.rotateHz * t;
        p.positionX.linearRampToValueAtTime(Math.sin(a), t);
        p.positionZ.linearRampToValueAtTime(-Math.cos(a), t);
      }
      return;
    }
    const step = () => {
      const t = ctx.currentTime + 0.1, a = 2 * Math.PI * this.rotateHz * t;
      p.positionX.linearRampToValueAtTime(Math.sin(a), t);
      p.positionZ.linearRampToValueAtTime(-Math.cos(a), t);
    };
    step();
    this.rotTimer = setInterval(step, 80);
  }

  /**
   * Keep playing with the screen off (opt-in). The same guarded output (after the master level and the
   * limiter) is sent through an <audio> element, which browsers such as Chrome on Android treat as media:
   * it keeps playing when the screen locks and shows lock-screen controls. Nothing else changes; the sound
   * never plays twice. Must be called from a tap. Returns false where the browser can't do it.
   */
  async setScreenOffPlayback(on: boolean): Promise<boolean> {
    const ctx = this.ctx, lim = this.limiter;
    if (!ctx || !lim) return false;
    if (on && !this.bg) {
      if (typeof ctx.createMediaStreamDestination !== "function" || typeof Audio === "undefined") return false;
      const dest = ctx.createMediaStreamDestination();
      const el = new Audio();
      el.srcObject = dest.stream;
      lim.connect(dest);
      try {
        await el.play();
      } catch {
        lim.disconnect(dest);
        return false;
      }
      lim.disconnect(ctx.destination);
      this.bg = { dest, el };
    } else if (!on && this.bg) {
      lim.connect(ctx.destination);
      lim.disconnect(this.bg.dest);
      this.bg.el.pause();
      this.bg.el.srcObject = null;
      this.bg = null;
    }
    return true;
  }

  get screenOffPlayback() {
    return !!this.bg;
  }

  /** Choose the output device, where the browser allows it (feature-detected, spec 2.3). */
  static canChooseOutput(): boolean {
    return typeof AudioContext !== "undefined" && "setSinkId" in AudioContext.prototype;
  }

  async setOutputDevice(id: string) {
    const ctx = this.ctx as Ctx | null;
    if (ctx?.setSinkId) await ctx.setSinkId(id);
  }

  async close() {
    if (this.rotTimer) clearInterval(this.rotTimer);
    await this.setScreenOffPlayback(false);
    await this.ctx?.close();
    this.ctx = null;
    this.node = null;
    this.setState({ ready: false });
  }
}

export const DEFAULT_MASTER_DB = Math.round(20 * Math.log10(MASTER_DEFAULT_GAIN));
