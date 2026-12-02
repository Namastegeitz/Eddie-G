#!/usr/bin/env node
/* Header image for the Google Play developer page (Eddie G).
   Google's spec: 4096 × 2304, JPG or 24-bit PNG, no alpha.
   Gold & velvet, matching the developer icon. The scene: a saucer lifts a glyph board off a
   quiet planet while a small alien on a rock watches, and another peeks out of a crater.
   No text: Google crops the header differently on phones and computers, so the story sits in
   the middle.

   node tools/dev-header.mjs [outDir]   -> developer-header-4096x2304.jpg / .png */
import { mkdirSync } from 'node:fs';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';
import { chromium } from 'playwright';
import { alienHead } from './dev-icons.mjs';
import { grid, ufo, GLYPHS } from './dev-icons-round2.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const W = 4096, H = 2304, CX = 2048;
const GOLD = '#e2b34a', CREAM = '#fff1c8', HONEY = '#ffd98a';

let seed = 1;
const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
const pick = (a) => a[Math.floor(rnd() * a.length)];
const f = (n) => n.toFixed(1);
/** The horizon: a gentle curve, highest in the middle (like the icon's planet). */
const hy = (x) => { const t = (x + 100) / 4296; return 1960 - 2 * t * (1 - t) * 380; };

const U = { x: CX, y: 690, s: 3.2 };
const BEAM = { top: U.y + 16 * U.s, topHw: 56 * U.s, bottom: 1990, bottomHw: 600 };
const beamHw = (y) => BEAM.topHw + (BEAM.bottomHw - BEAM.topHw) * ((y - BEAM.top) / (BEAM.bottom - BEAM.top));
const inBeam = (x, y, pad = 0) => y > BEAM.top && y < BEAM.bottom && Math.abs(x - CX) < beamHw(y) - pad;

