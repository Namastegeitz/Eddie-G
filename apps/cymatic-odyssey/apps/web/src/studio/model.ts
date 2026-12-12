export {
  A4_CHOICES, clampA4, layer, normalizeStack, PRESETS, TRADITION_BANK, traditionLayer, type Layer, type Preset,
} from "@clc/core-audio";

export const AUDIO_LIMITS_NOTE =
  "Sound starts at -18 dBFS, fades in over 2 s and out over 3 s, and never goes above -1 dBFS. FADE ALL (top right) fades everything to silence in 2 s.";
