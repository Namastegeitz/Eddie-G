/* Deep Field set pieces: the hero objects of the chapter-2 sector backdrops (tools/plates).

   A recipe may carry `feature` (from the plate's cast): { kind, ... }. The WebGL renderer then
   draws it in one full-screen pass into the planet layer, over the nebula and the stars and
   under the near sprites. Positions in the cast are shares of the picture (x of the width,
   y of the height), so one cast works for the wide, upright and card cuts; sizes say what
   they are a share of. The live sky never sets a feature, so phones never compile this.

     comets    Frost Comet Field: icy comets with dust and ion tails, drifting ice shards, frozen haze
     ember     Ember Moon: a volcanic moon with lava rivers and sulfur plumes, a dark moonlet, embers
     ocean     Tidal Ocean World: a water world's horizon with sun glitter, clouds, aurora, twin moons
     storm     Storm Giant: a gas giant's cloud deck from low orbit, a storm eye, lightning
     crystals  Crystal Asteroid Belt: lumpy asteroids with prismatic crystals, a belt of dust
     gate      The Dark Gate: a dying red star inside an ancient ring megastructure */

import { HEAD, NOISE } from './shaders.js';
import { createRng } from '../../engine/rng.js';

export const FEATURE_KINDS = { comets: 1, ember: 2, ocean: 3, storm: 4, crystals: 5, gate: 6 };

const deg = Math.PI / 180;

/**
 * Uniforms for a feature on a W x H picture: kind, 16 vec4 (uP) and up to 48 vec4 (uR, the
 * asteroid list). Pure, so the unit tests can check it.
 */
export function featureParams(f, W, H) {
  const kind = FEATURE_KINDS[f?.kind] || 0;
  const P = new Float32Array(64), R = new Float32Array(48 * 4);
  let rn = 0;
  const m = Math.min(W, H), diag = Math.hypot(W, H);
  const set = (i, a, b = 0, c = 0, d = 0) => P.set([a, b, c, d], i * 4);
  if (kind === 1) {
    // Comets: head (x, y share), r (share of the diagonal), tail angle (deg, screen, y down),
    // len (share of the diagonal), curve, brightness.
    (f.comets || []).slice(0, 4).forEach((c, i) => {
      const a = c.angle * deg;
      set(i * 2, c.x * W, c.y * H, c.r * diag, c.len * diag);
      set(i * 2 + 1, Math.cos(a), Math.sin(a), c.curve ?? 0.12, c.bright ?? 1);
    });
    set(8, f.haze ?? 1, f.shards ?? 1, (f.drift ?? 30) * deg, m);
  } else if (kind === 2) {
    set(0, f.moon.x * W, f.moon.y * H, f.moon.r * m, f.spin ?? 0.6);
    set(1, f.moonlet.x * W, f.moonlet.y * H, f.moonlet.r * m, 0);
    set(2, ...(f.plumes || [100, 160, 220]).map((a) => a * deg), f.plumeSize ?? 0.16);
    set(3, f.embers ?? 1, f.haze ?? 1, m, 0);
  } else if (kind === 3) {
    const R0 = f.planet.r * diag;
    set(0, f.planet.x * W, f.planet.top * H + R0, R0, 0);
    const l = f.light || [0.15, 0.85, -0.5];
    const ll = Math.hypot(...l);
    set(1, l[0] / ll, l[1] / ll, l[2] / ll, 0);
    f.moons.slice(0, 2).forEach((mo, i) => set(2 + i, mo.x * W, mo.y * H, mo.r * m, mo.tint ?? i));
    const au = f.aurora || {};
    set(4, (au.from ?? -60) * deg, (au.to ?? 10) * deg, (au.height ?? 0.2) * H, au.strength ?? 1);
  } else if (kind === 4) {
    const R0 = f.planet.r * Math.max(W, H);
    set(0, f.planet.x * W, f.planet.top * H + R0, R0, 0);
    set(1, f.eye.x * W, f.eye.y * H, f.eye.r * Math.sqrt(W * H), f.eye.twist ?? 2.2);
    (f.bolts || []).slice(0, 6).forEach((b, i) => set(2 + i, b.x * W, b.y * H, b.size * m, b.angle * deg));
  } else if (kind === 5) {
    // The belt: a band from (x0, y0) to (x1, y1) (shares), width a share of the short side.
    const b = f.belt;
    set(0, b.x0 * W, b.y0 * H, b.x1 * W, b.y1 * H);
    set(1, b.width * m, f.dust ?? 1, 0, 0);
    set(2, f.star.x * W, f.star.y * H, f.star.r * m, 0);
    if (f.prism) set(3, f.prism.x * W, f.prism.y * H, f.prism.len * Math.hypot(W, H), f.prism.spread ?? 0.22);
    // Asteroids along the belt, by a seeded scatter; the given heroes on top. Far (small) first.
    const rng = createRng(`belt:${f.seed || 'c'}`);
    const list = [];
    const n = f.count ?? 30;
    for (let i = 0; i < n; i++) {
      const t = (i + rng.next() * 0.9) / n;
      const off = (rng.next() - 0.5) * 2 * b.width * m * 0.55;
      const ux = b.x1 * W - b.x0 * W, uy = b.y1 * H - b.y0 * H, ul = Math.hypot(ux, uy);
      const x = b.x0 * W + ux * t - (uy / ul) * off, y = b.y0 * H + uy * t + (ux / ul) * off;
      const r = m * (0.012 + Math.pow(rng.next(), 2.4) * 0.05);
      list.push([x, y, r, rng.next() * 97]);
    }
    for (const h of f.heroes || []) list.push([h.x * W, h.y * H, h.r * m, h.seed ?? rng.next() * 97]);
    list.sort((a, c) => a[2] - c[2]);
    list.slice(0, 48).forEach((a, i) => R.set(a, i * 4));
    rn = Math.min(48, list.length);
  } else if (kind === 6) {
    const tall = H > W; // upright cuts can center the gate and widen the ring
    const Rr = Math.min(W * (tall ? f.ring.wTall ?? f.ring.w : f.ring.w), H * f.ring.h);
    set(0, (tall ? f.star.xTall ?? f.star.x : f.star.x) * W, f.star.y * H, Rr, f.star.r);
    set(1, f.ring.open, f.ring.tilt, f.ring.height, f.ring.thick ?? 0.035);
    set(2, f.shell ?? 1, f.runes ?? 1, m, 0);
  }
  return { kind, P, R, rn };
}

