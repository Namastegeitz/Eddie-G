#!/usr/bin/env node
/* Header image for the Google Play developer page (Eddie G): a phoenix of fire flying out
   through space, a nebula and galaxies in the distance.
   Google's spec: 4096 x 2304, JPG or 24-bit PNG, no alpha. Drawn at that size (no upscaling):
     - the sky (nebula, stars, spiral galaxies) by the game's own Deep Field engine,
     - the phoenix, its glow and embers with Canvas 2D.
   No text: Google crops the header differently on phones and computers, so the bird sits in
   the middle. No photos, no third-party art.

   PW_CHROMIUM=/opt/pw-browsers/chromium node tools/dev-phoenix.mjs [outDir]
   (default outDir: ../store-launch/developer-profile/neutron-phoenix)
     developer-header-4096x2304.png        lossless, 24-bit (sharpest; upload this one)
     developer-header-4096x2304.jpg        high quality JPG, much smaller
     developer-header-4096x2304-1mb.jpg    the same under 1 MB, in case Play asks for a smaller file
     header-preview.jpg                    1600 px wide, to look at on a phone */
import { mkdirSync, writeFileSync } from 'node:fs';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createServer } from 'vite';
import { chromium } from 'playwright';
import sharp from 'sharp';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const out = resolve(process.argv[2] || join(root, '..', 'store-launch', 'developer-profile', 'neutron-phoenix'));
mkdirSync(out, { recursive: true });
const W = 4096, H = 2304;

