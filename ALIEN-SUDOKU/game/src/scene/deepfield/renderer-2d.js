/* Canvas2D fallback for devices without WebGL2: the same scene and sprites, drawn more
   simply. The nebula, planets and ground are painted once per scene into offscreen
   canvases; stars, flying stars, the UFO, the beam and the characters move every frame. */

import { GIANT } from './palettes.js';
import { K, BEAM_GOLD } from './scene.js';
import { createRng } from '../../engine/rng.js';
import { CELL, GRID } from './atlas.js';

const ADD = new Set([K.GLOW, K.NEAR, K.STREAK, K.LINE, K.GLINT]);
const rgba = (c, a = 1) => `rgba(${Math.round(c[0] * 255)},${Math.round(c[1] * 255)},${Math.round(c[2] * 255)},${a})`;

function valueNoise(seed) {
  const h = (x, y) => {
    let n = (x * 374761393 + y * 668265263 + seed * 1442695041) | 0;
    n = Math.imul(n ^ (n >>> 13), 1274126177);
    return ((n ^ (n >>> 16)) >>> 0) / 4294967296;
  };
  const n = (x, y) => {
    const xi = Math.floor(x), yi = Math.floor(y), xf = x - xi, yf = y - yi;
    const u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf);
    const a = h(xi, yi), b = h(xi + 1, yi), c = h(xi, yi + 1), d = h(xi + 1, yi + 1);
    return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
  };
  return (x, y, oct = 4) => {
    let s = 0, amp = 0.5;
    for (let i = 0; i < oct; i++) { s += amp * n(x, y); x = x * 1.6 + y * 1.2 + 3.1; y = -x * 0.75 + y * 1.6 + 1.7; amp *= 0.5; }
    return s;
  };
}

