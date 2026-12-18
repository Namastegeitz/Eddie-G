/* Deep Field shaders (GLSL ES 3.00). Positions are CSS pixels, y down, unless a comment
   says otherwise; "y up" frames are used for lighting.

   Lighting rule, shared by every object: one key light (a distant star off-frame upper-left,
   warm white), a violet fill from the nebula, and the gold tractor beam as a local light. */

export const HEAD = '#version 300 es\nprecision highp float;\n';

export const NOISE = `
float hash12(vec2 p){ vec3 p3 = fract(vec3(p.xyx) * .1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float hash13(vec3 p3){ p3 = fract(p3 * .1031); p3 += dot(p3, p3.zyx + 31.32); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p){ vec2 i = floor(p), f = fract(p); vec2 u = f * f * (3. - 2. * f);
  return mix(mix(hash12(i), hash12(i + vec2(1, 0)), u.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), u.x), u.y); }
float fbm(vec2 p, int oct){ float s = 0., a = .5; mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
  for (int i = 0; i < 7; i++){ if (i >= oct) break; s += a * vnoise(p); p = m * p + vec2(3.1, 1.7); a *= .5; } return s; }
float vnoise3(vec3 p){ vec3 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f);
  return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x), mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
             mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x), mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
float fbm3(vec3 p, int oct){ float s = 0., a = .5; for (int i = 0; i < 5; i++){ if (i >= oct) break; s += a * vnoise3(p); p = p * 2.03 + vec3(1.7, 9.2, 3.1); a *= .5; } return s; }
`;

/** Full-screen triangle pair. vUv: screen (0,0 top-left); vTex: GL texture space. */
export const VS_FULL = `${HEAD}
in vec2 aPos; out vec2 vUv; out vec2 vTex;
void main(){ vTex = aPos * .5 + .5; vUv = vec2(vTex.x, 1. - vTex.y); gl_Position = vec4(aPos, 0, 1); }`;

/** A rectangle in CSS px (uRect: center x, y, half w, half h). */
export const VS_RECT = `${HEAD}
in vec2 aPos; uniform vec4 uRect; uniform vec2 uView; out vec2 vPx;
void main(){ vPx = uRect.xy + aPos * uRect.zw; vec2 c = vPx / uView * 2. - 1.; gl_Position = vec4(c.x, -c.y, 0, 1); }`;

/* ------------------------------------------------------------------ nebula (offscreen)
   Domain-warped fBm in astrophoto color, dust lanes, black pockets, young stars lighting the
   gas, and the protoplanetary swirl. Rotates with the sky around the pole. Alpha = gas
   density, read by the sky pass for the dust sparkles. */
export const FS_NEBULA = `${HEAD}${NOISE}
in vec2 vUv; out vec4 o;
uniform vec2 uView, uPole, uOff; uniform float uTime, uRot, uScale, uWarp, uLanes, uDust; uniform int uOct;
uniform vec3 uHa, uO3, uBody; uniform vec4 uGlow[6]; uniform vec4 uSwirl; uniform vec3 uSwirl2; uniform float uHor;
void main(){
  vec2 px = vUv * uView;
  vec2 d = px - uPole; float c = cos(uRot), s = sin(uRot);
  vec2 sp = uPole + vec2(c * d.x - s * d.y, s * d.x + c * d.y);
  float m = min(uView.x, uView.y);
  vec2 p = sp / m * uScale + uOff;
  float t = uTime;
  vec2 q = vec2(fbm(p + vec2(0., t * .004), 4), fbm(p + vec2(5.2, 1.3) - vec2(t * .003, 0.), 4));
  vec2 r = vec2(fbm(p + uWarp * q + vec2(1.7, 9.2) + t * .005, 4), fbm(p + uWarp * q + vec2(8.3, 2.8) - t * .004, 4));
  float f = fbm(p + uWarp * r, uOct);
  float big = fbm(p * .33 + vec2(3.1, 7.7) + q * .5, 3);
  float mask = smoothstep(.38, .68, big);
  float fine = fbm(p * 3.6 + r * 2. + vec2(2., 9.), 4);
  float dens = smoothstep(.42, .9, f) * mask * (.4 + .95 * fine);
  float wisp = smoothstep(.28, .78, f) * mask * (.3 + .85 * fine);
  vec3 col = uBody * wisp * .5;
  col += uHa * pow(dens, 1.4) * .95;
  col += mix(uHa, vec3(1., .88, .92), .55) * pow(dens, 3.) * .55;
  float edge = smoothstep(.12, .5, length(r - q)) * smoothstep(.32, .62, f) * (1. - dens);
  col += uO3 * edge * mask * .42 * (.4 + fine);
  float ridge = 1. - abs(fbm(p * 1.8 + r * 1.4 + vec2(11., 4.), 4) * 2. - 1.);
  float lane = smoothstep(.7, .96, ridge) * uLanes * smoothstep(.25, .55, f) * uDust;
  col *= 1. - clamp(lane, 0., 1.) * .9;
  dens *= 1. - clamp(lane, 0., 1.);
  for (int i = 0; i < 6; i++){
    vec4 g = uGlow[i]; vec2 gd = sp - g.xy;
    float e = exp(-dot(gd, gd) / (g.z * g.z));
    vec3 gc = g.w < 0. ? vec3(1., .74, .5) : vec3(.72, .84, 1.);
    col += gc * abs(g.w) * e * (.12 + 1.1 * smoothstep(.3, .85, f)) * (1. - lane * .7);
    dens = max(dens, e * abs(g.w) * .6);
  }
  // Protoplanetary disk: a glowing spiral turning in place around a bright core.
  vec2 sd = sp - uSwirl.xy; float ca = cos(uSwirl2.x), sa = sin(uSwirl2.x);
  vec2 sl = vec2(ca * sd.x + sa * sd.y, -sa * sd.x + ca * sd.y); sl.y /= uSwirl.w;
  float rr = length(sl) / uSwirl.z, ang = atan(sl.y, sl.x);
  float spin = uSwirl2.y * uSwirl2.z * .05;
  float arm = pow(.5 + .5 * cos(2. * ang - 5.5 * log(rr + .04) - spin), 3.);
  float disk = arm * exp(-rr * 2.4) * smoothstep(.0, .12, rr) * (.55 + .7 * fbm(sl / uSwirl.z * 4. + 7., 3));
  float core = exp(-rr * rr * 70.) * 1.2 + exp(-rr * rr * 9.) * .25;
  vec2 kp = vec2(cos(spin * 1.3 + 1.), sin(spin * 1.3 + 1.)) * .42;
  float knot = exp(-dot(rr * vec2(cos(ang), sin(ang)) - kp, rr * vec2(cos(ang), sin(ang)) - kp) * 900.) * .7;
  col += (mix(uHa, vec3(1., .78, .55), .55) * disk * .55 + vec3(1., .86, .66) * core * .7 + vec3(1., .9, .7) * knot) * .8;
  // Extinction near the horizon: thicker air, redder and dimmer.
  float above = clamp((uHor - px.y) / uView.y, 0., 1.);
  col *= mix(vec3(.55, .42, .5), vec3(1.), smoothstep(0., .22, above));
  col = 1. - exp(-col * 1.55);
  o = vec4(col, clamp(dens, 0., 1.));
}`;