// ---------- 1. the sky, from the game's engine ----------
// The engine draws one spiral galaxy per sky. Same seed, galaxy moved: the only change is the
// galaxy, so each extra render adds its galaxy (what got brighter) onto the first.
const HIDE = { x: 0, y: 0, r: 0 };
const SKY = { seed: 'p2', sector: 2, mix: 1 };
const GALAXIES = [
  { x: 0.86, y: 0.74, size: 0.15, tilt: 0.45, angle: -0.5, dir: 1 },
  { x: 0.91, y: 0.17, size: 0.075, tilt: 0.5, angle: 0.45, dir: -1 },
  { x: 0.12, y: 0.87, size: 0.06, tilt: 0.36, angle: -0.25, dir: 1 },
  { x: 0.34, y: 0.09, size: 0.045, tilt: 0.62, angle: 1.0, dir: 1 },
  { x: 0.7, y: 0.94, size: 0.035, tilt: 0.3, angle: 0.2, dir: -1 },
];
const server = await createServer({ root, server: { port: 5194, strictPort: true, host: '127.0.0.1' }, logLevel: 'error' });
await server.listen();
const browser = await chromium.launch({ executablePath: process.env.PW_CHROMIUM || undefined, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
let sky;
try {
  const layers = [];
  for (const swirl of GALAXIES) {
    const cast = { giant: HIDE, moon: HIDE, extra: false, swirl };
    const page = await browser.newPage({ viewport: { width: W / 2, height: H / 2 }, deviceScaleFactor: 2 });
    const errors = [];
    page.on('pageerror', (e) => errors.push(e.message));
    await page.goto(`http://127.0.0.1:5194/tools/preview/deepfield.html?still=1&rm=1&tier=ultra&preset=plate&seed=${SKY.seed}&sector=${SKY.sector}&mix=${SKY.mix}&cast=${encodeURIComponent(JSON.stringify(cast))}`);
    await page.waitForFunction(() => window.__df && window.__df.state().atlasReady, null, { timeout: 120000 });
    const state = await page.evaluate(() => { window.__df.step(0.5); return window.__df.state(); });
    if (state.kind !== 'webgl2' || errors.length) throw new Error(`sky: ${state.kind} ${errors.join('; ')}`);
    layers.push(await sharp(await page.screenshot({ type: 'png' })).removeAlpha().raw().toBuffer());
    await page.close();
  }
  const base = layers[0], acc = Buffer.from(base);
  for (const layer of layers.slice(1)) {
    for (let i = 0; i < acc.length; i++) { const d = layer[i] - base[i]; if (d > 2) acc[i] = Math.min(255, acc[i] + d); }
  }
  sky = await sharp(acc, { raw: { width: W, height: H, channels: 3 } }).png().toBuffer();
} finally {
  await server.close();
}

// ---------- 2. the phoenix and its glow (runs in the page) ----------
function paint(cfg, skyImg) {
  const { W, H } = cfg;
  const TAU = Math.PI * 2;
  let seed = cfg.seed;
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  const rr = (a, b) => a + rnd() * (b - a);
  const lerp = (a, b, t) => a + (b - a) * t;
  const canvas = (w = W, h = H) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; };
  const rgba = (c, a) => `rgba(${c[0]},${c[1]},${c[2]},${Math.max(0, Math.min(1, a)).toFixed(4)})`;
  const mixc = (p, q, t) => [Math.round(lerp(p[0], q[0], t)), Math.round(lerp(p[1], q[1], t)), Math.round(lerp(p[2], q[2], t))];
  // Fire, from the hot root of a feather to its tip.
  const FIRE = [[0, [255, 250, 228]], [0.18, [255, 222, 120]], [0.42, [255, 160, 50]], [0.66, [255, 92, 36]], [0.86, [236, 46, 58]], [1, [196, 28, 96]]];
  const fire = (t) => {
    t = Math.max(0, Math.min(1, t));
    for (let i = 1; i < FIRE.length; i++) if (t <= FIRE[i][0]) { const [a, ca] = FIRE[i - 1], [b, cb] = FIRE[i]; return mixc(ca, cb, (t - a) / (b - a)); }
    return FIRE[FIRE.length - 1][1];
  };
  const halo = (x, cx, cy, r, c, a) => {
    const g = x.createRadialGradient(cx, cy, 0, cx, cy, r);
    [[0, 1], [0.1, 0.6], [0.25, 0.3], [0.45, 0.12], [0.7, 0.035], [1, 0]].forEach(([o, m]) => g.addColorStop(o, rgba(c, a * m)));
    x.fillStyle = g; x.beginPath(); x.arc(cx, cy, r, 0, TAU); x.fill();
  };

  const main = canvas();
  const m = main.getContext('2d');
  m.drawImage(skyImg, 0, 0, W, H);

  // A little more depth behind the bird so the fire reads.
  const { bx, by, S, rot } = cfg.bird;
  const v = m.createRadialGradient(bx, by - 250, 200, bx, by - 250, 1700);
  v.addColorStop(0, 'rgba(6,2,16,0.45)'); v.addColorStop(1, 'rgba(6,2,16,0)');
  m.fillStyle = v; m.fillRect(0, 0, W, H);

  // ---------- the phoenix, drawn into its own layer ----------
  const P = canvas();
  const p = P.getContext('2d');
  const F = canvas();
  const q = F.getContext('2d'); // soft layer: flames and glowing ribbons, blurred onto P
  for (const c of [p, q]) {
    c.translate(bx, by); c.rotate(rot); c.scale(S, S);
    c.globalCompositeOperation = 'lighter';
    c.lineCap = 'round'; c.lineJoin = 'round';
  }
  const tips = [];

  /** A feather: quadratic spine from (x0, y0) along angle a, length len, half-width w,
      bend b (share of len, sideways), heat h0 at the root to h1 at the tip (0 hot, 1 cool). */
  function feather(x0, y0, a, len, w, b, h0, h1, alpha, opt = {}) {
    const dx = Math.cos(a), dy = Math.sin(a), nx = -dy, ny = dx;
    const cx = x0 + dx * len * 0.5 + nx * b * len, cy = y0 + dy * len * 0.5 + ny * b * len;
    const tx = x0 + dx * len, ty = y0 + dy * len;
    const N = Math.max(16, Math.round(len / 10));
    const sp = [];
    for (let i = 0; i <= N; i++) {
      const s = i / N, u = 1 - s;
      const px = u * u * x0 + 2 * u * s * cx + s * s * tx, py = u * u * y0 + 2 * u * s * cy + s * s * ty;
      let gx = 2 * u * (cx - x0) + 2 * s * (tx - cx), gy = 2 * u * (cy - y0) + 2 * s * (ty - cy);
      const gl = Math.hypot(gx, gy) || 1; gx /= gl; gy /= gl;
      const sm = (a0, a1, v) => { const q = Math.max(0, Math.min(1, (v - a0) / (a1 - a0))); return q * q * (3 - 2 * q); };
      const prof = opt.plume ? (0.12 + 0.88 * sm(0.0, 0.72, s)) * Math.pow(1 - sm(0.7, 1, s), 0.9) * Math.min(1, s * 14)
        : Math.pow(Math.sin(Math.PI * Math.pow(s, 0.72)), 0.85);
      sp.push({ x: px, y: py, nx: -gy, ny: gx, w: w * prof, s });
    }
    // Vane.
    const grad = p.createLinearGradient(x0, y0, tx, ty);
    for (let k = 0; k <= 6; k++) { const t = k / 6; grad.addColorStop(t, rgba(fire(lerp(h0, h1, t)), alpha * (t > 0.7 ? Math.pow((1 - t) / 0.3, 1.4) : 1))); }
    p.fillStyle = grad;
    p.beginPath();
    sp.forEach((q, i) => (i ? p.lineTo(q.x + q.nx * q.w, q.y + q.ny * q.w) : p.moveTo(q.x, q.y)));
    for (let i = sp.length - 1; i >= 0; i--) { const q = sp[i]; p.lineTo(q.x - q.nx * q.w * 0.82, q.y - q.ny * q.w * 0.82); }
    p.closePath(); p.fill();
    // Barbs: fine lines from the shaft out to the edge, swept toward the tip, a little uneven.
    const at = (f) => { const i = Math.max(0, Math.min(sp.length - 1, f)), i0 = Math.floor(i), i1 = Math.min(sp.length - 1, i0 + 1), k = i - i0, A = sp[i0], Bq = sp[i1];
      return { x: lerp(A.x, Bq.x, k), y: lerp(A.y, Bq.y, k), nx: lerp(A.nx, Bq.nx, k), ny: lerp(A.ny, Bq.ny, k), w: lerp(A.w, Bq.w, k) }; };
    const bands = 4, paths = Array.from({ length: bands }, () => new Path2D());
    const per = opt.plume ? 3 : 2;
    for (let i = 1; i < sp.length - 1; i++) {
      const path = paths[Math.min(bands - 1, Math.floor((i / sp.length) * bands))];
      for (const side of [1, -0.82]) {
        for (let k = 0; k < per; k++) {
          if (rnd() < 0.22) continue;
          const f0 = i + k / per + rr(-0.15, 0.15);
          const q0 = at(f0), q1 = at(f0 + rr(1.6, 3.4));
          const wv = q0.w * side * rr(0.82, 1.0);
          path.moveTo(q0.x, q0.y);
          path.quadraticCurveTo(q0.x + q0.nx * wv * 0.5, q0.y + q0.ny * wv * 0.5, q1.x + q0.nx * wv, q1.y + q0.ny * wv);
        }
      }
    }
    paths.forEach((path, band) => {
      const t = (band + 0.5) / bands;
      p.strokeStyle = rgba(mixc(fire(lerp(h0, h1, t)), [255, 255, 255], 0.3), alpha * 0.5 * (1 - t * 0.45));
      p.lineWidth = opt.barb || 1.1;
      p.stroke(path);
    });
    // Bright edge on the outer side and the shaft.
    p.beginPath();
    sp.forEach((q, i) => (i ? p.lineTo(q.x + q.nx * q.w, q.y + q.ny * q.w) : p.moveTo(q.x, q.y)));
    const eg = p.createLinearGradient(x0, y0, tx, ty);
    eg.addColorStop(0, rgba([255, 244, 214], alpha * 0.9)); eg.addColorStop(0.7, rgba(fire(lerp(h0, h1, 0.7)), alpha * 0.6)); eg.addColorStop(1, rgba(fire(h1), 0));
    p.strokeStyle = eg; p.lineWidth = opt.edge || 2.2; p.stroke();
    p.beginPath();
    sp.forEach((q, i) => (i ? p.lineTo(q.x, q.y) : p.moveTo(q.x, q.y)));
    const sg = p.createLinearGradient(x0, y0, tx, ty);
    sg.addColorStop(0, rgba([255, 252, 236], alpha * 1.4)); sg.addColorStop(0.85, rgba(fire(lerp(h0, h1, 0.6)), alpha * 0.8)); sg.addColorStop(1, rgba(fire(h1), 0));
    p.strokeStyle = sg; p.lineWidth = opt.shaft || 3; p.stroke();
    // Soft tongues of flame carrying on from the tip.
    const flames = opt.flames ?? 2;
    for (let k = 0; k < flames; k++) {
      let fa = a + rr(-0.16, 0.16), fx = tx - dx * len * 0.06, fy = ty - dy * len * 0.06;
      const fl = len * rr(0.3, 0.6), steps = 18, ph = rr(0, TAU), wob = rr(0.6, 1.4), fw = w * rr(0.14, 0.28);
      const pts = [];
      for (let i = 0; i <= steps; i++) {
        const t = i / steps;
        pts.push({ x: fx, y: fy, a: fa, t });
        fa += Math.sin(ph + t * wob * Math.PI) * 0.05;
        fx += Math.cos(fa) * fl / steps; fy += Math.sin(fa) * fl / steps;
      }
      const g2 = q.createLinearGradient(pts[0].x, pts[0].y, pts[steps].x, pts[steps].y);
      g2.addColorStop(0, rgba(fire(Math.min(0.6, h1 - 0.3)), alpha * 0.75)); g2.addColorStop(0.5, rgba(fire(0.72), alpha * 0.4)); g2.addColorStop(1, rgba(fire(0.86), 0));
      q.fillStyle = g2;
      q.beginPath();
      const prof = (t) => fw * Math.pow(Math.sin(Math.PI * Math.pow(t, 0.55)), 1.1);
      pts.forEach((pt, i) => { const ww = prof(pt.t); const ox = -Math.sin(pt.a) * ww, oy = Math.cos(pt.a) * ww; i ? q.lineTo(pt.x + ox, pt.y + oy) : q.moveTo(pt.x + ox, pt.y + oy); });
      for (let i = pts.length - 1; i >= 0; i--) { const pt = pts[i]; const ww = prof(pt.t); q.lineTo(pt.x + Math.sin(pt.a) * ww, pt.y - Math.cos(pt.a) * ww); }
      q.closePath(); q.fill();
    }
    tips.push({ x: tx, y: ty, a, len });
  }

  const bez = (P0, P1, P2, P3, t) => { const u = 1 - t; return [u * u * u * P0[0] + 3 * u * u * t * P1[0] + 3 * u * t * t * P2[0] + t * t * t * P3[0], u * u * u * P0[1] + 3 * u * u * t * P1[1] + 3 * u * t * t * P2[1] + t * t * t * P3[1]]; };

  /** A wing from its leading edge (cubic), mirrored by side (-1 left, +1 right). */
  function wing(edge, side, k) {
    const ang = (deg) => (side < 0 ? Math.PI - (deg * Math.PI) / 180 : (deg * Math.PI) / 180);
    // Rows from the back (long, cooler) to the front (short, hot).
    const rows = [
      { n: 13, u: [0.5, 1.02], deg: [62, -14], len: [600, 900], w: [44, 50], b: [0.05, -0.04], h: [0.22, 1], a: 0.22, inset: 18 },
      { n: 18, u: [0.04, 0.62], deg: [86, 58], len: [430, 600], w: [40, 46], b: [0.03, 0.05], h: [0.2, 0.98], a: 0.2, inset: 22 },
      { n: 16, u: [0.42, 0.95], deg: [55, 2], len: [330, 430], w: [34, 38], b: [0.04, -0.02], h: [0.12, 0.88], a: 0.22, inset: 50 },
      { n: 22, u: [0.02, 0.8], deg: [88, 40], len: [210, 280], w: [30, 30], b: [0.03, 0.03], h: [0.08, 0.78], a: 0.2, inset: 40 },
      { n: 26, u: [0.02, 0.92], deg: [95, 30], len: [110, 150], w: [24, 22], b: [0.02, 0.02], h: [0.05, 0.62], a: 0.2, inset: 26 },
    ];
    for (const r of rows) {
      for (let i = 0; i < r.n; i++) {
        const t = r.n === 1 ? 0 : i / (r.n - 1);
        const u = lerp(r.u[0], r.u[1], t);
        let [x0, y0] = bez(...edge, Math.min(1, u));
        const d = lerp(r.deg[0], r.deg[1], Math.pow(t, 0.9)) + rr(-2.5, 2.5);
        if (r.inset) { const ia = ang(d), di = rr(r.inset * 0.3, r.inset); x0 += Math.cos(ia) * di; y0 += Math.sin(ia) * di; }
        feather(x0, y0, ang(d), lerp(r.len[0], r.len[1], Math.pow(t, 1.2)) * k * rr(0.95, 1.05), lerp(r.w[0], r.w[1], t) * k, lerp(r.b[0], r.b[1], t) * -side, r.h[0], r.h[1], r.a);
      }
    }
    // The leading edge burns brightest: a warm glow laid over the feather roots (not a line above them).
    const dy = 30 * k;
    q.beginPath();
    q.moveTo(edge[0][0], edge[0][1] + dy); q.bezierCurveTo(edge[1][0], edge[1][1] + dy, edge[2][0], edge[2][1] + dy, edge[3][0], edge[3][1] + dy);
    for (const [lw, c, a] of [[70, 0.3, 0.07], [30, 0.2, 0.1]]) { q.strokeStyle = rgba(fire(c), a); q.lineWidth = lw * k; q.stroke(); }
  }

  const B = cfg.shape;
  // Tail: long streamers of fire, each a bundle of fine strands over a soft glowing ribbon.
  const sm = (a0, a1, v) => { const k = Math.max(0, Math.min(1, (v - a0) / (a1 - a0))); return k * k * (3 - 2 * k); };
  B.tail.forEach((t) => {
    const pts = [];
    let [x, y] = B.tailRoot, aa = (t.deg * Math.PI) / 180;
    t.segs.forEach((sg) => {
      const steps = Math.round(sg.len / 6);
      for (let k = 0; k < steps; k++) {
        const u = k / steps;
        const head = aa + sg.turn * u + Math.sin(Math.PI * u) * sg.bend * 2.2;
        pts.push({ x, y, a: head });
        x += Math.cos(head) * 6; y += Math.sin(head) * 6;
      }
      aa += sg.turn;
    });
    const N = pts.length;
    const width = (s) => t.w * (0.12 + 0.88 * sm(0.15, 0.82, s)) * (1 - 0.75 * sm(0.86, 1, s));
    // Soft ribbon.
    for (let i = 1; i < N; i++) {
      const s = i / N, A = pts[i - 1], Bp = pts[i];
      q.strokeStyle = rgba(fire(lerp(0.2, 0.95, s)), 0.13 * (1 - Math.pow(s, 4)));
      q.lineWidth = width(s) * 1.7;
      q.beginPath(); q.moveTo(A.x, A.y); q.lineTo(Bp.x, Bp.y); q.stroke();
    }
    // Strands.
    const strands = 9;
    for (let k = 0; k < strands; k++) {
      const o = (k / (strands - 1)) * 2 - 1, ph = rr(0, TAU), fr = rr(4, 9), endAt = rr(0.86, 1);
      for (let i = 4; i < N * endAt; i += 3) {
        const s = i / N, A = pts[i - 3], Bp = pts[i];
        const off = (si, P_) => { const ww = width(si) * (o * 0.85 + Math.sin(ph + si * fr) * 0.12); return [P_.x - Math.sin(P_.a) * ww, P_.y + Math.cos(P_.a) * ww]; };
        const [ax, ay] = off((i - 3) / N, A), [bx2, by2] = off(s, Bp);
        p.strokeStyle = rgba(fire(lerp(0.12, 0.92, s)), lerp(0.34, 0.16, s) * (1 - sm(0.8, endAt, s)) * (1 - Math.abs(o) * 0.35));
        p.lineWidth = lerp(3.2, 1.3, s);
        p.beginPath(); p.moveTo(ax, ay); p.lineTo(bx2, by2); p.stroke();
      }
    }
    // Flames off the end and embers along the way.
    const E = pts[N - 1];
    for (let k = 0; k < 5; k++) {
      let fa = E.a + rr(-0.35, 0.35), fx = E.x, fy = E.y;
      const fl = rr(220, 440), fw = width(0.92) * rr(0.14, 0.28), steps = 16, ph = rr(0, TAU);
      const fp = [];
      for (let i = 0; i <= steps; i++) { const tt = i / steps; fp.push({ x: fx, y: fy, a: fa, t: tt }); fa += Math.sin(ph + tt * 3) * 0.06; fx += Math.cos(fa) * fl / steps; fy += Math.sin(fa) * fl / steps; }
      const g3 = q.createLinearGradient(fp[0].x, fp[0].y, fp[steps].x, fp[steps].y);
      g3.addColorStop(0, rgba(fire(0.62), 0.42)); g3.addColorStop(1, rgba(fire(0.9), 0));
      q.fillStyle = g3; q.beginPath();
      const pr = (tt) => fw * Math.pow(Math.sin(Math.PI * Math.pow(tt, 0.5)), 1.1);
      fp.forEach((pt, i) => { const ww = pr(pt.t); i ? q.lineTo(pt.x - Math.sin(pt.a) * ww, pt.y + Math.cos(pt.a) * ww) : q.moveTo(pt.x - Math.sin(pt.a) * ww, pt.y + Math.cos(pt.a) * ww); });
      for (let i = fp.length - 1; i >= 0; i--) { const pt = fp[i]; const ww = pr(pt.t); q.lineTo(pt.x + Math.sin(pt.a) * ww, pt.y - Math.cos(pt.a) * ww); }
      q.closePath(); q.fill();
    }
    for (let i = Math.round(N * 0.3); i < N; i += 14) tips.push({ x: pts[i].x, y: pts[i].y, a: pts[i].a, len: 200 });
  });
  wing(B.wingR, 1, 0.92);
  wing(B.wingL, -1, 1);
  // Body, neck and head: one glowing form, feathered over.
  const [hx, hy] = B.head;
  const form = new Path2D();
  form.moveTo(-40, 300);
  form.bezierCurveTo(-160, 200, -150, -40, -70, -170);
  form.bezierCurveTo(-20, -250, 40, -330, 70, -430);
  form.bezierCurveTo(85, -500, 100, -600, hx - 20, hy - 70);
  form.bezierCurveTo(hx + 30, hy - 92, hx + 92, hy - 70, hx + 110, hy - 34);
  form.bezierCurveTo(hx + 96, hy + 4, hx + 60, hy + 34, hx + 10, hy + 48);
  form.bezierCurveTo(150, -440, 150, -330, 120, -220);
  form.bezierCurveTo(120, -60, 80, 160, -40, 300);
  form.closePath();
  const fg = p.createLinearGradient(-60, 300, hx, hy);
  fg.addColorStop(0, 'rgba(255,110,40,0.12)'); fg.addColorStop(0.35, 'rgba(255,180,90,0.3)'); fg.addColorStop(0.7, 'rgba(255,210,130,0.34)'); fg.addColorStop(1, 'rgba(255,220,150,0.4)');
  p.fillStyle = fg; p.fill(form);
  halo(p, 0, -60, 330, [255, 160, 70], 0.26);
  halo(p, 30, -150, 160, [255, 236, 200], 0.36);
  for (let i = 0; i < 70; i++) {
    const t = i / 69;
    const y = lerp(-200, 260, t) + rr(-12, 12), x = lerp(30, -40, t) + rr(-70, 70) * Math.sin(Math.PI * Math.min(1, t * 1.15));
    feather(x, y, (lerp(96, 106, rnd()) * Math.PI) / 180 + rr(-0.25, 0.25), rr(110, 170), rr(24, 32), rr(-0.04, 0.04), lerp(0.04, 0.3, t), lerp(0.55, 0.85, t), 0.22, { flames: t > 0.6 ? 1 : 0 });
  }
  const neck = [[50, -240], [80, -340], [100, -450], [hx - 30, hy + 20]];
  for (let i = 0; i < 40; i++) {
    const t = i / 39;
    const [x, y] = bez(...neck, t);
    const wv = lerp(70, 40, t);
    feather(x + rr(-wv, wv) * 0.6, y, ((104 + t * 26) * Math.PI) / 180 + rr(-0.18, 0.18), rr(80, 130) * (1 - t * 0.35), rr(20, 26) * (1 - t * 0.3), 0.03, 0.1, 0.66, 0.18, { flames: 0 });
  }
  // Plumes swept back from the head, and the crest.
  for (const c of B.cheek) feather(hx - 10 + c.dx, hy + c.dy, (c.deg * Math.PI) / 180, c.len, c.w, c.bend, 0.08, 1, 0.34, { flames: 1, barb: 1 });
  for (const c of B.crest) feather(hx - 30, hy - 60, (c.deg * Math.PI) / 180, c.len, c.w, c.bend, 0.05, 1, 0.38, { flames: 2, barb: 1 });
  halo(p, hx + 20, hy - 10, 220, [255, 170, 90], 0.16);
  // Head: a sleek raptor's head with a hooked beak and a burning eye.
  const head = new Path2D();
  head.moveTo(hx - 70, hy + 30);
  head.bezierCurveTo(hx - 80, hy - 40, hx - 10, hy - 88, hx + 60, hy - 74);
  head.bezierCurveTo(hx + 100, hy - 66, hx + 118, hy - 44, hx + 120, hy - 26);
  head.bezierCurveTo(hx + 90, hy + 6, hx + 40, hy + 40, hx - 70, hy + 30);
  p.globalCompositeOperation = 'source-over';
  const hg = p.createRadialGradient(hx + 30, hy - 56, 6, hx + 10, hy - 20, 150);
  hg.addColorStop(0, 'rgba(255,236,170,0.97)'); hg.addColorStop(0.45, 'rgba(255,176,64,0.95)'); hg.addColorStop(1, 'rgba(226,84,30,0.9)');
  p.fillStyle = hg; p.fill(head);
  // Feather lines on the head, swept back.
  p.save(); p.clip(head);
  for (let i = 0; i < 26; i++) {
    const yy = hy - 80 + i * 5.2;
    p.strokeStyle = `rgba(255,${200 + (i % 3) * 18},${120 + (i % 4) * 20},0.35)`; p.lineWidth = 1.6;
    p.beginPath(); p.moveTo(hx + 110, yy - 10); p.quadraticCurveTo(hx + 20, yy + 6, hx - 90, yy + 22); p.stroke();
  }
  p.restore();
  p.strokeStyle = 'rgba(255,236,190,0.5)'; p.lineWidth = 2.5; p.stroke(head);
  // Beak.
  const beak = new Path2D();
  beak.moveTo(hx + 104, hy - 50);
  beak.bezierCurveTo(hx + 160, hy - 66, hx + 228, hy - 52, hx + 250, hy - 14);
  beak.bezierCurveTo(hx + 254, hy - 2, hx + 246, hy + 10, hx + 236, hy + 14);
  beak.bezierCurveTo(hx + 232, hy - 6, hx + 210, hy - 18, hx + 180, hy - 16);
  beak.bezierCurveTo(hx + 150, hy - 12, hx + 124, hy - 4, hx + 108, hy - 8);
  beak.closePath();
  const kg = p.createLinearGradient(hx + 104, hy - 50, hx + 250, hy + 10);
  kg.addColorStop(0, 'rgba(255,240,196,1)'); kg.addColorStop(0.6, 'rgba(255,196,84,1)'); kg.addColorStop(1, 'rgba(232,110,36,1)');
  p.fillStyle = kg; p.fill(beak);
  p.strokeStyle = 'rgba(255,250,230,0.9)'; p.lineWidth = 2; p.stroke(beak);
  p.globalCompositeOperation = 'lighter';
  // Eye: almond of white-blue fire with a flame line trailing back.
  const ex = hx + 44, ey = hy - 40;
  halo(p, ex, ey, 70, [110, 220, 255], 0.75);
  p.fillStyle = 'rgba(235,252,255,1)';
  p.beginPath(); p.moveTo(ex - 26, ey + 6); p.quadraticCurveTo(ex, ey - 16, ex + 26, ey - 2); p.quadraticCurveTo(ex, ey + 14, ex - 26, ey + 6); p.fill();
  halo(p, ex + 2, ey - 2, 16, [255, 255, 255], 1);
  const ln = p.createLinearGradient(ex - 26, ey + 6, ex - 140, ey + 36);
  ln.addColorStop(0, 'rgba(255,230,170,0.9)'); ln.addColorStop(1, 'rgba(255,120,60,0)');
  p.strokeStyle = ln; p.lineWidth = 5;
  p.beginPath(); p.moveTo(ex - 24, ey + 6); p.quadraticCurveTo(ex - 80, ey + 12, ex - 140, ey + 40); p.stroke();
  p.globalCompositeOperation = 'lighter';

  // Embers shed by the feathers, drifting back along the flight.
  const drift = [Math.cos(cfg.driftAng), Math.sin(cfg.driftAng)];
  for (let i = 0; i < cfg.embers; i++) {
    const tp = tips[Math.floor(rnd() * tips.length)];
    const d = Math.pow(rnd(), 1.8) * 900;
    const x = tp.x + drift[0] * d + rr(-60, 60) + Math.sin(d / 90 + i) * 40, y = tp.y + drift[1] * d + rr(-60, 60);
    const f = d / 900, r = lerp(5.5, 1.2, f) * rr(0.5, 1.2);
    const c = fire(lerp(0.15, 0.95, f + rr(-0.1, 0.1)));
    halo(p, x, y, r * 5, c, 0.5 * (1 - f * 0.6));
    p.fillStyle = rgba(mixc(c, [255, 255, 255], 0.5), 0.9 * (1 - f * 0.5));
    p.beginPath(); p.arc(x, y, r * 0.6, 0, TAU); p.fill();
  }
  p.setTransform(1, 0, 0, 1, 0, 0);

  // The path it came along: a faint stream of fire from the lower left.
  const trail = cfg.trail;
  for (let i = 0; i < 1400; i++) {
    const t = Math.pow(rnd(), 0.7);
    const [x, y] = bez(...trail, t);
    const spread = lerp(260, 30, t);
    const px = x + rr(-1, 1) * spread, py = y + rr(-1, 1) * spread;
    const c = fire(lerp(0.95, 0.35, t));
    halo(p, px, py, lerp(10, 30, t), c, lerp(0.08, 0.3, t));
    p.fillStyle = rgba(c, lerp(0.3, 0.9, t)); p.beginPath(); p.arc(px, py, lerp(1, 3, t), 0, TAU); p.fill();
  }

  // Soft layer onto the bird.
  p.setTransform(1, 0, 0, 1, 0, 0);
  p.globalCompositeOperation = 'lighter';
  p.filter = 'blur(4px)'; p.globalAlpha = 0.85; p.drawImage(F, 0, 0);
  p.filter = 'blur(1px)'; p.globalAlpha = 0.35; p.drawImage(F, 0, 0);
  p.filter = 'none'; p.globalAlpha = 1;

  // ---------- light: the bird lights the gas around it, then glows ----------
  m.globalCompositeOperation = 'lighter';
  halo(m, bx, by - 300, 1900, [255, 120, 60], 0.2);
  halo(m, bx, by - 200, 800, [255, 190, 110], 0.22);
  for (const [blur, a] of [[120, 0.3], [40, 0.34], [12, 0.28]]) {
    m.filter = `blur(${blur}px)`; m.globalAlpha = a; m.drawImage(P, 0, 0);
  }
  m.filter = 'none'; m.globalAlpha = 1;
  m.drawImage(P, 0, 0);
  m.globalCompositeOperation = 'source-over';

  // Crisp details over the glow, so the face reads: eye, the line behind it, the beak's edge.
  {
    const [hx, hy] = B.head, ex = hx + 44, ey = hy - 40;
    m.save();
    m.translate(bx, by); m.rotate(rot); m.scale(S, S);
    m.lineCap = 'round';
    const almond = (k) => { m.beginPath(); m.moveTo(ex - 32 * k, ey + 7 * k); m.quadraticCurveTo(ex, ey - 22 * k, ex + 32 * k, ey - 3 * k); m.quadraticCurveTo(ex, ey + 18 * k, ex - 32 * k, ey + 7 * k); };
    const liner = m.createLinearGradient(ex - 30, ey + 8, ex - 170, ey + 50);
    liner.addColorStop(0, 'rgba(206,62,18,0.95)'); liner.addColorStop(1, 'rgba(206,62,18,0)');
    m.strokeStyle = liner; m.lineWidth = 9;
    m.beginPath(); m.moveTo(ex - 26, ey + 8); m.quadraticCurveTo(ex - 90, ey + 16, ex - 170, ey + 50); m.stroke();
    almond(1.3); m.fillStyle = 'rgba(200,58,16,0.95)'; m.fill();
    almond(1); const eg2 = m.createRadialGradient(ex + 4, ey - 4, 2, ex, ey, 30);
    eg2.addColorStop(0, '#ffffff'); eg2.addColorStop(0.5, '#bff4ff'); eg2.addColorStop(1, '#4fd2ff'); m.fillStyle = eg2; m.fill();
    m.fillStyle = 'rgba(120,20,8,0.9)'; m.beginPath(); m.ellipse(ex + 6, ey - 3, 5, 11, 0.1, 0, TAU); m.fill();
    m.fillStyle = '#ffffff'; m.beginPath(); m.arc(ex + 12, ey - 9, 3.5, 0, TAU); m.fill();
    m.strokeStyle = 'rgba(206,84,24,0.85)'; m.lineWidth = 3.5;
    m.beginPath(); m.moveTo(hx + 112, hy - 6); m.quadraticCurveTo(hx + 180, hy - 18, hx + 236, hy + 10); m.stroke();
    m.fillStyle = 'rgba(206,84,24,0.8)'; m.beginPath(); m.ellipse(hx + 140, hy - 34, 7, 3.5, -0.2, 0, TAU); m.fill();
    m.strokeStyle = 'rgba(232,110,40,0.45)'; m.lineWidth = 3;
    for (let i = 0; i < 4; i++) { m.beginPath(); m.moveTo(hx + 70 - i * 26, hy - 66 + i * 8); m.quadraticCurveTo(hx + 20 - i * 26, hy - 50 + i * 12, hx - 40 - i * 22, hy - 30 + i * 18); m.stroke(); }
    m.restore();
  }
  return main.toDataURL('image/png');
}

const cfg = {
  W, H, seed: 1859,
  bird: { bx: 2060, by: 1330, S: 0.86, rot: 0.2 },
  driftAng: 2.1, embers: 2600,
  trail: [[-200, 2500], [300, 2300], [1000, 1900], [1880, 1500]],
  shape: {
    tailRoot: [-30, 250],
    tail: [
      { deg: 118, w: 70, segs: [{ len: 420, bend: 0.06, turn: 0.35 }, { len: 420, bend: -0.05, turn: -0.3 }, { len: 520, bend: 0.04, turn: 0 }] },
      { deg: 104, w: 64, segs: [{ len: 460, bend: 0.05, turn: 0.28 }, { len: 400, bend: -0.06, turn: -0.4 }, { len: 460, bend: 0.05, turn: 0 }] },
      { deg: 132, w: 66, segs: [{ len: 380, bend: 0.06, turn: 0.3 }, { len: 420, bend: -0.04, turn: -0.25 }, { len: 480, bend: 0.03, turn: 0 }] },
      { deg: 95, w: 56, segs: [{ len: 420, bend: 0.03, turn: 0.4 }, { len: 360, bend: -0.06, turn: -0.35 }, { len: 400, bend: 0.06, turn: 0 }] },
      { deg: 145, w: 58, segs: [{ len: 360, bend: 0.05, turn: 0.22 }, { len: 360, bend: -0.04, turn: -0.2 }, { len: 420, bend: 0.03, turn: 0 }] },
      { deg: 112, w: 48, segs: [{ len: 300, bend: -0.05, turn: 0.5 }, { len: 300, bend: 0.06, turn: -0.2 }, { len: 360, bend: -0.04, turn: 0 }] },
      { deg: 126, w: 46, segs: [{ len: 320, bend: 0.06, turn: 0.1 }, { len: 280, bend: -0.06, turn: 0.3 }, { len: 340, bend: 0.04, turn: 0 }] },
      { deg: 100, w: 26, segs: [{ len: 520, bend: 0.04, turn: 0.42 }, { len: 520, bend: -0.05, turn: -0.35 }, { len: 600, bend: 0.05, turn: 0 }] },
      { deg: 138, w: 24, segs: [{ len: 480, bend: 0.05, turn: 0.3 }, { len: 500, bend: -0.05, turn: -0.3 }, { len: 560, bend: 0.04, turn: 0 }] },
      { deg: 122, w: 22, segs: [{ len: 560, bend: -0.04, turn: 0.25 }, { len: 520, bend: 0.05, turn: -0.4 }, { len: 520, bend: -0.04, turn: 0 }] },
    ],
    wingL: [[-70, -170], [-330, -260], [-640, -560], [-1050, -800]],
    wingR: [[110, -190], [360, -300], [640, -600], [1000, -860]],
    head: [160, -580],
    cheek: [
      { dx: -40, dy: 10, deg: 168, len: 260, w: 20, bend: -0.1 },
      { dx: -30, dy: 30, deg: 152, len: 220, w: 18, bend: -0.08 },
      { dx: -50, dy: -10, deg: 185, len: 240, w: 16, bend: -0.12 },
    ],
    crest: [
      { deg: -150, len: 320, w: 18, bend: 0.1 },
      { deg: -134, len: 380, w: 20, bend: 0.08 },
      { deg: -118, len: 280, w: 16, bend: 0.06 },
      { deg: -166, len: 260, w: 15, bend: 0.12 },
    ],
  },
};

const page = await browser.newPage();
// Same origin for the page and the sky, so the canvas can be read back.
await page.route('http://sky.local/**', (route) => (route.request().url().endsWith('/sky.png')
  ? route.fulfill({ body: sky, contentType: 'image/png' })
  : route.fulfill({ body: '<!DOCTYPE html><body style="margin:0;background:#000"></body>', contentType: 'text/html' })));
await page.goto('http://sky.local/');
const url = await page.evaluate(async ({ cfg, src }) => {
  const img = await new Promise((ok, no) => { const im = new Image(); im.onload = () => ok(im); im.onerror = no; im.src = 'http://sky.local/sky.png'; });
  return (0, eval)(`(${src})`)(cfg, img);
}, { cfg, src: paint.toString() });
await browser.close();
const png = Buffer.from(url.split(',')[1], 'base64');

const save = async (name, maxBytes, qualities) => {
  let buf, q;
  for (q of qualities) {
    buf = await sharp(png).flatten({ background: '#000000' }).jpeg({ quality: q, mozjpeg: true, chromaSubsampling: q >= 90 ? '4:4:4' : '4:2:0' }).toBuffer();
    if (buf.length <= maxBytes) break;
  }
  writeFileSync(join(out, name), buf);
  return `${name} ${(buf.length / 1024).toFixed(0)} KB q${q}`;
};
await sharp(png).flatten({ background: '#000000' }).png({ compressionLevel: 9, adaptiveFiltering: true }).toFile(join(out, 'developer-header-4096x2304.png'));
console.log(await save('developer-header-4096x2304.jpg', 6 * 1024 * 1024, [95, 94, 92, 90]));
console.log(await save('developer-header-4096x2304-1mb.jpg', 1000 * 1000, [86, 82, 78, 74, 70, 66, 62]));
await sharp(png).resize(1600).jpeg({ quality: 88 }).toFile(join(out, 'header-preview.jpg'));
