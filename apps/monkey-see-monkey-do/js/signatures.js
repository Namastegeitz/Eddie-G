// How each animal moves (see js/species.js for who is who).
//
// GROOVES add a little of the animal's own way of moving to the groove the
// monkey dances between moves: subtle, and only in the body, tail and wings
// (never a raised arm, a lifted foot or a nod, which could be read as one of
// the six dance moves). They are halved while you watch and copy.
//
// SIGNATURES are the move only that animal can pull off. Each is a function of
// t (0..1 over the move) that adds to the pose like every other animation in
// js/monkey.js, starts and ends at zero (so it flows in and out of the groove
// without a jump: tests/unit.mjs checks every one), and may fire stage
// effects with once() ('land', 'thud', 'leap', 'roar', 'dust', 'fire', 'burst',
// 'ember', 'sparkle', 'splash', 'dizzy', and for the Robo-Monkey, Ghost and
// Ninja 'powerdown', 'boot', 'ding', 'vanish', 'boo', 'smoke', 'chop'; js/game.js
// turns them into dust, sparks and sound). With Reduce motion on, the big
// whole-body turns (the panda's roll, the Dalmatian's spins, the Ninja's flip)
// become a rock, a half turn and a tuck jump, the robot looks left and right
// instead of spinning its head right round, and the cow jumps lower.
import { TAU, clamp01, smooth, ease, span, arc, SIDE, setFace, setHand, crouch, leg, arm, once } from './posekit.js';

const calm = (ctx) => !!(ctx && ctx.monkey && ctx.monkey.danceAmp < 1);

// How high the panda's hips must rise at each 16th of its roll so that no part
// of the curled-up body goes through the floor (measured on the real model,
// with the short dip after the upside-down moment smoothed over).
const ROLL_LIFT = [0.04, 0.25, 0.59, 0.84, 0.99, 0.99, 0.9, 0.84, 0.97, 1.39, 1.64, 1.71, 1.56, 1.08, 0.55, 0.24, 0.04];
function rollLift(u) {
  const x = clamp01(u) * (ROLL_LIFT.length - 1);
  const i = Math.min(ROLL_LIFT.length - 2, Math.floor(x));
  const f = x - i;
  const w = f * f * (3 - 2 * f);
  // ramps to zero at the very start and end so the move still begins and ends at rest
  return (ROLL_LIFT[i] + (ROLL_LIFT[i + 1] - ROLL_LIFT[i]) * w) * Math.min(1, clamp01(u) * 40, (1 - clamp01(u)) * 40);
}