/* ------------------------------------------------------------------ sky composite */
export const FS_SKY = `${HEAD}${NOISE}
in vec2 vUv; in vec2 vTex; out vec4 o;
uniform sampler2D uNeb; uniform vec2 uView; uniform float uTw, uHor, uFg, uSeed, uSparkle;
uniform vec3 uAir;
void main(){
  vec2 px = vUv * uView;
  vec4 n = texture(uNeb, vTex);
  vec3 bloom = textureLod(uNeb, vTex, 2.5).rgb * .45 + textureLod(uNeb, vTex, 4.5).rgb * .35;
  float h = px.y / uView.y;
  vec3 col = mix(vec3(.004, .004, .014), vec3(.03, .012, .04), smoothstep(.0, .95, h));
  col += n.rgb * (.8 + .55 * n.rgb) + bloom * .38;
  // Fine dust sparkles in the gas, twinkling slowly (under 2 Hz).
  vec2 cell = floor(px / 3.);
  float hs = hash12(cell + uSeed);
  if (hs > .982){
    vec2 pos = (cell + vec2(hash12(cell + 1.3), hash12(cell + 7.1))) * 3.;
    float tw = .5 + .5 * sin(uTw * (.4 + (hs - .982) * 80.) * 6.2832 + hs * 90.);
    col += vec3(1., .9, .82) * smoothstep(1.3, 0., length(px - pos)) * tw * n.a * uSparkle;
  }
  if (uFg > .5){
    float dy = uHor - px.y;
    float hy = max(dy, 0.) / uView.y;
    col += mix(vec3(.26, .05, .2), vec3(.62, .24, .22), exp(-hy * 22.)) * exp(-hy * 6.5) * .5;
    col += uAir * exp(-pow((dy - 10.) / 9., 2.)) * .35;
  }
  o = vec4(col, 1.);
}`;

/* ------------------------------------------------------------------ far stars (points) */
export const VS_STARS = `${HEAD}
in vec4 aStar; in vec3 aCol; in vec2 aTw;
uniform vec2 uView, uPole, uWedge; uniform float uRot, uTw, uDpr, uHor, uFg, uTwAmp, uBright;
out vec3 vC;
void main(){
  float a = aStar.y + uRot; a = uWedge.x + mod(a - uWedge.x, uWedge.y);
  vec2 pos = uPole + aStar.x * vec2(sin(a), cos(a));
  float b = aStar.z;
  float above = (uHor - pos.y) / uView.y;
  float hz = uFg > .5 ? smoothstep(0., .28, above) : mix(.55, 1., smoothstep(-.2, .5, above));
  float tw = 1. + uTwAmp * (.25 + .5 * (1. - hz)) * sin(uTw * aTw.x * 6.2832 + aTw.y);
  vec3 c = mix(aCol, vec3(1., .55, .36), (1. - hz) * .7);
  vC = c * b * tw * mix(.18, 1., hz) * uBright;
  gl_PointSize = (2.2 + 5.5 * b * b) * uDpr;
  vec2 cl = pos / uView * 2. - 1.;
  gl_Position = vec4(cl.x, -cl.y, 0, 1);
}`;
export const FS_STARS = `${HEAD}
in vec3 vC; out vec4 o;
void main(){ vec2 d = gl_PointCoord * 2. - 1.; float r2 = dot(d, d); float g = exp(-r2 * 7.) + exp(-r2 * 30.) * .6; o = vec4(vC * g, 0.); }`;

/* ------------------------------------------------------------------ planets (ray-cast spheres)
   uType 0: ringed gas giant; 1: cratered moon; 2: ice; 3: rocky; 4: banded; 5: ocean.
   Frame: y up, z toward the viewer, units of the planet radius. */
