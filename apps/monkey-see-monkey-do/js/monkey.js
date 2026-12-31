// The monkey: a cel-shaded cartoon built in code. Jointed arms with real
// hands (relaxed, open, fist and pointing poses), feet with an inner big toe,
// fluffy cheek and head tufts, eyes with coloured irises and lids that blink,
// a face that changes expression, a smooth curling tail, and slots for gear.
// Animation is layered: an idle groove that follows the beat, plus any
// number of moves/reactions added on top, plus springy ears, tuft and tail.
// Static parts are merged per joint (js/gfx.js) so the detail stays cheap.
import * as THREE from './vendor/three.module.min.js';
import { MOVES } from './moves.js';
import { getSkin } from './skins.js';
import { applySkin, flashMaterial, updateSkinFx, setAura, refreshSkinExtras } from './skinlook.js';
import { buildGear, updateGearFx } from './gear.js';
import { getItem, GEAR_SLOTS } from './shop.js';
import { addRim, rimAll, bakeStatic, mergeGeometries, tuftGeometry, canvas as makeCanvas } from './gfx.js';
import { TAU, clamp01, smooth, outBack, hump, JOINTS, SIDE, newPose, resetPose, setFace, setHand } from './posekit.js';
import { SPECIES, speciesFor } from './species.js';
import { SIGNATURES, GROOVES } from './signatures.js';

const OUTLINE = 0.028;

// Each joint follows its target like a soft spring: [natural frequency (rad/s), damping].
// The core of the body follows closely; elbows, hands and head trail a little and
// settle with a small overshoot, so every move has follow-through and flows into
// the next. Reduce motion makes them all critically damped (no overshoot).
const JOINT_SPRING = {
  hips: [44, 0.95], torso: [38, 0.85], head: [30, 0.72],
  shL: [34, 0.8], shR: [34, 0.8], elL: [27, 0.66], elR: [27, 0.66], haL: [21, 0.55], haR: [21, 0.55],
  hipL: [40, 0.9], hipR: [40, 0.9], knL: [38, 0.88], knR: [38, 0.88], ftL: [34, 0.85], ftR: [34, 0.85],
  earL: [26, 0.5], earR: [26, 0.5],
};
const wrapAngle = (d) => d - Math.round(d / TAU) * TAU;

const HAND_POSES = ['relax', 'open', 'fist', 'point'];
const TAIL_SEGS = 12;

/**
 * Cel-shading steps as a tiny texture. Every toon material gets one: without it
 * three.js uses fwidth(), which older phones on WebGL 1 can't compile.
 */
export function makeGradient(levels = [90, 170, 235, 255]) {
  const data = new Uint8Array(levels.length * 4);
  levels.forEach((v, i) => data.set([v, v, v, 255], i * 4));
  const tex = new THREE.DataTexture(data, levels.length, 1, THREE.RGBAFormat);
  tex.minFilter = THREE.NearestFilter;
  tex.magFilter = THREE.NearestFilter;
  tex.needsUpdate = true;
  return tex;
}

// ---------------------------------------------------------------- move animations
// Each gets (pose, t 0..1, seconds elapsed, extra). s = -1 for screen-left limbs.

function armUp(p, side, t) {
  const s = SIDE[side];
  const k = hump(t, 0.28, 0.7);
  const sh = side === 'L' ? 'shL' : 'shR';
  const el = side === 'L' ? 'elL' : 'elR';
  const ha = side === 'L' ? 'haL' : 'haR';
  // a little wind-up down and in before the arm swings up
  const wind = t < 0.12 ? Math.sin((t / 0.12) * Math.PI) * 0.18 : 0;
  p.j[sh][2] += s * (2.25 * k - wind);
  p.j[sh][0] += -0.25 * k;
  p.j[el][2] += s * (0.25 + 0.3 * Math.sin(t * TAU * 2.2)) * k; // wave
  p.j[el][0] += 0.2 * k;
  p.j[ha][2] += s * 0.4 * Math.sin(t * TAU * 2.2 + 1) * k;
  p.j.torso[2] += -s * 0.1 * k;
  p.j.head[2] += s * 0.12 * k;
  p.j.head[1] += s * 0.18 * k;
  p.hipsY += 0.03 * k;
  if (k > 0.25) setHand(p, side, 'open', 2);
  setFace(p, 1, 'grin', null, 0.5);
}

function legStomp(p, side, t, el, ctx) {
  const s = SIDE[side];
  const lift = t < 0.42 ? outBack(t / 0.42) : t < 0.52 ? 1 : 1 - smooth((t - 0.52) / 0.12);
  const hip = side === 'L' ? 'hipL' : 'hipR';
  const kn = side === 'L' ? 'knL' : 'knR';
  const ft = side === 'L' ? 'ftL' : 'ftR';
  p.j[hip][0] += -1.35 * lift;
  p.j[hip][2] += s * 0.18 * lift;
  p.j[kn][0] += 1.85 * lift;
  p.j[ft][0] += -0.35 * lift;
  p.j.torso[2] += -s * 0.14 * lift;
  p.j.torso[0] += -0.06 * lift;
  // arms balance: opposite arm swings up, same arm out a little
  const op = side === 'L' ? 'shR' : 'shL';
  const me = side === 'L' ? 'shL' : 'shR';
  p.j[op][2] += -s * 0.85 * lift;
  p.j[me][2] += s * 0.35 * lift;
  setHand(p, 'B', 'fist', 1);
  // stomp: body dips after the foot lands
  if (t > 0.62) {
    const d = (t - 0.62) / 0.38;
    p.hipsY += -0.09 * Math.sin(Math.min(1, d * 2.2) * Math.PI) * (1 - d);
    p.squash += 0.08 * Math.max(0, 1 - d * 2.5);
  }
  if (ctx && !ctx.stomped && t >= 0.64) {
    ctx.stomped = true;
    ctx.monkey.emit('stomp', side);
  }
  setFace(p, 1, 'grin', null, 0.2);
}

function headBob(p, t) {
  const n = Math.abs(Math.sin(t * TAU));
  const env = 1 - smooth((t - 0.85) / 0.15);
  p.j.head[0] += 0.38 * n * env;
  p.j.torso[0] += 0.06 * n * env;
  p.hipsY += -0.06 * n * env;
  p.j.earL[2] += 0.45 * n * env;
  p.j.earR[2] += -0.45 * n * env;
  p.j.shL[2] += -0.25 * n * env;
  p.j.shR[2] += 0.25 * n * env;
  setHand(p, 'B', 'fist', 1);
  setFace(p, 1, 'grin', 'happy', 0.6);
}

const FLAIRS = {
  wiggle(p, t) {
    const env = hump(t, 0.15, 0.85);
    const w = Math.sin(t * TAU * 2);
    p.j.hips[2] += 0.3 * w * env;
    p.j.hips[1] += 0.25 * w * env;
    p.j.torso[2] += -0.28 * w * env;
    // hands on hips
    p.j.shL[2] += -0.55 * env; p.j.shR[2] += 0.55 * env;
    p.j.elL[2] += 1.5 * env; p.j.elR[2] += -1.5 * env;
    p.j.elL[0] += -0.4 * env; p.j.elR[0] += -0.4 * env;
    p.j.head[2] += 0.12 * w * env;
    p.tail += 1.2 * env;
    setHand(p, 'B', 'fist', 1);
    setFace(p, 1, 'tongue', 'happy', 0.4);
  },
  spin(p, t) {
    const env = hump(t, 0.15, 0.8);
    p.ry += TAU * smooth(t / 0.9);
    p.j.shL[2] += -1.3 * env; p.j.shR[2] += 1.3 * env;
    p.j.hipL[0] += -0.5 * env; p.j.knL[0] += 0.9 * env;
    p.hipsY += 0.08 * env;
    setHand(p, 'B', 'open', 1);
    setFace(p, 1, 'grin', 'happy', 0.5);
  },
  shimmy(p, t) {
    const env = hump(t, 0.15, 0.85);
    const w = Math.sin(t * TAU * 3);
    p.j.torso[1] += 0.32 * w * env;
    p.j.shL[0] += 0.5 * w * env; p.j.shR[0] += -0.5 * w * env;
    p.j.shL[2] += -0.7 * env; p.j.shR[2] += 0.7 * env;
    p.j.elL[0] += -0.9 * env; p.j.elR[0] += -0.9 * env;
    p.hipsY += -0.05 * Math.abs(w) * env;
    p.j.knL[0] += 0.25 * env; p.j.knR[0] += 0.25 * env; p.j.hipL[0] += -0.15 * env; p.j.hipR[0] += -0.15 * env;
    setHand(p, 'B', 'open', 1);
    setFace(p, 1, 'grin', 'happy', 0.7);
  },
  robot(p, t) {
    const seg = Math.min(3, Math.floor(t * 4));
    const f = smooth(((t * 4) % 1) / 0.18);
    const poses = [
      [1, 0, -0.5], // [left up?, right up?, head yaw]
      [0, 1, 0.5],
      [1, 1, 0],
      [0, 0, 0],
    ];
    const prev = poses[Math.max(0, seg - 1)];
    const cur = poses[seg];
    const mix = (a, b) => a + (b - a) * (seg === 0 ? smooth(t * 4 / 0.18) : f);
    const env = 1 - smooth((t - 0.85) / 0.15);
    const lu = mix(seg === 0 ? 0 : prev[0], cur[0]) * env;
    const ru = mix(seg === 0 ? 0 : prev[1], cur[1]) * env;
    const hy = mix(seg === 0 ? 0 : prev[2], cur[2]) * env;
    p.j.shL[2] += -1.25 * lu; p.j.elL[2] += -1.57 * lu;
    p.j.shR[2] += 1.25 * ru; p.j.elR[2] += 1.57 * ru;
    p.j.shL[0] += -1.2 * (1 - lu) * env; p.j.elL[0] += -0.6 * (1 - lu) * env;
    p.j.shR[0] += -1.2 * (1 - ru) * env; p.j.elR[0] += -0.6 * (1 - ru) * env;
    p.j.head[1] += hy;
    p.hipsY += -0.04 * env;
    setHand(p, 'B', 'open', 1);
    setFace(p, 1, 'flat', 'wide', 0.3);
  },
};

