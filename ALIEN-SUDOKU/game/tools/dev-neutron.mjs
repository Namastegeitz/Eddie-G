#!/usr/bin/env node
/* Eddie G developer icon, "Neutron star": a blue-white neutron star with electrons on three
   orbits, like an atom's symbol, in the game's colors. (The header is tools/dev-phoenix.mjs.)
     developer-icon-512.png   Google Play developer icon: 512 x 512, 32-bit PNG.
                              Play shows it in a circle, so all of it sits inside.
     icon-preview.png         the icon square, in Play's circle and at small sizes.
   The painter can also carry glyph tiles on the orbits (rider), unused by the icon.
   Drawn with Canvas 2D in Chromium (no photos, no third-party art).

   PW_CHROMIUM=/opt/pw-browsers/chromium node tools/dev-neutron.mjs [outDir]
   (default outDir: ../store-launch/developer-profile/neutron-phoenix) */
import { mkdirSync, writeFileSync } from 'node:fs';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';
import sharp from 'sharp';
import { LINEUPS } from '../src/data/glyphs/index.js';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const out = resolve(process.argv[2] || join(root, '..', 'store-launch', 'developer-profile', 'neutron-phoenix'));
mkdirSync(out, { recursive: true });

// The feature graphic's board (tools/store-assets.mjs HERO_GLYPHS).
const HERO = ['softies-1', 'creatures-2', 'hostile-2', 'creatures-5', 'encounters-1', 'softies-6', 'gnarly-1', 'hostile-6', 'softies-9'];
const glyphs = HERO.map((ref) => {
  const [key, n] = ref.split('-');
  const L = LINEUPS[key];
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="512" height="512"><defs>${L.defs || ''}</defs>${L.symbols[n - 1]}</svg>`;
  return { src: `data:image/svg+xml;base64,${Buffer.from(svg).toString('base64')}`, color: L.colors[n - 1] };
});

// Everything below runs in the page.
function paint(cfg) {
  const { W, H, mode } = cfg;
  const c = document.createElement('canvas');
  c.width = W; c.height = H;
  document.body.append(c);
  const x = c.getContext('2d');
  let s = cfg.seed;
  const rnd = () => ((s = (s * 16807) % 2147483647) / 2147483647);
  const TAU = Math.PI * 2;
  const rgba = (hex, a) => { const n = parseInt(hex.slice(1), 16); return `rgba(${n >> 16},${(n >> 8) & 255},${n & 255},${a})`; };
  const K = cfg.k; // pixels per design unit (icon is designed at 512, header at 4096)

  const halo = (cx, cy, r, hex, a) => {
    const g = x.createRadialGradient(cx, cy, 0, cx, cy, r);
    [[0, 1], [0.08, 0.62], [0.2, 0.3], [0.4, 0.11], [0.7, 0.03], [1, 0]].forEach(([o, m]) => g.addColorStop(o, rgba(hex, a * m)));
    x.fillStyle = g;
    x.beginPath(); x.arc(cx, cy, r, 0, TAU); x.fill();
  };

  // ---------- sky ----------
  function sky(cx, cy) {
    const g = x.createRadialGradient(cx, cy, 0, cx, cy, Math.hypot(W, H) * 0.62);
    g.addColorStop(0, '#1a0c48'); g.addColorStop(0.32, '#0d0630'); g.addColorStop(0.7, '#070219'); g.addColorStop(1, '#03010a');
    x.fillStyle = g; x.fillRect(0, 0, W, H);
    // Gas: soft blobs along wandering paths, added together.
    x.globalCompositeOperation = 'lighter';
    for (const cl of cfg.clouds) {
      let px = cl.x * W, py = cl.y * H, ang = cl.a;
      for (let i = 0; i < cl.n; i++) {
        ang += (rnd() - 0.5) * 0.5;
        px += Math.cos(ang) * cl.step * K; py += Math.sin(ang) * cl.step * K * 0.6;
        const r = (cl.r[0] + rnd() * (cl.r[1] - cl.r[0])) * K;
        halo(px, py, r, cl.color, cl.alpha * (0.5 + rnd()));
      }
    }
    // Stars.
    x.globalCompositeOperation = 'source-over';
    const n = Math.round((W * H) / cfg.starArea);
    for (let i = 0; i < n; i++) {
      const sx = rnd() * W, sy = rnd() * H;
      const big = rnd() < 0.035;
      const r = (big ? 1.1 + rnd() * 1.1 : 0.35 + rnd() * 0.7) * K;
      const col = ['#ffffff', '#dfe9ff', '#cfe0ff', '#fff2d6', '#ffe0f4'][Math.floor(rnd() * 5)];
      x.globalAlpha = big ? 0.95 : 0.25 + rnd() * 0.6;
      if (big) { x.globalCompositeOperation = 'lighter'; halo(sx, sy, r * 7, col, 0.35); x.globalCompositeOperation = 'source-over'; }
      x.fillStyle = col; x.beginPath(); x.arc(sx, sy, r, 0, TAU); x.fill();
    }
    x.globalAlpha = 1;
  }

  // ---------- the neutron star's magnetic field and beams ----------
  function field(cx, cy, R, tilt, Ls, a) {
    x.save(); x.translate(cx, cy); x.rotate(tilt);
    x.globalCompositeOperation = 'lighter';
    const Lmax = Math.max(...Ls);
    for (const L of Ls) {
      const g = x.createRadialGradient(0, 0, R, 0, 0, L * 0.42);
      g.addColorStop(0, `rgba(150,215,255,${a})`); g.addColorStop(0.6, `rgba(120,170,255,${a * 0.45})`); g.addColorStop(1, 'rgba(120,150,255,0)');
      x.strokeStyle = g;
      x.lineWidth = (0.9 + (L / Lmax) * 0.5) * K;
      for (const side of [-1, 1]) {
        x.beginPath();
        let on = false;
        for (let i = 0; i <= 400; i++) {
          const th = 0.001 + (Math.PI - 0.002) * (i / 400);
          const r = L * Math.sin(th) ** 2;
          if (r < R * 1.03) { on = false; continue; }
          const px = side * r * Math.sin(th), py = -r * Math.cos(th);
          if (!on) { x.moveTo(px, py); on = true; } else x.lineTo(px, py);
        }
        x.stroke();
      }
    }
    x.restore();
  }
  function beams(cx, cy, R, tilt, len, width, a) {
    x.save(); x.translate(cx, cy); x.rotate(tilt);
    x.globalCompositeOperation = 'lighter';
    for (const dir of [-1, 1]) {
      for (const [wm, am, blur] of [[1, 0.5, 6], [0.38, 0.9, 2], [0.12, 1, 0.6]]) {
        const g = x.createLinearGradient(0, 0, 0, dir * len);
        g.addColorStop(0, `rgba(215,240,255,${a * am})`); g.addColorStop(0.25, `rgba(150,205,255,${a * am * 0.55})`); g.addColorStop(1, 'rgba(120,170,255,0)');
        x.fillStyle = g;
        x.filter = `blur(${blur * K}px)`;
        x.beginPath();
        x.moveTo(-R * 0.35, dir * R * 0.7); x.lineTo(-width * wm, dir * len); x.lineTo(width * wm, dir * len); x.lineTo(R * 0.35, dir * R * 0.7);
        x.closePath(); x.fill();
      }
    }
    x.filter = 'none';
    x.restore();
  }

  // ---------- the star itself ----------
  function star(cx, cy, R, tilt) {
    x.globalCompositeOperation = 'lighter';
    halo(cx, cy, R * 16, '#4f6dff', 0.32);
    halo(cx, cy, R * 7, '#7fc4ff', 0.55);
    halo(cx, cy, R * 3, '#d9f0ff', 0.9);
    x.globalCompositeOperation = 'source-over';
    const g = x.createRadialGradient(cx - R * 0.3, cy - R * 0.3, R * 0.05, cx, cy, R);
    g.addColorStop(0, '#ffffff'); g.addColorStop(0.5, '#f1f8ff'); g.addColorStop(0.82, '#bfe0ff'); g.addColorStop(1, '#93c6ff');
    x.fillStyle = g; x.beginPath(); x.arc(cx, cy, R, 0, TAU); x.fill();
    // Hot spots where the field meets the surface.
    x.globalCompositeOperation = 'lighter';
    for (const d of [-1, 1]) {
      const hx = cx + Math.sin(tilt) * -d * R * 0.78, hy = cy + Math.cos(tilt) * d * R * 0.78;
      halo(hx, hy, R * 0.75, '#ffffff', 0.9);
    }
    halo(cx, cy, R * 1.6, '#ffffff', 0.6);
    x.globalCompositeOperation = 'source-over';
  }
  function spikes(cx, cy, R, len, a) {
    x.save(); x.translate(cx, cy);
    x.globalCompositeOperation = 'lighter';
    for (const [rot, lm, am] of [[0, 1, 1], [Math.PI / 2, 0.8, 0.9], [Math.PI / 4, 0.38, 0.45], [-Math.PI / 4, 0.38, 0.45]]) {
      x.save(); x.rotate(rot);
      const L = len * lm, t = R * 0.11;
      const g = x.createLinearGradient(-L, 0, L, 0);
      g.addColorStop(0, 'rgba(190,225,255,0)'); g.addColorStop(0.45, `rgba(225,242,255,${a * am * 0.7})`); g.addColorStop(0.5, `rgba(255,255,255,${a * am})`);
      g.addColorStop(0.55, `rgba(225,242,255,${a * am * 0.7})`); g.addColorStop(1, 'rgba(190,225,255,0)');
      x.fillStyle = g;
      x.beginPath(); x.moveTo(-L, 0); x.lineTo(0, -t); x.lineTo(L, 0); x.lineTo(0, t); x.closePath(); x.fill();
      x.restore();
    }
    x.restore();
  }

  // ---------- orbits and electrons ----------
  const pt = (o, t) => {
    const ex = o.a * Math.cos(t), ey = o.b * Math.sin(t);
    return [o.cx + ex * Math.cos(o.rot) - ey * Math.sin(o.rot), o.cy + ex * Math.sin(o.rot) + ey * Math.cos(o.rot)];
  };
  const depth = (t) => (Math.sin(t) + 1) / 2; // 1 = nearest the viewer
  // Glow passes are drawn sharp into a scratch layer and blurred once (a blur per stroke is very slow).
  const scratch = document.createElement('canvas');
  scratch.width = W; scratch.height = H;
  const sx = scratch.getContext('2d');
  function orbit(o, front) {
    const N = 240;
    for (const [w, am, blur] of [[o.w * 4.5, 0.16, 3], [o.w * 1.8, 0.5, 0.8], [o.w * 0.6, 1, 0]]) {
      const g = blur ? sx : x;
      if (blur) { sx.globalCompositeOperation = 'source-over'; sx.clearRect(0, 0, W, H); }
      g.globalCompositeOperation = 'lighter';
      g.lineCap = 'round';
      g.lineWidth = w * K;
      for (let i = 0; i < N; i++) {
        const t0 = (front ? 0 : Math.PI) + (Math.PI * i) / N, t1 = t0 + Math.PI / N + 0.002;
        const d = depth((t0 + t1) / 2);
        const [ax, ay] = pt(o, t0), [bx, by] = pt(o, t1);
        g.strokeStyle = rgba(o.color, am * o.alpha * (0.32 + 0.68 * d));
        g.beginPath(); g.moveTo(ax, ay); g.lineTo(bx, by); g.stroke();
      }
      if (blur) {
        x.globalCompositeOperation = 'lighter';
        x.filter = `blur(${blur * K}px)`; x.drawImage(scratch, 0, 0); x.filter = 'none';
      }
    }
  }
  function electron(o, t, size) {
    x.globalCompositeOperation = 'lighter';
    const d = depth(t), sz = size * K * (0.72 + 0.4 * d);
    // Trail behind it along the orbit.
    for (let i = 60; i >= 1; i--) {
      const [px, py] = pt(o, t - i * 0.012);
      const f = 1 - i / 60;
      x.fillStyle = rgba(o.color, 0.06 + 0.22 * f * f);
      x.beginPath(); x.arc(px, py, sz * (0.25 + 0.55 * f), 0, TAU); x.fill();
    }
    const [px, py] = pt(o, t);
    halo(px, py, sz * 6, o.color, 0.75);
    halo(px, py, sz * 2.2, '#ffffff', 0.7);
    x.globalCompositeOperation = 'source-over';
    const g = x.createRadialGradient(px - sz * 0.3, py - sz * 0.3, 0, px, py, sz);
    g.addColorStop(0, '#ffffff'); g.addColorStop(0.45, rgba(o.color, 1)); g.addColorStop(1, rgba(o.color, 0.9));
    x.fillStyle = g; x.beginPath(); x.arc(px, py, sz, 0, TAU); x.fill();
  }
  function rider(o, t, img, color, size) {
    const d = depth(t), sz = size * K * (0.7 + 0.42 * d);
    const [px, py] = pt(o, t);
    x.globalAlpha = 0.55 + 0.45 * d;
    x.globalCompositeOperation = 'lighter';
    halo(px, py, sz * 1.25, color, 0.4);
    x.globalCompositeOperation = 'source-over';
    const r = sz * 0.22, hw = sz / 2;
    x.beginPath(); x.roundRect(px - hw, py - hw, sz, sz, r);
    const g = x.createLinearGradient(px, py - hw, px, py + hw);
    g.addColorStop(0, '#2a1760'); g.addColorStop(1, '#140a33');
    x.fillStyle = g; x.fill();
    x.lineWidth = sz * 0.035; x.strokeStyle = rgba(color, 0.95);
    x.shadowColor = color; x.shadowBlur = sz * 0.25; x.stroke(); x.shadowBlur = 0;
    x.drawImage(img, px - hw * 0.82, py - hw * 0.82, sz * 0.82, sz * 0.82);
    x.globalAlpha = 1;
  }

  // ---------- compose ----------
  const { cx, cy, R, tilt } = cfg.star;
  sky(cx, cy);
  field(cx, cy, R, tilt, cfg.field.L, cfg.field.a);
  beams(cx, cy, R, tilt, cfg.beams.len, cfg.beams.w, cfg.beams.a);
  const orbits = cfg.orbits.map((o) => ({ ...o, cx, cy }));
  // Things on the far side of the star, then the star, then the near side.
  const items = [];
  orbits.forEach((o, i) => {
    for (const e of o.electrons) items.push({ t: e, d: depth(e), draw: () => electron(o, e, cfg.eSize) });
    (o.riders || []).forEach((r) => items.push({ t: r.t, d: depth(r.t), draw: () => rider(o, r.t, cfg.imgs[r.g], cfg.glyphColors[r.g], cfg.rSize) }));
  });
  orbits.forEach((o) => orbit(o, false));
  items.filter((it) => Math.sin(it.t) < 0).sort((p, q) => p.d - q.d).forEach((it) => it.draw());
  star(cx, cy, R, tilt);
  spikes(cx, cy, R, cfg.spikes.len, cfg.spikes.a);
  orbits.forEach((o) => orbit(o, true));
  items.filter((it) => Math.sin(it.t) >= 0).sort((p, q) => p.d - q.d).forEach((it) => it.draw());
  return c.toDataURL('image/png');
}

// Colors from the game: green, magenta, cyan, gold.
const GREEN = '#39ff9c', PINK = '#ff4fd8', CYAN = '#5ff0ff', GOLD = '#ffd36b';
const TILT = -0.42;

const ICON = 2048; // drawn 4x, then scaled to 512
const icon = {
  mode: 'icon', W: ICON, H: ICON, k: ICON / 512, seed: 20261213, starArea: 9000,
  clouds: [
    { x: 0.12, y: 0.2, a: 0.6, n: 70, step: 6, r: [40, 110], color: '#6a3cff', alpha: 0.05 },
    { x: 0.85, y: 0.82, a: 3.6, n: 70, step: 6, r: [40, 110], color: '#ff4fd8', alpha: 0.035 },
    { x: 0.15, y: 0.85, a: -0.4, n: 50, step: 6, r: [40, 100], color: '#1fc9c0', alpha: 0.03 },
  ],
  star: { cx: ICON / 2, cy: ICON / 2, R: 33 * 4, tilt: TILT },
  field: { L: [170, 250, 350, 480].map((v) => v * 4), a: 0.55 },
  beams: { len: 300 * 4, w: 34 * 4, a: 0.5 },
  spikes: { len: 175 * 4, a: 0.9 },
  eSize: 14,
  orbits: [
    { a: 205 * 4, b: 66 * 4, rot: 0, w: 3.6, color: GREEN, alpha: 0.95, electrons: [0.62] },
    { a: 205 * 4, b: 66 * 4, rot: Math.PI / 3, w: 3.6, color: GOLD, alpha: 0.95, electrons: [2.25] },
    { a: 205 * 4, b: 66 * 4, rot: (2 * Math.PI) / 3, w: 3.6, color: PINK, alpha: 0.95, electrons: [1.2] },
  ],
};

const browser = await chromium.launch(process.env.PW_CHROMIUM ? { executablePath: process.env.PW_CHROMIUM } : {});
const page = await browser.newPage();
await page.setContent('<!DOCTYPE html><body style="margin:0;background:#000"></body>');
const render = async (cfg) => {
  const url = await page.evaluate(async ({ cfg, glyphs, src }) => {
    cfg.imgs = await Promise.all(glyphs.map((gl) => new Promise((ok, no) => { const im = new Image(); im.onload = () => ok(im); im.onerror = no; im.src = gl.src; })));
    cfg.glyphColors = glyphs.map((gl) => gl.color);
    document.body.innerHTML = '';
    return (0, eval)(`(${src})`)(cfg);
  }, { cfg, glyphs, src: paint.toString() });
  return Buffer.from(url.split(',')[1], 'base64');
};

const iconBig = await render(icon);
const icon512 = await sharp(iconBig).resize(512, 512, { kernel: 'lanczos3' }).ensureAlpha().png({ compressionLevel: 9 }).toBuffer();
writeFileSync(join(out, 'developer-icon-512.png'), icon512);

await browser.close();

// Preview: square, Play's circle, small sizes, on Play's light background.
const circle = (n) => Buffer.from(`<svg width="${n}" height="${n}"><circle cx="${n / 2}" cy="${n / 2}" r="${n / 2}" fill="#fff"/></svg>`);
const round = async (n) => sharp(icon512).resize(n, n, { kernel: 'lanczos3' }).composite([{ input: circle(n), blend: 'dest-in' }]).png().toBuffer();
const tiles = [{ input: icon512, left: 24, top: 24 }, { input: await round(512), left: 560, top: 24 }];
let y = 24;
for (const n of [96, 64, 48, 32]) { tiles.push({ input: await round(n), left: 1096 + (96 - n) / 2, top: y }); y += n + 28; }
await sharp({ create: { width: 1216, height: 560, channels: 3, background: '#f5f5f7' } }).composite(tiles).png().toFile(join(out, 'icon-preview.png'));

const meta = await sharp(join(out, 'developer-icon-512.png')).metadata();
console.log(`icon ${meta.width}x${meta.height} ${meta.channels * 8}-bit -> ${out}`);