export const SIGNATURES = {
  // Ooh-ooh ah-ah: bounce on bent knees, one hand scratching the head, the other
  // tucked in the armpit with the elbow flapping; halfway through, swap hands.
  monkey(p, t, el) {
    const E = span(t, 0, 1, 0.12);
    const b = Math.abs(Math.sin(t * Math.PI * 4));
    p.hipsY += 0.1 * b * E;
    crouch(p, 0.09 * (1 - b), E);
    const flap = Math.sin(t * TAU * 4);
    const scratch = Math.sin(el * 26);
    const first = span(t, 0, 0.56, 0.12), second = span(t, 0.44, 1, 0.12);
    for (const [head, pit, k] of [['R', 'L', first], ['L', 'R', second]]) {
      const sh = SIDE[head], sp = SIDE[pit];
      // up and over: the forearm folds behind the head
      arm(p, head, 2.5, 0.25, 0, k);
      p.j['el' + head][2] += sh * (1.8 + 0.15 * scratch) * k;
      p.j['ha' + head][0] += 0.35 * scratch * k;
      // elbow out, hand in the armpit, flapping
      arm(p, pit, 0.9 + 0.3 * flap, 0, 0, k);
      p.j['el' + pit][2] += -sp * 2.6 * k;
    }
    p.j.head[2] += 0.16 * Math.sin(t * TAU * 2) * E;
    p.j.torso[1] += 0.12 * Math.sin(t * TAU * 2) * E;
    p.tail += 1.2 * E;
    p.tailWag += 0.6 * E;
    setFace(p, 2, Math.floor(t * 8) % 2 ? 'o' : 'grin', 'happy', 0.8);
  },

  // Wiggle low, pounce, land, roar.
  tiger(p, t, el, ctx) {
    const low = span(t, 0, 0.42, 0.12);
    const wig = ease(t, 0.08, 0.3) * (1 - ease(t, 0.32, 0.38));
    crouch(p, 0.24, low);
    p.j.torso[0] += 0.4 * low;
    p.j.head[0] += -0.3 * low;
    p.j.hips[1] += 0.26 * Math.sin(el * 26) * wig;
    p.j.hips[2] += 0.07 * Math.sin(el * 26) * wig;
    arm(p, 'L', 0.25, 0.9, 0.5, low);
    arm(p, 'R', 0.25, 0.9, 0.5, low);
    p.tailWag += 1 * low;
    const air = arc(t, 0.36, 0.6);
    const reach = span(t, 0.34, 0.64, 0.06);
    p.hipsY += 0.42 * air;
    p.z += 0.4 * ease(t, 0.36, 0.56) * (1 - ease(t, 0.72, 1));
    p.j.torso[0] += 0.45 * reach;
    p.j.head[0] += -0.25 * reach;
    arm(p, 'L', 0.35, 1.9, 0.1, reach);
    arm(p, 'R', 0.35, 1.9, 0.1, reach);
    p.j.hipL[0] += 0.45 * air; p.j.hipR[0] += 0.3 * air;
    p.j.knL[0] += 0.5 * air; p.j.knR[0] += 0.6 * air;
    const land = arc(t, 0.58, 0.72);
    p.squash += 0.12 * land;
    crouch(p, 0.12, land);
    once(ctx, 'land', t, 0.6);
    const roar = span(t, 0.64, 0.98, 0.08);
    p.j.torso[0] += -0.28 * roar;
    p.j.head[0] += -0.2 * roar + 0.06 * Math.sin(el * 40) * roar;
    arm(p, 'L', 1.3, 0.5, 1.2, roar);
    arm(p, 'R', 1.3, 0.5, 1.2, roar);
    if (reach > 0.3 || roar > 0.3) setHand(p, 'B', 'open', 2);
    once(ctx, 'roar', t, 0.68);
    if (roar > 0.2) setFace(p, 2, 'o', 'wide', -0.7);
    else setFace(p, 2, 'grin', 'open', 0.3);
  },

  // Stalk low with slow paw steps, eyes on something off to the side; then look at you and wink.
  leopard(p, t, el) {
    const E = span(t, 0, 0.74, 0.12);
    crouch(p, 0.2, E);
    p.j.torso[0] += 0.45 * E;
    p.j.head[0] += -0.38 * E;
    const step = Math.sin(clamp01(t / 0.66) * 3 * Math.PI);
    arm(p, 'L', 0.2, 1.0 + 0.45 * step, 0.4, E);
    arm(p, 'R', 0.2, 1.0 - 0.45 * step, 0.4, E);
    p.j.torso[1] += 0.12 * step * E;
    p.j.hips[1] += -0.08 * step * E;
    const side = span(t, 0.04, 0.64, 0.1);
    p.j.head[1] += (-0.55 - 0.1 * step) * side;
    p.z += 0.14 * ease(t, 0, 0.66) * (1 - ease(t, 0.75, 1));
    p.tailCurl += 0.6 * E;
    const look = span(t, 0.62, 1, 0.08);
    p.j.head[2] += 0.22 * look;
    p.tailWag += 0.8 * look;
    if (look > 0.3) setFace(p, 2, 'grin', 'wink', 0.6);
    else setFace(p, 2, 'flat', 'open', -0.3);
  },

  // Crouch, leap high with knees tucked and the tail swinging, land balanced on one foot.
  snowleopard(p, t, el, ctx) {
    const prep = arc(t, 0, 0.26);
    crouch(p, 0.22, prep);
    arm(p, 'L', 0.3, -0.4, 0, prep);
    arm(p, 'R', 0.3, -0.4, 0, prep);
    once(ctx, 'leap', t, 0.2);
    const air = arc(t, 0.2, 0.62);
    p.hipsY += 0.6 * air;
    const tuck = arc(t, 0.26, 0.58);
    leg(p, 'L', 1.15, 1.9, tuck);
    leg(p, 'R', 1.15, 1.9, tuck);
    arm(p, 'L', 1.5, 0.3, 0.2, air);
    arm(p, 'R', 1.5, 0.3, 0.2, air);
    p.tailCurl += 1.0 * air;
    p.tail += 1.2 * air;
    once(ctx, 'land', t, 0.62, { side: 'L' });
    const bal = span(t, 0.6, 1, 0.1);
    p.j.hipR[0] += 0.7 * bal;
    p.j.knR[0] += 1.1 * bal;
    p.j.torso[0] += 0.2 * bal;
    arm(p, 'L', 1.5, 0, 0, bal);
    arm(p, 'R', 1.5, 0, 0, bal);
    p.j.hips[2] += 0.08 * Math.sin(el * 7) * bal;
    p.j.torso[2] += -0.1 * Math.sin(el * 7 + 0.6) * bal;
    p.tailWag += 0.4 * bal;
    setHand(p, 'B', 'open', 2);
    if (bal > 0.3) setFace(p, 2, t > 0.85 ? 'grin' : 'flat', 'open', 0.4);
    else setFace(p, 2, 'grin', 'happy', 0.8);
  },

  // Run on the spot at full speed (feet kicking up dust), then skid to a stop.
  cheetah(p, t, el, ctx) {
    const run = span(t, 0, 0.72, 0.08);
    // five strides: any faster and the knees can't come up high enough to read as running
    const a = Math.sin(clamp01(t / 0.7) * 5 * TAU);
    p.j.torso[0] += 0.32 * run;
    p.j.head[0] += -0.25 * run;
    leg(p, 'L', 1.45 * Math.max(0, a) + 0.15, 2.0 * Math.max(0, a) + 0.3, run);
    leg(p, 'R', 1.45 * Math.max(0, -a) + 0.15, 2.0 * Math.max(0, -a) + 0.3, run);
    p.hipsY += (0.06 * Math.abs(a) - 0.04) * run;
    arm(p, 'L', 0.15, -0.9 * a, 1.4, run);
    arm(p, 'R', 0.15, 0.9 * a, 1.4, run);
    setHand(p, 'B', 'fist', 2);
    for (let i = 0; i < 10; i++) once(ctx, 'dust' + i, t, ((i + 0.75) / 10) * 0.7, { side: i % 2 ? 'R' : 'L' });
    const skid = span(t, 0.7, 1, 0.08);
    p.j.torso[0] += -0.25 * skid;
    p.j.hipL[0] += -0.6 * skid;
    p.j.knL[0] += 0.15 * skid;
    crouch(p, 0.1, skid);
    arm(p, 'L', 1.2, 0, 0, skid);
    arm(p, 'R', 1.2, 0, 0, skid);
    p.z += -0.12 * span(t, 0.7, 1, 0.1);
    once(ctx, 'dust10', t, 0.72, { side: 'L' });
    if (skid > 0.3) setFace(p, 2, t > 0.86 ? 'grin' : 'o', 'happy', 0.8);
    else setFace(p, 2, 'grin', 'wide', -0.2);
  },

  // Lean onto the front legs and kick both back legs high, twice, then toss the head.
  zebra(p, t, el, ctx) {
    const kicks = [[0.06, 0.44, 0.8], [0.46, 0.86, 1]];
    kicks.forEach(([a, b, big], i) => {
      const k = arc(t, a, b) * big;
      p.j.torso[0] += 0.75 * k;
      p.j.head[0] += -0.35 * k;
      arm(p, 'L', 0.2, 1.5, 0, k);
      arm(p, 'R', 0.2, 1.5, 0, k);
      p.hipsY += 0.22 * k;
      p.j.hipL[0] += 1.0 * k; p.j.hipR[0] += 1.0 * k;
      p.j.knL[0] += 0.4 * k; p.j.knR[0] += 0.4 * k;
      once(ctx, 'land' + i, t, b - 0.03);
    });
    const toss = arc(t, 0.84, 1);
    p.j.head[0] += -0.35 * toss;
    p.j.head[2] += 0.2 * toss;
    p.tailWag += 1 * span(t, 0, 1, 0.1);
    setHand(p, 'B', 'fist', 2);
    setFace(p, 2, 'grin', 'happy', 0.7);
  },

  // Stretch up tall and thin on tiptoes, reach the treetops, munch, then boing back down.
  giraffe(p, t, el) {
    const E = span(t, 0.04, 0.8, 0.18);
    p.squash += -0.26 * E;
    p.hipsY += 0.17 * E; // high enough for the tiptoes
    p.j.ftL[0] += 0.5 * E; p.j.ftR[0] += 0.5 * E;
    arm(p, 'L', 2.75, 0.25, 0.25, E);
    arm(p, 'R', 2.75, 0.25, 0.25, E);
    p.j.head[0] += -0.45 * E;
    p.j.torso[2] += 0.1 * Math.sin(el * 3) * E;
    p.j.hips[2] += -0.05 * Math.sin(el * 3) * E;
    setHand(p, 'B', 'open', 2);
    const munch = span(t, 0.28, 0.78, 0.05);
    setFace(p, 2, munch > 0.2 && Math.floor(el * 9) % 2 ? 'o' : 'smile', 'happy', 0.6);
    const boing = arc(t, 0.78, 0.92) - 0.5 * arc(t, 0.9, 1);
    p.squash += 0.12 * boing;
  },

  // Plop down, turn side-on, roll right over backwards like a ball, face front, pat the belly.
  panda(p, t, el, ctx) {
    const sit = span(t, 0.02, 0.94, 0.16);
    // the bottom drops only as fast as the legs fold forward, so the feet slide out along the floor
    p.hipsY += -(0.78 - 0.4 * Math.cos(1.45 * sit) - 0.38 * Math.cos(1.2 * sit) + 0.03 * sit);
    p.j.hipL[0] += -1.45 * sit; p.j.hipR[0] += -1.45 * sit;
    p.j.knL[0] += 0.25 * sit; p.j.knR[0] += 0.25 * sit;
    p.j.hipL[2] += -0.2 * sit; p.j.hipR[2] += 0.2 * sit;
    once(ctx, 'land', t, 0.16);
    const tuck = arc(t, 0.2, 0.64);
    if (calm(ctx)) {
      p.j.hips[0] += -0.5 * arc(t, 0.24, 0.6);
      p.hipsY += 0.32 * arc(t, 0.24, 0.6);
    } else {
      // side-on, so the roll turns in the picture like a wheel
      p.ry += (Math.PI / 2) * span(t, 0.17, 0.68, 0.07);
      const u = ease(t, 0.24, 0.6);
      p.j.hips[0] += -TAU * u;
      p.hipsY += rollLift(u);
      p.z += -0.3 * arc(t, 0.24, 0.66);
    }
    p.hipsY += 0.1 * arc(t, 0.52, 0.76); // bob up onto the bottom as the legs unfold
    p.j.torso[0] += 0.9 * tuck;
    p.j.head[0] += 0.5 * tuck;
    p.j.hipL[0] += -0.6 * tuck; p.j.hipR[0] += -0.6 * tuck;
    p.j.knL[0] += 1.6 * tuck; p.j.knR[0] += 1.6 * tuck;
    arm(p, 'L', 0.3, 1.2, 1.4, tuck);
    arm(p, 'R', 0.3, 1.2, 1.4, tuck);
    const pat = span(t, 0.62, 0.92, 0.05);
    arm(p, 'L', 0.35, 0.55, 1.5 + 0.3 * Math.sin(el * 18), pat);
    arm(p, 'R', 0.35, 0.55, 1.5 + 0.3 * Math.sin(el * 18 + Math.PI), pat);
    p.j.head[2] += 0.15 * Math.sin(el * 6) * pat;
    if (tuck > 0.4) setFace(p, 2, 'o', 'wide', 1);
    else setFace(p, 2, 'grin', 'happy', 0.7);
  },

  // A startled hop back, then up on tiptoes with the arms flung high and wide.
  redpanda(p, t, el) {
    const back = arc(t, 0, 0.2);
    p.hipsY += 0.15 * back;
    p.z += -0.15 * ease(t, 0, 0.2) * (1 - ease(t, 0.75, 1));
    const tall = span(t, 0.12, 0.78, 0.1);
    p.squash += -0.1 * tall;
    p.hipsY += 0.13 * tall; // high enough for the tiptoes
    p.j.ftL[0] += 0.4 * tall; p.j.ftR[0] += 0.4 * tall;
    const tremble = Math.sin(el * 38) * 0.06;
    arm(p, 'L', 2.3 + tremble, 0.5, 0.3, tall);
    arm(p, 'R', 2.3 - tremble, 0.5, 0.3, tall);
    p.j.torso[0] += -0.12 * tall;
    p.tailCurl += 0.8 * tall;
    p.tail += 1.0 * tall;
    if (tall > 0.3) setHand(p, 'B', 'open', 2);
    const sheep = span(t, 0.76, 1, 0.08);
    p.j.head[2] += 0.2 * sheep;
    p.tailWag += 1 * sheep;
    if (sheep > 0.3) setFace(p, 2, 'grin', 'happy', 0.4, 1);
    else setFace(p, 2, 'o', 'wide', 1);
  },

  // Rub the paws together, peek left and right, then tiptoe off on two big sneaky steps.
  raccoon(p, t, el) {
    const wash = span(t, 0, 0.42, 0.08);
    arm(p, 'L', -0.25, 1.0, 1.3, wash);
    arm(p, 'R', -0.25, 1.0, 1.3, wash);
    const rub = Math.sin(el * 30) * 0.2 * wash;
    p.j.elL[2] += rub; p.j.elR[2] += rub;
    p.j.head[0] += 0.3 * wash;
    p.j.torso[0] += 0.12 * wash;
    const peek = -span(t, 0.4, 0.5, 0.03) + span(t, 0.5, 0.6, 0.03);
    p.j.head[1] += 0.6 * peek;
    p.j.torso[1] += 0.15 * peek;
    const sneak = span(t, 0.58, 1, 0.08);
    const st = Math.sin(clamp01((t - 0.6) / 0.38) * TAU);
    crouch(p, 0.12, sneak);
    leg(p, 'L', 0.9 * Math.max(0, st), undefined, sneak);
    leg(p, 'R', 0.9 * Math.max(0, -st), undefined, sneak);
    p.hipsY += 0.03 * Math.abs(st) * sneak;
    p.j.torso[0] += 0.3 * sneak;
    arm(p, 'L', 0.2, 0.9, 1.0, sneak);
    arm(p, 'R', 0.2, 0.9, 1.0, sneak);
    p.j.haL[0] += 0.3 * Math.sin(el * 20) * sneak;
    p.j.haR[0] += 0.3 * Math.sin(el * 20 + 1) * sneak;
    setHand(p, 'B', 'open', 2);
    if (sneak > 0.3) setFace(p, 2, 'grin', 'wink', 0.8);
    else if (Math.abs(peek) > 0.3) setFace(p, 2, 'flat', 'wide', 1);
    else setFace(p, 2, 'smile', 'happy', 0.5);
  },

  // Spin round and round after the tail (looking back at it), then wobble, dizzy and happy.
  dalmatian(p, t, el, ctx) {
    const E = span(t, 0, 0.8, 0.08);
    if (calm(ctx)) p.ry += Math.PI * arc(t, 0.05, 0.78);
    else p.ry += -TAU * 2 * ease(t, 0.05, 0.78);
    p.j.torso[0] += 0.35 * E;
    p.j.torso[1] += -0.45 * E;
    p.j.head[1] += -0.7 * E;
    crouch(p, 0.12, E);
    p.hipsY += 0.06 * Math.abs(Math.sin(el * 16)) * E;
    arm(p, 'L', 0.3, 1.0, 0.6, E);
    arm(p, 'R', 0.3, 1.0, 0.6, E);
    p.tailWag += 1.2 * span(t, 0, 1, 0.08);
    p.tail += 1 * E;
    const dz = span(t, 0.78, 1, 0.05);
    p.j.hips[2] += 0.1 * Math.sin(el * 9) * dz;
    p.j.head[2] += 0.2 * Math.sin(el * 9 + 1) * dz;
    once(ctx, 'dizzy', t, 0.78);
    if (dz > 0.3) setFace(p, 2, 'grin', 'closed', 0.3, 1);
    else setFace(p, 2, 'tongue', 'happy', 0.8);
  },

  // Crouch, jump right over the moon (legs tucked, arms out), "moo", land with a thud.
  cow(p, t, el, ctx) {
    const prep = arc(t, 0, 0.24);
    crouch(p, 0.26, prep);
    arm(p, 'L', 0.4, -0.5, 0, prep);
    arm(p, 'R', 0.4, -0.5, 0, prep);
    once(ctx, 'leap', t, 0.2);
    const air = arc(t, 0.2, 0.76);
    p.hipsY += (calm(ctx) ? 0.45 : 0.8) * air;
    const tuck = arc(t, 0.24, 0.72);
    leg(p, 'L', 1.0, 1.8, tuck);
    leg(p, 'R', 1.0, 1.8, tuck);
    arm(p, 'L', 1.6, 0.2, 0.2, air);
    arm(p, 'R', 1.6, 0.2, 0.2, air);
    p.j.torso[0] += -0.15 * air;
    p.j.head[0] += -0.3 * air;
    p.tail += 1 * air;
    setHand(p, 'B', 'open', 2);
    const land = arc(t, 0.74, 0.92);
    p.squash += 0.16 * land;
    crouch(p, 0.14, land);
    once(ctx, 'thud', t, 0.76);
    if (air > 0.2) setFace(p, 2, 'o', 'wide', 0.9);
    else setFace(p, 2, 'grin', 'happy', 0.8);
  },

  // Rise on beating wings, rear back, then lunge and breathe fire.
  dragon(p, t, el, ctx) {
    const E = span(t, 0, 1, 0.1);
    p.spread += 1 * E;
    p.flap += (0.5 + 0.5 * span(t, 0.1, 0.55, 0.1)) * E;
    const rear = span(t, 0.05, 0.5, 0.12);
    p.hipsY += 0.22 * rear + 0.05 * Math.sin(el * 14) * E;
    p.j.torso[0] += -0.35 * rear;
    p.j.head[0] += -0.35 * rear;
    arm(p, 'L', 1.1, 0.6, 1.3, rear);
    arm(p, 'R', 1.1, 0.6, 1.3, rear);
    leg(p, 'L', 0.3, 0.5, rear);
    leg(p, 'R', 0.15, 0.4, rear);
    const fire = span(t, 0.48, 0.88, 0.06);
    // lunge with the chest but keep the chin up, so the fire goes out at you, not into the floor
    p.j.torso[0] += 0.45 * fire;
    p.j.head[0] += -0.3 * fire + 0.05 * Math.sin(el * 30) * fire;
    p.z += 0.12 * fire;
    arm(p, 'L', 0.9, -0.3, 0.4, fire);
    arm(p, 'R', 0.9, -0.3, 0.4, fire);
    p.hipsY += 0.1 * fire;
    for (let i = 0; i < 7; i++) once(ctx, 'fire' + i, t, 0.52 + i * 0.045, { big: i === 0 });
    p.tailWag += 0.8 * E;
    setHand(p, 'B', 'open', 2);
    if (fire > 0.2) setFace(p, 2, 'o', 'wide', -0.6);
    else setFace(p, 2, 'grin', 'open', -0.4);
  },

  // Curl up small like a glowing ember, then burst up with wings and arms spread wide.
  phoenix(p, t, el, ctx) {
    const curl = span(t, 0, 0.42, 0.14);
    crouch(p, 0.3, curl);
    p.j.torso[0] += 0.7 * curl;
    p.j.head[0] += 0.5 * curl;
    arm(p, 'L', -0.2, 1.3, 1.6, curl);
    arm(p, 'R', -0.2, 1.3, 1.6, curl);
    p.spread += -0.6 * curl;
    once(ctx, 'burst', t, 0.38);
    const rise = span(t, 0.36, 0.96, 0.12);
    p.hipsY += 0.5 * rise + 0.05 * Math.sin(el * 6) * rise;
    arm(p, 'L', 2.4, 0.1, 0.1, rise);
    arm(p, 'R', 2.4, 0.1, 0.1, rise);
    p.j.torso[0] += -0.2 * rise;
    p.j.head[0] += -0.3 * rise;
    p.spread += 1 * rise;
    p.flap += 0.8 * rise;
    leg(p, 'L', 0.25, 0.6, rise);
    leg(p, 'R', 0.1, 0.4, rise);
    p.tail += 1 * rise;
    for (let i = 0; i < 4; i++) once(ctx, 'ember' + i, t, 0.5 + i * 0.1);
    setHand(p, 'B', 'open', 2);
    if (rise > 0.2) setFace(p, 2, 'grin', 'happy', 0.9);
    else setFace(p, 2, 'flat', 'closed', 0);
  },

  // Prance with high knees and pointed toes, then rear up, paw the air and sparkle.
  unicorn(p, t, el, ctx) {
    const pr = span(t, 0, 0.52, 0.08);
    const a = Math.sin(clamp01(t / 0.5) * 3 * TAU);
    leg(p, 'L', 1.45 * Math.max(0, a), 1.8 * Math.max(0, a), pr);
    leg(p, 'R', 1.45 * Math.max(0, -a), 1.8 * Math.max(0, -a), pr);
    p.j.ftL[0] += 0.6 * Math.max(0, a) * pr;
    p.j.ftR[0] += 0.6 * Math.max(0, -a) * pr;
    p.hipsY += 0.08 * Math.abs(a) * pr;
    arm(p, 'L', 0.3, 1.2, 1.4, pr);
    arm(p, 'R', 0.3, 1.2, 1.4, pr);
    p.j.head[0] += -0.2 * pr;
    const rear = span(t, 0.48, 0.94, 0.1);
    p.j.torso[0] += -0.3 * rear;
    p.j.head[0] += -0.35 * rear + 0.15 * Math.sin(el * 10) * rear;
    p.hipsY += 0.12 * rear;
    leg(p, 'R', 1.3, 1.9, rear);
    arm(p, 'L', 0.4, 1.9 + 0.4 * Math.sin(el * 14), 1.6, rear);
    arm(p, 'R', 0.4, 1.9 + 0.4 * Math.sin(el * 14 + Math.PI), 1.6, rear);
    for (let i = 0; i < 4; i++) once(ctx, 'sparkle' + i, t, 0.56 + i * 0.09);
    setHand(p, 'B', 'fist', 2);
    setFace(p, 2, 'grin', 'happy', 1);
  },

  // Arms together overhead, a wave runs up the body, a hop and a dive with a splash, then swim back up.
  mermonkey(p, t, el, ctx) {
    const up = span(t, 0, 0.84, 0.12);
    arm(p, 'L', 2.85, 0, 0, up);
    arm(p, 'R', 2.85, 0, 0, up);
    p.j.hipL[2] += 0.06 * up; p.j.hipR[2] += -0.06 * up;
    const w = (k) => Math.sin(el * 9 - k);
    const wave = span(t, 0.02, 0.5, 0.1);
    p.j.hips[2] += 0.12 * w(0) * wave;
    p.j.torso[2] += -0.16 * w(0.9) * wave;
    p.j.head[2] += 0.14 * w(1.8) * wave;
    const hop = arc(t, 0.42, 0.62);
    p.hipsY += 0.3 * hop;
    const dive = arc(t, 0.58, 0.88);
    crouch(p, 0.3, dive);
    p.j.torso[0] += 0.6 * dive;
    p.j.head[0] += 0.3 * dive;
    once(ctx, 'splash', t, 0.66);
    const swim = span(t, 0.8, 1, 0.06);
    arm(p, 'L', 1.2 + 0.4 * Math.sin(el * 10), 0.4, 0.3, swim);
    arm(p, 'R', 1.2 + 0.4 * Math.sin(el * 10 + Math.PI), 0.4, 0.3, swim);
    p.tailWag += 0.6 * span(t, 0, 1, 0.1);
    setHand(p, 'B', 'open', 2);
    if (dive > 0.3) setFace(p, 2, 'o', 'closed', 0.6);
    else setFace(p, 2, 'grin', 'happy', 0.7);
  },

  // Lean back cool, snap the fingers, slide away and back, jazz hands.
  jazzcat(p, t, el) {
    const E = span(t, 0, 1, 0.08);
    p.j.torso[0] += -0.1 * E;
    const snap = span(t, 0, 0.42, 0.06);
    const sn = Math.floor(t / 0.1) % 2;
    arm(p, 'L', 0.7, 0.6, 1.6 + (sn === 0 ? 0.15 : 0), snap);
    arm(p, 'R', 0.7, 0.6, 1.6 + (sn === 1 ? 0.15 : 0), snap);
    // a snap flicks the fingers loose from a fist (no single raised finger: from the back
    // of the hand it can look rude)
    if (snap > 0.3) { setHand(p, 'L', sn === 0 ? 'relax' : 'fist', 2); setHand(p, 'R', sn === 1 ? 'relax' : 'fist', 2); }
    p.j.torso[1] += 0.1 * Math.sin(el * 12) * snap;
    p.j.head[2] += 0.1 * Math.sin(el * 6) * snap;
    const sl = span(t, 0.38, 0.82, 0.08);
    p.x += 0.45 * ease(t, 0.4, 0.58) * (1 - ease(t, 0.62, 0.8));
    p.j.hipL[2] += -0.35 * sl;
    p.j.torso[2] += 0.12 * sl;
    arm(p, 'R', 1.1, 0, 0, sl);
    arm(p, 'L', 0.6, 0, 0, sl);
    crouch(p, 0.06, sl);
    const jh = span(t, 0.8, 1, 0.05);
    arm(p, 'L', 0.9, 0.5, 0.4, jh);
    arm(p, 'R', 0.9, 0.5, 0.4, jh);
    p.j.haL[2] += 0.25 * Math.sin(el * 30) * jh;
    p.j.haR[2] += -0.25 * Math.sin(el * 30) * jh;
    if (jh > 0.2) setHand(p, 'B', 'open', 3);
    setFace(p, 2, 'grin', jh > 0.2 ? 'wink' : 'happy', 0.5);
  },

  // --- not animals (31 Dec 2026) ---

  // Glitch, power down (slump, eyes off), a beat of nothing, then boot back up one
  // joint at a time like servos, spin the head right round (only a robot can) and "ding".
  robot(p, t, el, ctx) {
    const tw = arc(t, 0, 0.1);
    p.j.head[2] += 0.16 * Math.sin(el * 34) * tw;
    p.j.torso[1] += 0.05 * Math.sin(el * 34 + 1) * tw;
    once(ctx, 'powerdown', t, 0.07);
    // switched off: each part drops together, then comes back on in turn
    const drop = ease(t, 0.07, 0.26);
    const on = (a) => drop * (1 - ease(t, a, a + 0.045));
    const body = on(0.42), head = on(0.47), armL = on(0.52), armR = on(0.57);
    p.j.torso[0] += 0.5 * body;
    crouch(p, 0.1, body);
    p.j.head[0] += 0.55 * head;
    // the arms hang straight down from the slumped chest, then click into the robot pose
    arm(p, 'L', 0, -0.5, 0, armL);
    arm(p, 'R', 0, -0.5, 0, armR);
    once(ctx, 'boot', t, 0.42);
    const pose = (a) => ease(t, a, a + 0.045) * (1 - ease(t, 0.86, 0.97));
    arm(p, 'L', 0.18, 0, 1.57, pose(0.52));
    arm(p, 'R', 0.18, 0, 1.57, pose(0.57));
    // all systems go: the head spins a full turn and clicks back to the front
    if (calm(ctx)) p.j.head[1] += 0.9 * Math.sin(TAU * ease(t, 0.62, 0.84));
    else p.j.head[1] += TAU * ease(t, 0.62, 0.84);
    once(ctx, 'ding', t, 0.85);
    const done = arc(t, 0.84, 1);
    p.hipsY += 0.06 * done;
    p.j.elL[0] += -0.45 * done; p.j.elR[0] += -0.45 * done;
    setHand(p, 'B', t > 0.55 && t < 0.97 ? 'fist' : 'open', 2);
    if (t < 0.08) setFace(p, 2, 'flat', 'wide', 0.6, 1);
    else if (t < 0.42) setFace(p, 2, 'flat', 'closed', -0.2);
    else if (t < 0.62) setFace(p, 2, 'flat', 'open', 0);
    else if (t < 0.84) setFace(p, 2, 'o', 'wide', 0.8);
    else setFace(p, 2, 'grin', 'happy', 0.6);
  },

  // Float up off the floor, legs dangling, and drift on the air; fade nearly out of
  // sight, slip up close while you can hardly see it, and pop back right in front of you: Boo!
  ghost(p, t, el, ctx) {
    const fl = span(t, 0, 1, 0.2);
    p.hipsY += 0.3 * fl + 0.035 * Math.sin(el * 3.4) * fl;
    // the legs hang together, toes pointing down, trailing behind the body's sway
    p.j.hipL[2] += 0.06 * fl; p.j.hipR[2] += -0.06 * fl;
    p.j.knL[0] += 0.35 * fl; p.j.knR[0] += 0.3 * fl;
    p.j.ftL[0] += 0.55 * fl; p.j.ftR[0] += 0.55 * fl;
    const w = (k) => Math.sin(el * 4.2 - k);
    p.j.hips[2] += 0.07 * w(0) * fl;
    p.j.torso[2] += -0.09 * w(0.8) * fl;
    p.j.head[2] += 0.08 * w(1.6) * fl;
    p.j.hipL[0] += 0.12 * w(2.2) * fl; p.j.hipR[0] += 0.12 * w(2.6) * fl;
    // spooky arms out in front, wrists drooping, drifting one way and the other
    const spook = span(t, 0.04, 0.58, 0.12);
    arm(p, 'L', -0.2, 1.35, 0.2, spook);
    arm(p, 'R', -0.2, 1.35, 0.2, spook);
    p.j.haL[0] += 0.7 * spook; p.j.haR[0] += 0.7 * spook;
    p.x += 0.2 * Math.sin(clamp01((t - 0.1) / 0.4) * TAU) * spook;
    // fade nearly away, slip up close, and pop back in
    once(ctx, 'vanish', t, 0.3);
    p.fade += 0.85 * ease(t, 0.3, 0.44) * (1 - ease(t, 0.55, 0.6));
    p.z += 0.7 * ease(t, 0.42, 0.56) * (1 - ease(t, 0.76, 0.94));
    const boo = span(t, 0.55, 0.8, 0.05);
    arm(p, 'L', 2.2, 0.5, 0.5, boo);
    arm(p, 'R', 2.2, 0.5, 0.5, boo);
    p.j.torso[0] += -0.2 * boo;
    p.j.head[0] += -0.15 * boo;
    p.squash += -0.1 * arc(t, 0.55, 0.68);
    once(ctx, 'boo', t, 0.57);
    // then a giggle at the fright it gave you
    const gig = span(t, 0.78, 0.96, 0.05);
    p.j.torso[0] += 0.12 * gig;
    p.j.head[2] += 0.1 * Math.sin(el * 14) * gig;
    p.hipsY += 0.02 * Math.sin(el * 28) * gig;
    setHand(p, 'B', boo > 0.3 ? 'open' : 'relax', 2);
    if (boo > 0.3) setFace(p, 2, 'o', 'wide', -0.8);
    else if (gig > 0.3) setFace(p, 2, 'grin', 'happy', 0.6);
    else setFace(p, 2, 'o', 'open', 0.7, 1);
  },

  // Salute, a puff of smoke, a side flip, a silent landing low with a slice of the
  // hand through the air, then a bow.
  ninja(p, t, el, ctx) {
    // hands meet in front of the chest, fist in palm (never single raised fingers:
    // from the back of the hand they can look rude)
    const salute = (k) => {
      arm(p, 'L', -0.35, 0.9, 1.7, k);
      arm(p, 'R', -0.35, 0.9, 1.7, k);
      p.j.elL[2] += 0.7 * k; p.j.elR[2] += -0.7 * k;
    };
    const sign = span(t, 0, 0.22, 0.08);
    crouch(p, 0.16, sign);
    salute(sign);
    p.j.head[0] += 0.12 * sign;
    once(ctx, 'smoke', t, 0.18);
    // up through the smoke and over sideways, knees hugged in
    const air = arc(t, 0.18, 0.56);
    // high enough that the big head clears the floor upside down (measured on the real model)
    p.hipsY += (calm(ctx) ? 0.35 : 0.95) * air;
    if (!calm(ctx)) p.j.hips[2] += -TAU * ease(t, 0.22, 0.52);
    const tuck = arc(t, 0.2, 0.54);
    leg(p, 'L', 1.3, 2.1, tuck);
    leg(p, 'R', 1.3, 2.1, tuck);
    arm(p, 'L', 0.5, 0.7, 1.6, tuck);
    arm(p, 'R', 0.5, 0.7, 1.6, tuck);
    p.j.torso[0] += 0.45 * tuck;
    p.j.head[0] += 0.25 * tuck;
    // land low and wide, without a sound: just a puff of smoke
    once(ctx, 'smoke1', t, 0.55, { soft: true });
    const low = span(t, 0.54, 0.84, 0.07);
    crouch(p, 0.26, low);
    p.j.hipL[2] += -0.25 * low; p.j.hipR[2] += 0.25 * low;
    p.j.torso[0] += 0.2 * low;
    arm(p, 'L', 0.6, -0.5, 0.3, low);
    // the right hand goes up, and slices down and forward like a blade
    const up = ease(t, 0.55, 0.62) * (1 - ease(t, 0.63, 0.68));
    const cut = ease(t, 0.63, 0.68) * (1 - ease(t, 0.8, 0.86));
    arm(p, 'R', 2.3, 0.2, 0.6, up);
    arm(p, 'R', 0.3, 1.45, 0, cut);
    once(ctx, 'chop', t, 0.64);
    // and a bow, with the same salute
    const hands = span(t, 0.82, 1, 0.07);
    salute(hands);
    const bow = arc(t, 0.84, 1);
    p.j.torso[0] += 0.5 * bow;
    p.j.head[0] += 0.25 * bow;
    if (sign > 0.3 || hands > 0.3) { setHand(p, 'L', 'open', 2); setHand(p, 'R', 'fist', 2); }
    else if (cut > 0.3 || up > 0.3) { setHand(p, 'R', 'open', 2); setHand(p, 'L', 'fist', 2); }
    else setHand(p, 'B', 'fist', 2);
    if (hands > 0.3) setFace(p, 2, 'smile', 'closed', 0.3);
    else setFace(p, 2, 'flat', 'open', -0.6);
  },
};