// Reactions
function cheer(p, t, el) {
  const env = hump(t, 0.12, 0.85);
  p.j.shL[2] += (-2.6 + 0.2 * Math.sin(el * 22)) * env;
  p.j.shR[2] += (2.6 + 0.2 * Math.sin(el * 22 + 1)) * env;
  p.j.elL[2] += -0.3 * env; p.j.elR[2] += 0.3 * env;
  p.hipsY += 0.32 * Math.abs(Math.sin(t * TAU * 1.5)) * env;
  p.j.knL[0] += 0.5 * env * Math.abs(Math.sin(t * TAU * 1.5)); p.j.knR[0] += 0.5 * env * Math.abs(Math.sin(t * TAU * 1.5));
  p.j.hipL[0] += -0.3 * env * Math.abs(Math.sin(t * TAU * 1.5)); p.j.hipR[0] += -0.3 * env * Math.abs(Math.sin(t * TAU * 1.5));
  p.j.head[0] += -0.2 * env;
  p.tail += 1.5 * env;
  setHand(p, 'B', 'open', 3);
  setFace(p, 3, 'grin', 'happy', 0.9);
}

function oops(p, t, el, ctx) {
  // 1) stumble and flail  2) wobble, dizzy  3) sheepish head scratch
  const a = hump(clamp01(t / 0.45), 0.25, 0.6);
  const flail = Math.sin(el * 24);
  p.j.torso[2] += 0.42 * a;
  p.j.torso[0] += -0.2 * a;
  p.j.head[0] += -0.25 * a;
  p.j.shL[2] += (-1.3 - 0.6 * flail) * a;
  p.j.shR[2] += (1.3 - 0.6 * flail) * a;
  p.j.hipR[0] += -0.7 * a; p.j.knR[0] += 0.6 * a;
  p.hipsY += 0.06 * a;
  const b = clamp01((t - 0.3) / 0.35) * (1 - smooth((t - 0.62) / 0.12));
  p.j.hips[2] += 0.18 * Math.sin(el * 9) * b;
  p.j.head[2] += 0.25 * Math.sin(el * 9 + 1) * b;
  const c = smooth((t - 0.55) / 0.15) * (1 - smooth((t - 0.9) / 0.1));
  p.j.shR[2] += 2.15 * c; p.j.elR[2] += -2.1 * c; p.j.elR[0] += -0.5 * c;
  p.j.haR[0] += 0.4 * Math.sin(el * 30) * c;
  p.j.head[2] += -0.22 * c;
  if (ctx && !ctx.dizzy && t > 0.2) { ctx.dizzy = true; ctx.monkey.emit('dizzy'); }
  if (t < 0.55) { setHand(p, 'B', 'open', 3); setFace(p, 3, 'o', 'wide', 1, 0); }
  else { setHand(p, 'R', 'relax', 3); setFace(p, 3, 'flat', 'open', 0.2, 1); }
}

function pointAtYou(p, t) {
  const k = hump(t, 0.25, 0.75);
  p.j.shR[0] += -1.45 * k;
  p.j.shR[2] += -0.2 * k;
  p.j.elR[0] += 0.2 * k;
  p.j.head[2] += -0.12 * k;
  p.j.torso[1] += -0.12 * k;
  if (k > 0.2) setHand(p, 'R', 'point', 2);
  setFace(p, 2, 'grin', 'wink', 0.6);
}

function jumpLift(p, t) {
  // crouch, spring up stretched, land squashed
  const crouch = t < 0.15 ? Math.sin((t / 0.15) * Math.PI) : 0;
  p.hipsY += 0.42 * Math.sin(clamp01((t - 0.08) / 0.75) * Math.PI) - 0.08 * crouch;
  p.squash += 0.05 * crouch - 0.04 * Math.sin(clamp01((t - 0.1) / 0.3) * Math.PI);
  p.j.shL[2] += -0.6 * Math.sin(t * Math.PI); p.j.shR[2] += 0.6 * Math.sin(t * Math.PI);
  setHand(p, 'B', 'open', 1);
  setFace(p, 1, 'grin', 'happy', 0.8);
}

function hop(p, t) {
  p.hipsY += 0.14 * Math.sin(clamp01(t / 0.7) * Math.PI);
  setFace(p, 1, 'grin', 'happy', 0.8);
}

function sad(p, t, el) {
  const k = smooth(t * 4);
  p.j.torso[0] += 0.32 * k;
  p.j.head[0] += 0.42 * k;
  p.j.shL[2] += 0.22 * k; p.j.shR[2] += -0.22 * k;
  p.j.shL[0] += -0.25 * k; p.j.shR[0] += -0.25 * k;
  p.j.head[2] += 0.06 * Math.sin(el * 1.3) * k;
  p.hipsY += -0.08 * k;
  p.j.knL[0] += 0.2 * k; p.j.knR[0] += 0.2 * k; p.j.hipL[0] += -0.1 * k; p.j.hipR[0] += -0.1 * k;
  p.tail += -0.8 * k;
  setFace(p, 3, 'frown', 'sad', -1, 1);
}

function scratch(p, t, el) {
  const c = hump(t, 0.2, 0.8);
  p.j.shL[2] += -2.15 * c; p.j.elL[2] += 2.1 * c; p.j.elL[0] += -0.5 * c;
  p.j.haL[0] += 0.4 * Math.sin(el * 26) * c;
  p.j.head[2] += 0.2 * c;
  setFace(p, 1, 'flat', 'open', 0.4, 1);
}

function waveHello(p, t, el) {
  const k = hump(t, 0.2, 0.8);
  p.j.shR[2] += 2.3 * k;
  p.j.elR[2] += (0.5 + 0.45 * Math.sin(el * 12)) * k;
  p.j.head[2] += -0.1 * k;
  if (k > 0.2) setHand(p, 'R', 'open', 2);
  setFace(p, 1, 'grin', 'happy', 0.6);
}

function stretchYawn(p, t) {
  const k = hump(t, 0.35, 0.7);
  p.j.shL[2] += -2.7 * k; p.j.shR[2] += 2.7 * k;
  p.j.elL[2] += 0.6 * k; p.j.elR[2] += -0.6 * k;
  p.j.torso[0] += -0.12 * k;
  p.j.head[0] += -0.25 * k;
  setHand(p, 'B', 'open', 1);
  setFace(p, 1, 'o', 'closed', 0.5);
}

function turnAround(p, t) {
  // show off the back: turn, hold, turn back
  p.ry += Math.PI * hump(t, 0.3, 0.7);
  setFace(p, 1, 'grin', 'happy', 0.5);
}

const ACTIONS = {
  TURN: turnAround,
  LA: (p, t) => armUp(p, 'L', t),
  RA: (p, t) => armUp(p, 'R', t),
  LL: (p, t, el, ctx) => legStomp(p, 'L', t, el, ctx),
  RL: (p, t, el, ctx) => legStomp(p, 'R', t, el, ctx),
  HD: (p, t) => headBob(p, t),
  JUMP: jumpLift,
  HOP: hop,
  CHEER: cheer,
  OOPS: oops,
  POINT: pointAtYou,
  SAD: sad,
  SCRATCH: scratch,
  WAVE: waveHello,
  YAWN: stretchYawn,
};

// ---------------------------------------------------------------- eyes

