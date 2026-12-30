import workletUrl from "@clc/core-audio/worklet?worker&url";
import { AudioEngine } from "@clc/core-audio/engine";
import { measureFrequency, peakAbs, type Layer } from "@clc/core-audio";
import { guardian } from "./safety";

/** One audio engine for the whole app. FADE ALL reaches it through the Safety Guardian. */
let engine: AudioEngine | null = null;

export function getEngine(): AudioEngine | null {
  if (!AudioEngine.supported()) return null;
  if (!engine) {
    engine = new AudioEngine(workletUrl);
    guardian.onFadeAll((ms) => engine?.fadeAll(ms));
  }
  return engine;
}

// Hook for the browser accuracy test (tests/audio_browser.cjs): renders the real worklet offline.
(globalThis as Record<string, unknown>).__clcAudio = {
  render: async (layers: Layer[], seconds: number, opts?: Parameters<typeof AudioEngine.renderOffline>[3]) => {
    const buf = await AudioEngine.renderOffline(workletUrl, layers, seconds, opts);
    return { sr: buf.sampleRate, L: buf.getChannelData(0), R: buf.getChannelData(1) };
  },
  measureFrequency,
  peakAbs,
};