export const FS_PLANET = `${HEAD}${NOISE}
in vec2 vPx; out vec4 o;
uniform vec3 uC; uniform int uType; uniform float uSpin, uTilt, uOpen, uTime, uDpr, uSeed;
uniform vec3 uL, uB0, uB1, uB2, uAtmo, uRingC, uAmb; uniform vec4 uStorm; uniform vec2 uShine;
uniform vec4 uCr[16];
vec2 rot(vec2 v, float a){ float c = cos(a), s = sin(a); return vec2(c * v.x - s * v.y, s * v.x + c * v.y); }
float ringDens(float rr){
  float d = smoothstep(1.3, 1.4, rr) * smoothstep(2.34, 2.22, rr);
  d *= .62 + .22 * sin(rr * 23.) + .1 * sin(rr * 61.) + .06 * sin(rr * 140.);
  d *= mix(.35, 1., smoothstep(1.5, 1.62, rr));
  float gap = smoothstep(1.83, 1.85, rr) * smoothstep(1.93, 1.91, rr);
  d *= 1. - .92 * gap;
  float enc = smoothstep(2.08, 2.09, rr) * smoothstep(2.12, 2.11, rr);
  return clamp(d * (1. - .7 * enc), 0., 1.);
}
vec3 bodyOf(vec3 n){
  vec3 b = uType == 0 ? vec3(n.x, n.y * sin(uOpen) - n.z * cos(uOpen), n.y * cos(uOpen) + n.z * sin(uOpen)) : vec3(n.x, n.z, n.y);
  float cs = cos(uSpin), sn = sin(uSpin);
  return vec3(cs * b.x - sn * b.y, sn * b.x + cs * b.y, b.z);
}
float moonH(vec3 b){
  float h = 0.;
  for (int i = 0; i < 16; i++){
    vec4 cr = uCr[i]; float x = length(b - cr.xyz) / cr.w;
    h += (x < 1. ? (x * x - 1.) * .55 : 0.) + exp(-pow((x - 1.) / .2, 2.)) * .3;
  }
  return h * .05 + fbm3(b * 6. + uSeed, 3) * .025;
}
void main(){
  vec2 p = (vPx - uC.xy) / uC.z; p.y = -p.y;
  p = rot(p, -uTilt);
  vec3 L = normalize(vec3(rot(uL.xy, -uTilt), uL.z));
  float r2 = dot(p, p), rl = sqrt(r2);
  float px1 = 1. / (uC.z * uDpr);
  vec3 col = vec3(0.); float alpha = 0.;
  float zs = -1e9;
  vec3 Nr = vec3(0., cos(uOpen), sin(uOpen));
  vec3 u2 = vec3(0., sin(uOpen), -cos(uOpen));
  if (r2 < 1.){
    float z = sqrt(1. - r2); zs = z;
    vec3 n = vec3(p, z);
    vec3 b = bodyOf(n);
    float lat = b.z;
    vec3 alb; float ndl = dot(n, L);
    float lit;
    if (uType == 1 || uType == 3){
      // Craters: bowls with raised rims, plus maria and fine grain. The bump is measured
      // along two surface tangents, so small moons stay smooth.
      vec3 t1 = normalize(cross(vec3(0., 1., 0.), n) + vec3(1e-4, 0., 0.)), t2 = cross(n, t1);
      float e = .012;
      float h0 = moonH(b), h1 = moonH(bodyOf(normalize(n + t1 * e))), h2 = moonH(bodyOf(normalize(n + t2 * e)));
      vec3 np = normalize(n - ((h1 - h0) * t1 + (h2 - h0) * t2) / e * .9);
      float mar = fbm3(b * 1.6 + uSeed * .3, 3);
      alb = uType == 1 ? vec3(.64, .62, .6) * mix(.6, 1., smoothstep(.4, .58, mar)) : mix(uB2, uB0, smoothstep(.35, .7, mar)) * .8;
      alb *= .94 + .12 * vnoise3(b * 16.);
      lit = max(dot(np, L), 0.) * smoothstep(-.02, .05, ndl);
      float shine = max(dot(n, normalize(vec3(uShine, .35))), 0.) * .06 * (1. - smoothstep(-.05, .1, ndl));
      col = alb * (lit * vec3(1., .96, .9) + uAmb * .35) + vec3(.55, .6, .75) * shine;
      if (uType == 3) col += uAtmo * pow(1. - z, 4.) * smoothstep(-.2, .4, ndl) * .5;
    } else {
      float tur = fbm3(b * vec3(2.4, 2.4, 1.2) + uSeed, 4);
      float v = lat * (uType == 0 ? 5.2 : 3.6) + (tur - .5) * (uType == 2 ? .5 : 1.05) + fbm3(vec3(b.xy * 7., b.z * 26.) + uSeed, 3) * .18;
      float t1 = .5 + .5 * sin(v * 3.1), t2 = .5 + .5 * sin(v * 7.3 + 1.);
      alb = mix(mix(uB0, uB1, t1), uB2, t2 * .5);
      alb *= mix(1., .72, smoothstep(.6, .95, abs(lat)));
      if (uType == 5){
        float land = smoothstep(.5, .56, fbm3(b * 2.2 + uSeed, 4));
        alb = mix(vec3(.08, .2, .42), mix(uB1, uB2, .5) * .8, land);
        float cloud = smoothstep(.5, .75, fbm3(b * 3.5 + vec3(uTime * .01, 0., 0.) + 11., 4));
        alb = mix(alb, vec3(.95), cloud * .8);
      }
      if (uType == 0){
        for (int k = 0; k < 2; k++){
          vec2 st = k == 0 ? uStorm.xy : uStorm.zw;
          float slat = st.x, slon = st.y * 6.2832;
          float lonb = atan(b.y, b.x), latb = asin(clamp(b.z, -1., 1.));
          float dl = mod(lonb - slon + 3.1416, 6.2832) - 3.1416;
          float e = pow(dl * cos(slat) / (k == 0 ? .2 : .12), 2.) + pow((latb - slat) / (k == 0 ? .08 : .05), 2.);
          float swirl = .5 + .5 * sin(sqrt(e) * 9. - atan(latb - slat, dl) * 2.);
          alb = mix(alb, mix(vec3(.95, .55, .35), vec3(1., .9, .78), swirl), exp(-e * 1.6) * .85);
        }
      }
      lit = smoothstep(-.14, .32, ndl) * (.3 + .7 * max(ndl, 0.));
      if (uType == 0){
        float den = dot(L, Nr);
        if (abs(den) > .001){
          float t = -dot(n, Nr) / den;
          if (t > 0.) lit *= 1. - ringDens(length(n + t * L)) * .78;
        }
      }
      col = alb * (lit * vec3(1., .95, .88) + uAmb * .3) * mix(.55, 1., pow(z, .4));
      col += uAtmo * pow(1. - z, 3.) * smoothstep(-.3, .45, ndl) * .75;
    }
    alpha = clamp((1. - rl) / px1, 0., 1.);
    col *= alpha;
  }
  // Atmosphere halo just outside the disk.
  if (rl >= 1. && uType != 1){
    float ndl = dot(normalize(vec3(p, 0.)), L);
    float halo = exp(-(rl - 1.) * 22.) * smoothstep(-.4, .5, ndl) * (uType == 3 ? .25 : .45);
    col += uAtmo * halo;
  }
  if (uType == 0 && abs(Nr.z) > .01){
    float zr = -p.y * Nr.y / Nr.z;
    vec3 X = vec3(p, zr);
    float rr = length(X);
    if (rr > 1.28 && rr < 2.36 && (r2 >= 1. || zr > zs)){
      float dd = ringDens(rr);
      float grain = .75 + .5 * vnoise3(vec3(X.x, dot(X, u2), 0.) * 160. + vec3(0., 0., uTime * .35));
      float lightR = .3 + .7 * abs(dot(L, Nr));
      float bb = dot(X, L), cc = dot(X, X) - 1., disc = bb * bb - cc;
      float shadow = (disc > 0. && -bb - sqrt(disc) > 0.) ? smoothstep(0., .02, disc) : 0.;
      vec3 rc = uRingC * (.72 + .28 * sin(rr * 9. + 1.)) * lightR * grain * (1. - shadow * .88) + uAmb * .08;
      float ra = dd * .85;
      col = rc * ra + col * (1. - ra);
      alpha = ra + alpha * (1. - ra);
    }
  }
  o = vec4(col, alpha);
}`;