function defs() {
  const noise = (id, freq, s, oct, matrix) => `<filter id="${id}" filterUnits="userSpaceOnUse" x="0" y="0" width="${W}" height="${H}"><feTurbulence type="fractalNoise" baseFrequency="${freq}" numOctaves="${oct}" seed="${s}"/><feColorMatrix type="matrix" values="${matrix}"/></filter>`;
  const blur = (id, sd) => `<filter id="${id}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="${sd}"/></filter>`;
  const maskOf = (id, cx, cy, r) => `<radialGradient id="${id}g" cx="${cx}" cy="${cy}" r="${r}"><stop offset="0" stop-color="#fff"/><stop offset="1" stop-color="#000"/></radialGradient><mask id="${id}" maskUnits="userSpaceOnUse" x="0" y="0" width="${W}" height="${H}"><rect width="${W}" height="${H}" fill="url(#${id}g)"/></mask>`;
  return `
  <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#07010a"/><stop offset="0.42" stop-color="#1e0619"/><stop offset="0.62" stop-color="#3a1033"/>
    <stop offset="0.72" stop-color="#6a2448"/><stop offset="0.8" stop-color="#a24a58"/><stop offset="1" stop-color="#a24a58"/></linearGradient>
  ${noise('nebA', '0.0009 0.0015', 7, 6, '0 0 0 0 0.64  0 0 0 0 0.22  0 0 0 0 0.40  2.4 0 0 0 -1.0')}
  ${noise('nebB', '0.0012 0.0018', 19, 6, '0 0 0 0 0.98  0 0 0 0 0.74  0 0 0 0 0.40  2.6 0 0 0 -1.25')}
  ${noise('dust', '0.0016 0.0028', 31, 5, '0 0 0 0 0.02  0 0 0 0 0.0  0 0 0 0 0.02  2.2 0 0 0 -1.0')}
  ${noise('grain', '0.85', 3, 1, '0 0 0 0 1  0 0 0 0 0.95  0 0 0 0 0.85  0.9 0 0 0 -0.42')}
  ${maskOf('mA', 0.28, 0.32, 0.62)}${maskOf('mB', 0.74, 0.26, 0.42)}${maskOf('mD', 0.5, 0.35, 0.75)}
  ${blur('soft', 6)}${blur('blur20', 20)}${blur('blur40', 40)}${blur('blur90', 90)}
  <filter id="gg" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="14" result="b"/><feFlood flood-color="${HONEY}"/><feComposite in2="b" operator="in" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
  <radialGradient id="gas" cx="0.7" cy="0.36" r="0.78"><stop offset="0" stop-color="#ffe2a8"/><stop offset="0.32" stop-color="#d08a52"/><stop offset="0.68" stop-color="#6a2444"/><stop offset="1" stop-color="#1a0614"/></radialGradient>
  <linearGradient id="ringG" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#a23b5c"/><stop offset="0.5" stop-color="${GOLD}"/><stop offset="1" stop-color="#ffe9a8"/></linearGradient>
  <clipPath id="gasClip"><circle cx="760" cy="540" r="250"/></clipPath>
  <radialGradient id="moon" cx="0.75" cy="0.32" r="0.8"><stop offset="0" stop-color="#fff6e0"/><stop offset="0.45" stop-color="#c9a8c0"/><stop offset="1" stop-color="#2a0a24"/></radialGradient>
  <linearGradient id="comet" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${CREAM}" stop-opacity="0"/><stop offset="1" stop-color="${CREAM}" stop-opacity="0.9"/></linearGradient>
  <radialGradient id="hglow" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#ffb070" stop-opacity="0.6"/><stop offset="0.5" stop-color="#a23b5c" stop-opacity="0.25"/><stop offset="1" stop-color="#a23b5c" stop-opacity="0"/></radialGradient>
  <linearGradient id="groundG" gradientUnits="userSpaceOnUse" x1="0" y1="1760" x2="0" y2="2304"><stop offset="0" stop-color="#5c1e46"/><stop offset="0.35" stop-color="#2e0b26"/><stop offset="1" stop-color="#100309"/></linearGradient>
  <linearGradient id="beamG" gradientUnits="userSpaceOnUse" x1="0" y1="${BEAM.top}" x2="0" y2="${BEAM.bottom}"><stop offset="0" stop-color="${CREAM}" stop-opacity="0.62"/><stop offset="0.6" stop-color="${HONEY}" stop-opacity="0.3"/><stop offset="1" stop-color="${HONEY}" stop-opacity="0.16"/></linearGradient>
  <radialGradient id="pool" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="${CREAM}" stop-opacity="0.85"/><stop offset="0.5" stop-color="${HONEY}" stop-opacity="0.35"/><stop offset="1" stop-color="${HONEY}" stop-opacity="0"/></radialGradient>
  <linearGradient id="flare" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ffe9a8" stop-opacity="0"/><stop offset="0.5" stop-color="#fff6e0" stop-opacity="0.85"/><stop offset="1" stop-color="#ffe9a8" stop-opacity="0"/></linearGradient>
  <radialGradient id="vig" cx="0.5" cy="0.46" r="0.72"><stop offset="0.55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.62"/></radialGradient>`;
}

function starfield() {
  seed = 4242;
  const cols = ['#fff6e0', '#ffe9a8', '#f4d8ff', '#ffffff', '#ffd2c2'];
  let out = '';
  for (let i = 0; i < 1900; i++) {
    const x = rnd() * W, y = rnd() * H;
    if (y > hy(x) - 40) continue;
    const r = 0.8 + Math.pow(rnd(), 3) * 3.4;
    out += `<circle cx="${f(x)}" cy="${f(y)}" r="${r.toFixed(2)}" fill="${pick(cols)}" opacity="${(0.3 + rnd() * 0.7).toFixed(2)}"/>`;
  }
  for (let i = 0; i < 40; i++) { // a few bright ones with soft glints
    const x = rnd() * W, y = rnd() * (hy(rnd() * W) - 260);
    if (inBeam(x, y, -120) || Math.hypot(x - CX, y - U.y) < 640 || Math.hypot(x - 760, y - 540) < 330) continue;
    const L = 16 + rnd() * 46;
    out += `<g transform="translate(${f(x)} ${f(y)})" opacity="${(0.55 + rnd() * 0.45).toFixed(2)}"><circle r="${f(L / 5)}" fill="#fff6e0" opacity="0.55" filter="url(#soft)"/><circle r="${f(L / 14 + 1)}" fill="#fff"/><path d="M${f(-L)} 0 H${f(L)} M0 ${f(-L)} V${f(L)}" stroke="${CREAM}" stroke-width="2" opacity="0.7"/></g>`;
  }
  return out;
}