export function create2DRenderer(canvas) {
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;
  let size = { W: 1, H: 1, dpr: 1 };
  let scene = null, atlas = null;
  let neb = null, planets = null, ground = null;

  function off(w, h) { const c = document.createElement('canvas'); c.width = Math.max(1, w); c.height = Math.max(1, h); return c; }

  function paintNebula() {
    const r = scene.recipe, n = r.nebula, L = scene.L;
    const w = 160, h = Math.max(40, Math.round(160 * L.H / L.W));
    const c = off(w, h), x = c.getContext('2d');
    const img = x.createImageData(w, h);
    const fbm = valueNoise(r.starSeed & 0xffff);
    const m = Math.min(L.W, L.H);
    for (let j = 0; j < h; j++) {
      for (let i = 0; i < w; i++) {
        const px = (i / w) * L.W, py = (j / h) * L.H;
        const p0 = (px / m) * n.scale + n.offset[0], p1 = (py / m) * n.scale + n.offset[1];
        const q0 = fbm(p0, p1, 3), q1 = fbm(p0 + 5.2, p1 + 1.3, 3);
        const f = fbm(p0 + n.warp * q0, p1 + n.warp * q1, 4);
        const big = fbm(p0 * 0.33 + 3.1, p1 * 0.33 + 7.7, 3);
        const mask = Math.min(1, Math.max(0, (big - 0.34) / 0.28));
        const dens = Math.min(1, Math.max(0, (f - 0.4) / 0.5)) * mask;
        const body = Math.min(1, Math.max(0, (f - 0.22) / 0.5)) * mask * 0.75;
        const edge = Math.min(1, Math.max(0, (Math.abs(q0 - q1) - 0.05) / 0.3)) * (1 - dens) * mask * 0.45;
        const o = (j * w + i) * 4;
        for (let k = 0; k < 3; k++) img.data[o + k] = Math.min(255, 255 * (n.body[k] * body + n.ha[k] * Math.pow(dens, 1.5) * 1.15 + n.o3[k] * edge) + (k === 2 ? 4 : 1));
        img.data[o + 3] = 255;
      }
    }
    x.putImageData(img, 0, 0);
    neb = c;
  }

  function sphere(x, cx, cy, R, c0, c1, c2, light = true) {
    const g = x.createRadialGradient(cx - R * 0.35, cy - R * 0.35, R * 0.1, cx, cy, R);
    g.addColorStop(0, rgba(c0)); g.addColorStop(0.6, rgba(c1)); g.addColorStop(1, rgba(c2));
    x.fillStyle = g;
    x.beginPath(); x.arc(cx, cy, R, 0, Math.PI * 2); x.fill();
    if (light) {
      const s = x.createLinearGradient(cx - R, cy - R, cx + R, cy + R);
      s.addColorStop(0.45, 'rgba(0,0,0,0)'); s.addColorStop(0.85, 'rgba(6,3,12,0.85)');
      x.fillStyle = s; x.beginPath(); x.arc(cx, cy, R, 0, Math.PI * 2); x.fill();
    }
  }

  function paintPlanets() {
    const { W, H, dpr } = size, L = scene.L, r = scene.recipe;
    const c = off(W * dpr, H * dpr), x = c.getContext('2d');
    x.scale(dpr, dpr);
    // Ringed giant: back ring, banded sphere, front ring.
    const G = L.giant, g = r.giant;
    const ring = (front) => {
      x.save(); x.translate(G.x, G.y); x.rotate(-g.tilt);
      x.beginPath(); x.rect(-G.r * 3, front ? 0 : -G.r * 3, G.r * 6, G.r * 3); x.clip();
      for (const [rr, a, w] of [[1.5, 0.35, 0.14], [1.7, 0.6, 0.16], [2.05, 0.55, 0.2], [2.25, 0.35, 0.08]]) {
        x.strokeStyle = rgba(GIANT.ring, a); x.lineWidth = G.r * w;
        x.beginPath(); x.ellipse(0, 0, G.r * rr, G.r * rr * Math.sin(g.open), 0, 0, Math.PI * 2); x.stroke();
      }
      x.restore();
    };
    if (G.r > 0) {
    ring(false);
    x.save(); x.beginPath(); x.arc(G.x, G.y, G.r, 0, Math.PI * 2); x.clip();
    x.translate(G.x, G.y); x.rotate(-g.tilt);
    for (let i = -8; i < 8; i++) {
      x.fillStyle = rgba(GIANT.bands[(i + 16) % 3]);
      x.fillRect(-G.r, (i / 8) * G.r, G.r * 2, G.r / 8 + 1);
    }
    x.restore();
    const sh = x.createLinearGradient(G.x - G.r, G.y - G.r, G.x + G.r, G.y + G.r);
    sh.addColorStop(0.35, 'rgba(0,0,0,0)'); sh.addColorStop(0.9, 'rgba(6,3,12,0.9)');
    x.fillStyle = sh; x.beginPath(); x.arc(G.x, G.y, G.r, 0, Math.PI * 2); x.fill();
    ring(true);
    }
    const M = L.moon;
    if (M.r > 0) sphere(x, M.x, M.y, M.r, [0.85, 0.83, 0.8], [0.55, 0.53, 0.52], [0.2, 0.19, 0.2]);
    const rng = createRng(`moon2d:${r.moon.craters}`);
    for (let i = 0; i < (M.r > 0 ? 7 : 0); i++) {
      const a = rng.next() * 6.28, d = rng.next() * 0.7 * M.r, cr = M.r * (0.08 + rng.next() * 0.14);
      x.fillStyle = 'rgba(30,26,34,0.35)';
      x.beginPath(); x.arc(M.x + Math.cos(a) * d, M.y + Math.sin(a) * d, cr, 0, 6.28); x.fill();
    }
    const X = L.extra(r.extra.side, r.extra.size);
    if (X.r > 0) sphere(x, X.x, X.y, X.r, r.extra.palette[0], r.extra.palette[1], r.extra.palette[2]);
    planets = c;
  }

  function paintGround() {
    const { W, H, dpr } = size, L = scene.L;
    const c = off(W * dpr, H * dpr), x = c.getContext('2d');
    x.scale(dpr, dpr);
    const fbm = valueNoise(17);
    x.beginPath(); x.moveTo(0, L.hor);
    for (let i = 0; i <= 64; i++) x.lineTo((i / 64) * W, L.hor - H * (0.006 + 0.04 * Math.pow(fbm(i / 64 * 4.5, 1, 3), 1.6)));
    x.lineTo(W, H); x.lineTo(0, H); x.closePath();
    const g = x.createLinearGradient(0, L.hor, 0, H);
    g.addColorStop(0, '#1b0f1d'); g.addColorStop(0.15, '#2a1622'); g.addColorStop(1, '#120a12');
    x.fillStyle = g; x.fill();
    const pool = x.createRadialGradient(L.beam.botX, L.beam.botY, 0, L.beam.botX, L.beam.botY, L.beam.botW * 2.2);
    pool.addColorStop(0, rgba(BEAM_GOLD, 0.35)); pool.addColorStop(1, rgba(BEAM_GOLD, 0));
    x.fillStyle = pool; x.fillRect(0, L.hor, W, H - L.hor);
    // Crater.
    const cr = L.crater;
    x.fillStyle = '#070308'; x.beginPath(); x.ellipse(cr.x, cr.y, cr.rx, cr.ry, 0, 0, 6.28); x.fill();
    x.strokeStyle = 'rgba(190,150,170,0.35)'; x.lineWidth = cr.ry * 0.25;
    x.beginPath(); x.ellipse(cr.x, cr.y, cr.rx * 1.05, cr.ry * 1.1, 0, Math.PI * 1.05, Math.PI * 1.95); x.stroke();
    // Rock.
    const R = L.rock;
    x.beginPath();
    x.moveTo(R.x - R.w * 1.1, R.y);
    x.bezierCurveTo(R.x - R.w * 1.2, R.y - R.h * 0.6, R.x - R.w * 0.5, R.y - R.h * 1.05, R.x, R.y - R.h * 1.02);
    x.bezierCurveTo(R.x + R.w * 0.6, R.y - R.h, R.x + R.w * 1.2, R.y - R.h * 0.5, R.x + R.w * 1.1, R.y);
    x.closePath();
    const rg = x.createLinearGradient(R.x - R.w, R.y - R.h, R.x + R.w, R.y);
    rg.addColorStop(0, '#4a3640'); rg.addColorStop(0.6, '#24181f'); rg.addColorStop(1, '#3a2a1a');
    x.fillStyle = rg; x.fill();
    x.strokeStyle = rgba(BEAM_GOLD, 0.5); x.lineWidth = 2; x.stroke();
    // Crystals.
    for (const s of L.shards) {
      const dx = Math.sin(s.a), dy = -Math.cos(s.a), px = Math.cos(s.a), py = Math.sin(s.a), w = s.len * 0.19;
      const tip = [s.x + dx * s.len, s.y + dy * s.len], mid = [s.x + dx * s.len * 0.7, s.y + dy * s.len * 0.7];
      x.fillStyle = '#a8752a';
      x.beginPath(); x.moveTo(s.x, s.y); x.lineTo(mid[0] - px * w, mid[1] - py * w); x.lineTo(...tip); x.closePath(); x.fill();
      x.fillStyle = '#ffd27a';
      x.beginPath(); x.moveTo(s.x, s.y); x.lineTo(mid[0] + px * w, mid[1] + py * w); x.lineTo(...tip); x.closePath(); x.fill();
    }
    ground = c;
  }

  function cellRect(code) {
    const span = Math.floor(code / 256), idx = code - span * 256;
    return [(idx % GRID) * CELL, Math.floor(idx / GRID) * CELL, span * CELL, span * CELL];
  }

  function drawSprites(b) {
    const f = b.f, { dpr } = size, L = scene.L;
    for (let i = 0; i < b.n; i++) {
      const o = i * 12;
      const kind = f[o + 6], param = f[o + 7], a = f[o + 8], c = [f[o + 9], f[o + 10], f[o + 11]];
      if (a <= 0.003) continue;
      ctx.globalCompositeOperation = ADD.has(kind) ? 'lighter' : 'source-over';
      ctx.setTransform(dpr * f[o + 2], dpr * f[o + 4], dpr * f[o + 3], dpr * f[o + 5], dpr * f[o], dpr * f[o + 1]);
      ctx.globalAlpha = Math.min(1, a);
      if (kind === K.GLOW || kind === K.NEAR) {
        const g = ctx.createRadialGradient(0, 0, 0, 0, 0, 1);
        if (kind === K.NEAR) {
          g.addColorStop(0, rgba(c, 1)); g.addColorStop(0.05, rgba(c, 0.55)); g.addColorStop(0.22, rgba(c, 0.07)); g.addColorStop(1, rgba(c, 0));
        } else {
          g.addColorStop(0, rgba(c, 1)); g.addColorStop(0.3, rgba(c, 0.5)); g.addColorStop(1, rgba(c, 0));
        }
        ctx.fillStyle = g; ctx.fillRect(-1, -1, 2, 2);
        if (kind === K.NEAR) { ctx.fillStyle = rgba(c, 0.35); ctx.fillRect(-0.8, -0.01, 1.6, 0.02); ctx.fillRect(-0.01, -0.8, 0.02, 1.6); }
      } else if (kind === K.STREAK) {
        const g = ctx.createLinearGradient(-1, 0, 1, 0);
        g.addColorStop(0, rgba(c, 0)); g.addColorStop(1, rgba(c, 1));
        ctx.fillStyle = g; ctx.fillRect(-1, -0.35, 2, 0.7);
      } else if (kind === K.LINE) {
        ctx.fillStyle = rgba(c, 1); ctx.fillRect(-1, -0.3, 2, 0.6);
      } else if (kind === K.GLINT) {
        ctx.fillStyle = rgba(c, 1); ctx.fillRect(-1, -0.06, 2, 0.12); ctx.fillRect(-0.06, -1, 0.12, 2);
      } else if (kind === K.TILE) {
        ctx.fillStyle = '#140f1c'; ctx.strokeStyle = rgba([1, 0.8, 0.45], 0.9); ctx.lineWidth = 0.1;
        ctx.beginPath(); ctx.roundRect(-0.9, -0.9, 1.8, 1.8, 0.24); ctx.fill(); ctx.stroke();
        if (param >= 0 && atlas) ctx.drawImage(atlas, ...cellRect(param), -0.68, -0.68, 1.36, 1.36);
      } else if (kind === K.GLYPH || kind === K.PLAIN || kind === K.PEEK) {
        if (!atlas || param < 0) continue;
        if (kind === K.PEEK) {
          ctx.save();
          ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
          const cr = L.crater;
          ctx.beginPath(); ctx.moveTo(cr.x - cr.rx, 0); ctx.lineTo(cr.x - cr.rx, cr.y);
          ctx.ellipse(cr.x, cr.y, cr.rx, cr.ry, 0, Math.PI, 0, true);
          ctx.lineTo(cr.x + cr.rx, 0); ctx.closePath(); ctx.clip();
          ctx.setTransform(dpr * f[o + 2], dpr * f[o + 4], dpr * f[o + 3], dpr * f[o + 5], dpr * f[o], dpr * f[o + 1]);
          ctx.drawImage(atlas, ...cellRect(param), -1, -1, 2, 2);
          ctx.restore();
        } else ctx.drawImage(atlas, ...cellRect(param), -1, -1, 2, 2);
      } else if (kind === K.ARM) {
        ctx.strokeStyle = rgba(c); ctx.lineWidth = 0.3; ctx.lineCap = 'round';
        ctx.beginPath(); ctx.moveTo(-0.95, 0); ctx.lineTo(0.4, 0); ctx.stroke();
        ctx.fillStyle = rgba(c); ctx.beginPath(); ctx.arc(0.62, 0, 0.26, 0, 6.28); ctx.fill();
      } else if (kind === K.PLATE) {
        ctx.fillStyle = 'rgba(8,6,14,0.6)'; ctx.fillRect(-1, -1, 2, 2);
        ctx.strokeStyle = rgba([1, 0.8, 0.42], 0.9); ctx.lineWidth = 0.05; ctx.strokeRect(-0.97, -0.97, 1.94, 1.94);
      }
    }
    ctx.globalAlpha = 1;
    ctx.globalCompositeOperation = 'source-over';
  }

  function drawUfo() {
    const { dpr } = size, L = scene.L, u = scene.ufo, R = L.ufo.r, t = scene.motion;
    ctx.setTransform(dpr, 0, 0, dpr, dpr * u.x, dpr * u.y);
    ctx.rotate(u.roll);
    const dome = ctx.createRadialGradient(-R * 0.12, -R * 0.3, R * 0.02, 0, -R * 0.1, R * 0.45);
    dome.addColorStop(0, 'rgba(255,240,200,0.95)'); dome.addColorStop(1, 'rgba(120,90,60,0.85)');
    ctx.fillStyle = dome; ctx.beginPath(); ctx.ellipse(0, -R * 0.08, R * 0.4, R * 0.36, 0, Math.PI, 0); ctx.fill();
    const hull = ctx.createLinearGradient(0, -R * 0.2, 0, R * 0.16);
    hull.addColorStop(0, '#f1eef6'); hull.addColorStop(0.45, '#9b97a8'); hull.addColorStop(1, '#2a2632');
    ctx.fillStyle = hull; ctx.beginPath(); ctx.ellipse(0, 0, R, R * 0.2, 0, 0, Math.PI * 2); ctx.fill();
    for (let i = 0; i < 12; i++) {
      const a = (i / 12) * Math.PI;
      const k = 0.25 + 0.75 * Math.pow(0.5 + 0.5 * Math.cos(a * 6 - t * 1.6), 4);
      ctx.fillStyle = rgba(i % 2 ? [1, 0.95, 0.85] : [1, 0.78, 0.36], k);
      ctx.beginPath(); ctx.arc(Math.cos(a) * R * 0.94, Math.sin(a) * R * 0.12, R * 0.035, 0, 6.28); ctx.fill();
    }
    const em = ctx.createRadialGradient(0, R * 0.16, 0, 0, R * 0.16, R * 0.3);
    em.addColorStop(0, rgba(BEAM_GOLD, 0.95)); em.addColorStop(1, rgba(BEAM_GOLD, 0));
    ctx.fillStyle = em; ctx.fillRect(-R * 0.3, 0, R * 0.6, R * 0.4);
  }

  function drawBeam() {
    const { dpr } = size, L = scene.L, u = scene.ufo, b = L.beam, topY = u.y + L.ufo.r * L.ufo.beamDy;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.globalCompositeOperation = 'lighter';
    const g = ctx.createLinearGradient(0, topY, 0, b.botY);
    g.addColorStop(0, rgba(BEAM_GOLD, 0.42)); g.addColorStop(1, rgba(BEAM_GOLD, 0.16));
    ctx.fillStyle = g;
    ctx.beginPath(); ctx.moveTo(u.x - b.topW, topY); ctx.lineTo(u.x + b.topW, topY); ctx.lineTo(b.botX + b.botW, b.botY); ctx.lineTo(b.botX - b.botW, b.botY); ctx.closePath(); ctx.fill();
    ctx.globalCompositeOperation = 'source-over';
  }

  function drawStars(o, dx = 0, dy = 0) {
    const { dpr } = size, L = scene.L, s = scene.stars, n = Math.min(scene.starCount, 2400);
    const { start, width } = scene.wedge;
    ctx.setTransform(dpr, 0, 0, dpr, dpr * dx, dpr * dy);
    ctx.globalCompositeOperation = 'lighter';
    for (let i = 0; i < n; i++) {
      const k = i * 9;
      let a = s[k + 1] + scene.rot;
      a = start + ((((a - start) % width) + width) % width);
      const x = L.pole.x + s[k] * Math.sin(a), y = L.pole.y + s[k] * Math.cos(a);
      if (x < 0 || y < 0 || x > L.W || y > L.H || (o.fg && y > L.hor)) continue;
      const b = s[k + 2] * (1 + 0.25 * (o.twAmp ?? 1) * Math.sin(scene.real * s[k + 7] * 6.28 + s[k + 8]));
      ctx.fillStyle = rgba([s[k + 4], s[k + 5], s[k + 6]], Math.min(1, b * 1.4));
      const sz = 0.8 + b * 1.8;
      ctx.fillRect(x - sz / 2, y - sz / 2, sz, sz);
    }
    ctx.globalCompositeOperation = 'source-over';
  }

  return {
    kind: 'canvas2d',
    resize(W, H, dpr) { size = { W, H, dpr }; canvas.width = Math.round(W * dpr); canvas.height = Math.round(H * dpr); neb = planets = ground = null; },
    setScene(s) { scene = s; neb = planets = ground = null; },
    setAtlas(c) { atlas = c; },
    invalidateGround() { ground = null; },
    render(o) {
      if (!scene) return;
      if (!neb) paintNebula();
      if (!planets) paintPlanets();
      if (o.fg && !ground) paintGround();
      const { W, H, dpr } = size, L = scene.L;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      const v = ctx.createLinearGradient(0, 0, 0, H);
      v.addColorStop(0, '#010104'); v.addColorStop(1, '#08030b');
      ctx.fillStyle = v; ctx.fillRect(0, 0, W, H);
      ctx.globalCompositeOperation = 'lighter';
      ctx.imageSmoothingEnabled = true;
      // Tilt parallax (o.tilt, CSS px): planets by the full amount, the far sky by half.
      const t = o.tilt, m = t ? 6 : 0, fx = t ? t.x * 0.5 : 0, fy = t ? t.y * 0.5 : 0;
      ctx.drawImage(neb, -m + fx, -m + fy, W + 2 * m, H + 2 * m);
      ctx.globalCompositeOperation = 'source-over';
      drawStars(o, fx, fy);
      drawSprites(scene.batches.sky);
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.drawImage(planets, t ? Math.round(t.x * dpr) : 0, t ? Math.round(t.y * dpr) : 0);
      drawSprites(scene.batches.mid);
      if (o.fg) {
        ctx.setTransform(1, 0, 0, 1, 0, 0);
        ctx.drawImage(ground, 0, 0);
        drawSprites(scene.batches.fg);
        drawBeam();
        drawSprites(scene.batches.back);
        drawSprites(scene.batches.front);
        drawUfo();
      }
      const dark = 1 - (o.bright ?? 1) * (1 - (o.dim ?? 0));
      if (dark > 0.001) {
        ctx.setTransform(1, 0, 0, 1, 0, 0);
        ctx.fillStyle = `rgba(0,0,0,${Math.min(1, dark)})`;
        ctx.fillRect(0, 0, canvas.width, canvas.height);
      }
      void L;
    },
    dispose() {},
  };
}
