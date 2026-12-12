import { JUST_RATIOS, SCHUMANN_HZ, TRADITION_BANK } from "./ratios";
import { LAYER_DEFAULTS, type Layer } from "./types";

let uid = 0;
export const newLayerId = () => `L${Date.now().toString(36)}${(uid++).toString(36)}`;
export const layer = (label: string, over: Partial<Layer>): Layer => ({ ...LAYER_DEFAULTS, id: newLayerId(), label, ...over });

export interface Preset {
  id: string;
  name: string;
  group: "basic" | "hemispheric" | "drive" | "tradition";
  /** shown with the preset; claim IDs point into the claims register */
  note: string;
  claimId?: string;
  layers: () => Layer[];
}

export const PRESETS: Preset[] = [
  {
    id: "pure", name: "Pure tone", group: "basic", note: "One sine tone on the listen bus.",
    layers: () => [layer("Tone", { carrierHz: 220, gain: 0.6 })],
  },
  {
    id: "binaural", name: "Binaural beat", group: "basic", claimId: "C-BIN-01",
    note: "Left ear 197 Hz, right ear 203 Hz: a 6 Hz beat you hear in your head. Headphones only.",
    layers: () => [layer("Binaural 6 Hz", { mode: "binaural", carrierHz: 200, beatHz: 6, gain: 0.6 })],
  },
  {
    id: "binaural-stack", name: "Stacked binaural (experimental)", group: "basic", claimId: "C-BIN-01",
    note: "6 Hz on 200 Hz plus 10 Hz on 400 Hz. Stacking is experimental and not research-backed.",
    layers: () => [
      layer("Binaural 6 Hz", { mode: "binaural", carrierHz: 200, beatHz: 6, gain: 0.5 }),
      layer("Binaural 10 Hz", { mode: "binaural", carrierHz: 400, beatHz: 10, gain: 0.35 }),
    ],
  },
  {
    id: "monaural", name: "Monaural beat", group: "basic", claimId: "C-MON-01",
    note: "Two tones summed in both channels: the beat is in the air, so it works on room speakers.",
    layers: () => [layer("Monaural 6 Hz", { mode: "monaural", carrierHz: 200, beatHz: 6, gain: 0.6 })],
  },
  {
    id: "isochronic", name: "Isochronic pulses", group: "basic",
    note: "A 300 Hz tone gated 4 times a second with soft edges. Works on speakers.",
    layers: () => [layer("Isochronic 4/s", { mode: "isochronic", carrierHz: 300, beatHz: 4, duty: 0.5, gain: 0.6 })],
  },
  {
    id: "ear-swap", name: "Ear Swap", group: "hemispheric", claimId: "C-HEMI-01",
    note: "Hemispheric Alternation a: the binaural offset swaps left and right every 30 s with a 3 s crossfade. An experiential audio mode.",
    layers: () => [layer("Ear Swap", { mode: "binaural", carrierHz: 200, beatHz: 6, gain: 0.6, earSwap: { periodS: 30, crossfadeS: 3 }, group: "hemispheric" })],
  },
  {
    id: "bilateral", name: "Bilateral Pulse", group: "hemispheric", claimId: "C-HEMI-01",
    note: "Hemispheric Alternation b: a soft pulse alternates left, right, once a second each side. An experiential audio mode.",
    layers: () => [layer("Bilateral Pulse", { mode: "bilateral", carrierHz: 330, beatHz: 1, gain: 0.5, group: "hemispheric" })],
  },
  {
    id: "bilateral-noise", name: "Bilateral Pulse (soft noise)", group: "hemispheric", claimId: "C-HEMI-01",
    note: "The same alternation with pink-noise pulses instead of a tone.",
    layers: () => [layer("Bilateral noise", { mode: "bilateral", carrierHz: 330, beatHz: 0.8, gain: 0.45, noise: true, group: "hemispheric" })],
  },
  {
    id: "rotating", name: "Rotating Field", group: "hemispheric", claimId: "C-HEMI-01",
    note: "Hemispheric Alternation c: a soft fifth slowly circles your head, once every 10 s. On headphones it uses a 3D (HRTF) panner.",
    layers: () => [
      layer("Root", { carrierHz: 220, gain: 0.4, rotateHz: 0.1, group: "hemispheric" }),
      layer("Fifth", { carrierHz: 330, gain: 0.25, rotateHz: 0.1, group: "hemispheric" }),
    ],
  },
  {
    id: "convergence", name: "Hemisphere Split → Convergence", group: "hemispheric", claimId: "C-HEMI-01",
    note: "Hemispheric Alternation d: a fifth on the left and a major third on the right glide to unison over 10 minutes.",
    layers: () => convergence(220, 10),
  },
  {
    id: "two-freq", name: "Two-frequency forcing 4:5 (experimental)", group: "drive", claimId: "C-EXP-01",
    note: "Drive bus: 40 Hz and 50 Hz for a 12-fold quasipattern. Needs water + glycerin in a shallow layer; plain water may not show it. The flicker guard turns the 50 Hz tone down to 10 % unless Lab mode is on.",
    layers: () => [
      layer("Drive 40 Hz", { bus: "drive", carrierHz: 40, gain: 0.6 }),
      layer("Drive 50 Hz (5:4)", { bus: "drive", carrierHz: 50, gain: 0.5 }),
    ],
  },
  {
    id: "drive-single", name: "Single drive tone", group: "drive",
    note: "Drive bus: one 36 Hz tone for the transducer (the water answers at 18 Hz).",
    layers: () => [layer("Drive 36 Hz", { bus: "drive", carrierHz: 36, gain: 0.6 })],
  },
  {
    id: "schumann", name: "7.83 Hz binaural", group: "tradition", claimId: "C-SCH-01",
    note: "A 7.83 Hz binaural beat. 7.83 Hz is a natural electromagnetic resonance of the Earth; no established health link.",
    layers: () => [layer("7.83 Hz beat", { mode: "binaural", carrierHz: 200, beatHz: SCHUMANN_HZ, gain: 0.6 })],
  },
];

