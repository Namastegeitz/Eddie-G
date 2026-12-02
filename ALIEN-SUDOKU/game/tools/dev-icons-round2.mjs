#!/usr/bin/env node
/* Developer icon, round 2: 15 variations of the owner's pick, #20 "Tractor beam" with
   #8's glyph grid floating inside the UFO's light.

   node tools/dev-icons-round2.mjs [outDir]
   then: python3 tools/dev-icons-sheet.py <outDir> "<title>" */
import { writeFileSync } from 'node:fs';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { render, svg, stars, glow, radial, linear, alienHead } from './dev-icons.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');

const BG = {
  space: radial('bg', [[0, '#2a0d55'], [0.55, '#10052a'], [1, '#05010f']]),
  plum: radial('bg', [[0, '#3a1240'], [1, '#0f030c']]),
  sunset: linear('bg', [[0, '#1a0638'], [0.6, '#5c0f6b'], [1, '#c2386b']]),
  navy: radial('bg', [[0, '#123a72'], [1, '#040b1c']]),
  light: linear('bg', [[0, '#f6f0ff'], [1, '#d8c8ff']]),
  flat: '',
};

// Little alien glyphs for the eight outer cells (the game's boards use glyphs, not digits).
const GLYPHS = [
  (c) => `<circle r="15" fill="none" stroke="${c}" stroke-width="6"/>`,
  (c) => `<path d="M0 -17 L16 12 H-16 Z" fill="${c}"/>`,
  (c) => `<path d="M0 -18 L15 0 L0 18 L-15 0 Z" fill="${c}"/>`,
  (c) => `<path d="M-16 0 H16 M0 -16 V16" stroke="${c}" stroke-width="7" stroke-linecap="round"/>`,
  (c) => `<path d="M0 -18 L5 -6 L18 -6 L8 3 L12 16 L0 8 L-12 16 L-8 3 L-18 -6 L-5 -6 Z" fill="${c}"/>`,
  (c) => `<path d="M5 -17 A17 17 0 1 0 5 17 A13 13 0 1 1 5 -17 Z" fill="${c}"/>`,
  (c) => `<rect x="-14" y="-14" width="28" height="28" rx="4" fill="none" stroke="${c}" stroke-width="6"/>`,
  (c) => `<path d="M-13 -13 L13 13 M13 -13 L-13 13" stroke="${c}" stroke-width="7" stroke-linecap="round"/>`,
];

/** #8's 3×3 grid: pink frame, dark cells, a green centre cell with an alien face. */
function grid({ x = 256, y = 350, size = 150, rot = 12, frame = '#ff4fd8', frameW = 5, cell = '#1d0f3d', cellStroke = '#7b5cff', center = '#39ff9c', face = '#05010f', eye = '#39ff9c', glyphs = null, glowOn = false }) {
  const s = size / 268;
  let cells = '', g = 0;
  for (let i = 0; i < 9; i++) {
    const cx = -120 + (i % 3) * 82, cy = -120 + Math.floor(i / 3) * 82;
    cells += `<rect x="${cx}" y="${cy}" width="76" height="76" rx="12" fill="${i === 4 ? center : cell}" stroke="${cellStroke}" stroke-width="3"/>`;
    if (glyphs && i !== 4) cells += `<g transform="translate(${cx + 38} ${cy + 38}) scale(1.05)">${GLYPHS[g++](glyphs)}</g>`;
  }
  return `<g transform="translate(${x} ${y}) rotate(${rot}) scale(${s.toFixed(4)})"${glowOn ? ' filter="url(#gg)"' : ''}>
    <rect x="-134" y="-134" width="268" height="268" rx="24" fill="${cell}" opacity="0.55"/>
    ${cells}
    <rect x="-134" y="-134" width="268" height="268" rx="24" fill="none" stroke="${frame}" stroke-width="${(frameW / s).toFixed(1)}"/>
    ${alienHead({ x: 0, y: 0, s: 0.22, skin: face, skinDark: face, eye, shine: false })}
  </g>`;
}