function skyObjects() {
  // A ringed gas giant, high on the left; a small moon on the right; one comet.
  return `
  <g opacity="0.95">
    <ellipse cx="760" cy="540" rx="520" ry="92" transform="rotate(-14 760 540)" fill="none" stroke="url(#ringG)" stroke-width="26" opacity="0.45"/>
    <circle cx="760" cy="540" r="250" fill="url(#gas)"/>
    <g clip-path="url(#gasClip)" opacity="0.2" transform="rotate(-14 760 540)">
      ${[-150, -95, -40, 20, 70, 130, 175].map((dy, i) => `<ellipse cx="760" cy="${540 + dy}" rx="320" ry="${14 + (i % 3) * 8}" fill="#2a0a24"/>`).join('')}
    </g>
    <circle cx="760" cy="540" r="250" fill="none" stroke="#ffe9a8" stroke-width="3" opacity="0.35"/>
    <g transform="rotate(-14 760 540)"><path d="M240 540 A520 92 0 0 0 1280 540" fill="none" stroke="url(#ringG)" stroke-width="26" opacity="0.85"/></g>
  </g>
  <circle cx="3470" cy="400" r="66" fill="url(#moon)"/>
  <path d="M2760 330 L3330 190" stroke="url(#comet)" stroke-width="5" stroke-linecap="round"/>
  <circle cx="3330" cy="190" r="16" fill="${CREAM}" filter="url(#soft)"/><circle cx="3330" cy="190" r="6" fill="#fff"/>`;
}

function ground() {
  // Bumpy far ridge along the horizon curve, a gold rim on its top edge, then darker dunes.
  seed = 99;
  const pts = [];
  for (let x = -100; x <= W + 100; x += 48) pts.push([x, hy(x) - (6 + rnd() * 18 + (Math.sin(x / 210) + 1) * 14)]);
  const top = pts.map(([x, y], i) => `${i ? 'L' : 'M'}${f(x)} ${f(y)}`).join(' ');
  const dune = (y0, amp, per, ph, fill, op) => {
    let d = `M-100 ${y0}`;
    for (let x = -100; x <= W + 100; x += 64) d += ` L${x} ${f(y0 + Math.sin(x / per + ph) * amp + Math.sin(x / (per * 0.37) + ph * 2) * amp * 0.35)}`;
    return `<path d="${d} L${W + 100} ${H + 10} L-100 ${H + 10} Z" fill="${fill}" opacity="${op}"/>`;
  };
  return `
  <ellipse cx="${CX}" cy="1800" rx="2800" ry="440" fill="url(#hglow)"/>
  <path d="${top} L${W + 100} ${H + 10} L-100 ${H + 10} Z" fill="url(#groundG)"/>
  <path d="${top}" fill="none" stroke="${GOLD}" stroke-width="14" opacity="0.35" filter="url(#blur20)"/>
  <path d="${top}" fill="none" stroke="${HONEY}" stroke-width="4" opacity="0.85"/>
  ${dune(1990, 26, 380, 0.4, '#24081d', 0.75)}
  ${dune(2130, 34, 300, 2.1, '#16050f', 0.85)}`;
}

