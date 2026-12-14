/// <reference lib="es2022" />
/**
 * AudioWorklet processors. Load with audioContext.audioWorklet.addModule(url):
 *  - "clc-tone-bank": the oscillator bank. Outputs: [LISTEN stereo, DRIVE stereo (mono on both), SPATIAL mono].
 *  - "clc-limiter": a final stereo look-ahead limiter + -1 dBFS hard clip for the mixed output.
 */
import { ToneBank, type BankMessage } from "./dsp";
import { PeakLimiter } from "./limiter";

declare const sampleRate: number;
declare function registerProcessor(name: string, ctor: unknown): void;
declare class AudioWorkletProcessor {
  readonly port: MessagePort;
  constructor(options?: unknown);
}

class ToneBankProcessor extends AudioWorkletProcessor {
  private readonly bank: ToneBank;
  private lastStatus = 0;
  private readonly spare = new Float32Array(128);
  constructor(options: { processorOptions?: { hrtf?: boolean; init?: BankMessage[] } }) {
    super(options);
    this.bank = new ToneBank(sampleRate, { hrtf: options?.processorOptions?.hrtf });
    // Messages given at construction apply before the first sample. An OfflineAudioContext renders faster
    // than real time, so port messages could arrive after the audio is already rendered.
    for (const m of options?.processorOptions?.init ?? []) this.bank.handle(m);
    this.port.onmessage = (e: MessageEvent<BankMessage | { type: "status?" }>) => {
      if (e.data.type === "status?") this.port.postMessage({ type: "status", status: this.bank.status() });
      else this.bank.handle(e.data);
    };
  }
  process(_inputs: Float32Array[][], outputs: Float32Array[][]): boolean {
    const [listen, drive, spatial] = outputs;
    const lL = listen![0]!, lR = listen![1] ?? listen![0]!;
    const frames = lL.length;
    const spare = this.spare.length >= frames ? this.spare : new Float32Array(frames);
    const dL = drive?.[0] ?? spare, dR = drive?.[1] ?? dL;
    this.bank.process(lL, lR, dL, dR, spatial?.[0] ?? null, frames);
    const t = currentFrameSeconds();
    if (t - this.lastStatus > 0.25) {
      this.lastStatus = t;
      this.port.postMessage({ type: "status", status: this.bank.status() });
    }
    return true;
  }
}

declare const currentTime: number;
const currentFrameSeconds = () => currentTime;

class LimiterProcessor extends AudioWorkletProcessor {
  private readonly lim = new PeakLimiter(sampleRate);
  process(inputs: Float32Array[][], outputs: Float32Array[][]): boolean {
    const inp = inputs[0], out = outputs[0]!;
    const L = out[0]!, R = out[1] ?? out[0]!;
    if (!inp || inp.length === 0) {
      L.fill(0);
      R.fill(0);
    } else {
      L.set(inp[0]!);
      R.set(inp[1] ?? inp[0]!);
    }
    this.lim.process(L, R, L.length);
    return true;
  }
}

registerProcessor("clc-tone-bank", ToneBankProcessor);
registerProcessor("clc-limiter", LimiterProcessor);