/** #20's saucer, optionally with an alien pilot under the glass. */
function ufo({ x = 256, y = 160, s = 1, hull = '#b9c4e6', dark = '#59628a', dome = '#8ff7ff', light = '#39ff9c', pilot = null, shine = true }) {
  return `<g transform="translate(${x} ${y}) scale(${s})">
    ${pilot
      ? `${alienHead({ x: 0, y: -50, s: 0.17, skin: pilot, skinDark: '#1fa85a', eye: '#0b0420', shine: true })}
    <path d="M-68 -14 C -66 -102 66 -102 68 -14 Z" fill="${dome}" opacity="0.3" stroke="${dome}" stroke-width="4"/>
    <path d="M-44 -56 C -36 -80 -12 -86 2 -84" stroke="#fff" stroke-width="6" fill="none" stroke-linecap="round" opacity="0.75"/>`
      : `<path d="M-62 -6 C -60 -60 60 -60 62 -6 Z" fill="${dome}" opacity="0.85"/>
    ${shine ? '<path d="M-40 -32 C -30 -50 0 -52 10 -46" stroke="#fff" stroke-width="6" fill="none" stroke-linecap="round" opacity="0.7"/>' : ''}`}
    <ellipse cx="0" cy="0" rx="140" ry="36" fill="${hull}"/>
    <ellipse cx="0" cy="10" rx="120" ry="20" fill="${dark}"/>
    ${[-90, -45, 0, 45, 90].map((dx) => `<circle cx="${dx}" cy="8" r="9" fill="${light}"/>`).join('')}
  </g>`;
}

function compose(o) {
  const U = { x: 256, y: 160, s: 1, ...o.ufo };
  const B = { top: 56, bottom: 150, to: 512, color: '#8ff7ff', opacity: 0.6, ...o.beam };
  let defs = BG[o.bg ?? 'space'];
  defs += o.flat
    ? ''
    : `<linearGradient id="beam" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${B.color}" stop-opacity="${B.opacity}"/><stop offset="1" stop-color="${B.color}" stop-opacity="0"/></linearGradient>`;
  if (o.gridGlow) defs += glow('gg', 7, o.gridGlow);
  if (o.badge) defs += '<path id="bot" d="M52 256 A204 204 0 0 0 460 256"/>';
  const top = U.y + 16 * U.s;
  let body = o.bg === 'flat' ? `<rect width="512" height="512" fill="${o.flatBg ?? '#1b0b3a'}"/>` : '<rect width="512" height="512" fill="url(#bg)"/>';
  if (o.stars !== 0) body += stars(o.stars ?? 60, { color: o.starColor ?? '#fff', s: o.seed ?? 11 });
  if (o.horizon) {
    const H = { fill: '#2fbf71', rim: '#8dffc0', ...(o.horizon === true ? {} : o.horizon) };
    body += `<path d="M-20 452 Q256 384 532 452 V532 H-20 Z" fill="${H.fill}"/>${H.shade ? `<path d="M-20 474 Q256 412 532 474 V532 H-20 Z" fill="${H.shade}"/>` : ''}<path d="M-20 452 Q256 384 532 452" stroke="${H.rim}" stroke-width="5" fill="none"/>`;
  }
  body += `<path d="M${U.x - B.top * U.s} ${top} L${U.x + B.top * U.s} ${top} L${U.x + B.bottom} ${B.to} L${U.x - B.bottom} ${B.to} Z" fill="${o.flat ? B.color : 'url(#beam)'}"${o.flat ? ` opacity="${B.opacity}"` : ''}/>`;
  if (o.sparkles) body += stars(34, { color: B.color === '#8ff7ff' ? '#e8fdff' : '#fff', min: 1.2, max: 3.4, area: [U.x - 70, top + 30, U.x + 70, B.to - 40], s: 23 });
  body += grid({ ...o.grid, glowOn: !!o.gridGlow });
  body += ufo({ ...U, shine: !o.flat });
  if (o.badge) {
    body += `<circle cx="256" cy="256" r="236" fill="none" stroke="${o.badge.ring}" stroke-width="8"/>`;
    body += `<text font-family="Orbitron" font-weight="900" font-size="34" fill="${o.badge.text}" letter-spacing="10"><textPath href="#bot" startOffset="50%" text-anchor="middle">EDDIE G</textPath></text>`;
  }
  return svg(defs, body);
}

