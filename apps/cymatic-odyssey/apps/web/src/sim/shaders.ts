/** WebGL2 shaders for the simulator. Same model as field.ts (the CPU copy is tested; keep the two in step). */
export const VERT = `#version 300 es
in vec2 aPos;
out vec2 vP;
uniform float uZoom;
uniform vec2 uAspect;
void main() {
  vP = aPos * uAspect / uZoom;
  gl_Position = vec4(aPos, 0.0, 1.0);
}`;

export const FRAG = `#version 300 es
precision highp float;
in vec2 vP;
out vec4 outColor;
uniform int uSource;      // 0 bowl modes, 1 N-wave
uniform int uView;        // 0 reflection (camera above, LED ring), 1 projection (caustics on a wall)
uniform int uN;
uniform float uK;
uniform float uPh[12];
uniform int uModes;
uniform float uMN[4];
uniform float uMJp[4];
uniform float uMAmp[4];
uniform float uMPh[4];
uniform sampler2D uProf;  // rows = modes; RGBA = J, J'/j', J''/j'^2 over rho in [0, 1]
uniform float uSteep;     // slope scale × standing-wave factor cos(wt)
uniform float uSteepAbs;  // slope scale (focal distance)
uniform float uKEff;
uniform float uFocus;
uniform float uRingA;
uniform float uRingW;
uniform vec3 uPal0;
uniform vec3 uPal1;
uniform vec3 uPal2;
uniform float uContrast;
uniform float uExposure;
const float TAU = 6.28318530718;
const float PW = 1024.0; // profile texture width (samples over rho in [0, 1])

void addPolar(inout float h, inout vec2 g, inout vec3 H, float A, float R, float Rp, float Rpp, float n, float c, float s, float r, float ct, float st) {
  float hh = R * c, hr = Rp * c, ht = -n * R * s, hrr = Rpp * c, hrt = -n * Rp * s, htt = -n * n * R * c;
  float a = hr / r + htt / (r * r), b = hrt / r - ht / (r * r);
  h += A * hh;
  g += A * vec2(ct * hr - (st / r) * ht, st * hr + (ct / r) * ht);
  H += A * vec3(ct * ct * hrr + st * st * a - 2.0 * st * ct * b,
                st * st * hrr + ct * ct * a + 2.0 * st * ct * b,
                st * ct * (hrr - a) + (ct * ct - st * st) * b);
}

void main() {
  float rr = length(vP);
  if (rr > 1.0) {
    float rim = smoothstep(1.04, 1.0, rr);
    outColor = vec4(vec3(0.031, 0.035, 0.086) + rim * 0.06 * uExposure, 1.0);
    return;
  }
  float h = 0.0; vec2 g = vec2(0.0); vec3 H = vec3(0.0);
  if (uSource == 1) {
    float s = uSteep / (float(uN) * uK);
    for (int j = 0; j < 12; j++) {
      if (j >= uN) break;
      float t = TAU * float(j) / float(uN);
      vec2 d = vec2(cos(t), sin(t));
      float a = uK * dot(vP, d) + uPh[j];
      float c = cos(a), sn = sin(a);
      h += s * c;
      g += -s * uK * sn * d;
      H += -s * uK * uK * c * vec3(d.x * d.x, d.y * d.y, d.x * d.y);
    }
  } else {
    float r = max(rr, 1e-3), th = atan(vP.y, vP.x), ct = cos(th), st = sin(th);
    for (int i = 0; i < 4; i++) {
      if (i >= uModes) break;
      vec4 pr = texture(uProf, vec2((min(r, 1.0) * (PW - 1.0) + 0.5) / PW, (float(i) + 0.5) / 4.0));
      float jp = uMJp[i];
      float A = uSteep * uMAmp[i] / jp;
      float c = cos(uMN[i] * th + uMPh[i]), sn = sin(uMN[i] * th + uMPh[i]);
      addPolar(h, g, H, A, pr.x, pr.y * jp, pr.z * jp * jp, uMN[i], c, sn, r, ct, st);
    }
  }
  vec3 col;
  if (uView == 0) {
    vec3 nrm = normalize(vec3(-g, 1.0));
    vec3 rf = vec3(2.0 * nrm.z * nrm.xy, 2.0 * nrm.z * nrm.z - 1.0);
    float ang = acos(clamp(rf.z, -1.0, 1.0));
    float ring = exp(-pow((ang - uRingA) / uRingW, 2.0));
    float az = fract(atan(rf.y, rf.x) / TAU + 1.0);
    float seg = az * 3.0, t = fract(seg);
    int i = int(floor(seg)) % 3;
    vec3 a = i == 0 ? uPal0 : i == 1 ? uPal1 : uPal2;
    vec3 b = i == 0 ? uPal1 : i == 1 ? uPal2 : uPal0;
    vec3 rc = mix(a, b, t * t * (3.0 - 2.0 * t));
    col = vec3(0.015, 0.02, 0.035) + rc * ring;
  } else {
    float D = uFocus / max(1e-6, uSteepAbs * uKEff);
    float det = (1.0 + D * H.x) * (1.0 + D * H.y) - D * D * H.z * H.z;
    float I = 1.0 / max(abs(det), 0.06);
    float v = (I * I) / (I * I + 6.0);
    float core = max(0.0, v - 0.65) * 0.8;
    vec3 tint = mix(uPal0, uPal1, clamp(0.5 + h * 4.0, 0.0, 1.0));
    col = tint * v * 1.35 + vec3(core);
  }
  col = (vec3(0.2) + (col - vec3(0.2)) * uContrast) * uExposure;
  outColor = vec4(min(col, vec3(1.0)), 1.0);
}`;
