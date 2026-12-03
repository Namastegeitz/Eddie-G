/* Deep Field quality per graphics level, and the frame-time rule that steps it down.

   stars: far-field stars that are on screen at once. nebulaScale: resolution of the nebula
   texture (share of the canvas); nebulaEvery / planetEvery: refresh it every N frames.
   shootEvery: seconds between shooting stars. fps: target frame rate of the full scene. */

export const DF_TIERS = {
  low: { stars: 800, nearStars: 6, fliers: 2, cargo: 8, shootEvery: [8, 15], dprCap: 1, nebulaScale: 0.25, nebulaEvery: 4, planetScale: 0.75, planetEvery: 4, octaves: 4, fps: 30 },
  medium: { stars: 2000, nearStars: 9, fliers: 4, cargo: 10, shootEvery: [4, 9], dprCap: 1.5, nebulaScale: 0.34, nebulaEvery: 3, planetScale: 1, planetEvery: 3, octaves: 5, fps: 60 },
  high: { stars: 4000, nearStars: 12, fliers: 6, cargo: 12, shootEvery: [2, 6], dprCap: 2, nebulaScale: 0.5, nebulaEvery: 2, planetScale: 1, planetEvery: 2, octaves: 6, fps: 60 },
  ultra: { stars: 4000, nearStars: 14, fliers: 7, cargo: 14, shootEvery: [2, 6], dprCap: 2, nebulaScale: 0.5, nebulaEvery: 1, planetScale: 1, planetEvery: 1, octaves: 6, fps: 60 },
};

export const TIER_ORDER = ['low', 'medium', 'high', 'ultra'];

/** What a preset changes. bright: final brightness; speed: motion speed; fg: draw the
    ground, UFO and beam; shooters / near: shooting stars and close stars allowed. */
export const PRESETS = {
  full: { bright: 1, speed: 1, fg: true, shooters: true, near: true, traffic: true, fpsCap: 60 },
  sky: { bright: 0.8, speed: 1, fg: false, shooters: true, near: true, traffic: true, fpsCap: 60 },
  calm: { bright: 0.35, speed: 0.25, fg: false, shooters: false, near: false, traffic: false, fpsCap: 30 },
  // A still picture of the sky at full brightness: the sector backdrops (tools/plates).
  plate: { bright: 1, speed: 0, fg: false, shooters: false, near: true, traffic: false, fpsCap: 30 },
};

/**
 * Average-frame-time watch. Feed it the time between animation frames (ms). It answers
 * true once the average of the last `window` frames passes `limitMs`, then starts over.
 * Gaps over 250 ms (a tab switch, a pause) are ignored.
 */
export function createAvgWatch({ window = 120, limitMs = 20 } = {}) {
  let n = 0, sum = 0;
  return (dt) => {
    if (!(dt > 0) || dt > 250) return false;
    n++;
    sum += dt;
    if (n < window) return false;
    const over = sum / n > limitMs;
    n = 0;
    sum = 0;
    return over;
  };
}

/**
 * The next step when frames run long: one tier down while there is one, then a still
 * picture ('static'). Only Auto steps down; a level the player chose is kept (null).
 */
export function stepDown(tier, auto) {
  if (!auto) return null;
  const i = TIER_ORDER.indexOf(tier);
  return i > 0 ? TIER_ORDER[i - 1] : 'static';
}

/** Pixel ratio for a tier: the device's, capped (2 High/Ultra, 1.5 Medium, 1 Low). */
export function dprFor(tier, deviceDpr = 1) {
  return Math.max(1, Math.min(deviceDpr || 1, (DF_TIERS[tier] || DF_TIERS.medium).dprCap));
}
