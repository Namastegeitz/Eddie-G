// Auto graphics: which step down to take when frames are slow. Decisions only, no
// drawing, so tests/unit.mjs can check every case. js/main.js measures and applies.
// Conventional adaptive quality (Build One); nothing neural.

/**
 * The steps Auto can take, best picture first.
 * sharpnessFirst (Settings > Display > Soften first): try High at 85% and 70%
 * sharpness before Medium. Skipped where they would do nothing (the player already
 * picked that sharpness) or drop below one drawn pixel per screen point (too soft
 * on an ordinary PC monitor). Off: High, Medium, Low, as before.
 */
export function autoSteps({ sharpnessFirst = false, userScale = 1, dpr = 1, maxDpr = 2 } = {}) {
  const steps = [{ level: 'high', scale: 1, px: userScale }];
  if (sharpnessFirst) {
    for (const s of [0.85, 0.7]) if (s < userScale && Math.min(dpr, maxDpr) * s >= 1) steps.push({ level: 'high', scale: s, px: s });
  }
  steps.push({ level: 'medium', scale: 1, px: userScale }, { level: 'low', scale: 1, px: userScale });
  return steps;
}

/** Changes when the list of steps does (Sharpness changed, window moved to another screen). */
export const stepsKey = (steps) => steps.map((s) => `${s.level}@${s.scale}`).join();

const nextLevel = (steps, i) => steps.findIndex((s, k) => k > i && s.level !== steps[i].level);

/** Where Auto is now. If that step is gone (a setting changed), the last one at the same level. */
export function stepIndex(steps, level, scale = 1) {
  const exact = steps.findIndex((s) => s.level === level && s.scale === scale);
  if (exact >= 0) return exact;
  return Math.max(0, steps.map((s) => s.level).lastIndexOf(level));
}

/**
 * The next step down. Frame time can fall at most as fast as the pixel count, so a
 * sharpness step that can't reach the target even then is skipped.
 */
export function nextStep(steps, i, fps, target) {
  let j = i + 1;
  if (j >= steps.length) return i;
  while (steps[j].level === steps[i].level && fps * (steps[i].px / steps[j].px) ** 2 < target) j++;
  return j;
}

/**
 * After measuring one 3-second window at step i. prev = { i, fps, base } of the step
 * before, where base is the first step measured at that level. A new level is compared
 * with base, so earlier sharpness steps can't hide how much it helped.
 * prev only fits the list it was made with: drop it when stepsKey changes.
 * Returns { i, prev, done, capped }.
 */
export function probeStep(steps, i, prev, fps, target) {
  if (prev) {
    const sharpnessOnly = steps[i].level === steps[prev.i].level;
    const was = sharpnessOnly ? prev : prev.base;
    if (was.fps >= 20 && fps < was.fps * 1.05) {
      // Fewer pixels didn't help, so pixels aren't what's slow here. Fewer things to
      // draw still might: try the next level before deciding the frame rate is capped.
      if (sharpnessOnly) return { i: nextLevel(steps, i), prev, done: false, capped: false };
      // A lower level didn't help: the browser is capping the frame rate (battery saver,
      // a 30 Hz screen), not the graphics. Go back up and stay.
      return { i: was.i, prev, done: true, capped: true };
    }
  }
  if (fps < target && i < steps.length - 1) {
    const base = prev && steps[prev.base.i].level === steps[i].level ? prev.base : { i, fps };
    return { i: nextStep(steps, i, fps, target), prev: { i, fps, base }, done: false, capped: false };
  }
  return { i, prev, done: true, capped: false };
}

/**
 * While playing, after one 5-second window at step i. Two slow windows in a row take a
 * step down. w = { slow, soft }: slow windows so far, and the frame rate just before a
 * sharpness step (null otherwise). If that step didn't help, the next level follows at
 * once instead of softening further.
 * Returns { i, slow, soft, cooldown, say }: say is 'level', 'soft' or null.
 */
export function watchStep(steps, i, w, fps, target) {
  const isSlow = fps < target;
  if (w.soft != null) {
    if (isSlow && fps < w.soft * 1.05) return { i: nextLevel(steps, i), slow: 0, soft: null, cooldown: 30, say: 'level' };
    return { i, slow: isSlow ? 1 : 0, soft: null, cooldown: 0, say: 'soft' };
  }
  const slow = isSlow ? w.slow + 1 : 0;
  if (slow < 2 || i >= steps.length - 1) return { i, slow, soft: null, cooldown: 0, say: null };
  const j = nextStep(steps, i, fps, target);
  const sharpnessOnly = steps[j].level === steps[i].level;
  return { i: j, slow: 0, soft: sharpnessOnly ? fps : null, cooldown: sharpnessOnly ? 2 : 30, say: sharpnessOnly ? null : 'level' };
}
