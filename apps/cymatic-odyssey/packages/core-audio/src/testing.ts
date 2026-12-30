import { normalizeStack } from "./stack";
import { ToneBank } from "./dsp";
import type { Layer } from "./types";

export interface Rendered {
  L: Float32Array;
  R: Float32Array;
  D: Float32Array;
  sr: number;
  bank: ToneBank;
  warnings: string[];
}

/** Offline render of a stack through the real oscillator bank (the code the AudioWorklet runs). */
export function renderStack(
  layers: Layer[],
  seconds: number,
  opts: { sr?: number; headphonesOk?: boolean; lab?: boolean; master?: number; fadeS?: number; events?: Array<{ at: number; run: (b: ToneBank) => void }> } = {},
): Rendered {
  const sr = opts.sr ?? 48000;
  const bank = new ToneBank(sr);
  const { layers: res, warnings } = normalizeStack(layers, { headphonesOk: opts.headphonesOk ?? true });
  bank.setStack(res);
  if (opts.lab) bank.handle({ type: "lab", on: true });
  if (opts.master !== undefined) bank.setMaster(opts.master);
  bank.start(opts.fadeS);
  const N = Math.round(seconds * sr);
  const L = new Float32Array(N), R = new Float32Array(N), D = new Float32Array(N), D2 = new Float32Array(N);
  const events = [...(opts.events ?? [])].sort((a, b) => a.at - b.at);
  for (let i = 0; i < N; i += 128) {
    while (events.length && events[0]!.at * sr <= i) events.shift()!.run(bank);
    const f = Math.min(128, N - i);
    bank.process(L.subarray(i, i + f), R.subarray(i, i + f), D.subarray(i, i + f), D2.subarray(i, i + f), null, f);
  }
  return { L, R, D, sr, bank, warnings };
}

export const seg = (x: Float32Array, sr: number, a: number, b: number) => x.subarray(Math.round(a * sr), Math.round(b * sr));