function beam() {
  const { top, topHw, bottom, bottomHw } = BEAM;
  let streaks = '';
  seed = 777;
  for (let i = 0; i < 16; i++) {
    const u = -0.92 + rnd() * 1.84;
    streaks += `<path d="M${f(CX + u * topHw)} ${top} L${f(CX + u * bottomHw)} ${bottom}" stroke="${CREAM}" stroke-width="${f(6 + rnd() * 26)}" opacity="${(0.05 + rnd() * 0.1).toFixed(2)}"/>`;
  }
  let dots = '';
  for (let i = 0; i < 900 && dots.length < 60000; i++) {
    const y = top + 60 + rnd() * (bottom - top - 80), x = CX + (rnd() * 2 - 1) * beamHw(y);
    if (!inBeam(x, y, 20)) continue;
    dots += `<circle cx="${f(x)}" cy="${f(y)}" r="${(1.2 + Math.pow(rnd(), 2) * 4.5).toFixed(2)}" fill="${rnd() < 0.5 ? CREAM : HONEY}" opacity="${(0.25 + rnd() * 0.7).toFixed(2)}"/>`;
  }
  const poly = `M${CX - topHw} ${top} L${CX + topHw} ${top} L${CX + bottomHw} ${bottom} L${CX - bottomHw} ${bottom} Z`;
  return `
  <path d="${poly}" fill="url(#beamG)"/>
  <path d="M${CX - topHw * 0.6} ${top} L${CX + topHw * 0.6} ${top} L${CX + bottomHw * 0.5} ${bottom} L${CX - bottomHw * 0.5} ${bottom} Z" fill="${CREAM}" opacity="0.16" filter="url(#blur40)"/>
  <g filter="url(#blur20)">${streaks}</g>
  <ellipse cx="${CX}" cy="${bottom}" rx="720" ry="96" fill="url(#pool)"/>
  ${dots}`;
}

/** Small glyph tiles drifting up the beam, as if the board is being lifted piece by piece. */
function tiles() {
  const T = [[1830, 1050, 70, -20], [2290, 1120, 60, 25], [1740, 1640, 80, 12], [2360, 1700, 74, -18], [1990, 1790, 64, 30], [1640, 1900, 90, -6], [2450, 1905, 84, 10], [2160, 1940, 96, -4]];
  return T.map(([x, y, s, r], i) => `<g transform="translate(${x} ${y}) rotate(${r})" filter="url(#gg)" opacity="${(0.95 - i * 0.03).toFixed(2)}">
    <rect x="${-s / 2}" y="${-s / 2}" width="${s}" height="${s}" rx="${s * 0.16}" fill="#2a1020" stroke="${GOLD}" stroke-width="4"/>
    <g transform="scale(${(s / 76 * 1.15).toFixed(3)})">${GLYPHS[i % GLYPHS.length](GOLD)}</g></g>`).join('');
}

function saucer() {
  const lights = [-90, -45, 0, 45, 90].map((dx) => `<circle cx="${CX + dx * U.s}" cy="${U.y + 8 * U.s}" r="${9 * U.s * 2.4}" fill="${HONEY}" opacity="0.45"/>`).join('');
  const fy = U.y + 8 * U.s;
  return `
  <ellipse cx="${CX}" cy="${U.y + 34 * U.s}" rx="${130 * U.s}" ry="${24 * U.s}" fill="${HONEY}" opacity="0.5" filter="url(#blur40)"/>
  ${ufo({ ...U, hull: '#f3e3b0', dark: '#5a3a12', dome: '#ffe9a8', light: GOLD })}
  <g filter="url(#blur20)">${lights}</g>
  <path d="M${CX - 128 * U.s} ${U.y - 6 * U.s} A${140 * U.s} ${36 * U.s} 0 0 1 ${CX + 128 * U.s} ${U.y - 6 * U.s}" fill="none" stroke="#fff" stroke-width="6" opacity="0.5"/>
  <rect x="${CX - 1150}" y="${fy - 22}" width="2300" height="44" fill="url(#flare)" opacity="0.26" filter="url(#blur20)"/>
  <rect x="${CX - 900}" y="${fy - 3}" width="1800" height="6" fill="url(#flare)" opacity="0.7"/>`;
}