const irisCache = new Map();
/** A painted iris: coloured ring, darker rim, black pupil (or a glowing core). */
function irisTexture(color, glow) {
  const key = color + (glow ? 'g' : '');
  if (irisCache.has(key)) return irisCache.get(key);
  const S = 128;
  const cv = makeCanvas(S, S);
  const g = cv.getContext('2d');
  const c = new THREE.Color(color);
  const css = (k) => {
    const d = c.clone();
    if (k >= 0) d.lerp(new THREE.Color(1, 1, 1), k);
    else d.multiplyScalar(1 + k);
    return '#' + d.getHexString();
  };
  g.translate(S / 2, S / 2);
  if (glow) {
    const grd = g.createRadialGradient(0, 0, 0, 0, 0, S / 2);
    grd.addColorStop(0, '#ffffff');
    grd.addColorStop(0.28, css(0.6));
    grd.addColorStop(0.7, css(0));
    grd.addColorStop(0.92, css(-0.3));
    grd.addColorStop(1, css(-0.5));
    g.fillStyle = grd;
    g.fillRect(-S / 2, -S / 2, S, S);
  } else {
    g.fillStyle = css(-0.55);
    g.fillRect(-S / 2, -S / 2, S, S);
    const grd = g.createRadialGradient(0, 0, S * 0.12, 0, 0, S * 0.47);
    grd.addColorStop(0, css(0.35));
    grd.addColorStop(0.55, css(0.05));
    grd.addColorStop(1, css(-0.25));
    g.fillStyle = grd;
    g.beginPath(); g.arc(0, 0, S * 0.46, 0, TAU); g.fill();
    // fibres
    for (let i = 0; i < 48; i++) {
      const a = (i / 48) * TAU;
      g.strokeStyle = i % 2 ? css(0.3) : css(-0.2);
      g.globalAlpha = 0.45;
      g.lineWidth = 1.6;
      g.beginPath();
      g.moveTo(Math.cos(a) * S * 0.2, Math.sin(a) * S * 0.2);
      g.lineTo(Math.cos(a) * S * 0.43, Math.sin(a) * S * 0.43);
      g.stroke();
    }
    g.globalAlpha = 1;
    // pupil
    g.fillStyle = '#0a0604';
    g.beginPath(); g.arc(0, 0, S * 0.22, 0, TAU); g.fill();
    // shade from the lid at the top
    const sh = g.createLinearGradient(0, -S / 2, 0, 0);
    sh.addColorStop(0, 'rgba(0,0,0,0.45)');
    sh.addColorStop(1, 'rgba(0,0,0,0)');
    g.fillStyle = sh;
    g.fillRect(-S / 2, -S / 2, S, S / 2);
  }
  const t = new THREE.CanvasTexture(cv);
  t.colorSpace = THREE.SRGBColorSpace;
  irisCache.set(key, t);
  return t;
}

/** A sphere with flat, front-facing UVs so a painted disc sits on its face. */
function discSphere(r) {
  const g = new THREE.SphereGeometry(r, 32, 16);
  const p = g.attributes.position;
  const uv = g.attributes.uv;
  for (let i = 0; i < p.count; i++) uv.setXY(i, p.getX(i) / (2 * r) + 0.5, p.getY(i) / (2 * r) + 0.5);
  return g;
}

// ---------------------------------------------------------------- the monkey

export class Monkey {
  constructor({ outlines = true } = {}) {
    this.outlines = true; // always built; setOutlines() shows or hides them
    this.outlinesOn = outlines;
    this.lightOn = false; // Settings > Display > Lighter monkey (used on Low and Medium)
    this.light = false; // wearing the lighter shapes right now
    this.root = new THREE.Group();
    this.root.name = 'monkey';
    this.j = {};
    this.mats = {};
    this.anims = [];
    this.pose = newPose();
    this.flair = 'wiggle';
    this.listeners = {};
    this.look = new THREE.Vector2();
    this.lookTarget = new THREE.Vector2();
    this.saccade = new THREE.Vector2();
    this.saccadeAt = 1;
    this.blinkAt = 2;
    this.blinkT = 0;
    this.lidAmt = 0;
    this.highlight = {};
    this.time = 0;
    this.danceAmp = 1;
    this.species = 'monkey'; // which animal the skin is (js/species.js)
    this.focus = false; // true while the player watches or copies: the animal's groove is halved
    this.wingFlap = 0;
    this.wingSpread = 0;
    this.rainbow = false;
    this.gradient = makeGradient();
    this.geoCache = new Map();
    this.outlineMat = new THREE.MeshBasicMaterial({ color: 0x24140b, side: THREE.BackSide });
    this.extraGroups = [];
    this.skinFx = [];
    this.aura = null;
    this.spring = { ear: 0, earV: 0, tuft: 0, tuftV: 0, tail: 0, tailV: 0, lastY: 0, lastVy: 0 };
    this.build();
    this.setSkin('cocoa');
  }

  on(name, fn) { (this.listeners[name] = this.listeners[name] || []).push(fn); }
  emit(name, arg) { for (const fn of this.listeners[name] || []) fn(arg); }

  // ------------------------------------------------------------ building

  toon(color) {
    return addRim(new THREE.MeshToonMaterial({ color, gradientMap: this.gradient }));
  }

  /** Cached geometry: sphere, capsule or tuft, smoother the bigger it is. */
  geo(kind, a, b = 0, extra = 0, light = false) {
    const key = `${kind}:${a}:${b}:${extra}${light ? ':light' : ''}`;
    let g = this.geoCache.get(key);
    if (!g) {
      if (kind === 'sph') {
        const r = a;
        const [w, h] = light ? (r >= 0.4 ? [32, 22] : r >= 0.2 ? [22, 14] : r >= 0.1 ? [16, 10] : [12, 7])
          : r >= 0.4 ? [48, 32] : r >= 0.2 ? [32, 22] : r >= 0.1 ? [24, 16] : [16, 10];
        g = new THREE.SphereGeometry(a + extra, w, h);
      } else if (kind === 'cap') g = new THREE.CapsuleGeometry(a + extra, b, 6, a >= 0.1 ? 24 : 14);
      else if (kind === 'tuft') g = tuftGeometry(a + extra, b + extra * 1.6, 12);
      if (!light) g.userData.recipe = [kind, a, b, extra];
      this.geoCache.set(key, g);
    }
    return g;
  }

  /** The same mesh with about two-thirds of the detail in its spheres, or null if it has none. */
  lightGeometry(mesh) {
    const one = mesh.geometry.userData.recipe;
    if (one) return one[0] === 'sph' ? this.geo(...one, true) : null;
    if (!mesh.userData.parts || !mesh.userData.parts.some((p) => p.recipe[0] === 'sph')) return null;
    const copies = mesh.userData.parts.map(({ recipe, at }) => this.geo(...recipe, true).clone().applyMatrix4(at));
    return mergeGeometries(copies);
  }

  /**
   * Swap the body between its full and lighter shapes. Lighter ones are built the
   * first time they're needed. If that ever fails, the full monkey stays.
   */
  setLight(on) {
    if (on === this.light || (on && this.lightFailed)) return;
    const swaps = [];
    try {
      this.root.traverse((o) => {
        if (!o.isMesh) return;
        const u = o.userData;
        if (on && u.lightGeo === undefined) u.lightGeo = this.lightGeometry(o);
        if (on ? u.lightGeo : u.fullGeo) swaps.push(o);
      });
    } catch (e) {
      this.lightFailed = true;
      console.warn('Lighter monkey unavailable, keeping the full one:', e);
      return;
    }
    for (const o of swaps) {
      const was = o.geometry;
      if (on) { o.userData.fullGeo = was; o.geometry = o.userData.lightGeo; } else { o.geometry = o.userData.fullGeo; o.userData.fullGeo = null; }
      was.dispose(); // frees its graphics memory; it uploads again if it's needed again
    }
    this.light = on;
  }

  /** Add a shape (with its outline shell) to a parent group. */
  part(parent, kind, a, b, mat, pos, scale, rot, outline = true) {
    const m = new THREE.Mesh(this.geo(kind, a, b), mat);
    if (pos) m.position.set(...pos);
    if (scale) m.scale.set(...scale);
    if (rot) m.rotation.set(...rot);
    m.userData.static = true;
    parent.add(m);
    if (outline && this.outlines) {
      const o = new THREE.Mesh(this.geo(kind, a, b, OUTLINE), this.outlineMat);
      o.position.copy(m.position);
      o.scale.copy(m.scale);
      o.rotation.copy(m.rotation);
      o.userData.outline = true;
      o.userData.static = true;
      parent.add(o);
    }
    return m;
  }

  joint(name, parent, pos, rest = [0, 0, 0]) {
    const g = new THREE.Group();
    g.name = name;
    g.position.set(...pos);
    g.rotation.set(...rest);
    g.userData.rest = new THREE.Euler(...rest);
    parent.add(g);
    this.j[name] = g;
    return g;
  }

  regionMats(region) {
    const m = { fur: this.toon(0x8a5230), skin: this.toon(0xf3c9a0) };
    this.mats[region] = m;
    return m;
  }