const ROUND2 = [
  { name: 'Classic blend', o: { grid: {} } },
  { name: 'Straight up', o: { ufo: { y: 150, s: 0.95 }, grid: { rot: 0, size: 168, y: 352 } } },
  { name: 'Pilot aboard', o: { ufo: { y: 172, pilot: '#5df28f' }, grid: { y: 360, rot: -10 } } },
  { name: 'Neon green', o: { beam: { color: '#39ff9c', opacity: 0.5 }, gridGlow: '#39ff9c', ufo: { light: '#ff4fd8', dome: '#b8ffd6' }, grid: { frame: '#39ff9c', cell: '#06240f', cellStroke: '#39ff9c', rot: 8 } } },
  { name: 'Glyph board', o: { grid: { size: 168, rot: 8, y: 352, glyphs: '#c58bff' } } },
  { name: 'Gold & velvet', o: { bg: 'plum', starColor: '#ffe9a8', beam: { color: '#ffd98a', opacity: 0.5 }, ufo: { hull: '#f3e3b0', dark: '#5a3a12', dome: '#ffe9a8', light: '#e2b34a' }, grid: { frame: '#e2b34a', cell: '#2a1020', cellStroke: '#8a5a12', center: '#e2b34a', face: '#2a1020', eye: '#e2b34a' } } },
  { name: 'Sunset abduction', o: { bg: 'sunset', beam: { color: '#ffb3e6', opacity: 0.6 }, ufo: { light: '#ffe66b' }, grid: { frame: '#ffe66b', cell: '#2a0638', cellStroke: '#ff4fd8', center: '#3de8ff', eye: '#3de8ff' } } },
  { name: 'Planet horizon', o: { horizon: true, ufo: { y: 140 }, beam: { to: 440 }, grid: { y: 316, size: 140, rot: -8 } } },
  { name: 'Big & bold', o: { ufo: { y: 150, s: 1.22 }, beam: { top: 56, bottom: 180 }, grid: { size: 182, y: 352, rot: 10, frameW: 6 } } },
  { name: 'Sparkle beam', o: { sparkles: true, beam: { opacity: 0.72 }, gridGlow: '#8ff7ff', grid: { rot: 14 } } },
  { name: 'Flat minimal', o: { bg: 'flat', flat: true, stars: 0, beam: { opacity: 0.22 }, ufo: { hull: '#d7dcf0', dark: '#4b537a' }, grid: { rot: 0 } } },
  { name: 'Night blue', o: { bg: 'navy', beam: { color: '#bfe9ff', opacity: 0.55 }, ufo: { light: '#3de8ff', dome: '#d6f3ff' }, grid: { frame: '#3de8ff', cell: '#0b1f3f', cellStroke: '#3d7cff', center: '#3de8ff', eye: '#3de8ff' } } },
  { name: 'Badge ring', o: { badge: { ring: '#8ff7ff', text: '#e8fdff' }, ufo: { y: 140, s: 0.85 }, beam: { bottom: 118, to: 420 }, grid: { y: 290, size: 128 } } },
  { name: 'Light mode', o: { bg: 'light', starColor: '#7b5cff', stars: 40, beam: { color: '#7b5cff', opacity: 0.42 }, ufo: { hull: '#2a0d55', dark: '#140629', dome: '#7ff0ff', light: '#39ff9c' }, grid: { cell: '#2a0d55' } } },
  { name: 'Hot pink', o: { beam: { color: '#ff4fd8', opacity: 0.55 }, ufo: { light: '#3de8ff', dome: '#ffc6f2' }, grid: { frame: '#ff8ae6', cell: '#2a0638', cellStroke: '#ff4fd8' } } },
].map((v) => ({ name: v.name, svg: () => compose(v.o) }));

/** The owner's choice: round 2 #8 (Planet horizon) in #6's Gold & velvet colours. */
const FINAL = {
  name: 'Final: gold & velvet planet horizon',
  svg: () => compose({
    bg: 'plum', starColor: '#ffe9a8', horizon: { fill: '#4a1638', shade: '#2e0b22', rim: '#e2b34a' },
    beam: { color: '#ffd98a', opacity: 0.5, to: 440 },
    ufo: { y: 140, hull: '#f3e3b0', dark: '#5a3a12', dome: '#ffe9a8', light: '#e2b34a' },
    grid: { y: 316, size: 140, rot: -8, frame: '#e2b34a', cell: '#2a1020', cellStroke: '#8a5a12', center: '#e2b34a', face: '#2a1020', eye: '#e2b34a' },
  }),
};

export { ROUND2, FINAL, GLYPHS, compose, grid, ufo };

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (process.argv[2] === 'final') {
    const out = resolve(join(root, '..', 'store-launch', 'developer-profile', 'final'));
    const [f] = await render([FINAL], out);
    const { renameSync } = await import('node:fs');
    renameSync(f.file, join(out, 'developer-icon-512.png'));
    console.log(`final -> ${join(out, 'developer-icon-512.png')}`);
    process.exit(0);
  }
  const out = resolve(process.argv[2] ?? join(root, '..', 'store-launch', 'developer-profile', 'icons-round2'));
  const files = await render(ROUND2, out);
  writeFileSync(join(out, 'names.json'), JSON.stringify(files.map((f, i) => ({ n: i + 1, name: f.name })), null, 1));
  console.log(`${files.length} icons -> ${out}`);
}