/** The curious ones: a small alien on a rock pointing at the beam, and eyes in a crater. */
function watchers() {
  const fx = 1390, feet = 1874;
  const fig = (fill) => `
    <path d="M${fx - 15} ${feet - 100} h30 a8 8 0 0 1 8 8 v56 a8 8 0 0 1 -8 8 h-30 a8 8 0 0 1 -8 -8 v-56 a8 8 0 0 1 8 -8 z" fill="${fill}"/>
    <path d="M${fx - 9} ${feet - 30} L${fx - 12} ${feet}" stroke="${fill}" stroke-width="12" stroke-linecap="round"/>
    <path d="M${fx + 9} ${feet - 30} L${fx + 12} ${feet}" stroke="${fill}" stroke-width="12" stroke-linecap="round"/>
    <path d="M${fx - 20} ${feet - 88} L${fx - 34} ${feet - 46}" stroke="${fill}" stroke-width="10" stroke-linecap="round"/>
    <path d="M${fx + 20} ${feet - 88} L${fx + 62} ${feet - 122} L${fx + 84} ${feet - 156}" stroke="${fill}" stroke-width="10" stroke-linecap="round" fill="none"/>
    <path d="M${fx - 12} ${feet - 166} Q${fx - 22} ${feet - 200} ${fx - 40} ${feet - 212}" stroke="${fill}" stroke-width="6" fill="none" stroke-linecap="round"/>
    <path d="M${fx + 12} ${feet - 166} Q${fx + 22} ${feet - 200} ${fx + 40} ${feet - 212}" stroke="${fill}" stroke-width="6" fill="none" stroke-linecap="round"/>
    ${alienHead({ x: fx, y: feet - 134, s: 0.24, skin: fill, skinDark: fill, eye: fill, shine: false })}`;
  const rock = `M1150 2000 L1215 1918 L1290 1884 L1350 ${feet - 2} L1470 ${feet - 6} L1545 1902 L1610 1950 L1660 2010 Z`;
  return `
  <path d="${rock}" fill="#1a0613"/>
  <path d="M1470 ${feet - 6} L1545 1902 L1610 1950" fill="none" stroke="${HONEY}" stroke-width="5" opacity="0.7"/>
  <g transform="translate(6 0)" filter="url(#blur20)" opacity="0.8">${fig(HONEY)}</g>
  ${fig('#140410')}
  <g transform="translate(${fx} ${feet - 134}) scale(0.24)">
    <path d="M-30 -10 C -40 -60 -110 -70 -112 -25 C -114 20 -50 45 -30 -10 Z" fill="${GOLD}"/><path d="M30 -10 C 40 -60 110 -70 112 -25 C 114 20 50 45 30 -10 Z" fill="${GOLD}"/>
  </g>
  <circle cx="${fx - 40}" cy="${feet - 212}" r="7" fill="${GOLD}"/><circle cx="${fx + 40}" cy="${feet - 212}" r="7" fill="${GOLD}"/>
  <ellipse cx="2800" cy="1952" rx="175" ry="46" fill="#24081d"/>
  <ellipse cx="2800" cy="1956" rx="138" ry="28" fill="#08020a"/>
  <path d="M2662 1952 A138 28 0 0 1 2938 1952" fill="none" stroke="${HONEY}" stroke-width="3" opacity="0.45"/>
  <g filter="url(#soft)" opacity="0.8"><ellipse cx="2776" cy="1952" rx="16" ry="9" fill="${GOLD}"/><ellipse cx="2824" cy="1952" rx="16" ry="9" fill="${GOLD}"/></g>
  <ellipse cx="2776" cy="1952" rx="12" ry="6" fill="${CREAM}" transform="rotate(-12 2776 1952)"/><ellipse cx="2824" cy="1952" rx="12" ry="6" fill="${CREAM}" transform="rotate(12 2824 1952)"/>`;
}