  build() {
    const R = this.root;
    const body = this.regionMats('FL');
    const headM = this.regionMats('HD');
    const dark = this.toon(0x4a2a17);
    this.darkMat = dark;
    const white = new THREE.MeshBasicMaterial({ color: 0xffffff });
    const ink = new THREE.MeshBasicMaterial({ color: 0x1b0f08 });
    this.inkMat = ink;
    this.eyeWhiteMat = new THREE.MeshBasicMaterial({ color: 0xffffff }); // skins recolour these
    this.pupilMat = new THREE.MeshBasicMaterial({ color: 0x1b0f08 });
    this.irisMat = new THREE.MeshBasicMaterial({ color: 0xffffff, map: irisTexture('#6e3f1e', false) });
    const mouthMat = new THREE.MeshBasicMaterial({ color: 0x4a1216 });
    const lipMat = new THREE.MeshBasicMaterial({ color: 0x5a1a1a });
    const tongueMat = this.toon(0xff6f8a);
    const blush = new THREE.MeshBasicMaterial({ color: 0xff7a8a, transparent: true, opacity: 0.45, depthWrite: false });
    this.blushMat = blush;

    // hips + torso
    const hips = this.joint('hips', R, [0, 1.02, 0]);
    this.hipsRestY = 1.02;
    this.part(hips, 'sph', 0.44, 0, body.fur, [0, 0.02, 0], [1, 0.78, 0.86]);
    const torso = this.joint('torso', hips, [0, 0.12, 0]);
    this.part(torso, 'sph', 0.5, 0, body.fur, [0, 0.42, 0], [1, 1.12, 0.84]);
    this.part(torso, 'sph', 0.5, 0, body.skin, [0, 0.36, 0.035], [0.74, 0.86, 0.84], null, false);
    this.chest = torso;

    // head
    const head = this.joint('head', torso, [0, 0.92, 0.02]);
    this.part(head, 'sph', 0.56, 0, headM.fur, [0, 0.46, -0.04], [1, 0.97, 0.95]);
    // fluffy cheek tufts framing the face
    for (const s of [-1, 1]) {
      for (const [x, y, z, rz, sz] of [[0.5, 0.36, 0.06, 1.7, 1], [0.5, 0.23, 0.13, 2.1, 1.05], [0.43, 0.11, 0.2, 2.55, 0.9]]) {
        this.part(head, 'tuft', 0.085, 0.17, headM.fur, [s * x, y, z], [sz, sz, sz * 0.8], [0, s * -0.2, -s * rz]);
      }
    }
    // a springy tuft on top (its own joint so it can bounce)
    const tuftJ = new THREE.Group();
    tuftJ.position.set(0, 0.95, -0.02);
    head.add(tuftJ);
    this.tuftJ = tuftJ;
    this.part(tuftJ, 'tuft', 0.075, 0.22, headM.fur, [0, 0.0, 0], null, [0.15, 0, 0.25]);
    this.part(tuftJ, 'tuft', 0.06, 0.17, headM.fur, [-0.1, -0.02, 0.03], null, [0.1, 0, 0.8]);
    this.part(tuftJ, 'tuft', 0.06, 0.16, headM.fur, [0.1, -0.03, 0.04], null, [0.1, 0, -0.6]);
    this.part(tuftJ, 'tuft', 0.055, 0.14, headM.fur, [0.0, -0.03, -0.1], null, [-0.5, 0, 0.1]);
    // face plate: two eye lobes + muzzle
    this.part(head, 'sph', 0.25, 0, headM.skin, [-0.16, 0.56, 0.27], [1, 1.08, 0.85], null, false);
    this.part(head, 'sph', 0.25, 0, headM.skin, [0.16, 0.56, 0.27], [1, 1.08, 0.85], null, false);
    this.part(head, 'sph', 0.3, 0, headM.skin, [0, 0.3, 0.33], [1.25, 0.86, 0.85]);
    // little brow ridge and nose bump give the face some shape
    this.part(head, 'sph', 0.08, 0, headM.skin, [0, 0.45, 0.55], [1.3, 0.75, 0.7], null, false);
    // nostrils
    this.part(head, 'sph', 0.03, 0, ink, [-0.065, 0.385, 0.61], [1.1, 0.7, 0.6], [0, 0, 0.4], false);
    this.part(head, 'sph', 0.03, 0, ink, [0.065, 0.385, 0.61], [1.1, 0.7, 0.6], [0, 0, -0.4], false);
    // cheeks
    this.part(head, 'sph', 0.085, 0, blush, [-0.31, 0.36, 0.42], [1, 0.7, 0.4], null, false);
    this.part(head, 'sph', 0.085, 0, blush, [0.31, 0.36, 0.42], [1, 0.7, 0.4], null, false);
    // ears with an inner fold
    for (const side of ['L', 'R']) {
      const s = SIDE[side];
      const ear = this.joint(side === 'L' ? 'earL' : 'earR', head, [s * 0.55, 0.5, -0.04], [0, s * 0.35, 0]);
      this.part(ear, 'sph', 0.21, 0, headM.fur, [s * 0.04, 0, 0], [0.45, 1, 1]);
      this.part(ear, 'sph', 0.15, 0, headM.skin, [s * 0.09, 0, 0.02], [0.3, 1, 1], null, false);
      this.part(ear, 'sph', 0.08, 0, dark, [s * 0.115, -0.01, 0.035], [0.3, 1.0, 0.85], null, false);
    }
    // eyes: white, coloured iris, highlights, and an upper lid that blinks
    this.eyes = [];
    const lidGeo = new THREE.SphereGeometry(0.15, 36, 18, 0, TAU, 0, Math.PI / 2);
    const lashGeo = new THREE.TorusGeometry(0.15, 0.009, 6, 40, Math.PI);
    lashGeo.rotateX(Math.PI / 2);
    const irisGeo = discSphere(0.078);
    for (const side of ['L', 'R']) {
      const s = SIDE[side];
      const eye = new THREE.Group();
      eye.position.set(s * 0.165, 0.6, 0.44);
      head.add(eye);
      const w = this.part(eye, 'sph', 0.135, 0, this.eyeWhiteMat, [0, 0, 0], [1, 1.18, 0.62], null, false);
      w.userData.static = false;
      const ring = new THREE.Mesh(this.geo('sph', 0.135, 0, 0.02), ink);
      ring.scale.set(w.scale.x, w.scale.y, w.scale.z * 0.55);
      ring.position.z = -0.02;
      eye.add(ring);
      const pupil = new THREE.Group();
      pupil.position.z = 0.061;
      eye.add(pupil);
      const iris = new THREE.Mesh(irisGeo, this.irisMat);
      iris.scale.set(1, 1.14, 0.36);
      pupil.add(iris);
      const hl = new THREE.Mesh(new THREE.CircleGeometry(0.026, 20), white);
      hl.position.set(0.03, 0.045, 0.031);
      pupil.add(hl);
      const hl2 = new THREE.Mesh(new THREE.CircleGeometry(0.012, 14), white);
      hl2.position.set(-0.025, -0.032, 0.03);
      pupil.add(hl2);
      // happy closed eye (^): an arc
      const arc = new THREE.Mesh(new THREE.TorusGeometry(0.085, 0.022, 8, 24, Math.PI), ink);
      arc.position.set(0, -0.02, 0.08);
      arc.visible = false;
      eye.add(arc);
      // the lid lives in the eye's squashed space so it hugs the eyeball
      const lidSpace = new THREE.Group();
      lidSpace.scale.set(1, 1.18, 0.62);
      eye.add(lidSpace);
      const lid = new THREE.Group();
      lidSpace.add(lid);
      const lidMesh = new THREE.Mesh(lidGeo, headM.skin);
      lid.add(lidMesh);
      const lash = new THREE.Mesh(lashGeo, ink);
      lid.add(lash);
      // brow
      const brow = new THREE.Mesh(this.geo('cap', 0.034, 0.13), dark);
      brow.rotation.z = Math.PI / 2;
      brow.position.set(s * 0.165, 0.81, 0.47);
      brow.scale.set(1, 1, 0.8);
      head.add(brow);
      this.eyes.push({ side, s, eye, white: w, ring, pupil, arc, brow, browBase: brow.position.y, lid, lidSpace, highlights: [hl, hl2] });
    }
    // mouths
    this.mouths = {};
    const dimple = (parent, x, y, z) => {
      const d = new THREE.Mesh(this.geo('sph', 0.022), lipMat);
      d.position.set(x, y, z);
      parent.add(d);
    };
    const smile = new THREE.Group();
    const sm = new THREE.Mesh(new THREE.TorusGeometry(0.12, 0.026, 10, 28, Math.PI), lipMat);
    sm.rotation.z = Math.PI;
    smile.add(sm);
    dimple(smile, -0.122, 0.006, 0);
    dimple(smile, 0.122, 0.006, 0);
    smile.position.set(0, 0.27, 0.6);
    head.add(smile);
    this.mouths.smile = smile;
    const grin = new THREE.Group();
    grin.position.set(0, 0.22, 0.58);
    const gm = new THREE.Mesh(this.geo('sph', 0.13), mouthMat);
    gm.scale.set(1.2, 0.78, 0.45);
    grin.add(gm);
    const lip = new THREE.Mesh(new THREE.TorusGeometry(0.13, 0.016, 8, 40), lipMat);
    lip.scale.set(1.2, 0.78, 1);
    lip.position.z = 0.02;
    grin.add(lip);
    const teeth = new THREE.Mesh(new THREE.CapsuleGeometry(0.028, 0.13, 4, 12), white);
    teeth.rotation.z = Math.PI / 2;
    teeth.scale.set(1, 1, 0.7);
    teeth.position.set(0, 0.055, 0.035);
    grin.add(teeth);
    const tongue = new THREE.Mesh(this.geo('sph', 0.075), tongueMat);
    tongue.scale.set(1.25, 0.6, 0.6);
    tongue.position.set(0, -0.045, 0.035);
    grin.add(tongue);
    head.add(grin);
    this.mouths.grin = grin;
    const tongueOut = new THREE.Group();
    tongueOut.position.set(0, 0.27, 0.6);
    const s2 = new THREE.Mesh(new THREE.TorusGeometry(0.12, 0.026, 10, 28, Math.PI), lipMat);
    s2.rotation.z = Math.PI;
    tongueOut.add(s2);
    dimple(tongueOut, -0.122, 0.006, 0);
    dimple(tongueOut, 0.122, 0.006, 0);
    const t2 = new THREE.Mesh(this.geo('sph', 0.075), tongueMat);
    t2.scale.set(0.9, 1.2, 0.5);
    t2.position.set(0.04, -0.13, 0.0);
    tongueOut.add(t2);
    const tline = new THREE.Mesh(new THREE.CapsuleGeometry(0.006, 0.07, 2, 6), new THREE.MeshBasicMaterial({ color: 0xd04a68 }));
    tline.position.set(0.04, -0.14, 0.04);
    tongueOut.add(tline);
    head.add(tongueOut);
    this.mouths.tongue = tongueOut;
    const o = new THREE.Group();
    const om = new THREE.Mesh(this.geo('sph', 0.075), mouthMat);
    om.scale.set(0.85, 1.15, 0.5);
    o.add(om);
    const ol = new THREE.Mesh(new THREE.TorusGeometry(0.075, 0.014, 8, 32), lipMat);
    ol.scale.set(0.85, 1.15, 1);
    ol.position.z = 0.028;
    o.add(ol);
    o.position.set(0, 0.22, 0.6);
    head.add(o);
    this.mouths.o = o;
    const frown = new THREE.Mesh(new THREE.TorusGeometry(0.1, 0.024, 10, 28, Math.PI), lipMat);
    frown.position.set(0, 0.17, 0.6);
    head.add(frown);
    this.mouths.frown = frown;
    const flat = new THREE.Mesh(this.geo('cap', 0.022, 0.14), lipMat);
    flat.rotation.z = Math.PI / 2 + 0.12;
    flat.position.set(0.01, 0.23, 0.62);
    head.add(flat);
    this.mouths.flat = flat;
    this.mouthName = 'smile';
    this.showMouth('smile');

    this.hatAnchor = new THREE.Group();
    this.hatAnchor.position.set(0, 0.98, -0.04);
    head.add(this.hatAnchor);
    this.eyesAnchor = new THREE.Group();
    this.eyesAnchor.position.set(0, 0.6, 0.5);
    head.add(this.eyesAnchor);
    this.neckAnchor = new THREE.Group();
    this.neckAnchor.position.set(0, 0.86, 0.06);
    torso.add(this.neckAnchor);
    this.backAnchor = new THREE.Group();
    this.backAnchor.position.set(0, 0.55, -0.42);
    torso.add(this.backAnchor);
    this.shoulderAnchor = new THREE.Group();
    this.shoulderAnchor.position.set(0.44, 0.88, -0.04);
    torso.add(this.shoulderAnchor);

    // arms and hands
    this.hands = {};
    for (const side of ['L', 'R']) {
      const s = SIDE[side];
      const m = this.regionMats(side === 'L' ? 'LA' : 'RA');
      const sh = this.joint('sh' + side, torso, [s * 0.47, 0.72, 0], [0, 0, s * 0.32]);
      this.part(sh, 'sph', 0.15, 0, m.fur, [0, -0.02, 0]);
      this.part(sh, 'cap', 0.115, 0.3, m.fur, [0, -0.24, 0]);
      const el = this.joint('el' + side, sh, [0, -0.46, 0], [-0.22, 0, 0]);
      this.part(el, 'sph', 0.112, 0, m.fur, [0, 0, 0]);
      this.part(el, 'cap', 0.105, 0.28, m.fur, [0, -0.2, 0]);
      // a fur cuff at the wrist
      this.part(el, 'sph', 0.118, 0, m.fur, [0, -0.36, 0], [1, 0.55, 1]);
      const ha = this.joint('ha' + side, el, [0, -0.42, 0]);
      this.hands[side] = this.buildHands(ha, s, m.skin);
    }
    // legs and feet
    for (const side of ['L', 'R']) {
      const s = SIDE[side];
      const m = this.regionMats(side === 'L' ? 'LL' : 'RL');
      const hip = this.joint('hip' + side, hips, [s * 0.22, -0.08, 0], [0, 0, s * 0.05]);
      this.part(hip, 'cap', 0.135, 0.22, m.fur, [0, -0.2, 0]);
      const kn = this.joint('kn' + side, hip, [0, -0.4, 0]);
      this.part(kn, 'sph', 0.128, 0, m.fur, [0, 0, 0]);
      this.part(kn, 'cap', 0.12, 0.2, m.fur, [0, -0.17, 0]);
      const ft = this.joint('ft' + side, kn, [0, -0.38, 0]);
      this.part(ft, 'sph', 0.17, 0, m.skin, [s * 0.02, -0.06, 0.1], [1, 0.52, 1.45]);
      this.part(ft, 'sph', 0.12, 0, m.skin, [s * 0.02, -0.045, -0.06], [1, 0.7, 1]);
      // three toes and an inner big toe that sticks out like a thumb
      for (let k = -1; k <= 1; k++) this.part(ft, 'sph', 0.052, 0, m.skin, [s * 0.04 + k * 0.075, -0.07, 0.32], [1, 0.75, 1.1]);
      this.part(ft, 'cap', 0.05, 0.07, m.skin, [-s * 0.13, -0.07, 0.2], [1, 0.8, 1], [Math.PI / 2, 0, s * 0.55]);
    }
    // tail: invisible chain of joints, drawn as one smooth tube
    this.tail = [];
    let parent = hips;
    for (let i = 0; i < TAIL_SEGS; i++) {
      const g = new THREE.Group();
      g.position.set(0, i === 0 ? -0.08 : 0.1, i === 0 ? -0.35 : 0);
      // out behind, then curling up into a question mark
      g.rotation.x = i === 0 ? -1.85 : i < 5 ? 0.05 : 0.23;
      g.userData.baseX = g.rotation.x;
      parent.add(g);
      this.tail.push(g);
      parent = g;
    }
    this.buildTail(hips, body.fur);

    // merge each joint's static shapes into a few meshes
    for (const g of [...Object.values(this.j), tuftJ]) bakeStatic(g, { shallow: true });

    this.accessories = {};
    this.gearFx = {};
    this.gearAura = null;
    // pick points for tapping the monkey
    this.hitPoints = {
      LA: [this.j.haL, this.j.elL],
      RA: [this.j.haR, this.j.elR],
      LL: [this.j.ftL, this.j.knL],
      RL: [this.j.ftR, this.j.knR],
      HD: [head],
      FL: [hips, torso],
    };
    this.anchors = { LA: this.j.haL, RA: this.j.haR, LL: this.j.ftL, RL: this.j.ftR, HD: head, FL: hips };

    R.traverse((o) => {
      if (!o.isMesh) return;
      o.frustumCulled = false;
      o.castShadow = o.material !== this.outlineMat && !o.material.transparent;
    });
    // Remember which meshes wear fur or skin, so skins can swap their materials
    this.skinnables = [];
    R.traverse((o) => {
      if (!o.isMesh) return;
      for (const [region, r] of Object.entries(this.mats)) {
        if (o.material === r.fur) this.skinnables.push({ mesh: o, region, role: 'fur' });
        else if (o.material === r.skin) this.skinnables.push({ mesh: o, region, role: 'skin' });
      }
    });
  }

