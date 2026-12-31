// Shared building blocks for the monkey's animations (js/monkey.js) and the
// animals' signature moves and grooves (js/signatures.js).
// A pose holds joint rotations [x, y, z] that animations add to, plus a few
// whole-body channels. Pure functions: tests/unit.mjs runs them in Node.

export const TAU = Math.PI * 2;
export const clamp01 = (x) => (x < 0 ? 0 : x > 1 ? 1 : x);
export const smooth = (x) => { x = clamp01(x); return x * x * (3 - 2 * x); };
export const outBack = (x) => { x = clamp01(x); const c = 1.7; return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2); };
// 0 -> 1 -> 0 over the move, with a quick rise and a held peak
export const hump = (t, rise = 0.3, hold = 0.65) => (t < rise ? outBack(t / rise) : t < hold ? 1 : 1 - smooth((t - hold) / (1 - hold)));
/** 0 before a, eases up to 1 by b. */
export const ease = (t, a, b) => smooth((t - a) / (b - a));
/** 0 outside [a, b]; eases in over `ramp` at the start and out over `ramp` at the end. */
export const span = (t, a, b, ramp = 0.1) => Math.min(ease(t, a, a + ramp), 1 - ease(t, b - ramp, b));
/** A smooth arc 0 -> 1 -> 0 between a and b (half a sine). */
export const arc = (t, a, b) => (t <= a || t >= b ? 0 : Math.sin(((t - a) / (b - a)) * Math.PI));

export const JOINTS = ['hips', 'torso', 'head', 'shL', 'shR', 'elL', 'elR', 'haL', 'haR', 'hipL', 'hipR', 'knL', 'knR', 'ftL', 'ftR', 'earL', 'earR'];
export const SIDE = { L: -1, R: 1 }; // L = left of the screen (x < 0)

export function newPose() {
  const j = {};
  for (const n of JOINTS) j[n] = [0, 0, 0];
  return {
    j, y: 0, ry: 0, hipsY: 0, squash: 0, tail: 0,
    // added Dec 2026 for the animals' moves: body slide (x, z), wings, tail
    x: 0, z: 0, flap: 0, spread: 0, tailWag: 0, tailCurl: 0,
    // added 31 Dec 2026 for the Ghost: 0 = solid, 1 = gone (see-through skins only)
    fade: 0,
    face: { mouth: null, eyes: null, brow: 0, tilt: 0, pri: -1 },
    hand: { L: 'relax', R: 'relax', priL: -1, priR: -1 },
  };
}

export function resetPose(p) {
  for (const n of JOINTS) { const v = p.j[n]; v[0] = 0; v[1] = 0; v[2] = 0; }
  p.y = 0; p.ry = 0; p.hipsY = 0; p.squash = 0; p.tail = 0;
  p.x = 0; p.z = 0; p.flap = 0; p.spread = 0; p.tailWag = 0; p.tailCurl = 0; p.fade = 0;
  p.face.mouth = null; p.face.eyes = null; p.face.brow = 0; p.face.tilt = 0; p.face.pri = -1;
  p.hand.L = 'relax'; p.hand.R = 'relax'; p.hand.priL = -1; p.hand.priR = -1;
}

export function setFace(p, pri, mouth, eyes, brow = 0, tilt = 0) {
  if (pri < p.face.pri) return;
  p.face.pri = pri;
  if (mouth) p.face.mouth = mouth;
  if (eyes) p.face.eyes = eyes;
  p.face.brow = brow;
  p.face.tilt = tilt;
}

/** Hand shape for side 'L', 'R' or 'B' (both). */
export function setHand(p, side, pose, pri = 1) {
  for (const s of side === 'B' ? ['L', 'R'] : [side]) {
    if (pri < p.hand['pri' + s]) continue;
    p.hand['pri' + s] = pri;
    p.hand[s] = pose;
  }
}

/**
 * Bend both knees so the hips drop by `d` while the feet stay flat on the
 * floor (thigh 0.4 + shin 0.38 long). k scales it (0..1).
 */
export function crouch(p, d, k = 1) {
  if (k <= 0 || d <= 0) return;
  const a = Math.acos(Math.max(-1, 1 - Math.min(0.7, d) / 0.78));
  p.hipsY -= d * k;
  for (const s of ['L', 'R']) {
    p.j['hip' + s][0] += -a * k;
    p.j['kn' + s][0] += 2 * a * k;
    p.j['ft' + s][0] += -a * k;
  }
}

/** One leg: thigh forward/up (lift, radians), knee bend. */
export function leg(p, side, lift, knee = lift * 1.3, k = 1) {
  p.j['hip' + side][0] += -lift * k;
  p.j['kn' + side][0] += knee * k;
  p.j['ft' + side][0] += -0.25 * lift * k;
}

/** One arm: out to the side (out, radians; ~1.57 is level, ~2.6 overhead), forward, and elbow bend. */
export function arm(p, side, out, fwd = 0, bend = 0, k = 1) {
  const s = SIDE[side];
  p.j['sh' + side][2] += s * out * k;
  p.j['sh' + side][0] += -fwd * k;
  p.j['el' + side][0] += -bend * k;
}

/** Fire an event once, when t passes `at` (ctx is per animation). */
export function once(ctx, key, t, at, arg) {
  if (!ctx || !ctx.monkey || t < at) return;
  ctx.fired = ctx.fired || {};
  if (ctx.fired[key]) return;
  ctx.fired[key] = true;
  ctx.monkey.emit('sig', { kind: key.replace(/\d+$/, ''), ...arg });
}
