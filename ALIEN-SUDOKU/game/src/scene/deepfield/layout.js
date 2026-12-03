/* Where everything sits, in CSS pixels, after the reference art: the UFO top-center with
   its beam lifting the 3x3 grid, the ringed planet upper-left, the moon upper-right, the
   rock with the waving figure lower-left, the crater lower-right, gold crystals in the
   bottom corners. Portrait phones and landscape tablets get their own proportions;
   `safeTop` keeps the UFO and planets clear of notches and cutouts. */

import { createRng } from '../../engine/rng.js';

const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

export function layout(W, H, { safeTop = 0, seed = 1, poleX = 0.5, anchor = null, cast = null } = {}) {
  const portrait = H >= W * 1.1;
  const m = Math.min(W, H);
  const top = safeTop;
  const hor = portrait ? H * 0.74 : H * 0.73;

  // `anchor` (CSS px box, optional): the page keeps this space free for the UFO (the home
  // screen's hero spot above the title). The saucer, dome to rim, is about 0.65 r tall,
  // with its center 0.45 r below the dome's top.
  let ufoR = portrait ? clamp(Math.min(W * 0.3, H * 0.13), 70, 210) : clamp(H * 0.16, 70, 240);
  let ufoX = W / 2, ufoY = top + (portrait ? H * 0.19 : H * 0.2);
  if (anchor && anchor.h > 20) {
    ufoR = clamp(Math.min(anchor.h / 0.78, portrait ? W * 0.32 : H * 0.2), 56, 240);
    ufoX = anchor.x + anchor.w / 2;
    ufoY = anchor.y + (anchor.h - 0.65 * ufoR) / 2 + 0.45 * ufoR;
  }
  const ufo = { x: ufoX, y: ufoY, r: ufoR, pitch: 0.2, beamDy: 0.2 };

  const ground = H - hor;
  const beam = {
    topX: ufo.x, topY: ufo.y + ufoR * ufo.beamDy, topW: ufoR * 0.34,
    botX: W / 2, botY: hor + ground * 0.42, botW: portrait ? ufoR * 1.05 : ufoR * 1.15,
  };
  const gridSize = ufoR * (portrait ? 0.95 : 0.9);
  const grid = { x: W / 2, y: beam.topY + (beam.botY - beam.topY) * 0.52, size: gridSize };

  const rockW = portrait ? W * 0.16 : clamp(W * 0.075, 50, 140);
  const rock = { x: portrait ? W * 0.17 : W * 0.2, y: hor + ground * 0.62, w: rockW, h: rockW * 1.15 };
  const figure = { x: rock.x - rock.w * 0.05, y: rock.y - rock.h * 0.92, size: portrait ? clamp(W * 0.17, 56, 150) : clamp(H * 0.13, 60, 150) };

  const crx = portrait ? W * 0.16 : clamp(W * 0.085, 60, 170);
  const crater = { x: portrait ? W * 0.78 : W * 0.78, y: hor + ground * 0.5, rx: crx, ry: crx * 0.3 };

  const gR = portrait ? clamp(W * 0.105, 30, 100) : clamp(H * 0.1, 40, 120);
  const giant = { x: portrait ? W * 0.19 : W * 0.16, y: top + (portrait ? H * 0.075 : H * 0.2), r: gR };
  const mR = portrait ? clamp(W * 0.065, 18, 60) : clamp(H * 0.055, 20, 64);
  const moon = { x: portrait ? W * 0.85 : W * 0.86, y: top + (portrait ? H * 0.06 : H * 0.13), r: mR };

  // Crystal clusters in the bottom corners: shards fanning up from a base point.
  const rng = createRng(`crystals:${seed}`);
  const shards = [];
  const cluster = (bx, by, scale, lean) => {
    const n = 5 + rng.int(4);
    for (let i = 0; i < n; i++) {
      const ang = lean + (rng.next() - 0.5) * 1.3;
      const len = scale * (0.45 + rng.next() * 0.75) * (1 - Math.abs(ang - lean) * 0.35);
      shards.push({ x: bx + (rng.next() - 0.5) * scale * 0.7, y: by - rng.next() * scale * 0.12, a: ang, len });
    }
  };
  const cs = portrait ? W * 0.16 : clamp(H * 0.13, 50, 150);
  cluster(W * 0.06, H * 0.995, cs, 0.35);
  cluster(W * 0.94, H * 0.995, cs * 0.9, -0.35);
  if (!portrait) cluster(W * 0.33, hor + ground * 0.82, cs * 0.45, 0.1);
  shards.sort((a, b) => a.y - b.y);

  // The extra planet: small and far, low in the sky, on one side.
  const extra = (side, size) => ({
    x: W * (0.5 + side * (portrait ? 0.32 : 0.33)),
    y: portrait ? H * 0.42 : H * 0.44,
    r: clamp(m * 0.035 * size, 8, 34),
  });

  // A still picture may place the bodies itself (recipe.cast; r 0 hides one).
  const place = (body, c) => { if (c) Object.assign(body, { x: c.x * W, y: c.y * H, r: c.r * m }); };
  place(giant, cast?.giant);
  place(moon, cast?.moon);
  const extraAt = cast?.extra === false ? () => ({ x: 0, y: 0, r: 0 }) : extra;

  // The celestial pole sits just above the frame; the sky turns around it.
  const pole = { x: W * poleX, y: -H * 0.32 };

  return { W, H, portrait, top, hor, ufo, beam, grid, rock, figure, crater, giant, moon, shards, extra: extraAt, pole, crystalCenters: [[W * 0.06, H], [W * 0.94, H]] };
}

/** The angular wedge (seen from the pole) that covers the screen, with a margin, and the
    radii it spans. Stars live only inside it and wrap around, so none pop on screen. */
export function skyWedge(L) {
  const { W, H, pole } = L;
  const corners = [[0, 0], [W, 0], [0, H], [W, H], [W / 2, 0]];
  let amin = Infinity, amax = -Infinity, rmin = Infinity, rmax = 0;
  for (const [x, y] of corners) {
    const dx = x - pole.x, dy = y - pole.y;
    const a = Math.atan2(dx, dy);
    amin = Math.min(amin, a);
    amax = Math.max(amax, a);
    rmax = Math.max(rmax, Math.hypot(dx, dy));
  }
  rmin = Math.max(0, -pole.y - 2);
  const margin = 0.08;
  return { start: amin - margin, width: amax - amin + 2 * margin, rmin, rmax: rmax + 8 };
}