  /** Four merged hand shapes per hand; one is shown at a time. */
  buildHands(ha, s, skin) {
    const poses = {};
    for (const pose of HAND_POSES) {
      const g = new THREE.Group();
      ha.add(g);
      // palm
      this.part(g, 'sph', 0.12, 0, skin, [0, -0.06, 0.01], [1.06, 1, 0.72]);
      const curl = { relax: -0.55, open: 0, fist: -2.1, point: -2.1 }[pose];
      const spread = pose === 'open' ? 0.28 : pose === 'relax' ? 0.12 : 0.04;
      // three fingers
      for (let i = 0; i < 3; i++) {
        const piv = new THREE.Group();
        piv.position.set((i - 1) * 0.068, -0.135, 0.015);
        const fingerCurl = pose === 'point' && i === 1 - s ? 0 : curl;
        piv.rotation.set(fingerCurl, 0, (i - 1) * spread);
        g.add(piv);
        const len = pose === 'fist' || (pose === 'point' && fingerCurl !== 0) ? 0.05 : 0.075;
        this.part(piv, 'cap', 0.042, len, skin, [0, -(0.04 + len / 2), 0]);
      }
      // thumb on the inner side
      const tp = new THREE.Group();
      tp.position.set(-s * 0.1, -0.06, 0.05);
      const thumbIn = pose === 'fist' || pose === 'point' ? 0.9 : pose === 'open' ? 0.2 : 0.45;
      tp.rotation.set(-0.4 - thumbIn * 0.7, 0, -s * (0.6 - thumbIn * 0.75));
      g.add(tp);
      this.part(tp, 'cap', 0.044, 0.06, skin, [0, -0.07, 0]);
      bakeStatic(g);
      g.visible = pose === 'relax';
      g.userData.pose = pose;
      poses[pose] = g;
    }
    return { poses, current: 'relax' };
  }