function foreground() {
  // Dark rocks in the bottom corners frame the shot; a few gold crystals catch the light.
  const crystal = (x, y, h, r) => `<g transform="translate(${x} ${y}) rotate(${r})"><path d="M0 0 L${h * 0.18} ${-h * 0.75} L0 ${-h} L${-h * 0.18} ${-h * 0.75} Z" fill="${GOLD}" opacity="0.9"/><path d="M0 0 L0 ${-h} L${h * 0.18} ${-h * 0.75} Z" fill="#fff1c8" opacity="0.55"/></g>`;
  return `
  <path d="M-20 2120 L120 2040 L300 2060 L420 2130 L560 2180 L660 2310 L-20 2310 Z" fill="#0b0207"/>
  <path d="M3500 2310 L3600 2170 L3760 2090 L3940 2070 L4110 2110 L4110 2310 Z" fill="#0b0207"/>
  <g filter="url(#gg)">${crystal(330, 2075, 120, -12)}${crystal(380, 2085, 80, 14)}${crystal(3800, 2095, 110, 8)}${crystal(3740, 2105, 70, -18)}</g>`;
}

function scene() {
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${W} ${H}" width="${W}" height="${H}"><defs>${defs()}</defs>
  <rect width="${W}" height="${H}" fill="url(#sky)"/>
  <rect width="${W}" height="${H}" filter="url(#nebA)" mask="url(#mA)" opacity="0.8"/>
  <rect width="${W}" height="${H}" filter="url(#nebB)" mask="url(#mB)" opacity="0.4"/>
  <rect width="${W}" height="${H}" filter="url(#dust)" mask="url(#mD)" opacity="0.55"/>
  ${starfield()}
  ${skyObjects()}
  ${ground()}
  ${beam()}
  <ellipse cx="${CX}" cy="1380" rx="420" ry="420" fill="${HONEY}" opacity="0.12" filter="url(#blur90)"/>
  ${tiles()}
  ${grid({ x: CX, y: 1380, size: 420, rot: -8, frame: GOLD, frameW: 10, cell: '#2a1020', cellStroke: '#8a5a12', center: GOLD, face: '#2a1020', eye: GOLD, glowOn: true })}
  ${saucer()}
  ${watchers()}
  ${foreground()}
  <rect width="${W}" height="${H}" fill="url(#vig)"/>
  <rect width="${W}" height="${H}" filter="url(#grain)" opacity="0.05"/>
</svg>`;
}

const out = resolve(process.argv[2] ?? join(root, '..', 'store-launch', 'developer-profile', 'final'));
mkdirSync(out, { recursive: true });
const browser = await chromium.launch(process.env.PW_CHROMIUM ? { executablePath: process.env.PW_CHROMIUM } : {});
const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
await page.setContent(`<!doctype html><html><head><style>html,body{margin:0;background:#07010a}svg{display:block}</style></head><body>${scene()}</body></html>`);
await page.waitForTimeout(400);
const raw = join(out, '.header-raw.png');
await page.screenshot({ path: raw, fullPage: false });
await browser.close();
// Google wants no alpha: write a 24-bit PNG and a JPG.
execFileSync('python3', ['-I', '-c', `
import sys, os
from PIL import Image
raw, out = sys.argv[1], sys.argv[2]
im = Image.open(raw).convert('RGB')
assert im.size == (4096, 2304), im.size
im.save(os.path.join(out, 'developer-header-4096x2304.png'), optimize=True)
im.save(os.path.join(out, 'developer-header-4096x2304.jpg'), quality=90, optimize=True, progressive=True, subsampling=0)
os.remove(raw)
`, raw, out]);
console.log(`header -> ${out}/developer-header-4096x2304.{jpg,png}`);