/** Tradition bank presets (spec 4.9): labelled Tradition (not science); no benefit text. */
export const traditionLayer = (hz: (typeof TRADITION_BANK)[number]) => layer(`${hz} Hz (tradition)`, { carrierHz: hz, gain: 0.5 });

/** Hemisphere Split → Convergence: a 3:2 fifth on the left, a 5:4 third on the right, gliding to unison. */
export function convergence(rootHz: number, minutes: number): Layer[] {
  const glide = (to: number) => ({ targetHz: to, durationS: minutes * 60, curve: "ease" as const });
  return [
    layer("Left root", { carrierHz: rootHz, pan: -1, gain: 0.35, group: "hemispheric" }),
    layer("Left fifth → unison", { carrierHz: rootHz * 1.5, pan: -1, gain: 0.25, glide: glide(rootHz), group: "hemispheric" }),
    layer("Right root", { carrierHz: rootHz, pan: 1, gain: 0.35, group: "hemispheric" }),
    layer("Right third → unison", { carrierHz: rootHz * 1.25, pan: 1, gain: 0.25, glide: glide(rootHz), group: "hemispheric" }),
  ];
}

/** Chord from the Ratio Composer as layers; drive chords use the drive bus range. */
export function chordLayers(rootHz: number, ratios: Array<{ p: number; q: number }>, bus: Layer["bus"]): Layer[] {
  const root = layer(`Root ${rootHz.toFixed(1)} Hz`, { carrierHz: rootHz, bus, gain: 0.5 });
  return [
    root,
    ...ratios
      .filter((r) => !(r.p === 1 && r.q === 1))
      .map((r) => {
        const nm = JUST_RATIOS.find((x) => x.p === r.p && x.q === r.q)?.name ?? `${r.p}:${r.q}`;
        return layer(`${nm} (${r.p}/${r.q})`, { carrierHz: (rootHz * r.p) / r.q, bus, gain: 0.35, ratioLock: { p: r.p, q: r.q, toLayer: root.id } });
      }),
  ];
}