  /** The tail tube (and its outline tube), rebuilt from the joint chain each frame. */
  buildTail(hips, mat) {
    const rings = TAIL_SEGS * 2 + 4; // two rings per segment + a rounded tip
    const sides = 12;
    const make = (m, outline) => {
      const n = (rings + 1) * (sides + 1);
      const geo = new THREE.BufferGeometry();
      geo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(n * 3), 3));
      geo.setAttribute('normal', new THREE.BufferAttribute(new Float32Array(n * 3), 3));
      const uv = new Float32Array(n * 2);
      for (let i = 0; i <= rings; i++) for (let k = 0; k <= sides; k++) uv.set([k / sides, i / rings * 3], (i * (sides + 1) + k) * 2);
      geo.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
      const idx = [];
      for (let i = 0; i < rings; i++) {
        for (let k = 0; k < sides; k++) {
          const a = i * (sides + 1) + k, b = a + sides + 1;
          idx.push(a, b, a + 1, a + 1, b, b + 1);
        }
      }
      geo.setIndex(idx);
      const mesh = new THREE.Mesh(geo, m);
      mesh.frustumCulled = false;
      if (outline) mesh.userData.outline = true;
      hips.add(mesh);
      return mesh;
    };
    this.tailMesh = make(mat, false);
    this.tailOutline = make(this.outlineMat, true);
    this.tailShape = { rings, sides };
    this._tm = { inv: new THREE.Matrix4(), m: new THREE.Matrix4(), pts: [], axes: [] };
  }

  updateTail() {
    const { rings, sides } = this.tailShape;
    const hips = this.j.hips;
    hips.updateMatrixWorld(true);
    const tm = this._tm;
    tm.inv.copy(hips.matrixWorld).invert();
    // centre points and frames along the chain (in hips space)
    const pts = [];
    const ups = [];
    const xs = [];
    for (let i = 0; i < this.tail.length; i++) {
      tm.m.multiplyMatrices(tm.inv, this.tail[i].matrixWorld);
      const e = tm.m.elements;
      pts.push(new THREE.Vector3(e[12], e[13], e[14]));
      ups.push(new THREE.Vector3(e[4], e[5], e[6]).normalize());
      xs.push(new THREE.Vector3(e[0], e[1], e[2]).normalize());
    }
    const last = pts[pts.length - 1];
    const lastUp = ups[ups.length - 1];
    pts.push(last.clone().addScaledVector(lastUp, 0.1));
    ups.push(lastUp.clone());
    xs.push(xs[xs.length - 1].clone());
    const P = this.tailMesh.geometry.attributes.position;
    const N = this.tailMesh.geometry.attributes.normal;
    const PO = this.tailOutline.geometry.attributes.position;
    const NO = this.tailOutline.geometry.attributes.normal;
    const c = new THREE.Vector3();
    const up = new THREE.Vector3();
    const x = new THREE.Vector3();
    const z = new THREE.Vector3();
    const n = new THREE.Vector3();
    const body = TAIL_SEGS * 2;
    const r0 = 0.085, r1 = 0.052;
    for (let i = 0; i <= rings; i++) {
      let rad;
      if (i <= body) {
        const f = i / 2;
        const k = Math.min(TAIL_SEGS - 1, Math.floor(f));
        const t = f - k;
        c.copy(pts[k]).lerp(pts[k + 1], t);
        up.copy(ups[k]).lerp(ups[k + 1], t).normalize();
        x.copy(xs[k]).lerp(xs[k + 1], t).normalize();
        rad = r0 + (r1 - r0) * (i / body);
      } else {
        // rounded tip: quarter circle
        const q = (i - body) / (rings - body);
        const a = q * Math.PI / 2;
        up.copy(ups[TAIL_SEGS]);
        x.copy(xs[TAIL_SEGS]);
        c.copy(pts[TAIL_SEGS]).addScaledVector(up, Math.sin(a) * r1);
        rad = Math.max(0.002, Math.cos(a) * r1);
      }
      z.crossVectors(x, up).normalize();
      for (let k = 0; k <= sides; k++) {
        const a = (k / sides) * TAU;
        n.copy(x).multiplyScalar(Math.cos(a)).addScaledVector(z, Math.sin(a));
        if (i > body) {
          const q = (i - body) / (rings - body);
          n.multiplyScalar(Math.cos(q * Math.PI / 2)).addScaledVector(up, Math.sin(q * Math.PI / 2)).normalize();
        }
        const idx = i * (sides + 1) + k;
        P.setXYZ(idx, c.x + n.x * rad, c.y + n.y * rad, c.z + n.z * rad);
        N.setXYZ(idx, n.x, n.y, n.z);
        const ro = rad + OUTLINE;
        PO.setXYZ(idx, c.x + n.x * ro, c.y + n.y * ro, c.z + n.z * ro);
        NO.setXYZ(idx, n.x, n.y, n.z);
      }
    }
    P.needsUpdate = true;
    N.needsUpdate = true;
    PO.needsUpdate = true;
    NO.needsUpdate = true;
  }

  // ------------------------------------------------------------ looks

  /** Wear a skin from js/skins.js (by id or definition). */
  setSkin(idOrSkin) {
    const skin = typeof idOrSkin === 'string' ? getSkin(idOrSkin) : idOrSkin;
    if (this.skin && this.skin.id === skin.id) return;
    this.species = speciesFor(skin.id);
    applySkin(this, skin);
    rimAll(this.root);
    for (const g of this.extraGroups || []) g.traverse((o) => { if (o.isMesh && o.material !== this.outlineMat) o.castShadow = !o.material.transparent; });
  }

  /** Iris colour from the skin's eyes ({ white, pupil, glow }). */
  setEyes(eyes = {}) {
    let col = eyes.pupil || '#6e3f1e';
    const c = new THREE.Color(col);
    if (!eyes.glow && c.r + c.g + c.b < 0.25) col = '#6e3f1e'; // very dark pupils read as warm brown eyes
    this.irisMat.map = irisTexture(col, !!eyes.glow);
    this.irisMat.needsUpdate = true;
    this.glowEyes = !!eyes.glow;
    for (const e of this.eyes) for (const h of e.highlights) h.visible = true;
  }

  setFlair(id) {
    this.flair = FLAIRS[id] ? id : 'wiggle';
  }

  clearAccessory(slot) {
    for (const g of this.accessories[slot] || []) {
      if (g.parent) g.parent.remove(g);
      g.traverse((o) => {
        if (o.geometry) o.geometry.dispose();
        if (o.material && o.material !== this.outlineMat) o.material.dispose();
      });
    }
    this.accessories[slot] = null;
    this.gearFx[slot] = [];
  }

  anchorFor(name) {
    return {
      hat: this.hatAnchor, head: this.j.head, eyes: this.eyesAnchor, neck: this.neckAnchor,
      back: this.backAnchor, shoulder: this.shoulderAnchor,
      handL: this.j.haL, handR: this.j.haR, footL: this.j.ftL, footR: this.j.ftR,
    }[name];
  }

  /** Put gear (js/gear.js) in a slot; 'none' takes it off. */
  setAccessory(slot, id) {
    if (slot === 'aura') {
      const item = id && id !== 'none' ? getItem('aura', id) : null;
      this.gearAura = item ? { type: item.id, color: item.auraColor || '#ffffff' } : null;
      this.refreshAura();
      return;
    }
    this.clearAccessory(slot);
    const built = buildGear(slot, id, { gradient: this.gradient, outlineMat: this.outlineMat });
    if (built) {
      this.accessories[slot] = built.parts.map((p) => {
        const a = this.anchorFor(p.anchor);
        a.add(p.group);
        rimAll(p.group);
        p.group.traverse((o) => {
          if (!o.isMesh) return;
          o.frustumCulled = false;
          o.castShadow = o.material !== this.outlineMat && !o.material.transparent;
        });
        return p.group;
      });
      this.gearFx[slot] = built.fx;
    }
    if (slot === 'hands') this.holding = !!built;
    if (slot === 'back') {
      // a back item replaces the skin's own wings / cape / jetpack / fin
      const hide = !!built;
      if (hide !== !!this.hideBackExtras) {
        this.hideBackExtras = hide;
        refreshSkinExtras(this);
        rimAll(this.root);
      }
    }
    this.setOutlines(this.outlinesOn);
  }

  /** Gear aura wins over the skin's aura. */
  refreshAura() {
    if (this.gearAura) setAura(this, this.gearAura.type, this.gearAura.color);
    else if (this.skin) setAura(this, this.skin.aura || null, this.skin.auraColor || '#ffffff');
  }

  /** Show or hide the cartoon outlines (hidden on Low graphics). */
  setOutlines(on) {
    this.outlinesOn = on;
    this.root.traverse((o) => {
      if (o.isMesh && o.material === this.outlineMat) o.visible = on;
    });
  }

  /** Match the stage's graphics level (js/stage.js QUALITY). */
  setQuality(level, Q) {
    this.level = level;
    if (Q) this.setOutlines(Q.outlines);
    this.setLight(this.lightOn && (level === 'low' || level === 'medium'));
  }

  applyLook(equipped) {
    const before = this.skin;
    this.setSkin(equipped.skin || equipped.fur || 'cocoa');
    this.setFlair(equipped.flair);
    for (const slot of GEAR_SLOTS) {
      if (this.wearing && this.wearing[slot] === (equipped[slot] || 'none') && slot !== 'aura') continue;
      this.setAccessory(slot, equipped[slot] || 'none');
    }
    if (before !== this.skin) this.refreshAura();
    this.wearing = { ...equipped };
  }

  // ------------------------------------------------------------ playing moves

  /** Start an animation. dur in seconds; `at` is game time (defaults to now). */
  play(name, dur, at) {
    const fn = name === 'FL' ? FLAIRS[this.flair] : name === 'SIG' ? SIGNATURES[this.species] || SIGNATURES.monkey : ACTIONS[name];
    if (!fn) return null;
    if (dur == null) dur = name === 'SIG' ? this.signatureDur() : 1;
    const a = { name, fn, start: at ?? this.time, dur: Math.max(0.15, dur), ctx: { monkey: this } };
    this.anims.push(a);
    return a;
  }

  /** How long this skin's signature move takes (seconds). */
  signatureDur() {
    return (SPECIES[this.species] || SPECIES.monkey).dur;
  }

  /** Play one step (a move, or a combo of two). */
  playStep(step, dur, at) {
    for (const id of step) this.play(id, dur, at);
    if (step.length > 1) {
      const legs = step.includes('LL') && step.includes('RL');
      this.play(legs ? 'JUMP' : 'HOP', dur, at);
    }
    for (const id of step) this.flash(id, at);
  }

  flash(id, at) {
    this.highlight[id] = { at: at ?? this.time, color: new THREE.Color(MOVES[id].color) };
  }

  stop(name) {
    this.anims = this.anims.filter((a) => (name ? a.name !== name : false));
  }

  isBusy(names) {
    return this.anims.some((a) => names.includes(a.name));
  }

  setLook(x, y) {
    this.lookTarget.set(Math.max(-1, Math.min(1, x)), Math.max(-1, Math.min(1, y)));
  }

  showMouth(name) {
    if (this.mouthName === name && this.mouths[name].visible) return;
    for (const [k, m] of Object.entries(this.mouths)) m.visible = k === name;
    this.mouthName = name;
  }

  // ------------------------------------------------------------ per frame

  update(time, dt, beat) {
    this.time = time;
    const p = this.pose;
    resetPose(p);

    // groove on the beat: the monkey keeps dancing between moves, and the
    // moves are layered on top of it, so the dance flows like a video
    const amp = this.danceAmp;
    const bf = beat - Math.floor(beat);
    const bob = (1 - Math.cos(bf * TAU)) / 2;
    p.hipsY += -0.055 * bob * amp;
    p.j.head[0] += 0.06 * bob * amp;
    p.j.knL[0] += 0.16 * bob * amp; p.j.knR[0] += 0.16 * bob * amp;
    p.j.hipL[0] += -0.08 * bob * amp; p.j.hipR[0] += -0.08 * bob * amp;
    // weight shifts from foot to foot over two beats: hips one way, chest the other
    const sway = Math.sin((beat / 2) * TAU);
    const sway2 = Math.sin((beat / 2) * TAU - 0.6); // the upper body follows a moment later
    p.j.hips[2] += 0.05 * sway * amp;
    p.j.torso[2] += -0.08 * sway2 * amp;
    p.j.torso[1] += 0.06 * sway2 * amp;
    p.j.head[2] += 0.06 * sway2 * amp;
    p.j.knL[0] += 0.07 * Math.max(0, sway) * amp; p.j.knR[0] += 0.07 * Math.max(0, -sway) * amp;
    // arms swing loosely with the sway, elbows bending on the beat
    p.j.shL[2] += -0.08 * (sway2 * 0.5 + 0.5) * amp;
    p.j.shR[2] += 0.08 * (0.5 - sway2 * 0.5) * amp;
    p.j.shL[0] += -0.1 * sway2 * amp; p.j.shR[0] += 0.1 * sway2 * amp;
    p.j.elL[0] += 0.16 * bob * amp; p.j.elR[0] += 0.16 * bob * amp;
    // fingers sway a touch with the arms
    p.j.haL[0] += 0.06 * sway * amp; p.j.haR[0] += -0.06 * sway * amp;
    // breathing
    this.chest.scale.y = 1 + 0.012 * Math.sin(time * 2.1);
    // the animal's own way of grooving (js/signatures.js), halved while the player watches or copies
    const groove = GROOVES[this.species];
    if (groove) groove(p, { beat, bf, bob, time, a: amp * (this.focus ? 0.5 : 1) });

    // look at the player's taps, with small eye darts when idle
    this.look.lerp(this.lookTarget, Math.min(1, dt * 6));
    this.lookTarget.multiplyScalar(Math.max(0, 1 - dt * 0.6));
    if (time > this.saccadeAt) {
      this.saccadeAt = time + 0.8 + Math.random() * 2.2;
      this.saccade.set((Math.random() - 0.5) * 0.5, (Math.random() - 0.5) * 0.3);
    }
    p.j.head[1] += 0.28 * this.look.x;
    p.j.head[0] += -0.1 * this.look.y;

    // active animations
    for (let i = this.anims.length - 1; i >= 0; i--) {
      const a = this.anims[i];
      const el = time - a.start;
      if (el < 0) continue;
      const t = el / a.dur;
      if (t >= 1) {
        // a signature move ends at rest: one last call at its very end, so a long frame
        // never skips its last sound or effect (the robot's "ding")
        if (a.name === 'SIG') a.fn(p, 0.9999, a.dur * 0.9999, a.ctx);
        this.anims.splice(i, 1);
        this.emit('end', a.name);
        continue;
      }
      a.fn(p, t, el, a.ctx);
    }

    this.smoothPose(p, dt);
    this.applySprings(p, dt);
    this.applyPose(p, time, dt);
    this.updateHands(p);
    this.updateTail();
    this.updateFace(p, time, dt);
    this.updateHighlights(time);
    if (this.rainbow) {
      const c = new THREE.Color().setHSL((time * 0.05) % 1, 0.65, 0.55);
      for (const [region, r] of Object.entries(this.mats)) {
        r.fur.userData.baseColor.copy(c);
        if (!this.highlight[region]) r.fur.color.copy(c);
      }
    }
    updateSkinFx(this, time, dt, Math.min(1, this.anims.length * 0.5));
    const energy = Math.min(1, this.anims.length * 0.5);
    for (const list of Object.values(this.gearFx)) if (list && list.length) updateGearFx(list, time, dt, energy, beat);
  }

  /**
   * Every joint follows its target on a soft spring (JOINT_SPRING), so moves
   * flow into each other and into the groove with follow-through, never a snap.
   * The body channels (height, squash, slide, wings, tail) ease without overshoot.
   */
  smoothPose(p, dt) {
    let sm = this.smoothed;
    if (!sm || dt <= 0) {
      if (!sm) {
        sm = this.smoothed = { j: {}, v: {}, hipsY: p.hipsY, ry: p.ry, squash: p.squash, x: p.x, z: p.z, flap: p.flap, spread: p.spread, tailWag: p.tailWag, tailCurl: p.tailCurl, fade: p.fade };
        for (const n of JOINTS) { sm.j[n] = p.j[n].slice(); sm.v[n] = [0, 0, 0]; }
      }
      if (dt <= 0) return;
    }
    const h = Math.min(dt, 0.1);
    const steps = Math.max(1, Math.ceil(h / 0.008));
    const sdt = h / steps;
    const still = this.danceAmp < 1; // Reduce motion: no overshoot
    for (const n of JOINTS) {
      const [w, z0] = JOINT_SPRING[n];
      const zeta = still ? Math.max(1, z0) : z0;
      const a = sm.j[n], v = sm.v[n], b = p.j[n];
      for (let i = 0; i < 3; i++) {
        // the hips can roll right over (the panda, the ninja) and the robot's head can
        // spin right round: take the short way back
        const target = n === 'hips' || n === 'head' ? a[i] + wrapAngle(b[i] - a[i]) : b[i];
        let x = a[i], vel = v[i];
        for (let k = 0; k < steps; k++) {
          vel += (w * w * (target - x) - 2 * zeta * w * vel) * sdt;
          x += vel * sdt;
        }
        a[i] = x; v[i] = vel; b[i] = x;
      }
    }
    const k = 1 - Math.exp(-dt / 0.035);
    for (const c of ['hipsY', 'squash', 'x', 'z', 'fade']) { sm[c] += (p[c] - sm[c]) * k; p[c] = sm[c]; }
    const kw = 1 - Math.exp(-dt / 0.12); // wings and tail settle a little slower
    for (const c of ['flap', 'spread', 'tailWag', 'tailCurl']) { sm[c] += (p[c] - sm[c]) * kw; p[c] = sm[c]; }
    // turning: take the short way round, so a full spin still reads as a spin
    let d = p.ry - sm.ry;
    d -= Math.round(d / TAU) * TAU;
    sm.ry += d * Math.min(1, k * 1.6);
    p.ry = sm.ry;
  }

  /** Ears, the head tuft and the tail lag behind bounces like soft springs. */
  applySprings(p, dt) {
    const sp = this.spring;
    if (dt <= 0) return;
    const y = p.hipsY;
    const vy = (y - sp.lastY) / dt;
    const acc = Math.max(-40, Math.min(40, (vy - sp.lastVy) / dt));
    sp.lastY = y;
    sp.lastVy = vy;
    const step = (x, v, k, c, drive) => {
      const a = -k * x - c * v + drive;
      v += a * dt;
      x += v * dt;
      return [Math.max(-0.6, Math.min(0.6, x)), v];
    };
    [sp.ear, sp.earV] = step(sp.ear, sp.earV, 160, 10, -acc * 0.9);
    [sp.tuft, sp.tuftV] = step(sp.tuft, sp.tuftV, 120, 7, -acc * 0.7 + p.j.head[1] * 0);
    [sp.tail, sp.tailV] = step(sp.tail, sp.tailV, 60, 6, -acc * 0.5);
    const amp = this.danceAmp;
    p.j.earL[2] += sp.ear * 0.5 * amp;
    p.j.earR[2] += -sp.ear * 0.5 * amp;
    this.tuftJ.rotation.x = sp.tuft * 0.6 * amp;
    this.tuftJ.rotation.z = -p.j.head[2] * 0.4;
  }

  applyPose(p, time) {
    for (const n of JOINTS) {
      const g = this.j[n];
      const r = g.userData.rest;
      const v = p.j[n];
      g.rotation.set(r.x + v[0], r.y + v[1], r.z + v[2]);
    }
    this.j.hips.position.y = this.hipsRestY + p.hipsY;
    this.j.hips.position.x = p.x;
    this.j.hips.position.z = p.z;
    this.root.rotation.y = p.ry;
    this.wingFlap = p.flap;
    this.wingSpread = p.spread;
    this.applyFade(p.fade);
    const sq = p.squash;
    this.root.scale.set(1 + sq * 0.5, 1 - sq, 1 + sq * 0.5);
    // tail sway (plus the springy lag)
    const amp = 0.12 + 0.12 * Math.max(-0.8, p.tail);
    const lag = this.spring.tail;
    for (let i = 0; i < this.tail.length; i++) {
      const g = this.tail[i];
      const droop = p.tail < 0 ? p.tail * 0.1 : 0;
      g.rotation.x = g.userData.baseX + (i > 0 ? Math.sin(time * 1.6 + i * 0.5) * 0.04 + droop + lag * 0.08 + p.tailCurl * 0.09 : 0);
      g.rotation.z = Math.sin(time * 2.2 + i * 0.45) * amp * (i === 0 ? 0.5 : 0.75) + p.tailWag * 0.16 * Math.sin(time * 15 - i * 0.6);
    }
  }

  /**
   * The Ghost's fade (its signature move): see-through skins only, so a skin that
   * isn't see-through never changes (switching it would rebuild its shaders mid-move).
   * The eyes, brows and mouth stay, so a faint face is left floating on the air.
   */
  applyFade(f) {
    f = clamp01(f || 0);
    if (f < 0.002) f = 0; // the eased fade only creeps towards 0: end exactly solid
    if (Math.abs(f - (this.faded || 0)) < 0.002 && (f > 0 || !this.faded)) return;
    this.faded = f;
    const mats = [this.outlineMat];
    for (const r of Object.values(this.mats)) mats.push(r.fur, r.skin);
    for (const mat of mats) {
      if (!mat || !mat.transparent) continue;
      if (mat.userData.baseOpacity === undefined) mat.userData.baseOpacity = mat.opacity;
      mat.opacity = mat.userData.baseOpacity * (1 - f);
    }
  }

  updateHands(p) {
    for (const side of ['L', 'R']) {
      const h = this.hands[side];
      const want = this.holding ? 'fist' : p.hand[side];
      if (want === h.current) continue;
      h.poses[h.current].visible = false;
      h.poses[want].visible = true;
      h.current = want;
    }
  }

  updateFace(p, time, dt) {
    const f = p.face;
    this.showMouth(f.mouth || 'smile');
    // blinking
    const eyesMode = f.eyes || 'open';
    if (time > this.blinkAt) {
      this.blinkT = 0.15;
      this.blinkAt = time + 2 + Math.random() * 3.5;
      if (Math.random() < 0.15) this.blinkAt = time + 0.3; // a double blink now and then
    }
    let blink = 0;
    if (this.blinkT > 0) {
      this.blinkT -= dt;
      blink = Math.sin(clamp01(1 - this.blinkT / 0.15) * Math.PI);
    }
    // lid rest angle per mood: negative = open wider
    const lidRest = { wide: -1.25, sad: -0.35, open: -0.85 }[eyesMode] ?? -0.85;
    this.lidAmt += (lidRest - this.lidAmt) * Math.min(1, dt * 14);
    const lookX = this.look.x + this.saccade.x * 0.5;
    const lookY = this.look.y + this.saccade.y * 0.5;
    for (const e of this.eyes) {
      let mode = eyesMode;
      if (mode === 'wink') mode = e.side === 'R' ? 'happy' : 'open';
      const happy = mode === 'happy' || mode === 'closed';
      e.arc.visible = happy;
      e.white.visible = !happy;
      e.ring.visible = !happy;
      e.lidSpace.visible = !happy;
      e.arc.rotation.z = mode === 'closed' ? Math.PI : 0;
      e.arc.position.y = mode === 'closed' ? 0.02 : -0.02;
      const wide = mode === 'wide' ? 1.12 : 1;
      e.eye.scale.set(wide, wide, 1);
      // lid: rest angle, then down over the eye for a blink (+1.45 = shut)
      const shut = happy ? 0 : blink;
      const ang = this.lidAmt + (1.5 - this.lidAmt) * shut;
      e.lid.rotation.x = ang;
      e.pupil.visible = !happy && ang < 0.55;
      e.pupil.position.x = lookX * 0.045;
      e.pupil.position.y = lookY * 0.04 - (mode === 'sad' ? 0.015 : 0);
      e.pupil.scale.setScalar(mode === 'wide' ? 0.82 : 1);
      for (const h of e.highlights) h.visible = ang < 0.1;
      // brows: raise, and tilt for worried (inner ends up)
      e.brow.position.y = e.browBase + f.brow * 0.05;
      e.brow.rotation.z = Math.PI / 2 - e.s * (f.tilt * 0.38) + e.s * 0.05;
    }
    this.blushMat.opacity = f.eyes === 'happy' ? 0.65 : 0.4;
  }

  updateHighlights(time) {
    for (const [id, h] of Object.entries(this.highlight)) {
      const r = this.mats[id];
      const el = time - h.at;
      if (el < 0) continue;
      const k = Math.max(0, 1 - el / 0.55);
      if (r) {
        flashMaterial(r.fur, h.color, k);
        flashMaterial(r.skin, h.color, k * 0.7);
      }
      if (k <= 0) delete this.highlight[id];
    }
  }

  // ------------------------------------------------------------ picking

  /** World position of the mouth (fire breath) or the top of the head (horn sparkles). */
  mouthWorld(target = new THREE.Vector3()) {
    this.j.head.updateMatrixWorld(true);
    return this.j.head.localToWorld(target.set(0, 0.25, 0.7));
  }

  /** The way the mouth faces, in world space (for the dragon's fire). */
  mouthDir(target = new THREE.Vector3()) {
    this.j.head.updateMatrixWorld(true);
    return target.set(0, -0.15, 1).transformDirection(this.j.head.matrixWorld);
  }

  hornWorld(target = new THREE.Vector3()) {
    this.j.head.updateMatrixWorld(true);
    return this.j.head.localToWorld(target.set(0, 1.3, 0.32));
  }

  anchorWorld(id, target = new THREE.Vector3()) {
    const g = this.anchors[id];
    return g ? g.getWorldPosition(target) : target.set(0, 1.5, 0);
  }

  /** Which body part is at screen point (x, y)? Returns a move id or null. */
  pick(x, y, camera, width, height) {
    const v = new THREE.Vector3();
    let best = null;
    let bestD = Infinity;
    const headPos = this.j.head.getWorldPosition(new THREE.Vector3()).add(new THREE.Vector3(0, 0.45, 0));
    const top = headPos.clone().project(camera);
    const bottom = new THREE.Vector3(0, 0, 0).project(camera);
    const scale = Math.abs(top.y - bottom.y) * height * 0.5; // monkey height in px
    for (const [id, groups] of Object.entries(this.hitPoints)) {
      for (const g of groups) {
        g.getWorldPosition(v);
        if (id === 'HD') v.y += 0.45;
        if (id === 'FL') v.y += 0.25;
        v.project(camera);
        const sx = (v.x * 0.5 + 0.5) * width;
        const sy = (-v.y * 0.5 + 0.5) * height;
        let d = Math.hypot(sx - x, sy - y);
        if (id === 'HD') d *= 0.6; // the head is big
        if (d < bestD) { bestD = d; best = id; }
      }
    }
    return bestD < scale * 0.2 ? best : null;
  }
}
