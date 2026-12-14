/** Tone Stack data model (spec 4.2). One stack has up to 8 layers. */
export type Bus = "listen" | "drive" | "both";
export type LayerMode = "pure" | "binaural" | "monaural" | "isochronic" | "bilateral";
export type Waveform = "sine" | "triangle" | "soft-square";
export type GlideCurve = "linear" | "exponential" | "ease";

export interface Glide {
  targetHz: number;
  durationS: number;
  curve?: GlideCurve;
}
/** Slow swell: the layer's level dips by `depth` (0..0.9) and returns, at ≤0.5 Hz. */
export interface SlowLfo {
  hz: number;
  depth: number;
}
/** carrierHz = (other layer's carrierHz) · p / q */
export interface RatioLock {
  p: number;
  q: number;
  toLayer: string;
}
/** Hemispheric Alternation a: the binaural offset swaps L↔R every periodS with an equal-power crossfade. */
export interface EarSwap {
  periodS: number;
  crossfadeS: number;
}

export interface Layer {
  id: string;
  label: string;
  bus: Bus;
  mode: LayerMode;
  carrierHz: number;
  /** binaural / monaural: beat Δ (Hz). isochronic: gate rate (Hz). bilateral: L→R cycles per second. */
  beatHz: number;
  waveform: Waveform;
  /** 0..1 */
  gain: number;
  /** -1 (left) .. 1 (right); ignored by binaural and bilateral */
  pan: number;
  glide?: Glide;
  slowLFO?: SlowLfo;
  ratioLock?: RatioLock;
  mute?: boolean;
  solo?: boolean;
  /** isochronic duty cycle, 0.4..0.6 */
  duty?: number;
  earSwap?: EarSwap;
  /** Hemispheric Alternation c: the layer circles the head at 0.05..0.2 Hz */
  rotateHz?: number;
  /** bilateral: pink-noise pulses instead of a soft tone */
  noise?: boolean;
  /** layers made by the Hemispheric Alternation suite; gated by the Headphone Check like binaural */
  group?: "hemispheric";
}

/** A layer after the Safety Guardian and the range rules: what the DSP actually plays. */
export interface ResolvedLayer extends Layer {
  /** muted because the Headphone Check hasn't passed (binaural and hemispheric modes) */
  gated: boolean;
  /** isochronic rate actually used on the DRIVE bus (modulation guard: ≤3 Hz) */
  driveRateHz: number;
}

export interface StackContext {
  headphonesOk: boolean;
}

export interface StackResult {
  layers: ResolvedLayer[];
  warnings: string[];
}

export const LAYER_DEFAULTS: Omit<Layer, "id" | "label"> = {
  bus: "listen",
  mode: "pure",
  carrierHz: 220,
  beatHz: 6,
  waveform: "sine",
  gain: 0.5,
  pan: 0,
};

export const needsHeadphones = (l: Pick<Layer, "mode" | "earSwap" | "rotateHz" | "group">) =>
  l.mode === "binaural" || l.mode === "bilateral" || !!l.earSwap || !!l.rotateHz || l.group === "hemispheric";