/* One program for all six; uKind picks the scene. Output premultiplied (alpha 0 = adds light).
   Frames: px is CSS pixels, y down; lighting vectors are y up, z toward the viewer. */
export const FS_FEATURE = `${HEAD}${NOISE}
in vec2 vUv; out vec4 o;
uniform vec2 uView; uniform int uKind; uniform float uSeed; uniform vec3 uKey;
uniform vec4 uP[16]; uniform vec4 uR[48]; uniform int uRN;
const float PI = 3.14159265;
float sat(float x){ return clamp(x, 0., 1.); }
vec2 rot2(vec2 v, float a){ float c = cos(a), s = sin(a); return vec2(c * v.x - s * v.y, s * v.x + c * v.y); }
vec3 spectral(float x){ return clamp(abs(fract(x + vec3(0., 2. / 3., 1. / 3.)) * 6. - 3.) - 1., 0., 1.); }
vec4 over(vec4 top, vec4 under){ return top + under * (1. - top.a); }
// A sphere of radius R at c (px): its y-up normal (xyz) and its antialiased coverage (w).
vec4 ball(vec2 px, vec2 c, float R){
  vec2 p = (px - c) / R; p.y = -p.y;
  float r2 = dot(p, p);
  return vec4(p, sqrt(max(0., 1. - r2)), sat((1. - sqrt(r2)) * R + .5));
}
// A star glint: a core and four thin spikes.
float glint(vec2 d, float s){
  vec2 a = abs(d) / s;
  return exp(-dot(d, d) / (s * s * .08)) * 1.5 + (exp(-a.x * 18.) * exp(-a.y * .9) + exp(-a.y * 18.) * exp(-a.x * .9)) * .5;
}
// A small cratered moon lit by L, with fill light from F.
vec4 moonBall(vec2 px, vec2 c, float R, vec3 L, vec3 F, vec3 tint, float sd){
  vec4 s = ball(px, c, R);
  if (s.w <= 0.) return vec4(0.);
  vec3 n = s.xyz;
  float cr = fbm3(n * 3.2 + sd, 4), pits = smoothstep(.62, .7, vnoise3(n * 7. + sd * 2.));
  vec3 alb = tint * (.62 + .45 * cr) * (1. - pits * .35);
  float lit = max(dot(n, L), 0.);
  vec3 col = alb * (lit * vec3(1., .97, .92) + max(dot(n, F), 0.) * vec3(.16, .26, .4) + .02);
  return vec4(col * s.w, s.w);
}

// ------------------------------------------------------------ 1 Frost Comet Field
vec4 shardLayer(vec2 px, float cs, float dens, float k, float soft, float drift, float bright){
  vec2 cell = floor(px / cs);
  float h = hash12(cell + k * 17.3 + uSeed);
  // Shards drift in loose swarms, not evenly.
  float clump = smoothstep(.38, .72, fbm(cell * cs / uP[8].w * 1.2 + k * 3.1 + uSeed, 3));
  if (h > dens * clump) return vec4(0.);
  vec2 c = (cell + .5 + (vec2(hash12(cell + 3.1 + k), hash12(cell + 8.7 + k)) - .5) * .3) * cs;
  float len = cs * (.14 + .2 * hash12(cell + 5.5 + k));
  float wid = len * (.2 + .2 * hash12(cell + 9.9 + k));
  float ang = drift + (hash12(cell + 2.2 + k) - .5) * 1.4;
  vec2 q = rot2(px - c, -ang);
  float ax = len * (.25 + .35 * hash12(cell + 4.4 + k));
  float skew = (hash12(cell + 6.6 + k) - .5) * .6;
  float v = q.y - skew * q.x * wid / len;
  float hw = wid * min(1., (len - abs(q.x)) / (len - ax));
  float dEdge = hw - abs(v);
  float cov = sat(dEdge / (1. + soft) + .5) * step(abs(q.x), len);
  if (cov <= 0.) return vec4(0.);
  float endf = step(ax, abs(q.x)), sv = sign(v + 1e-4), su = sign(q.x);
  vec3 nl = normalize(vec3(endf * su * .6, sv * .8, .6));
  vec2 nxy = rot2(nl.xy, ang);
  vec3 N = normalize(vec3(nxy.x, -nxy.y, nl.z));
  float diff = max(dot(N, uKey), 0.);
  float spec = pow(max(dot(reflect(-uKey, N), vec3(0., 0., 1.)), 0.), 18.);
  float tone = hash12(cell + 1.7 + k);
  vec3 ice = mix(vec3(.36, .56, .82), vec3(.62, .8, .95), tone);
  vec3 col = ice * (.14 + .75 * diff) + vec3(.86, .95, 1.) * spec * 1.3;
  col += vec3(.7, .9, 1.) * smoothstep(2. + soft, 0., dEdge) * .45;
  col += vec3(.45, .7, 1.) * smoothstep(wid * .9, 0., abs(v)) * .12;
  col *= bright;
  float a = cov * .82;
  vec4 res = vec4(col * a, a);
  // Now and then a tip flashes.
  if (hash12(cell + 7.7 + k) > .8){
    vec2 tip = c + rot2(vec2(len * .92, 0.), ang);
    res.rgb += vec3(.8, .92, 1.) * glint(px - tip, len * .9) * .5 * bright;
  }
  return res;
}
vec4 comets(vec2 px){
  vec2 V = uView; float m = uP[8].w;
  vec3 add = vec3(0.);
  for (int i = 0; i < 4; i++){
    vec4 a = uP[i * 2], b = uP[i * 2 + 1];
    if (a.z <= 0.) continue;
    vec2 d = px - a.xy, dir = b.xy, per = vec2(-dir.y, dir.x);
    float al = dot(d, dir), pe = dot(d, per), r = a.z, len = a.w, u = max(al, 0.) / len;
    float pc = pe - b.z * al * max(al, 0.) / len;
    float w = r * 1.3 + max(al, 0.) * .17;
    float on = smoothstep(-r * .4, r * 2.5, al);
    float dust = exp(-pc * pc / (w * w) * 2.4) * exp(-u * 2.3) * on;
    dust *= .62 + .5 * vnoise(vec2(pc / w * 6. + uSeed + float(i) * 9., u * 3.));
    float w2 = r * .7 + max(al, 0.) * .04;
    float ion = exp(-pe * pe / (w2 * w2) * 3.) * exp(-u * 1.4) * smoothstep(-r, r * 4., al);
    ion *= .45 + .9 * fbm(vec2(u * 8. - uSeed - float(i) * 3., pe / w2 * 1.2), 4);
    float dd = dot(d, d);
    float coma = exp(-dd / (r * r * 10.)) * .85 + exp(-dd / (r * r * 70.)) * .22;
    float nuc = exp(-dd / (r * r * .3)) * 2.2;
    add += b.w * (vec3(.84, .92, 1.) * dust * .5 + vec3(.3, .6, 1.) * ion * .5 + vec3(.6, .88, 1.) * coma + vec3(1.) * nuc);
    add += b.w * vec3(.75, .9, 1.) * glint(d, r * 9.) * .35;
  }
  // Frozen haze: pale blue fog, thicker low in the picture.
  vec2 hp = px / m * 1.25 + uSeed * .1;
  float hz = smoothstep(.4, .92, fbm(hp + vec2(fbm(hp * 1.7 + 4., 3), 0.) * 1.3, 5));
  float low = .3 + .7 * smoothstep(.15, 1., px.y / V.y);
  add += vec3(.32, .5, .8) * hz * low * .2 * uP[8].x;
  vec4 col = vec4(add, 0.);
  float dr = uP[8].z, sh = uP[8].y;
  col = over(shardLayer(px, m * .045, .5 * sh, 1., 0., dr, .55), col);
  col = over(shardLayer(px, m * .085, .42 * sh, 2., .3, dr, .8), col);
  col = over(shardLayer(px, m * .17, .3 * sh, 3., 2., dr, 1.), col);
  return col;
}

// ------------------------------------------------------------ 2 Ember Moon
vec4 ember(vec2 px){
  vec2 c = uP[0].xy; float R = uP[0].z, spin = uP[0].w, m = uP[3].z;
  vec4 s = ball(px, c, R);
  vec2 p = (px - c) / R; p.y = -p.y; float rl = length(p);
  vec4 col = vec4(0.);
  // Sky: sulfur haze glowing around the moon, and rising embers.
  float hp = fbm(px / m * 1.6 + uSeed * .1, 5);
  vec3 sky = vec3(.5, .2, .05) * smoothstep(.35, .85, hp) * .32 * uP[3].y;
  sky += vec3(1., .42, .1) * exp(-max(rl - 1., 0.) * 2.6) * .26 + vec3(1., .6, .2) * exp(-max(rl - 1., 0.) * 9.) * .3;
  vec2 cell = floor(px / (m * .028));
  float h = hash12(cell + 31.);
  if (h > .86){
    vec2 ep = (cell + vec2(hash12(cell + 1.), hash12(cell + 2.))) * m * .028;
    float near = exp(-max(length((ep - c) / R) - 1., 0.) * 1.6);
    float e = exp(-dot(px - ep, px - ep) / (1.2 + 3. * h)) * (h - .86) * 9. * near * uP[3].x;
    sky += mix(vec3(1., .35, .05), vec3(1., .8, .4), hash12(cell + 3.)) * e;
  }
  col.rgb = sky;
  // Plumes: umbrella clouds of sulfur rising off the limb.
  for (int k = 0; k < 3; k++){
    float ang = uP[2][k];
    vec2 pc = vec2(cos(ang), sin(ang));
    vec2 dp = p - pc;
    float al = dot(dp, pc), ac = dot(dp, vec2(-pc.y, pc.x));
    float sz = uP[2].w * (1. - float(k) * .25);
    float d = length(vec2(al * 1.25, ac)) / sz;
    float tex = .55 + .8 * fbm(vec2(ac, al) / sz * 5. + float(k) * 7., 4);
    float dome = smoothstep(1.05, .8, d) * (.22 + .9 * exp(-pow((d - .86) / .1, 2.))) * smoothstep(-.01, .04, al);
    float stem = exp(-ac * ac / (sz * sz * .015)) * smoothstep(sz * .8, 0., al) * smoothstep(-.01, .02, al) * .5;
    col.rgb += mix(vec3(1., .55, .18), vec3(1., .86, .5), smoothstep(.5, 1., d)) * (dome + stem) * tex * .55;
  }
  if (s.w > 0.){
    vec3 n = s.xyz;
    vec3 b = vec3(n.x * cos(spin) - n.z * sin(spin), n.y, n.x * sin(spin) + n.z * cos(spin));
    float ndl = dot(n, uKey);
    float hgt = fbm3(b * 3.3 + uSeed, 5);
    float r1 = 1. - abs(fbm3(b * 1.9 + 7.3, 5) * 2. - 1.);
    float r2 = 1. - abs(fbm3(b * 4.6 + 1.7, 4) * 2. - 1.);
    float lk = vnoise3(b * 5. + 3.);
    float river = smoothstep(.93, .985, r1) + smoothstep(.955, .99, r2) * .5;
    float lakes = smoothstep(.8, .85, lk);
    float lava = sat(river + lakes);
    float sulf = smoothstep(.48, .72, fbm3(b * 1.6 + 11., 4));
    vec3 alb = mix(vec3(.2, .15, .13), vec3(.72, .58, .24), sulf * .8);
    alb = mix(alb, vec3(.07, .045, .04), smoothstep(.56, .3, hgt) * .55);
    float lit = smoothstep(-.12, .3, ndl) * (.3 + .7 * max(ndl, 0.)) * (.75 + .5 * hgt);
    vec3 surf = alb * (lit * vec3(1., .88, .72) + vec3(.1, .035, .02));
    float core = smoothstep(.975, 1., r1) + smoothstep(.87, .93, lk);
    vec3 lavaC = mix(vec3(.85, .16, .02), vec3(1., .78, .34), sat(core));
    surf = mix(surf, lavaC * 1.35, lava);
    surf += vec3(.75, .2, .03) * smoothstep(.8, .97, r1) * .22 + vec3(.8, .25, .04) * smoothstep(.7, .8, lk) * .2;
    surf += vec3(1., .5, .14) * pow(1. - n.z, 3.) * .6;
    col = over(vec4(surf * s.w, s.w), col);
  }
  // The moonlet: a dark rock in front, rimmed by the lava light.
  vec4 t = ball(px, uP[1].xy, uP[1].z);
  if (t.w > 0. && uP[1].z > 0.){
    vec3 n = t.xyz;
    vec2 tl = normalize(c - uP[1].xy); vec3 Lr = normalize(vec3(tl.x, -tl.y, .15));
    float rim = pow(max(dot(n, Lr), 0.), 2.) * 1.1;
    float tex = .7 + .5 * fbm3(n * 4. + 2., 4);
    vec3 mc = vec3(.08, .06, .06) * tex + vec3(1., .42, .12) * rim * tex + vec3(.2, .17, .15) * max(dot(n, uKey), 0.) * .6 * tex;
    col = over(vec4(mc * t.w, t.w), col);
  }
  return col;
}

// ------------------------------------------------------------ 3 Tidal Ocean World
vec4 ocean(vec2 px){
  vec2 c = uP[0].xy; float R = uP[0].z;
  vec3 Ls = uP[1].xyz;
  vec4 s = ball(px, c, R);
  vec2 p = (px - c) / R; p.y = -p.y; float rl = length(p);
  vec4 col = vec4(0.);
  // Twin moons, behind the planet's air.
  vec3 F = normalize(vec3(0., -1., .4));
  vec3 Lm = normalize(vec3(Ls.x - .35, Ls.y, .6));
  col = over(moonBall(px, uP[2].xy, uP[2].z, Lm, F, vec3(.8, .79, .8), 3.1), col);
  col = over(moonBall(px, uP[3].xy, uP[3].z, Lm, F, vec3(.66, .78, .95), 8.4), col);
  // Atmosphere above the limb, brighter toward the sun.
  float up = max(rl - 1., 0.) * R;
  float toward = .5 + .5 * dot(normalize(p), normalize(Ls.xy + vec2(1e-4)));
  col.rgb += vec3(.3, .62, 1.) * exp(-up / (uView.y * .012)) * (.18 + .55 * toward * toward) * step(1., rl);
  col.rgb += vec3(.12, .3, .6) * exp(-up / (uView.y * .08)) * .15 * step(1., rl);
  if (s.w > 0.){
    vec3 n = s.xyz;
    vec3 t1 = normalize(cross(vec3(0., 1., 0.), n) + vec3(1e-4, 0., 0.)), t2 = cross(n, t1);
    // Surface coordinates (px at the sub-viewer point; stretched toward the limb, like perspective).
    vec2 sc = vec2(atan(n.x, n.z), asin(clamp(n.y, -1., 1.))) * R;
    float ndl = dot(n, Ls);
    float day = smoothstep(-.2, .25, ndl);
    // Long swells and fine chop tilt the water; the glitter only shows inside the sun's path.
    vec2 wv = sc / (uView.y * .03);
    float e = .3;
    float h0 = fbm(wv * vec2(.5, 1.6) + uSeed, 4) + .35 * vnoise(wv * vec2(2.5, 7.));
    float hx = fbm((wv + vec2(e, 0.)) * vec2(.5, 1.6) + uSeed, 4) + .35 * vnoise((wv + vec2(e, 0.)) * vec2(2.5, 7.));
    float hy = fbm((wv + vec2(0., e)) * vec2(.5, 1.6) + uSeed, 4) + .35 * vnoise((wv + vec2(0., e)) * vec2(2.5, 7.));
    vec3 nw = normalize(n - (t1 * (hx - h0) + t2 * (hy - h0)) / e * .09);
    float fr = .02 + .98 * pow(1. - max(n.z, 0.), 5.);
    vec3 sea = mix(vec3(.004, .025, .075), vec3(.02, .11, .22), sat(ndl) * .7 + .25 * h0);
    vec3 refl = vec3(.16, .34, .6) * fr * .7;
    float sheen = max(dot(reflect(-Ls, n), vec3(0., 0., 1.)), 0.);
    float sp = max(dot(reflect(-Ls, nw), vec3(0., 0., 1.)), 0.);
    float path = smoothstep(.55, .97, sheen);
    vec3 sun = vec3(1., .92, .78) * (pow(sp, 320.) * 7. * path + pow(sheen, 40.) * .5 + pow(sheen, 6.) * .1);
    vec3 oc = sea * (.3 + .7 * day) + refl * day + sun * day;
    // Clouds: long bands and curls, lit, thinning toward the limb.
    vec2 cw = sc / (uView.y * .22);
    vec2 cq = vec2(fbm(cw * vec2(.6, 1.4) + 3., 4), fbm(cw * vec2(.6, 1.4) + 8., 4));
    float cl = fbm(cw * vec2(.7, 2.) + cq * 1.8 + uSeed, 6);
    float cloud = smoothstep(.5, .72, cl) * (.45 + .55 * n.z);
    vec3 cc = vec3(.9, .94, 1.) * (.06 + .9 * day * (.45 + .55 * max(ndl, 0.)));
    oc = mix(oc, cc, cloud * .9);
    oc += vec3(.2, .48, 1.) * pow(1. - n.z, 3.5) * .3 * (.3 + .7 * day);
    col = over(vec4(oc * s.w, s.w), col);
  }
  // Aurora: curtains over part of the limb, green below, violet above, with fine rays.
  float ang = atan(p.x, p.y);
  float a0 = uP[4].x, a1 = uP[4].y, ht = uP[4].z;
  float hh = (rl - 1.) * R;
  float span = smoothstep(a0, a0 + .1, ang) * smoothstep(a1, a1 - .1, ang);
  if (span > 0.){
    float along = ang * R;
    float fold = .45 + .55 * fbm(vec2(along / (uView.x * .12), 3.), 4);
    float lift = (fbm(vec2(along / (uView.x * .25), 7.), 3) - .5) * ht * 1.1;
    float hb = hh - lift;
    float prof = smoothstep(-ht * .03, ht * .05, hb) * (exp(-max(hb, 0.) / (ht * .45)) * .7 + exp(-max(hb, 0.) / (ht * 1.3)) * .4);
    prof += smoothstep(ht * .02, -ht * .1, hb) * smoothstep(-ht * .3, -ht * .04, hb) * .25;
    float rays = .35 + .65 * vnoise(vec2(along / 3.5, hb / (ht * 3.))) * (.55 + .45 * vnoise(vec2(along / 1.3, 3.)));
    rays *= .35 + .65 * pow(fbm(vec2(along / (uView.x * .04), 11.), 3), 1.5) * 1.6;
    float edge = exp(-pow(hb / (ht * .025), 2.)) * .5;
    vec3 ac = mix(vec3(.12, 1., .42), vec3(.78, .28, 1.), smoothstep(ht * .15, ht * .9, hb));
    col.rgb += ac * (prof * rays + edge * rays) * fold * span * uP[4].w;
  }
  return col;
}

// ------------------------------------------------------------ 4 Storm Giant
float boltDist(vec2 px, vec2 o, float sz, float a, float sd){
  vec2 dir = vec2(cos(a), sin(a)), per = vec2(-dir.y, dir.x);
  float best = 1e9;
  vec2 prev = o;
  for (int i = 1; i <= 7; i++){
    float fi = float(i);
    vec2 pt = o + dir * sz * fi / 7. + per * sz * (hash12(vec2(fi, sd)) - .5) * .32;
    vec2 pa = px - prev, ba = pt - prev;
    float hh = sat(dot(pa, ba) / dot(ba, ba));
    best = min(best, length(pa - ba * hh));
    if (i == 4){ // a side branch
      vec2 bdir = rot2(dir, (hash12(vec2(sd, 5.)) - .5) * 1.8);
      vec2 b2 = pt + bdir * sz * .35, pb = px - pt, bb = b2 - pt;
      float h2 = sat(dot(pb, bb) / dot(bb, bb));
      best = min(best, length(pb - bb * h2) * 1.4);
    }
    prev = pt;
  }
  return best;
}
// The cloud deck at surface position sc (px): color, and cloud-top height in hgt.
vec3 stormDeck(vec2 sc, vec2 s0, float rs, float tw, out float hgt){
  vec2 q = sc - s0;
  float r = length(q) / rs;
  // The storm drags the bands around itself, hardest near the eye.
  float phi = tw * (1.6 * exp(-r * 1.3) + .5 / (r + .4)) * smoothstep(3.2, .4, r);
  vec2 w = s0 + rot2(q, phi);
  // Zonal flow: noise stretched along the bands, domain-warped.
  vec2 z = vec2(w.x / (rs * 1.5), w.y / (rs * .26));
  vec2 wq = vec2(fbm(z + uSeed, 4), fbm(z + vec2(5.2, 1.3) + uSeed, 4));
  float tur = fbm(z + wq * 1.8, 5);
  float lat = w.y / (rs * .3) + (tur - .5) * 2.6;
  float band = sin(lat), band2 = sin(lat * .43 + 1.7);
  float fine = fbm(vec2(w.x / (rs * .32), w.y / (rs * .13)) + wq * 2.5, 5);
  float puffs = smoothstep(.45, .85, fbm(w / (rs * .12) + wq * 3. + 17., 4));
  vec3 cream = vec3(.86, .8, .68), tan = vec3(.7, .5, .34), brown = vec3(.38, .21, .15), slate = vec3(.3, .36, .5);
  vec3 cc = mix(brown, tan, smoothstep(-.8, .2, band));
  cc = mix(cc, cream, smoothstep(.25, .9, band) * (.7 + .3 * band2));
  cc = mix(cc, slate, smoothstep(.6, .85, fbm(z * .6 + 9., 4)) * .5);
  cc *= .8 + .32 * fine;
  float zone = smoothstep(-.1, .7, band);
  cc = mix(cc, cream * 1.05, puffs * zone * .45);
  cc *= .82;
  hgt = smoothstep(-.6, .9, band) * .6 + fine * .35 + puffs * zone * .5;
  // The eye wall towers; the eye itself is a deep, dark well.
  float wall = exp(-pow((r - .2) / .08, 2.));
  cc = mix(cc, vec3(.95, .92, .86), wall * .55 * (.6 + .4 * fine));
  hgt += wall * .8 - smoothstep(.2, .02, r) * 1.2;
  cc *= mix(.3, 1., smoothstep(.03, .19, r));
  cc = mix(cc, vec3(.12, .14, .24), smoothstep(.15, .02, r) * .8);
  return cc;
}
vec4 storm(vec2 px){
  vec2 c = uP[0].xy; float R = uP[0].z;
  vec4 s = ball(px, c, R);
  vec2 p = (px - c) / R; p.y = -p.y; float rl = length(p);
  vec4 col = vec4(0.);
  float up = max(rl - 1., 0.) * R;
  col.rgb += vec3(.55, .7, 1.) * exp(-up / (uView.y * .012)) * .5 * step(1., rl) + vec3(.3, .4, .7) * exp(-up / (uView.y * .06)) * .18 * step(1., rl);
  if (s.w <= 0.) return col;
  vec3 n = s.xyz;
  vec2 sc = vec2(atan(n.x, n.z), -asin(clamp(n.y, -1., 1.))) * R;
  vec4 e0 = ball(uP[1].xy, c, R);
  vec2 s0 = vec2(atan(e0.x, e0.z), -asin(clamp(e0.y, -1., 1.))) * R;
  float rs = uP[1].z, tw = uP[1].w;
  float hgt;
  vec3 cc = stormDeck(sc, s0, rs, tw, hgt);
  // Relief: the cloud tops catch the light and shade the troughs.
  // Calmed where the deck turns away, so foreshortened noise does not streak.
  vec2 g = vec2(dFdx(hgt), dFdy(hgt)) * 11.;
  float gm = length(g);
  if (gm > 1.1) g *= 1.1 / gm;
  g *= smoothstep(.12, .6, n.z);
  vec3 nb = normalize(vec3(-g.x, g.y, 1.));
  nb = normalize(n + nb - vec3(0., 0., 1.));
  float ndl = dot(nb, uKey);
  float lit = (.3 + .85 * max(ndl, 0.)) * (.5 + .5 * smoothstep(-.2, .5, dot(n, uKey)));
  vec3 surf = cc * lit;
  // Lightning deep in the cloud walls: a blue glow lighting the clouds from inside, and bolts.
  for (int i = 0; i < 6; i++){
    vec4 b = uP[2 + i];
    if (b.z <= 0.) continue;
    vec2 d = px - b.xy;
    float gl = exp(-dot(d, d) / (b.z * b.z * .2)), gl2 = exp(-dot(d, d) / (b.z * b.z * .9));
    float bd = boltDist(px, b.xy - vec2(cos(b.w), sin(b.w)) * b.z * .45, b.z * .9, b.w, float(i) * 3.7 + 1.);
    float near = smoothstep(b.z * 1.1, b.z * .2, length(d));
    // Parts of the bolt hide in the cloud.
    float seen = .35 + .65 * smoothstep(.35, .6, vnoise(px / (b.z * .12) + float(i) * 5.));
    surf = mix(surf, surf * vec3(.55, .66, 1.) * 1.7 + vec3(.3, .4, .8) * .45, gl * .85);
    surf += vec3(.35, .5, 1.) * gl2 * .14;
    surf += vec3(.85, .92, 1.) * (exp(-bd * bd / 1.3) * 1.2 * seen + exp(-bd * bd / 60.) * .4) * near;
  }
  // Limb: haze, and a cooler tone where the deck turns away.
  surf = mix(surf, vec3(.42, .52, .78) * (.25 + .5 * max(dot(n, uKey), 0.)), pow(1. - n.z, 4.) * .8);
  col = over(vec4(surf * s.w, s.w), col);
  return col;
}

// ------------------------------------------------------------ 5 Crystal Asteroid Belt
vec4 crystalRock(vec2 px, vec4 A){
  vec2 d = px - A.xy; float R = A.z, sd = A.w;
  if (dot(d, d) > R * R * 4.4) return vec4(0.);
  vec2 p = d / R; p.y = -p.y;
  float rl = length(p);
  float ang = atan(p.y, p.x);
  vec4 col = vec4(0.);
  // Rock: a lumpy body.
  float rr = 1. + .24 * (fbm(vec2(cos(ang), sin(ang)) * 1.4 + sd, 4) - .5) * 2.;
  float cov = sat((rr - rl) * R + .5);
  if (cov > 0.){
    float z = sqrt(max(0., 1. - pow(rl / rr, 2.)));
    vec3 n = normalize(vec3(p / rr, z));
    float bump = fbm(p * 3. + sd, 5);
    vec2 bg = vec2(fbm(p * 3. + sd + vec2(.04, 0.), 5) - bump, fbm(p * 3. + sd + vec2(0., .04), 5) - bump) / .04;
    n = normalize(n - vec3(bg, 0.) * .14);
    float diff = max(dot(n, uKey), 0.);
    vec3 alb = mix(vec3(.17, .15, .19), vec3(.38, .34, .38), bump) * (1. - smoothstep(.62, .7, vnoise(p * 9. + sd)) * .4);
    vec3 rc = alb * (diff * vec3(1., .96, .92) * 1.2 + vec3(.1, .06, .16)) + vec3(.5, .3, .8) * pow(1. - z, 3.) * .12;
    // Crystal grains in the rock face, sparkling.
    float gr = vnoise(p * 22. + sd * 3.);
    rc += spectral(gr * 3. + sd) * smoothstep(.9, .97, gr) * (.15 + .9 * diff);
    col = vec4(rc * cov, cov);
  }
  // Crystals: a cluster of prisms growing out of one side of the rock, splitting the light.
  float cnt = 1. + floor(hash12(vec2(sd, 3.)) * 2.99) + step(.05 * min(uView.x, uView.y), R);
  float base = sd * 2.3;
  for (int k = 0; k < 4; k++){
    float fk = float(k);
    if (fk >= cnt) break;
    float ca = base + (fk - (cnt - 1.) * .5) * .62 + (hash12(vec2(sd, fk)) - .5) * .5;
    vec2 dir = vec2(cos(ca), sin(ca)), per = vec2(-dir.y, dir.x);
    float L = .65 + .5 * hash12(vec2(fk, sd + 1.)), wd = .22 + .1 * hash12(vec2(fk + 4., sd));
    float b0 = .5 + .15 * hash12(vec2(sd, fk + 9.));
    vec2 qq = p - dir * b0;
    float u = dot(qq, dir), v = dot(qq, per);
    float hw = wd * min(1., (L - u) / (L * .34));
    float de = (hw - abs(v)) * R;
    float cv = sat(de + .5) * step(-.3, u) * step(u, L);
    if (cv <= 0.) continue;
    float f = v / max(hw, 1e-3);
    float facet = f < -.33 ? -1. : (f > .33 ? 1. : 0.);
    float tipf = step(L * .66, u);
    vec3 nl = normalize(vec3(tipf * .6, facet * .75, 1.));
    vec2 nxy = rot2(nl.xy, ca);
    vec3 N = normalize(vec3(nxy, nl.z));
    float diff = max(dot(N, uKey), 0.);
    float spec = pow(max(dot(reflect(-uKey, N), vec3(0., 0., 1.)), 0.), 14.);
    vec3 hue = spectral(sd * .13 + fk * .21 + u * .5 + facet * .17 + dot(N.xy, vec2(.5, .3)));
    vec3 glass = mix(vec3(.5, .48, .7), hue, .5);
    vec3 cc = glass * (.12 + .55 * diff) + mix(hue, vec3(1.), .35) * spec * 1.3 + hue * .1;
    cc += mix(hue, vec3(1.), .5) * smoothstep(1.4, 0., de) * .45;
    cc += hue * smoothstep(.3, 1., abs(f)) * .12 * (.5 + diff);
    float ca2 = cv * .9;
    col = over(vec4(cc * ca2, ca2), col);
    vec2 tipPx = A.xy + vec2(dir.x, -dir.y) * R * (L + b0 - .02);
    col.rgb += mix(hue, vec3(1.), .55) * glint(px - tipPx, R * .55) * .16 * (.3 + diff);
  }
  return col;
}
vec4 crystals(vec2 px){
  vec4 col = vec4(0.);
  // The belt's dust: tiny far rocks, a few catching color.
  vec2 a = uP[0].xy, b = uP[0].zw; float bw = uP[1].x;
  vec2 ab = b - a; float t = clamp(dot(px - a, ab) / dot(ab, ab), -.2, 1.2);
  float dist = length(px - (a + ab * t));
  float dens = exp(-dist * dist / (bw * bw * .5));
  col.rgb += vec3(.3, .22, .42) * dens * .1 * (.5 + fbm(px / (bw * .6) + uSeed, 4));
  vec2 cell = floor(px / 5.);
  float h = hash12(cell + uSeed);
  if (h < dens * .32 * uP[1].y){
    vec2 dp = (cell + vec2(hash12(cell + 1.), hash12(cell + 2.))) * 5.;
    float g = exp(-dot(px - dp, px - dp) / (.5 + h * 2.));
    vec3 cc = hash12(cell + 3.) > .965 ? spectral(hash12(cell + 4.)) * 1.2 : vec3(.55, .5, .6) * .5;
    col.rgb += cc * g;
  }
  // The star whose light the crystals catch.
  vec2 sd = px - uP[2].xy;
  col.rgb += vec3(.85, .92, 1.) * glint(sd, uP[2].z) * .9 + vec3(.6, .7, 1.) * exp(-length(sd) / (uP[2].z * 1.2)) * .25;
  // One crystal splits the star's light: a faint white beam in, a spread spectrum out.
  vec2 pc = uP[3].xy; float plen = uP[3].z;
  if (plen > 0.){
    vec2 din = normalize(pc - uP[2].xy);
    vec2 rel = px - pc;
    float along = dot(rel, din), acr = dot(rel, vec2(-din.y, din.x));
    float beamIn = exp(-acr * acr / 30.) * smoothstep(0., -plen * .1, along) * smoothstep(-length(pc - uP[2].xy), -length(pc - uP[2].xy) * .6, along);
    col.rgb += vec3(.85, .9, 1.) * beamIn * .1;
    float ang = atan(acr, along) / uP[3].w;
    float fan = smoothstep(1., .55, abs(ang)) * smoothstep(0., plen * .1, along) * exp(-along / (plen * .7));
    col.rgb += mix(spectral(.5 + ang * .42), vec3(.6), .25) * fan * .2;
  }
  for (int i = 0; i < 48; i++){
    if (i >= uRN) break;
    vec4 r = crystalRock(px, uR[i]);
    col = over(r, col);
  }
  return col;
}

// ------------------------------------------------------------ 6 The Dark Gate
vec3 gateStar(vec3 n, float sd){
  float gr = fbm3(n * 14. + sd, 5), big = fbm3(n * 2.6 + sd + 4., 4);
  float cells = .72 + .3 * smoothstep(.3, .8, gr) + .3 * (big - .5);
  float limb = pow(n.z, .55);
  vec3 c = mix(vec3(.42, .04, .03), vec3(.95, .3, .1), limb) * cells * (.5 + .7 * limb);
  c *= 1. - smoothstep(.64, .74, fbm3(n * 5. + sd + 9., 4)) * .35;
  c += vec3(1., .55, .25) * pow(1. - n.z, 4.) * .25;
  return c * 1.2;
}
vec4 gate(vec2 px){
  vec2 c = uP[0].xy; float Rr = uP[0].z, rs = uP[0].w;
  float open = uP[1].x, tilt = uP[1].y, hh = uP[1].z, th = uP[1].w;
  vec2 p = (px - c) / Rr; p.y = -p.y;
  vec4 col = vec4(0.);
  // Corona and the dying star's shed shell.
  float rp = length(p) / rs;
  col.rgb += vec3(1., .22, .08) * (exp(-max(rp - 1., 0.) * 3.5) * .55 + exp(-max(rp - 1., 0.) * .9) * .16);
  float shell = exp(-pow((rp - 2.6 - .3 * fbm(p * 3. + uSeed, 3)) / .35, 2.)) * (.4 + .8 * fbm(p * 5. + 2., 4));
  col.rgb += vec3(.7, .1, .08) * shell * .22 * uP[2].x;
  // Ray-cast: star sphere and the ring (a short tube around axis A), orthographic.
  vec3 A = vec3(0., cos(open), sin(open));
  A = vec3(A.x * cos(tilt) - A.y * sin(tilt), A.x * sin(tilt) + A.y * cos(tilt), A.z);
  vec3 ro = vec3(p, 10.), rd = vec3(0., 0., -1.);
  float tS = 1e9;
  vec2 sp = p / rs; float s2 = dot(sp, sp);
  if (s2 < 1.04) tS = 10. - sqrt(max(0., 1. - s2)) * rs;
  float tHit = 1e9; int part = -1; vec3 X;
  vec3 w = ro - dot(ro, A) * A, v = rd - dot(rd, A) * A;
  float qa = dot(v, v), qb = dot(w, v);
  for (int k = 0; k < 2; k++){
    float rad = k == 0 ? 1. + th : 1.;
    float qc = dot(w, w) - rad * rad, disc = qb * qb - qa * qc;
    if (disc <= 0.) continue;
    float sq = sqrt(disc);
    float t = k == 0 ? (-qb - sq) / qa : (-qb + sq) / qa; // outer near side, inner far side
    float y = dot(ro + rd * t, A);
    if (abs(y) < hh && t < tHit){ tHit = t; part = k; }
  }
  for (int k = 0; k < 2; k++){
    float hy = k == 0 ? hh : -hh;
    float den = dot(rd, A);
    if (abs(den) < 1e-5) continue;
    float t = (hy - dot(ro, A)) / den;
    vec3 P = ro + rd * t;
    float r = length(P - dot(P, A) * A);
    if (r > 1. && r < 1. + th && t < tHit){ tHit = t; part = 2 + k; }
  }
  // The three layers, far to near: the star, the ring, and the gate's dark film across the ring.
  vec4 starC = vec4(0.), ringC = vec4(0.), filmC = vec4(0.);
  if (tS < 1e8){
    vec3 n = vec3(sp, sqrt(max(0., 1. - s2)));
    float a = sat((1. - sqrt(s2)) * rs * Rr + .5);
    starC = vec4(gateStar(n, uSeed) * a, a);
  }
  float tP = 1e9;
  float den = dot(rd, A);
  if (abs(den) > 1e-5){
    tP = -dot(ro, A) / den;
    vec3 P = ro + rd * tP;
    float rp = length(P);
    if (rp < 1.){
      vec3 e1 = normalize(cross(A, vec3(0., 0., 1.))), e2 = cross(A, e1);
      float an = atan(dot(P, e2), dot(P, e1));
      float sw = fbm(vec2(an * 2. + rp * 5. - uSeed, rp * 4.), 5);
      float fa = .62 * smoothstep(1., .97, rp);
      vec3 fc = vec3(.02, .0, .04) * fa + vec3(.3, .08, .5) * smoothstep(.5, .9, sw) * .16 + vec3(.7, .25, 1.) * exp(-(1. - rp) * 18.) * .35;
      filmC = vec4(fc, fa);
    }
  }
  if (part >= 0){
    X = ro + rd * tHit;
    float y = dot(X, A);
    vec3 radial = normalize(X - y * A);
    vec3 e1 = normalize(cross(A, vec3(0., 0., 1.)));
    vec3 e2 = cross(A, e1);
    float phi = atan(dot(radial, e2), dot(radial, e1));
    float seg = phi / (2. * PI) * 72.;
    float fs = fract(seg), si = floor(seg);
    float seam = smoothstep(.04, .0, min(fs, 1. - fs));
    float yy = y / hh;
    float groove = smoothstep(.05, .0, abs(abs(yy) - .55));
    float plate = hash12(vec2(si, float(part)) + uSeed);
    vec3 metal = mix(vec3(.11, .1, .12), vec3(.2, .18, .19), plate) * (.85 + .3 * vnoise(vec2(phi * 220., yy * 6.)));
    vec3 cc;
    float toStar = 0.;
    if (part == 1){ // inner face, lit by the star
      vec3 L = normalize(-X);
      toStar = max(dot(-radial, L), 0.);
      cc = metal * vec3(1., .3, .12) * (.35 + 1.25 * toStar);
      cc += vec3(1., .4, .15) * pow(toStar, 8.) * .2;
    } else if (part == 0){ // outer face, turned away: a dark silhouette with a red rim
      cc = metal * .35 + vec3(.7, .14, .06) * smoothstep(.6, 1., abs(yy)) * .3;
      cc += metal * vec3(.3, .22, .4) * max(dot(radial, vec3(-.3, .5, .8)), 0.) * .4;
    } else { // the rims
      cc = metal * .5 + vec3(.6, .12, .05) * .12;
    }
    cc *= 1. - seam * .65;
    cc *= 1. - groove * .45;
    // Ancient runes: small gold marks on every few panels, glowing.
    if (part <= 1){
      vec2 g = vec2(fs * 4., (yy * .5 + .5) * 7.);
      vec2 gc = floor(g);
      float on = step(.55, hash12(gc + vec2(si * 7.1, float(part) * 3.))) * step(mod(si, 3.), .5);
      on *= step(1., gc.x) * step(gc.x, 2.) * step(1., gc.y) * step(gc.y, 5.);
      vec2 gf = fract(g) - .5;
      float mark = smoothstep(.36, .26, max(abs(gf.x), abs(gf.y)));
      vec3 gold = vec3(1., .72, .3) * (part == 0 ? 1.4 : .9) * uP[2].y;
      cc += gold * mark * on;
      // Guide lights along the edges.
      float li = smoothstep(.1, .0, abs(fs - .5)) * smoothstep(.07, .0, abs(abs(yy) - .9));
      cc += vec3(1., .5, .2) * li * 1.2;
    }
    ringC = vec4(cc, 1.);
  }
  // Composite far to near.
  float t0 = tS < 1e8 ? tS : 1e9, t1 = part >= 0 ? tHit : 1e9, t2 = tP < 1e8 && filmC.a > 0. ? tP : 1e9;
  for (int k = 0; k < 3; k++){
    float tf = max(max(t0 < 1e8 ? t0 : -1., t1 < 1e8 ? t1 : -1.), t2 < 1e8 ? t2 : -1.);
    if (tf < 0.) break;
    if (tf == t0){ col = over(starC, col); t0 = 1e9; }
    else if (tf == t1){ col = over(ringC, col); t1 = 1e9; }
    else { col = over(filmC, col); t2 = 1e9; }
  }
  return col;
}

void main(){
  vec2 px = vUv * uView;
  if (uKind == 1) o = comets(px);
  else if (uKind == 2) o = ember(px);
  else if (uKind == 3) o = ocean(px);
  else if (uKind == 4) o = storm(px);
  else if (uKind == 5) o = crystals(px);
  else if (uKind == 6){
    // The ring's edges are hard: four samples per pixel.
    o = (gate(px + vec2(-.25, -.25)) + gate(px + vec2(.25, -.25)) + gate(px + vec2(-.25, .25)) + gate(px + vec2(.25, .25))) * .25;
  }
  else o = vec4(0.);
  o = clamp(o, 0., 1.);
}`;