// g = { beat, bf (0..1 within the beat), bob (0..1 on the beat), time, a (strength) }
export const GROOVES = {
  monkey() {},
  tiger(p, g) {
    crouch(p, 0.035, g.a);
    const r = Math.sin(g.beat * Math.PI);
    p.j.shL[0] += -0.07 * r * g.a; p.j.shR[0] += 0.07 * r * g.a;
    p.tailWag += 0.25 * g.a;
  },
  leopard(p, g) {
    crouch(p, 0.04, g.a);
    p.j.hips[1] += -0.05 * Math.sin(g.beat * Math.PI) * g.a;
    p.j.torso[1] += 0.06 * Math.sin(g.beat * Math.PI - 0.8) * g.a;
    p.tailCurl += 0.3 * g.a;
  },
  snowleopard(p, g) {
    p.tailCurl += 0.5 * g.a;
    p.j.hips[2] += 0.03 * Math.sin(g.beat * Math.PI * 0.5) * g.a;
    p.j.torso[2] += -0.03 * Math.sin(g.beat * Math.PI * 0.5 - 0.6) * g.a;
  },
  cheetah(p, g) {
    p.hipsY += 0.025 * Math.abs(Math.sin(g.beat * TAU)) * g.a;
    p.j.ftL[0] += 0.12 * g.a; p.j.ftR[0] += 0.12 * g.a;
  },
  zebra(p, g) {
    p.j.head[2] += 0.07 * Math.sin(g.beat * Math.PI) * g.a;
    p.tailWag += 0.4 * g.a;
  },
  giraffe(p, g) {
    p.squash += -0.04 * g.a;
    const s = Math.sin(g.beat * Math.PI / 2);
    p.j.torso[2] += 0.07 * s * g.a;
    p.j.head[2] += 0.09 * Math.sin(g.beat * Math.PI / 2 - 0.7) * g.a;
  },
  panda(p, g) {
    const s = Math.sin(g.beat * Math.PI / 2);
    p.j.hips[2] += 0.05 * s * g.a;
    p.j.torso[2] += -0.04 * s * g.a;
    p.j.head[2] += 0.05 * s * g.a;
    p.squash += 0.02 * g.bob * g.a;
  },
  redpanda(p, g) {
    p.tailCurl += 0.4 * g.a;
    p.j.head[2] += 0.08 * Math.sin(g.beat * Math.PI) * g.a;
  },
  raccoon(p, g) {
    arm(p, 'L', 0.05, 0.35, 0.7, g.a * 0.8);
    arm(p, 'R', 0.05, 0.35, 0.7, g.a * 0.8);
    p.j.torso[0] += 0.05 * g.a;
  },
  dalmatian(p, g) {
    p.tailWag += 0.9 * g.a;
    p.hipsY += 0.015 * Math.abs(Math.sin(g.beat * TAU)) * g.a;
  },
  cow(p, g) {
    const s = Math.sin(g.beat * Math.PI / 2);
    p.j.hips[2] += 0.06 * s * g.a;
    p.j.head[1] += 0.06 * s * g.a;
    p.squash += 0.015 * g.bob * g.a;
  },
  dragon(p, g) {
    p.j.torso[0] += -0.05 * g.a;
    p.flap += 0.15 * g.a;
    p.spread += 0.2 * g.a;
    p.tail += 0.3 * g.a;
  },
  phoenix(p, g) {
    p.hipsY += (0.03 + 0.02 * Math.sin(g.time * 2.4)) * g.a;
    p.flap += 0.35 * g.a;
    p.spread += 0.3 * g.a;
  },
  unicorn(p, g) {
    p.j.head[0] += -0.06 * g.a;
    p.j.ftL[0] += 0.08 * g.a; p.j.ftR[0] += 0.08 * g.a;
  },
  mermonkey(p, g) {
    const w = (k) => Math.sin(g.time * 2.6 - k);
    p.j.hips[2] += 0.04 * w(0) * g.a;
    p.j.torso[2] += -0.05 * w(0.9) * g.a;
    p.j.head[2] += 0.05 * w(1.8) * g.a;
  },
  jazzcat(p, g) {
    p.j.torso[0] += -0.04 * g.a;
    if (g.bf > 0.45 && g.bf < 0.6) setHand(p, 'B', 'point', 0);
  },
  // ticks like clockwork: the head and chest turn in small, exact steps on the half beat
  robot(p, g) {
    const n = Math.floor(g.beat * 2);
    const at = [0, 1, 0, -1];
    const from = at[((n - 1) % 4 + 4) % 4], to = at[(n % 4 + 4) % 4];
    const v = from + (to - from) * smooth(((g.beat * 2) % 1) / 0.2);
    p.j.head[1] += 0.1 * v * g.a;
    p.j.torso[1] += -0.05 * v * g.a;
  },
  // hovers just off the floor, toes pointing down, rippling like a sheet on a line
  ghost(p, g) {
    p.hipsY += (0.045 + 0.012 * Math.sin(g.time * 2.2)) * g.a;
    p.j.ftL[0] += 0.3 * g.a; p.j.ftR[0] += 0.3 * g.a;
    const w = (k) => Math.sin(g.time * 2 - k);
    p.j.hips[2] += 0.03 * w(0) * g.a;
    p.j.torso[2] += -0.04 * w(0.8) * g.a;
    p.j.head[2] += 0.04 * w(1.6) * g.a;
  },
  // a low, ready stance, eyes moving round the room
  ninja(p, g) {
    crouch(p, 0.05, g.a);
    p.j.torso[0] += 0.06 * g.a;
    p.j.head[1] += 0.1 * Math.sin(g.beat * Math.PI / 4) * g.a;
  },
};