/* ------------------------------------------------------------------ ground (static)
   The plain we stand on: perspective regolith with micro-shadows, distant hills, the rock
   outcrop, the crater and the gold crystals. Rendered once per layout. */
export const FS_GROUND = `${HEAD}${NOISE}
in vec2 vUv; out vec4 o;
uniform vec2 uView, uFoot; uniform float uHor, uSeed, uDpr;
uniform vec3 uBeamC, uAmb, uHaze, uAir;
uniform vec4 uRock, uCrater; uniform vec4 uCr[24]; uniform int uCrN;
const vec3 KW = normalize(vec3(-.55, .36, .76));
const vec3 KS = normalize(vec3(-.62, .55, .56));
float F;
vec2 world(vec2 px){ float dy = max(px.y - uHor, .6); float z = F / dy; return vec2((px.x - uView.x * .5) * z / F * 1.0, z); }
float hgt(vec2 w, float det){
  float h = fbm(w * 1.3 + uSeed, 5) * .7;
  h += fbm(w * 7.5 + 17., 4) * .22 * det;
  vec2 c = floor(w * 9.); float pr = hash12(c + 5.);
  if (pr > .93){ vec2 f = fract(w * 9.) - .5 - (vec2(hash12(c), hash12(c + 2.)) - .5) * .5; h += smoothstep(.22, .0, length(f)) * .18 * det; }
  return h;
}
float rockSdf(vec2 px){
  vec2 c = uRock.xy; float w = uRock.z, hh = uRock.w;
  vec2 a = (px - (c + vec2(0., -.46 * hh))) / vec2(w, .56 * hh);
  vec2 b = (px - (c + vec2(-.5 * w, -.22 * hh))) / vec2(.62 * w, .34 * hh);
  vec2 e = (px - (c + vec2(.55 * w, -.18 * hh))) / vec2(.55 * w, .3 * hh);
  float d1 = (length(a) - 1.) * min(w, .56 * hh);
  float d2 = (length(b) - 1.) * min(.62 * w, .34 * hh);
  float d3 = (length(e) - 1.) * min(.55 * w, .3 * hh);
  float k = 12.;
  float d = -log(exp(-d1 / k) + exp(-d2 / k) + exp(-d3 / k)) * k;
  d = max(d, px.y - (c.y + hh * .08));
  return d + (fbm(px / (w * .55) + 3., 4) - .5) * w * .14;
}
void main(){
  vec2 px = vUv * uView;
  F = uView.y * .9;
  vec4 outc = vec4(0.);
  // Distant hills.
  float ridge = uHor - uView.y * (.006 + .04 * pow(fbm(vec2(px.x / uView.x * 4.5, uSeed), 4), 1.6));
  if (px.y > ridge){
    vec3 col;
    if (px.y < uHor + 1.){
      float tt = (px.y - ridge) / max(uHor - ridge, 1.);
      col = mix(vec3(.08, .03, .08), vec3(.16, .07, .13), tt) + vec3(.9, .55, .3) * .55 * exp(-(px.y - ridge) / 2.5);
      col = mix(col, uHaze, .3);
    } else {
      vec2 w = world(px);
      float det = smoothstep(18., 3., w.y);
      float e = .004 * w.y + .002;
      float h0 = hgt(w, det);
      float hx = hgt(w + vec2(e, 0.), det) - h0, hz = hgt(w + vec2(0., e), det) - h0;
      vec3 n = normalize(vec3(-hx / e * .12, 1., -hz / e * .12));
      float sh = 1.;
      for (int i = 1; i <= 3; i++){
        float s = float(i) * .06;
        float hh = hgt(w + KW.xz * s / length(KW.xz), det);
        sh *= 1. - smoothstep(0., .03, hh - h0 - s * KW.y * .9) * .3;
      }
      vec3 alb = mix(vec3(.16, .08, .13), vec3(.4, .24, .24), smoothstep(.28, .78, h0)) * (.8 + .4 * vnoise(w * 30.));
      float diff = max(dot(n, KW), 0.) * sh;
      float skyfill = exp(-(px.y - uHor) / (uView.y * .08));
      vec3 col0 = alb * (diff * vec3(1., .93, .82) * 1.1 + uAmb * (.7 + .5 * n.y) + vec3(.5, .2, .24) * skyfill * .6);
      vec2 fw = world(uFoot);
      vec3 ld = vec3(fw.x - w.x, 1.1, fw.y - w.y);
      float dist2 = dot(ld.xz, ld.xz);
      float bi = 1.1 / (1. + dist2 * 2.2);
      col0 += alb * uBeamC * bi * max(dot(n, normalize(ld)), 0.) * 2.2 * sh;
      float haze = smoothstep(1., 0., (px.y - uHor) / (uView.y - uHor));
      col = mix(col0, uHaze, pow(haze, 2.6) * .75);
      col *= mix(1., .55, smoothstep(.75, 1., abs(vUv.x - .5) * 2.) * smoothstep(.85, 1., vUv.y));
      // Crater.
      vec2 cq = (px - uCrater.xy) / uCrater.zw; float ce = length(cq);
      if (ce < 1.55){
        vec2 dir = cq / max(ce, .001);
        if (ce < 1.){
          float wall = smoothstep(.45, 1., ce);
          float lw = clamp(dot(dir, normalize(vec2(.55, .8))), 0., 1.);
          vec3 fl = alb * uAmb * .45;
          vec3 wl = alb * (vec3(1., .93, .82) * 1.2 * lw + uAmb * .7);
          col = mix(fl, wl, wall * (.35 + .65 * lw));
          float lb = clamp(dot(dir, normalize(uFoot - uCrater.xy)), 0., 1.);
          col += alb * uBeamC * .9 * lb * wall * bi * 3.;
          col *= .55 + .45 * smoothstep(.0, .5, ce);
        } else {
          float rim = exp(-pow((ce - 1.1) / .2, 2.));
          float lr = dot(dir, normalize(vec2(-.55, -.8)));
          col *= 1. + rim * (lr > 0. ? lr * 1.6 : lr * .6);
          col += vec3(.62, .44, .4) * rim * max(lr, 0.) * .4 + vec3(.5, .3, .3) * rim * .08;
          col += alb * uBeamC * rim * clamp(dot(-dir, normalize(uCrater.xy - uFoot)), 0., 1.) * bi * 1.5;
          float rays = smoothstep(.62, .8, fbm(vec2(atan(dir.y, dir.x) * 4., ce * 1.5) + uSeed, 3));
          col *= 1. + rays * .25 * smoothstep(1.55, 1.15, ce);
        }
      }
      // The rock's shadow, cast toward the viewer and right (key light behind, upper-left).
      vec2 sq = (px - (uRock.xy + vec2(uRock.z * .6, uRock.w * .05))) / vec2(uRock.z * 1.3, uRock.w * .16);
      col *= 1. - .55 * smoothstep(1., .2, length(sq));
    }
    outc = vec4(col, 1.);
  }
  // Rock outcrop.
  float d = rockSdf(px);
  if (d < 1.5){
    float ex = 1.5;
    vec2 g = vec2(rockSdf(px + vec2(ex, 0.)) - d, rockSdf(px + vec2(0., ex)) - d) / ex;
    float di = -d, w = uRock.z;
    float z = sqrt(clamp(di / (w * .55), 0., 1.));
    float rs = w * .2;
    float r0 = fbm(px / rs + 5., 4), rxh = fbm((px + vec2(1.5, 0.)) / rs + 5., 4) - r0, ryh = fbm((px + vec2(0., 1.5)) / rs + 5., 4) - r0;
    vec2 nn = vec2(rxh, -ryh) / 1.5 * rs * 1.6;
    vec3 n = normalize(vec3(vec2(g.x, -g.y) * (1. - z) * 1.5 - nn, z + .35));
    float crack = smoothstep(.035, .0, abs(fbm(px / (w * .45) + 5., 3) - .5)) * smoothstep(2., 8., di);
    vec3 alb = vec3(.3, .21, .23) * (.82 + .3 * vnoise(px / 3.)) * (1. - crack * .55);
    float diff = max(dot(n, KS), 0.);
    vec3 col = alb * (diff * vec3(1., .93, .82) * 1.05 + uAmb * (.45 + .4 * n.y));
    vec2 tb = uFoot - px; vec3 lb = normalize(vec3(tb.x, -tb.y, 50.));
    float bdist = length(tb) / uView.y;
    float bi = 1. / (1. + bdist * bdist * 30.);
    col += alb * uBeamC * max(dot(n, lb), 0.) * bi * 2.4;
    float edge = 1. - smoothstep(0., 7., di);
    col += uBeamC * edge * max(dot(normalize(vec2(g.x, g.y)), normalize(tb)), 0.) * bi * .9;
    float aa = clamp(1. - d / 1.5, 0., 1.);
    float a = aa;
    outc = vec4(mix(outc.rgb, col, a), max(outc.a, a));
  }
  // Gold crystals (sorted far to near; the nearest wins).
  for (int i = 0; i < 24; i++){
    if (i >= uCrN) break;
    vec4 cr = uCr[i];
    vec2 dir = vec2(sin(cr.z), -cos(cr.z)), per = vec2(cos(cr.z), sin(cr.z));
    vec2 rel = px - cr.xy;
    float u = dot(rel, dir) / cr.w, v = dot(rel, per) / (cr.w * .19);
    if (u < -.04 || u > 1.) continue;
    float hw = u < .7 ? mix(.6, 1., u / .7) : (1. - u) / .3;
    float av = abs(v);
    float edgeAA = (hw - av) * cr.w * .19 * uDpr;
    if (edgeAA < -1.) continue;
    float a = clamp(edgeAA, 0., 1.) * smoothstep(-.04, .03, u);
    float side = sign(v + 1e-4);
    vec3 n = normalize(vec3(per.x * side * .85, -per.y * side * .85, .55));
    vec2 tb = uFoot - cr.xy; vec3 lb = normalize(vec3(tb.x, -tb.y, 60.));
    float key = max(dot(n, KS), 0.), beam = max(dot(n, lb), 0.);
    vec3 gold = vec3(1., .78, .36);
    vec3 col = gold * (.16 + key * .75 + beam * .9) * mix(.55, 1., u);
    col += gold * .35 * (1. - av / hw);
    col += vec3(1., .95, .8) * exp(-v * v * 60.) * .45 * u;
    col *= av / hw > .9 ? .6 : 1.;
    outc = vec4(mix(outc.rgb, col, a), max(outc.a, a));
  }
  o = vec4(outc.rgb * outc.a, outc.a);
}`;

