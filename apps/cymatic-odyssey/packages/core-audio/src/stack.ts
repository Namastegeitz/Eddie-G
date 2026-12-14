import { AUDIO, guardBinaural, guardModulationHz } from "@clc/core-safety";
import type { Layer, ResolvedLayer, StackContext, StackResult } from "./types";
import { needsHeadphones } from "./types";

const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, Number.isFinite(v) ? v : lo));

/** Frequency range a layer may use, from its bus (spec 4.2: listen 20-2000 Hz; drive 5-1440 Hz, raised from 5-200 at Eddie's request). */
export function carrierRange(l: Pick<Layer, "bus" | "mode">): readonly [number, number] {
  if (l.mode === "binaural") return AUDIO.binauralCarrierHz;
  if (l.bus === "drive") return AUDIO.driveHz;
  if (l.bus === "both") return [AUDIO.listenHz[0], AUDIO.driveHz[1]];
  return AUDIO.listenHz;
}

/** carrierHz of ratio-locked layers follows the layer it's locked to (chains allowed, cycles ignored). */
export function resolveRatioLocks(layers: Layer[], warnings: string[] = []): Layer[] {
  const out = layers.map((l) => ({ ...l }));
  const byId = new Map(out.map((l) => [l.id, l]));
  for (const l of out) {
    if (!l.ratioLock) continue;
    const seen = new Set([l.id]);
    let cur: Layer | undefined = l;
    let factor = 1;
    while (cur?.ratioLock) {
      const { p, q, toLayer } = cur.ratioLock;
      if (!(p > 0 && q > 0)) break;
      if (seen.has(toLayer)) {
        warnings.push(`${l.label}: ratio lock forms a loop, ignored`);
        factor = NaN;
        break;
      }
      seen.add(toLayer);
      factor *= p / q;
      cur = byId.get(toLayer);
      if (!cur) {
        warnings.push(`${l.label}: locked to a layer that no longer exists, ignored`);
        factor = NaN;
        break;
      }
    }
    if (cur && Number.isFinite(factor) && cur !== l) l.carrierHz = cur.carrierHz * factor;
  }
  return out;
}

/** Apply every range rule and safety gate. The result is exactly what the oscillator bank plays. */
export function normalizeStack(input: Layer[], ctx: StackContext): StackResult {
  const warnings: string[] = [];
  let layers = input;
  if (layers.length > AUDIO.maxLayers) {
    warnings.push(`Only ${AUDIO.maxLayers} layers can play at once; the rest are ignored.`);
    layers = layers.slice(0, AUDIO.maxLayers);
  }
  layers = resolveRatioLocks(layers, warnings);
  const resolved = layers.map((raw): ResolvedLayer => {
    const l: ResolvedLayer = { ...raw, gated: false, driveRateHz: 0 };
    l.gain = clamp(l.gain, 0, 1);
    l.pan = clamp(l.pan, -1, 1);
    if ((l.mode === "binaural" || l.mode === "bilateral") && l.bus !== "listen") {
      warnings.push(`${l.label}: ${l.mode} layers are for the ears only, so this one plays on the listen bus.`);
      l.bus = "listen";
    }
    const [lo, hi] = carrierRange(l);
    const c0 = l.carrierHz;
    l.carrierHz = clamp(l.carrierHz, lo, hi);
    if (Math.abs(c0 - l.carrierHz) > 1e-9) warnings.push(`${l.label}: frequency held at ${l.carrierHz} Hz (allowed ${lo}-${hi} Hz on this bus).`);
    if (l.glide) {
      l.glide = { ...l.glide, targetHz: clamp(l.glide.targetHz, lo, hi), durationS: clamp(l.glide.durationS, AUDIO.minParamRampS, 4 * 3600) };
    }
    switch (l.mode) {
      case "binaural": {
        const b = guardBinaural(l.carrierHz, l.beatHz);
        if (b.clamped) warnings.push(`${l.label}: binaural beat held to ${AUDIO.binauralBeatHz[0]}-${AUDIO.binauralBeatHz[1]} Hz on a ${AUDIO.binauralCarrierHz[0]}-${AUDIO.binauralCarrierHz[1]} Hz carrier.`);
        l.carrierHz = b.carrierHz;
        l.beatHz = b.beatHz;
        break;
      }
      case "monaural":
        l.beatHz = clamp(l.beatHz, AUDIO.binauralBeatHz[0], AUDIO.binauralBeatHz[1]);
        break;
      case "isochronic": {
        l.beatHz = clamp(l.beatHz, AUDIO.isochronicRateHz[0], AUDIO.isochronicRateHz[1]);
        l.duty = clamp(l.duty ?? 0.5, AUDIO.isochronicDuty[0], AUDIO.isochronicDuty[1]);
        if (l.bus !== "listen") {
          const g = guardModulationHz(l.beatHz);
          l.driveRateHz = g.hz;
          if (g.clamped) warnings.push(`${l.label}: on the drive bus the pulse rate is slowed to ${g.hz} Hz, so the light on the wall can't flicker at ${l.beatHz} Hz.`);
        }
        break;
      }
      case "bilateral":
        l.beatHz = clamp(l.beatHz, AUDIO.bilateralRateHz[0], AUDIO.bilateralRateHz[1]);
        break;
      default:
        break;
    }
    if (l.slowLFO) l.slowLFO = { hz: clamp(l.slowLFO.hz, 0.01, AUDIO.slowLfoMaxHz), depth: clamp(l.slowLFO.depth, 0, 0.9) };
    if (l.rotateHz !== undefined) {
      if (l.mode === "binaural" || l.mode === "bilateral") delete l.rotateHz; // they already place sound in each ear
      else l.rotateHz = clamp(l.rotateHz, AUDIO.rotateHz[0], AUDIO.rotateHz[1]);
    }
    if (l.earSwap) {
      const periodS = clamp(l.earSwap.periodS, 4, 600);
      l.earSwap = { periodS, crossfadeS: clamp(l.earSwap.crossfadeS, 1, periodS / 2) };
      if (l.mode !== "binaural") delete l.earSwap;
    }
    if (needsHeadphones(l) && !ctx.headphonesOk) {
      l.gated = true;
      warnings.push(`${l.label}: needs headphones. Run the Headphone Check to turn it on.`);
    }
    return l;
  });
  if (resolved.filter((l) => l.mode === "binaural" && !l.gated && !l.mute).length > 1) {
    warnings.push("Stacked binaural layers are experimental; there's no research on stacking them.");
  }
  return { layers: resolved, warnings };
}