/* ------------------------------------------------------------------ tractor beam (additive) */
export const FS_BEAM = `${HEAD}${NOISE}
in vec2 vPx; out vec4 o;
uniform vec4 uBeam; uniform vec2 uBeamW; uniform vec3 uBeamC; uniform float uTime, uK;
void main(){
  float t = (vPx.y - uBeam.y) / (uBeam.w - uBeam.y);
  if (t < 0. || t > 1.) discard;
  float cx = mix(uBeam.x, uBeam.z, t), hw = mix(uBeamW.x, uBeamW.y, t);
  float u = (vPx.x - cx) / hw, au = abs(u);
  if (au > 1.2) discard;
  float soft = 1. - smoothstep(.8, 1.12, au);
  float core = exp(-u * u * 2.2) * .5;
  float rim = exp(-pow((au - .86) / .13, 2.)) * .32;
  float shafts = .72 + .56 * vnoise(vec2(u * 5. + 3., t * 2.6 - uTime * .16));
  float along = smoothstep(0., .05, t) * mix(1., .55, t) * (1. - smoothstep(.93, 1., t) * .6);
  float I = (core + rim) * shafts * along * soft;
  vec2 g = vec2(u * 8., t * 24. + uTime * .8);
  vec2 cell = floor(g), f = fract(g);
  float h = hash12(cell);
  vec2 mp = vec2(hash12(cell + 3.1), hash12(cell + 7.7)) * .8 + .1;
  float md = length((f - mp) * vec2(hw / 8., (uBeam.w - uBeam.y) / 24.));
  float mote = smoothstep(1.7, 0., md) * step(.55, h) * (.55 + .45 * sin(uTime * (.4 + h * 1.4) * 6.2832 + h * 40.));
  o = vec4(uBeamC * (I * uK + mote * .9 * soft * uK), 0.);
}`;

/* ------------------------------------------------------------------ the UFO (ray-cast)
   A lens-shaped saucer: a domed upper cap, a rim band carrying chasing lights, a shallow
   lower cap with the beam emitter, and a glass dome. Object frame: y up, units of the radius. */
export const FS_UFO = `${HEAD}${NOISE}
in vec2 vPx; out vec4 o;
uniform vec3 uU; uniform float uRoll, uPitch, uTime, uDpr; uniform vec3 uKey, uBeamC, uAmb;
uniform sampler2D uNeb;
const float H1 = .17, BY = -.1, H3 = .11;
vec3 rx(vec3 v, float a){ float c = cos(a), s = sin(a); return vec3(v.x, c * v.y - s * v.z, s * v.y + c * v.z); }
vec3 rz(vec3 v, float a){ float c = cos(a), s = sin(a); return vec3(c * v.x - s * v.y, s * v.x + c * v.y, v.z); }
vec2 sph(vec3 ro, vec3 rd, vec3 c, float r){ vec3 oc = ro - c; float b = dot(oc, rd); float h = b * b - dot(oc, oc) + r * r; if (h < 0.) return vec2(1e9, -1e9); h = sqrt(h); return vec2(-b - h, -b + h); }
vec2 slab(vec3 ro, vec3 rd, float y0, float y1){ if (abs(rd.y) < 1e-6) return (ro.y >= y0 && ro.y <= y1) ? vec2(-1e9, 1e9) : vec2(1e9, -1e9); float a = (y0 - ro.y) / rd.y, b = (y1 - ro.y) / rd.y; return vec2(min(a, b), max(a, b)); }
vec2 cyl(vec3 ro, vec3 rd, float r){ float a = dot(rd.xz, rd.xz), b = dot(ro.xz, rd.xz), c = dot(ro.xz, ro.xz) - r * r; float h = b * b - a * c; if (h < 0. || a < 1e-8) return vec2(1e9, -1e9); h = sqrt(h); return vec2((-b - h) / a, (-b + h) / a); }
vec3 toView(vec3 v){ return rz(rx(v, uPitch), uRoll); }
vec3 env(vec3 R){
  if (R.y > 0.){ vec2 uv = vec2(.5 + R.x * .35, .4 - R.y * .34); return texture(uNeb, vec2(uv.x, 1. - uv.y)).rgb * 1.8 + vec3(.05, .03, .07); }
  return mix(vec3(.09, .05, .08), uBeamC * .65, smoothstep(-.1, -.85, R.y)) + uAmb * .25;
}
float lightK(float pc){ return .3 + .7 * pow(.5 + .5 * cos(pc * 3. - uTime * 1.6), 4.); }
void main(){
  vec2 p = (vPx - uU.xy) / uU.z; p.y = -p.y;
  vec3 ro = rx(rz(vec3(p, 4.), -uRoll), -uPitch), rd = rx(rz(vec3(0., 0., -1.), -uRoll), -uPitch);
  float R1 = (1. + H1 * H1) / (2. * H1), R3 = (1. + H3 * H3) / (2. * H3);
  vec3 c1 = vec3(0., H1 - R1, 0.), c3 = vec3(0., BY - H3 + R3, 0.);
  vec2 a1 = sph(ro, rd, c1, R1), b1 = slab(ro, rd, 0., 10.);
  vec2 top = vec2(max(a1.x, b1.x), min(a1.y, b1.y));
  vec2 a2 = cyl(ro, rd, 1.), b2 = slab(ro, rd, BY, 0.);
  vec2 band = vec2(max(a2.x, b2.x), min(a2.y, b2.y));
  vec2 a3 = sph(ro, rd, c3, R3), b3 = slab(ro, rd, -10., BY);
  vec2 bot = vec2(max(a3.x, b3.x), min(a3.y, b3.y));
  float tin = 1e9, thick = 0.; int part = -1;
  if (top.x < top.y && top.x < tin){ tin = top.x; thick = top.y - top.x; part = 0; }
  if (band.x < band.y && band.x < tin){ tin = band.x; thick = band.y - band.x; part = 1; }
  if (bot.x < bot.y && bot.x < tin){ tin = bot.x; thick = bot.y - bot.x; part = 2; }
  vec2 sd = sph(ro, rd, vec3(0., .1, 0.), .38);
  bool dome = sd.x < sd.y && sd.x < tin;
  vec3 V = vec3(0., 0., 1.), L = normalize(uKey), Hv = normalize(L + V);
  vec3 col = vec3(0.); float alpha = 0.;
  if (dome){
    vec3 P = ro + rd * sd.x, n = toView(normalize(P - vec3(0., .1, 0.)));
    float fr = .15 + .85 * pow(1. - max(n.z, 0.), 3.);
    vec3 inside = mix(vec3(.42, .36, .5), vec3(.86, .84, .95), smoothstep(.05, .5, P.y)) * .7 + vec3(.5, .36, .14) * smoothstep(.32, .0, P.y);
    col = mix(inside, env(reflect(-V, n)) * 1.4 + vec3(.12, .1, .16), fr) + pow(max(dot(n, Hv), 0.), 140.) * 1.6 + pow(max(dot(n, Hv), 0.), 14.) * .14;
    alpha = clamp((sd.y - sd.x) * uU.z * uDpr * .6, 0., 1.);
  } else if (part >= 0){
    vec3 P = ro + rd * tin;
    vec3 no = part == 0 ? normalize(P - c1) : part == 2 ? normalize(P - c3) : normalize(vec3(P.x, 0., P.z));
    if (part == 0 && b1.x > a1.x) no = vec3(0., -1., 0.);
    if (part == 2 && b3.x > a3.x) no = vec3(0., 1., 0.);
    vec3 n = toView(no);
    float rad = length(P.xz);
    float brush = .9 + .2 * vnoise(vec2(rad * 230., .5)) + .06 * vnoise(vec2(rad * 900., 3.));
    vec3 base = (part == 1 ? vec3(.42, .36, .3) : vec3(.93, .86, .72)) * brush;
    vec3 T = toView(normalize(vec3(-P.z, 0., P.x)));
    float th = dot(T, Hv);
    float diff = max(dot(n, L), 0.);
    float aniso = pow(max(1. - th * th, 0.), 40.) * smoothstep(0., .3, diff);
    float spec = pow(max(dot(n, Hv), 0.), 80.);
    vec3 R = reflect(-V, n);
    float fr = .45 + .55 * pow(1. - max(n.z, 0.), 3.);
    col = base * (diff * vec3(1., .94, .84) * .7 + uAmb * (.45 + .35 * n.y)) + env(R) * base * fr;
    col += vec3(1., .94, .84) * (spec * .9 + aniso * .38);
    if (part == 2){
      col += uBeamC * .5 * smoothstep(.8, 0., rad);
      col = mix(col, uBeamC * (1.5 + .3 * sin(rad * 80. - uTime * 1.2)), smoothstep(.3, .2, rad));
    }
    if (part == 1){
      float phi = atan(P.z, P.x);
      float idx = floor(phi / 6.2832 * 14. + .5), pc = idx * 6.2832 / 14.;
      vec2 dd = vec2((phi - pc) * 1., (P.y - BY * .5) * 1.2);
      vec3 lc = mod(idx, 2.) < .5 ? vec3(1., .78, .36) : vec3(1., .9, .66);
      float d2 = dot(dd, dd);
      col = mix(col, lc * (1.1 + 1.2 * lightK(pc)), smoothstep(.0036, .0018, d2));
      col += lc * exp(-d2 * 300.) * .4 * lightK(pc);
      col *= .85 + .15 * smoothstep(.0, .02, min(-P.y, P.y - BY));
    }
    alpha = clamp(thick * uU.z * uDpr * .5, 0., 1.);
  }
  col *= alpha;
  for (int i = 0; i < 14; i++){
    float pc = float(i) * 6.2832 / 14.;
    vec3 lp = toView(vec3(cos(pc), BY * .5, sin(pc)));
    if (lp.z < .05) continue;
    vec2 dd = p - lp.xy;
    vec3 lc = mod(float(i), 2.) < .5 ? vec3(1., .78, .36) : vec3(1., .9, .66);
    col += lc * exp(-dot(dd, dd) * 260.) * lightK(pc) * .35;
  }
  o = vec4(col, alpha);
}`;

/* ------------------------------------------------------------------ sprites (instanced)
   One program for every small thing. Per instance: center, a 2x2 matrix (the quad's axes),
   kind, param, alpha and color. Output is premultiplied; alpha 0 means "add". */
export const VS_SPRITE = `${HEAD}
in vec2 aPos; in vec4 iA; in vec4 iB; in vec4 iC;
uniform vec2 uView;
out vec2 vL; out vec2 vPx; flat out float vKind; flat out float vParam; out vec4 vCol; out vec2 vAx; out vec2 vAy;
void main(){
  mat2 M = mat2(iA.z, iB.x, iA.w, iB.y);
  vec2 px = iA.xy + M * aPos;
  vL = aPos; vPx = px; vKind = iB.z; vParam = iB.w; vCol = iC; vAx = vec2(iA.z, iB.x); vAy = vec2(iA.w, iB.y);
  vec2 c = px / uView * 2. - 1.; gl_Position = vec4(c.x, -c.y, 0, 1);
}`;
export const FS_SPRITE = `${HEAD}
in vec2 vL; in vec2 vPx; flat in float vKind; flat in float vParam; in vec4 vCol; in vec2 vAx; in vec2 vAy;
out vec4 o;
uniform sampler2D uAtlas; uniform vec2 uBeamL; uniform vec3 uKey, uBeamC, uAmb; uniform vec4 uClip; uniform float uTime;
vec4 atlas(float code, vec2 uv){
  float span = floor(code / 256.), idx = code - span * 256.;
  vec2 cell = vec2(mod(idx, 8.), floor(idx / 8.));
  return texture(uAtlas, (cell + clamp(uv, .004, .996) * span) / 8.);
}
float sdRB(vec2 p, vec2 b, float r){ vec2 q = abs(p) - b + r; return length(max(q, 0.)) + min(max(q.x, q.y), 0.) - r; }
vec3 screenN(vec2 gl, float tilt){
  vec2 gs = vAx * gl.x + vAy * gl.y; float lg = length(gs);
  gs = lg > 1e-5 ? gs / lg : vec2(0.);
  return normalize(vec3(gs.x * tilt, -gs.y * tilt, 1.));
}
vec3 beamDir(){ vec2 d = uBeamL - vPx; return normalize(vec3(d.x, -d.y, 70.)); }
vec4 glyphLit(float code, vec2 uv, float rimK){
  vec4 t = atlas(code, uv);
  vec2 d = normalize(uBeamL - vPx + vec2(.001));
  float rim = t.a * (1. - atlas(code, uv + d * .045).a);
  vec3 c = t.rgb * vCol.yzw + uBeamC * rim * rimK * t.a;
  return vec4(c, t.a);
}
void main(){
  int k = int(vKind + .5);
  float a = vCol.x; vec3 c = vCol.yzw;
  vec2 q = vL;
  if (k == 0){
    float r2 = dot(q, q); o = vec4(c * a * exp(-r2 * 4.5) * (1. - smoothstep(.75, 1., r2)), 0.);
  } else if (k == 1){
    float r = length(q), r2 = r * r;
    float core = exp(-r2 * 900.) * 1.6 + exp(-r2 * 140.) * .55;
    float halo = exp(-r2 * 16.) * .16;
    float sp = exp(-abs(q.x) * 80.) * exp(-abs(q.y) * 3.) + exp(-abs(q.y) * 80.) * exp(-abs(q.x) * 3.);
    vec2 qd = vec2(q.x + q.y, q.y - q.x) * .7071;
    sp += .28 * (exp(-abs(qd.x) * 110.) * exp(-abs(qd.y) * 6.) + exp(-abs(qd.y) * 110.) * exp(-abs(qd.x) * 6.));
    sp *= 1. - smoothstep(.65, 1., max(abs(q.x), abs(q.y)));
    vec3 fr = vec3(exp(-pow((r - .17) / .024, 2.)), exp(-pow((r - .158) / .024, 2.)), exp(-pow((r - .146) / .024, 2.))) * .1;
    o = vec4((c * (core + halo + sp * .5) + fr * (c + .3)) * a, 0.);
  } else if (k == 2){
    float u = q.x * .5 + .5;
    float w = exp(-q.y * q.y * 3. / max(u * u, .02));
    float body = pow(u, 2.4) * w;
    float head = exp(-((q.x - .95) * (q.x - .95) * 500. + q.y * q.y * 3.));
    o = vec4(c * (body * .9 + head * 1.3) * a, 0.);
  } else if (k == 3){
    float d = sdRB(q, vec2(.88), .24);
    float aa = fwidth(d) * 1.2;
    float m = 1. - smoothstep(-aa, aa, d);
    if (m <= 0.) discard;
    float e = .02;
    vec2 gl = vec2(sdRB(q + vec2(e, 0.), vec2(.88), .24) - sdRB(q - vec2(e, 0.), vec2(.88), .24),
                   sdRB(q + vec2(0., e), vec2(.88), .24) - sdRB(q - vec2(0., e), vec2(.88), .24));
    float bev = clamp(-d / .2, 0., 1.);
    vec3 n = screenN(normalize(gl + 1e-6), (1. - bev) * 1.3);
    vec3 lb = beamDir();
    float key = max(dot(n, normalize(uKey)), 0.), bm = max(dot(n, lb), 0.);
    vec3 base = vec3(.075, .058, .1);
    vec3 col = base * (uAmb * 1.6 + key * .55) + base * c * bm * 2.;
    col += c * pow(max(dot(reflect(-lb, n), vec3(0., 0., 1.)), 0.), 22.) * .7 * (1. - bev * .6);
    col += vec3(1., .9, .7) * pow(max(dot(reflect(-normalize(uKey), n), vec3(0., 0., 1.)), 0.), 30.) * .2;
    if (vParam >= 0. && abs(q.x) < .7 && abs(q.y) < .7){
      vec2 uv = q / .7 * .5 + .5;
      vec4 g = atlas(vParam, uv);
      vec2 ld = normalize(vec2(-lb.x, lb.y) + vec2(.001));
      float g2 = atlas(vParam, uv + ld * .03).a;
      float lum = g.a > .01 ? dot(g.rgb / g.a, vec3(.3, .59, .11)) : 0.;
      vec3 gold = mix(vec3(.5, .32, .09), vec3(1., .87, .52), .35 + .65 * lum);
      vec3 inlay = gold * (.35 + .9 * length(c) * .58 + key * .3) + vec3(1., .9, .6) * clamp(g.a - g2, 0., 1.) * .8;
      inlay *= 1. - clamp(g2 - g.a, 0., 1.) * .6;
      col = mix(col, inlay, g.a);
    }
    o = vec4(col * m * a, m * a);
  } else if (k == 4 || k == 10){
    vec4 g = glyphLit(vParam, q * .5 + .5, k == 4 ? 1.1 : 0.);
    o = g * a;
  } else if (k == 9){
    float dx = (vPx.x - uClip.x) / uClip.z;
    float lip = uClip.y + uClip.w * sqrt(max(0., 1. - dx * dx));
    float vis = smoothstep(lip + 1., lip - 1., vPx.y) * step(abs(dx), .97);
    vec4 g = glyphLit(vParam, q * .5 + .5, 1.4);
    o = g * a * vis;
  } else if (k == 5){
    float g = exp(-q.y * q.y * 3.) * smoothstep(1., .8, abs(q.x));
    o = vec4(c * g * a, 0.);
  } else if (k == 6){
    float s = exp(-abs(q.x) * 12.) * exp(-q.y * q.y * 150.) + exp(-abs(q.y) * 12.) * exp(-q.x * q.x * 150.);
    s += exp(-dot(q, q) * 45.) * 1.2;
    o = vec4(c * s * a, 0.);
  } else if (k == 7){
    vec2 pa = q - vec2(-.95, 0.), ba = vec2(1.3, 0.);
    float hh = clamp(dot(pa, ba) / dot(ba, ba), 0., 1.);
    float dArm = length(pa - ba * hh) - .19;
    float dHand = length(q - vec2(.62, 0.)) - .26;
    float dF = min(min(length(q - vec2(.9, -.17)) - .09, length(q - vec2(.94, .02)) - .09), length(q - vec2(.86, .2)) - .09);
    float d = min(min(dArm, dHand), dF);
    float aa = fwidth(d);
    float m = 1. - smoothstep(-aa, aa, d);
    if (m <= 0.) discard;
    float edge = smoothstep(-.06, 0., d);
    vec3 col = c * (.45 + .55 * clamp(.5 - q.y, 0., 1.)) * (1. - edge * .55);
    vec3 lb = beamDir(); col += uBeamC * edge * max(lb.x * sign(vAx.x + 1e-4), 0.) * .7;
    o = vec4(col * m * a, m * a);
  } else if (k == 8){
    float d = sdRB(q, vec2(.98), .08);
    float aa = fwidth(d);
    float m = 1. - smoothstep(-aa, aa, d);
    if (m <= 0.) discard;
    float fr = smoothstep(.07, .05, abs(d + .055));
    float lines = 0.;
    for (int i = -1; i <= 1; i += 2){ lines = max(lines, smoothstep(.022, .008, abs(q.x - float(i) / 3.))); lines = max(lines, smoothstep(.022, .008, abs(q.y - float(i) / 3.))); }
    lines *= step(d, -.1);
    float sweep = exp(-pow((q.x + q.y) * .7 - vParam, 2.) * 14.);
    vec3 gold = vec3(1., .8, .42);
    vec3 plate = vec3(.035, .025, .06) * (1. + c * .4);
    vec3 col = mix(plate, gold * (.45 + c * .7 + sweep * .9), max(fr, lines * .75));
    float al = mix(.62, 1., max(fr, lines));
    o = vec4(col * m * a * al, m * a * al);
  } else {
    o = vec4(0.);
  }
}`;

/* ------------------------------------------------------------------ blit and fill */
export const FS_BLIT = `${HEAD}
in vec2 vUv; in vec2 vTex; out vec4 o; uniform sampler2D uTex; uniform float uA;
void main(){ o = texture(uTex, vTex) * uA; }`;
export const FS_FILL = `${HEAD}
in vec2 vUv; out vec4 o; uniform vec4 uColor;
void main(){ o = vec4(uColor.rgb * uColor.a, uColor.a); }`;
