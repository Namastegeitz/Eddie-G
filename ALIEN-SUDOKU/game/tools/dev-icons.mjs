#!/usr/bin/env node
/* Developer icon concepts for the Google Play developer profile (Eddie G).
   Google's spec: 512 × 512, 32-bit PNG. Shown in a circle on Google Play, so each
   design keeps its subject inside the middle ~80%.

   node tools/dev-icons.mjs round1 <outDir>      25 concepts + sheet.jpg
   (round 2 variations are made from the chosen concept: see ROUND2 at the bottom) */
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const font = (pkg, file) => `data:font/woff2;base64,${readFileSync(join(root, 'node_modules', '@fontsource', pkg, 'files', file)).toString('base64')}`;
const FONTS = `
@font-face{font-family:Orbitron;font-weight:900;src:url(${font('orbitron', 'orbitron-latin-900-normal.woff2')})}
@font-face{font-family:Orbitron;font-weight:700;src:url(${font('orbitron', 'orbitron-latin-700-normal.woff2')})}
@font-face{font-family:Cinzel;font-weight:700;src:url(${font('cinzel', 'cinzel-latin-700-normal.woff2')})}
@font-face{font-family:Cinzel;font-weight:900;src:url(${font('cinzel', 'cinzel-latin-900-normal.woff2')})}
@font-face{font-family:Bungee;src:url(${font('bungee', 'bungee-latin-400-normal.woff2')})}
@font-face{font-family:BlackOps;src:url(${font('black-ops-one', 'black-ops-one-latin-400-normal.woff2')})}
@font-face{font-family:Fredoka;font-weight:700;src:url(${font('fredoka', 'fredoka-latin-700-normal.woff2')})}
@font-face{font-family:Audiowide;src:url(${font('audiowide', 'audiowide-latin-400-normal.woff2')})}
@font-face{font-family:Exo;font-weight:800;src:url(${font('exo-2', 'exo-2-latin-800-normal.woff2')})}
@font-face{font-family:Grotesk;font-weight:700;src:url(${font('space-grotesk', 'space-grotesk-latin-700-normal.woff2')})}`;

// ---------- shared pieces ----------
let seed = 7;
const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
function stars(n, { color = '#fff', min = 0.6, max = 2.2, area = [0, 0, 512, 512], s = 11 } = {}) {
  seed = s;
  let out = '';
  for (let i = 0; i < n; i++) {
    const x = area[0] + rnd() * (area[2] - area[0]), y = area[1] + rnd() * (area[3] - area[1]);
    out += `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="${(min + rnd() * (max - min)).toFixed(2)}" fill="${color}" opacity="${(0.35 + rnd() * 0.65).toFixed(2)}"/>`;
  }
  return out;
}
const glow = (id, sd = 8, col = null) => `<filter id="${id}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="${sd}" result="b"/>${col ? `<feFlood flood-color="${col}"/><feComposite in2="b" operator="in" result="b"/>` : ''}<feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>`;
const radial = (id, stops, cx = '50%', cy = '45%', r = '70%') => `<radialGradient id="${id}" cx="${cx}" cy="${cy}" r="${r}">${stops.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('')}</radialGradient>`;
const linear = (id, stops, x2 = '0', y2 = '1') => `<linearGradient id="${id}" x1="0" y1="0" x2="${x2}" y2="${y2}">${stops.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('')}</linearGradient>`;
const svg = (defs, body) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512"><defs>${defs}</defs>${body}</svg>`;
const SPACE = (id = 'sp') => radial(id, [[0, '#2a0d55'], [0.55, '#10052a'], [1, '#05010f']]);

/** A friendly classic alien head (domed, big almond eyes), used by several concepts. */
function alienHead({ x = 256, y = 270, s = 1, skin = '#5df28f', skinDark = '#1fa85a', eye = '#0b0420', shine = true } = {}) {
  return `<g transform="translate(${x} ${y}) scale(${s})">
    <path d="M0 -150 C 95 -150 140 -80 140 -15 C 140 70 60 140 0 150 C -60 140 -140 70 -140 -15 C -140 -80 -95 -150 0 -150 Z" fill="${skin}"/>
    <path d="M0 150 C 60 140 140 70 140 -15 C 140 -40 133 -62 121 -82 C 125 20 70 110 0 128 C -70 110 -125 20 -121 -82 C -133 -62 -140 -40 -140 -15 C -140 70 -60 140 0 150 Z" fill="${skinDark}" opacity="0.55"/>
    <path d="M-30 -10 C -40 -60 -110 -70 -112 -25 C -114 20 -50 45 -30 -10 Z" fill="${eye}"/>
    <path d="M30 -10 C 40 -60 110 -70 112 -25 C 114 20 50 45 30 -10 Z" fill="${eye}"/>
    ${shine ? '<ellipse cx="-78" cy="-35" rx="12" ry="7" fill="#fff" opacity="0.9" transform="rotate(-20 -78 -35)"/><ellipse cx="78" cy="-35" rx="12" ry="7" fill="#fff" opacity="0.9" transform="rotate(20 78 -35)"/>' : ''}
    <path d="M-22 75 Q 0 88 22 75" stroke="${eye}" stroke-width="7" fill="none" stroke-linecap="round" opacity="0.7"/>
  </g>`;
}
/** A flying saucer, centered at (x, y). */
function saucer({ x = 256, y = 256, s = 1, hull = '#b9c4e6', dark = '#59628a', dome = '#8ff7ff', light = '#39ff9c' } = {}) {
  return `<g transform="translate(${x} ${y}) scale(${s})">
    <path d="M-62 -6 C -60 -60 60 -60 62 -6 Z" fill="${dome}" opacity="0.85"/>
    <path d="M-40 -32 C -30 -50 0 -52 10 -46" stroke="#fff" stroke-width="6" fill="none" stroke-linecap="round" opacity="0.7"/>
    <ellipse cx="0" cy="0" rx="140" ry="36" fill="${hull}"/>
    <ellipse cx="0" cy="10" rx="120" ry="20" fill="${dark}"/>
    ${[-90, -45, 0, 45, 90].map((dx) => `<circle cx="${dx}" cy="8" r="9" fill="${light}"/>`).join('')}
  </g>`;
}

// ---------- the 25 concepts ----------
const ROUND1 = [
  { name: 'Neon monogram', svg: () => svg(SPACE() + glow('g1', 10, '#39ff9c'), `<rect width="512" height="512" fill="url(#sp)"/>${stars(60)}
    <circle cx="256" cy="256" r="190" fill="none" stroke="#ff4fd8" stroke-width="6" opacity="0.8" stroke-dasharray="40 18"/>
    <text x="256" y="300" text-anchor="middle" font-family="Orbitron" font-weight="900" font-size="150" fill="#39ff9c" filter="url(#g1)" letter-spacing="-4">EG</text>`) },
  { name: 'Gold crest', svg: () => svg(radial('bg', [[0, '#1c1a14'], [1, '#050505']]) + linear('gold', [[0, '#fff1b8'], [0.45, '#e2b34a'], [1, '#8a5a12']], '1', '1'), `<rect width="512" height="512" fill="url(#bg)"/>${stars(40, { color: '#ffe9a8', max: 1.6 })}
    <circle cx="256" cy="256" r="196" fill="none" stroke="url(#gold)" stroke-width="10"/><circle cx="256" cy="256" r="176" fill="none" stroke="url(#gold)" stroke-width="2"/>
    <text x="256" y="305" text-anchor="middle" font-family="Cinzel" font-weight="900" font-size="170" fill="url(#gold)">EG</text>
    <path d="M196 340 H316" stroke="url(#gold)" stroke-width="4"/><path d="M256 92 l10 18 20 3 -15 14 4 20 -19 -10 -19 10 4 -20 -15 -14 20 -3z" fill="url(#gold)"/>`) },
  { name: 'Retro badge', svg: () => svg(radial('bg', [[0, '#ff7a3d'], [1, '#b3123f']]) + `<path id="arc" d="M96 256 A160 160 0 0 1 416 256"/><path id="arc2" d="M110 270 A146 146 0 0 0 402 270"/>`, `<rect width="512" height="512" fill="#1a0b2e"/>
    <circle cx="256" cy="256" r="210" fill="url(#bg)"/><circle cx="256" cy="256" r="192" fill="none" stroke="#ffe8c7" stroke-width="5"/>
    <text font-family="Bungee" font-size="46" fill="#ffe8c7" letter-spacing="6"><textPath href="#arc" startOffset="50%" text-anchor="middle">EDDIE G</textPath></text>
    <text font-family="Bungee" font-size="26" fill="#ffe8c7" letter-spacing="5"><textPath href="#arc2" startOffset="50%" text-anchor="middle">GAMES FROM SPACE</textPath></text>
    ${saucer({ x: 256, y: 268, s: 0.95, hull: '#ffe8c7', dark: '#2b1340', dome: '#7ff0ff', light: '#ffd23d' })}`) },
  { name: 'Dapper alien', svg: () => svg(radial('bg', [[0, '#7b3fe4'], [1, '#2a0d55']]), `<rect width="512" height="512" fill="url(#bg)"/>${stars(30, { max: 1.6 })}
    ${alienHead({ x: 256, y: 300, s: 1.05 })}
    <g transform="translate(256 140)"><rect x="-70" y="-110" width="140" height="120" rx="10" fill="#111"/><rect x="-70" y="-25" width="140" height="22" fill="#e2b34a"/><ellipse cx="0" cy="12" rx="120" ry="20" fill="#111"/></g>
    <circle cx="338" cy="268" r="34" fill="none" stroke="#e2b34a" stroke-width="7"/><path d="M370 282 q20 40 0 90" stroke="#e2b34a" stroke-width="4" fill="none"/>
    <g transform="translate(256 455)"><path d="M0 0 L-60 -28 L-60 28 Z M0 0 L60 -28 L60 28 Z" fill="#ff4fd8"/><circle r="14" fill="#c21d8f"/></g>`) },
  { name: 'Orbiting G', svg: () => svg(SPACE() + glow('g5', 6, '#3de8ff'), `<rect width="512" height="512" fill="url(#sp)"/>${stars(70)}
    <text x="256" y="335" text-anchor="middle" font-family="Exo" font-weight="800" font-size="300" fill="#3de8ff" filter="url(#g5)">G</text>
    <ellipse cx="256" cy="250" rx="200" ry="56" fill="none" stroke="#ff4fd8" stroke-width="7" transform="rotate(-18 256 250)"/>
    ${saucer({ x: 418, y: 196, s: 0.36 })}`) },
  { name: 'Alien eye', svg: () => svg(radial('iris', [[0, '#fff6a8'], [0.25, '#39ff9c'], [0.6, '#0f8f8a'], [1, '#05213a']]) + radial('bg', [[0, '#1e0b3a'], [1, '#05010f']]), `<rect width="512" height="512" fill="url(#bg)"/>${stars(50)}
    <path d="M40 256 C 130 120 382 120 472 256 C 382 392 130 392 40 256 Z" fill="#d9ffe9"/>
    <circle cx="256" cy="256" r="112" fill="url(#iris)"/><ellipse cx="256" cy="256" rx="24" ry="88" fill="#05010f"/>
    <circle cx="218" cy="210" r="18" fill="#fff" opacity="0.9"/><path d="M40 256 C 130 120 382 120 472 256" fill="none" stroke="#5df28f" stroke-width="10"/>`) },
  { name: 'Pixel alien', svg: () => { const P = ['X..........X', '.X........X.', '..XXXXXXXX..', '.XXXXXXXXXX.', 'XXOOXXXXOOXX', 'XXOWXXXXOWXX', 'XXXXXXXXXXXX', '.XXXMMMMXXX.', '..XXXXXXXX..', '...XXXXXX...']; const C = { X: '#39ff9c', O: '#0b0420', W: '#ffffff', M: '#ff4fd8' }; const s = 32, ox = 256 - (12 * s) / 2, oy = 256 - (10 * s) / 2; let r = ''; P.forEach((row, y) => [...row].forEach((c, x) => { if (C[c]) r += `<rect x="${ox + x * s}" y="${oy + y * s}" width="${s - 3}" height="${s - 3}" rx="4" fill="${C[c]}"/>`; })); return svg(linear('bg', [[0, '#0b1a4a'], [1, '#05010f']]) + glow('g7', 6, '#39ff9c'), `<rect width="512" height="512" fill="url(#bg)"/>${stars(40)}<g filter="url(#g7)">${r}</g>`); } },
  { name: 'Glyph grid', svg: () => { let cells = ''; for (let i = 0; i < 9; i++) { const x = 136 + (i % 3) * 82, y = 136 + Math.floor(i / 3) * 82; cells += `<rect x="${x}" y="${y}" width="76" height="76" rx="12" fill="${i === 4 ? '#39ff9c' : '#1d0f3d'}" stroke="#7b5cff" stroke-width="2"/>`; } return svg(SPACE(), `<rect width="512" height="512" fill="url(#sp)"/>${stars(40)}<rect x="122" y="122" width="268" height="268" rx="24" fill="none" stroke="#ff4fd8" stroke-width="6"/>${cells}${alienHead({ x: 256, y: 256, s: 0.22, skin: '#05010f', skinDark: '#05010f', eye: '#39ff9c', shine: false })}`); } },
  { name: 'Ringed planet', svg: () => svg(radial('pl', [[0, '#ffd8a8'], [0.6, '#e2884a'], [1, '#7a2d18']], '38%', '35%') + SPACE() + linear('ring', [[0, '#3de8ff'], [1, '#ff4fd8']], '1', '0'), `<rect width="512" height="512" fill="url(#sp)"/>${stars(80)}
    <ellipse cx="256" cy="256" rx="220" ry="56" fill="none" stroke="url(#ring)" stroke-width="16" transform="rotate(-16 256 256)" opacity="0.55"/>
    <circle cx="256" cy="256" r="120" fill="url(#pl)"/><path d="M146 232 Q256 210 366 232" stroke="#fff" stroke-width="6" opacity="0.25" fill="none"/>
    <path d="M36 290 A 220 56 -16 0 0 476 222" fill="none" stroke="url(#ring)" stroke-width="16" transform="rotate(0)"/>
    <text x="256" y="284" text-anchor="middle" font-family="Orbitron" font-weight="900" font-size="78" fill="#2a0d55" opacity="0.85">EG</text>`) },
  { name: 'Constellation EG', svg: () => { const pts = [[140, 150], [140, 256], [140, 362], [222, 150], [206, 256], [222, 362], [372, 172], [312, 150], [270, 200], [270, 312], [312, 362], [372, 342], [372, 272], [326, 272]]; const lines = [[3, 0], [0, 1], [1, 2], [2, 5], [1, 4], [6, 7], [7, 8], [8, 9], [9, 10], [10, 11], [11, 12], [12, 13]]; return svg(SPACE() + glow('g10', 5, '#cfe9ff'), `<rect width="512" height="512" fill="url(#sp)"/>${stars(110, { max: 1.4 })}${lines.map(([a, b]) => `<line x1="${pts[a][0]}" y1="${pts[a][1]}" x2="${pts[b][0]}" y2="${pts[b][1]}" stroke="#9fd8ff" stroke-width="4" opacity="0.75"/>`).join('')}<g filter="url(#g10)">${pts.map(([x, y], i) => `<circle cx="${x}" cy="${y}" r="${[0, 2, 6, 11].includes(i) ? 12 : 8}" fill="#fff"/>`).join('')}</g>`); } },
  { name: 'Rocket through ring', svg: () => svg(linear('bg', [[0, '#0d2b5c'], [1, '#05010f']]) + linear('fl', [[0, '#fff36b'], [1, '#ff4f4f']]), `<rect width="512" height="512" fill="url(#bg)"/>${stars(60)}
    <ellipse cx="256" cy="300" rx="190" ry="54" fill="none" stroke="#3de8ff" stroke-width="10" opacity="0.5"/>
    <g transform="rotate(35 256 256)"><path d="M256 70 C 300 120 304 230 290 320 H222 C 208 230 212 120 256 70 Z" fill="#e8ecff"/><circle cx="256" cy="180" r="26" fill="#3de8ff" stroke="#59628a" stroke-width="8"/>
    <path d="M222 260 L180 340 L226 320 Z M290 260 L332 340 L286 320 Z" fill="#ff4fd8"/><path d="M230 320 Q256 430 282 320 Z" fill="url(#fl)"/></g>
    <path d="M66 300 A190 54 0 0 0 446 300" fill="none" stroke="#3de8ff" stroke-width="10"/>`) },
  { name: 'Alien controller', svg: () => svg(radial('bg', [[0, '#14335a'], [1, '#05010f']]), `<rect width="512" height="512" fill="url(#bg)"/>${stars(40)}
    <path d="M206 170 Q190 110 160 96 M306 170 Q322 110 352 96" stroke="#39ff9c" stroke-width="10" fill="none" stroke-linecap="round"/><circle cx="160" cy="96" r="16" fill="#ff4fd8"/><circle cx="352" cy="96" r="16" fill="#ff4fd8"/>
    <path d="M120 200 H392 C 452 200 470 330 430 380 C 400 420 360 380 330 340 H182 C 152 380 112 420 82 380 C 42 330 60 200 120 200 Z" fill="#5df28f"/>
    <path d="M160 248 h24 v-24 h24 v24 h24 v24 h-24 v24 h-24 v-24 h-24z" fill="#0b0420"/><circle cx="340" cy="244" r="15" fill="#0b0420"/><circle cx="372" cy="276" r="15" fill="#0b0420"/>
    <ellipse cx="226" cy="300" rx="16" ry="10" fill="#0b0420"/><ellipse cx="286" cy="300" rx="16" ry="10" fill="#0b0420"/>`) },
  { name: 'Moon peeker', svg: () => svg(SPACE() + radial('moon', [[0, '#fff6d8'], [1, '#d9c38a']], '40%', '35%'), `<rect width="512" height="512" fill="url(#sp)"/>${stars(90)}
    <path d="M330 80 A 190 190 0 1 0 330 432 A 150 150 0 1 1 330 80 Z" fill="url(#moon)"/>
    ${alienHead({ x: 330, y: 300, s: 0.48 })}
    <path d="M300 372 C 290 360 296 350 306 354" stroke="#1fa85a" stroke-width="10" fill="none" stroke-linecap="round"/>`) },
  { name: 'Copper toroid', svg: () => svg(radial('bg', [[0, '#1a1410'], [1, '#050302']]) + linear('cu', [[0, '#ffd2a8'], [0.4, '#d9783a'], [1, '#5a230d']], '1', '1') + glow('g14', 14, '#ff9a4a'), `<rect width="512" height="512" fill="url(#bg)"/>${stars(30, { color: '#ffcfa0', max: 1.4 })}
    <g filter="url(#g14)"><ellipse cx="256" cy="256" rx="170" ry="170" fill="none" stroke="url(#cu)" stroke-width="64"/></g>
    ${Array.from({ length: 36 }, (_, i) => { const a = (i / 36) * Math.PI * 2; return `<line x1="${256 + Math.cos(a) * 140}" y1="${256 + Math.sin(a) * 140}" x2="${256 + Math.cos(a) * 200}" y2="${256 + Math.sin(a) * 200}" stroke="#3a1606" stroke-width="3" opacity="0.6"/>`; }).join('')}
    <circle cx="256" cy="256" r="40" fill="#ffb36b" opacity="0.25"/>`) },
  { name: 'Hex crystal', svg: () => svg(SPACE() + linear('gem', [[0, '#bff8ff'], [0.5, '#7b5cff'], [1, '#2a0d55']], '1', '1') + glow('g15', 10, '#7b5cff'), `<rect width="512" height="512" fill="url(#sp)"/>${stars(60)}
    <g filter="url(#g15)"><path d="M256 70 L417 163 V349 L256 442 L95 349 V163 Z" fill="url(#gem)"/></g>
    <path d="M256 70 L256 442 M95 163 L417 349 M417 163 L95 349" stroke="#fff" stroke-width="2" opacity="0.25"/>
    <text x="256" y="298" text-anchor="middle" font-family="Orbitron" font-weight="900" font-size="112" fill="#fff">EG</text>`) },
  { name: 'Comet signature', svg: () => svg(linear('bg', [[0, '#05010f'], [1, '#22104a']]) + linear('tail', [[0, '#ffffff00'], [1, '#3de8ff']], '1', '0') + glow('g16', 8, '#3de8ff'), `<rect width="512" height="512" fill="url(#bg)"/>${stars(70)}
    <path d="M40 190 Q 240 120 400 150" stroke="url(#tail)" stroke-width="22" fill="none" stroke-linecap="round"/><circle cx="404" cy="150" r="22" fill="#fff" filter="url(#g16)"/>
    <text x="256" y="320" text-anchor="middle" font-family="Audiowide" font-size="96" fill="#fff">Eddie G</text>
    <path d="M120 356 H392" stroke="#ff4fd8" stroke-width="6" stroke-linecap="round"/>`) },
  { name: 'Stencil plate', svg: () => svg('<pattern id="hz" width="40" height="40" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="20" height="40" fill="#ffd23d"/><rect x="20" width="20" height="40" fill="#141414"/></pattern>', `<rect width="512" height="512" fill="#141414"/>
    <rect x="56" y="56" width="400" height="400" rx="40" fill="url(#hz)"/><rect x="86" y="86" width="340" height="340" rx="26" fill="#1d1d1d"/>
    <text x="256" y="318" text-anchor="middle" font-family="BlackOps" font-size="190" fill="#ffd23d">EG</text>
    ${[[106, 106], [406, 106], [106, 406], [406, 406]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="9" fill="#777"/>`).join('')}`) },
  { name: 'Candy bubble', svg: () => svg(linear('bg', [[0, '#ffd6f2'], [1, '#b8e8ff']], '1', '1') + linear('t', [[0, '#ff5fb8'], [1, '#7b5cff']], '1', '1'), `<rect width="512" height="512" fill="url(#bg)"/>
    ${[[90, 110, 26], [420, 120, 18], [400, 410, 30], [110, 400, 16]].map(([x, y, r]) => `<circle cx="${x}" cy="${y}" r="${r}" fill="#fff" opacity="0.7"/>`).join('')}
    <circle cx="256" cy="256" r="170" fill="#fff" opacity="0.55"/>
    <text x="256" y="320" text-anchor="middle" font-family="Fredoka" font-weight="700" font-size="190" fill="url(#t)">eg</text>
    <path d="M200 120 Q190 80 170 70" stroke="#7b5cff" stroke-width="9" fill="none" stroke-linecap="round"/><circle cx="168" cy="68" r="13" fill="#ff5fb8"/>`) },
  { name: 'Galaxy swirl', svg: () => { let arms = ''; for (let k = 0; k < 2; k++) for (let i = 0; i < 140; i++) { const t = i / 140, a = t * 5.2 + k * Math.PI, r = 18 + t * 190; arms += `<circle cx="${256 + Math.cos(a) * r}" cy="${256 + Math.sin(a) * r * 0.82}" r="${(1 - t) * 9 + 2}" fill="${t < 0.3 ? '#fff4c8' : t < 0.6 ? '#9fd8ff' : '#c58bff'}" opacity="${(0.9 - t * 0.6).toFixed(2)}"/>`; } return svg(radial('bg', [[0, '#1d0b3d'], [1, '#05010f']]) + glow('g19', 6), `<rect width="512" height="512" fill="url(#bg)"/>${stars(80, { max: 1.3 })}<g filter="url(#g19)">${arms}<circle cx="256" cy="256" r="30" fill="#fff8dc"/></g>`); } },
  { name: 'Tractor beam', svg: () => svg(linear('beam', [[0, '#8ff7ff'], [1, '#8ff7ff00']]) + SPACE(), `<rect width="512" height="512" fill="url(#sp)"/>${stars(60)}
    <path d="M206 210 L306 210 L400 450 L112 450 Z" fill="url(#beam)" opacity="0.55"/>
    ${saucer({ x: 256, y: 186, s: 1.05 })}
    <g transform="translate(256 360) rotate(14)"><rect x="-40" y="-40" width="80" height="80" rx="10" fill="#1d0f3d" stroke="#39ff9c" stroke-width="5"/><path d="M-40 -13 H40 M-40 13 H40 M-13 -40 V40 M13 -40 V40" stroke="#39ff9c" stroke-width="2" opacity="0.6"/></g>`) },
  { name: 'Astronaut visor', svg: () => svg(radial('vis', [[0, '#ff4fd8'], [0.5, '#7b3fe4'], [1, '#0b1a4a']], '35%', '30%') + linear('suit', [[0, '#ffffff'], [1, '#b9c4e6']]), `<rect width="512" height="512" fill="#0b0420"/>${stars(50)}
    <circle cx="256" cy="250" r="190" fill="url(#suit)"/><path d="M120 250 C 120 150 392 150 392 250 C 392 340 120 340 120 250 Z" fill="url(#vis)"/>
    ${stars(25, { area: [150, 190, 362, 310], s: 5 })}<path d="M150 210 Q200 175 250 175" stroke="#fff" stroke-width="10" fill="none" stroke-linecap="round" opacity="0.6"/>
    <text x="256" y="408" text-anchor="middle" font-family="Orbitron" font-weight="900" font-size="54" fill="#59628a">EG</text>`) },
  { name: 'Synthwave sun', svg: () => { let grid = ''; for (let i = 0; i < 8; i++) grid += `<line x1="0" y1="${360 + i * i * 3 + i * 8}" x2="512" y2="${360 + i * i * 3 + i * 8}" stroke="#ff4fd8" stroke-width="2" opacity="0.7"/>`; for (let i = -6; i <= 6; i++) grid += `<line x1="256" y1="360" x2="${256 + i * 90}" y2="512" stroke="#ff4fd8" stroke-width="2" opacity="0.6"/>`; return svg(linear('sky', [[0, '#1a0638'], [1, '#5c0f6b']]) + linear('sun', [[0, '#ffe66b'], [1, '#ff3fa4']]), `<rect width="512" height="512" fill="url(#sky)"/>${stars(40, { area: [0, 0, 512, 250] })}
    <circle cx="256" cy="250" r="140" fill="url(#sun)"/>${[285, 310, 332, 352].map((y, i) => `<rect x="100" y="${y}" width="312" height="${6 + i * 3}" fill="#5c0f6b"/>`).join('')}
    <rect y="360" width="512" height="152" fill="#12021f"/>${grid}${alienHead({ x: 256, y: 312, s: 0.34, skin: '#12021f', skinDark: '#12021f', eye: '#3de8ff', shine: false })}`); } },
  { name: 'Portal', svg: () => { let rings = ''; for (let i = 0; i < 9; i++) rings += `<circle cx="256" cy="256" r="${200 - i * 18}" fill="none" stroke="${i % 2 ? '#3de8ff' : '#7b5cff'}" stroke-width="${10 - i * 0.6}" opacity="${0.9 - i * 0.07}" stroke-dasharray="${60 - i * 4} ${20 + i * 3}" transform="rotate(${i * 23} 256 256)"/>`; return svg(radial('core', [[0, '#e8fbff'], [0.4, '#3de8ff'], [1, '#05010f']]) + radial('bg', [[0, '#12063a'], [1, '#05010f']]), `<rect width="512" height="512" fill="url(#bg)"/>${stars(40)}<circle cx="256" cy="256" r="60" fill="url(#core)"/>${rings}${alienHead({ x: 256, y: 268, s: 0.3, skin: '#05010f', skinDark: '#05010f', eye: '#3de8ff', shine: false })}`); } },
  { name: 'Horizon e', svg: () => svg(linear('bg', [[0, '#05010f'], [1, '#0b2b3a']]) + '<linearGradient id="pl" gradientUnits="userSpaceOnUse" x1="116" y1="116" x2="396" y2="396"><stop offset="0" stop-color="#39ff9c"/><stop offset="1" stop-color="#3de8ff"/></linearGradient>', `<rect width="512" height="512" fill="url(#bg)"/>${stars(40)}
    <path d="M396 256 A 140 140 0 1 0 380 320" fill="none" stroke="url(#pl)" stroke-width="44" stroke-linecap="round"/>
    <path d="M116 256 H396" stroke="url(#pl)" stroke-width="40" stroke-linecap="round"/><circle cx="396" cy="168" r="18" fill="#ff4fd8"/>`) },
  { name: 'Mission patch', svg: () => svg(linear('bg', [[0, '#0d2b5c'], [1, '#081a38']]) + '<path id="ptop" d="M120 256 A136 136 0 0 1 392 256"/><clipPath id="inner"><circle cx="256" cy="256" r="200"/></clipPath>', `<rect width="512" height="512" fill="#0b0420"/>
    <circle cx="256" cy="256" r="214" fill="#e2e8ff"/><circle cx="256" cy="256" r="200" fill="url(#bg)"/>
    ${stars(40, { area: [90, 90, 422, 300], s: 3 })}<path d="M40 330 Q256 270 472 330 V480 H40 Z" fill="#5df28f" opacity="0.9" clip-path="url(#inner)"/>
    ${saucer({ x: 256, y: 250, s: 0.7 })}
    <text font-family="Grotesk" font-weight="700" font-size="34" fill="#fff" letter-spacing="8"><textPath href="#ptop" startOffset="50%" text-anchor="middle">EDDIE G</textPath></text>
    <text x="256" y="392" text-anchor="middle" font-family="Grotesk" font-weight="700" font-size="30" fill="#0b2b18" letter-spacing="6">GAMES</text>`) },
];

async function render(list, outDir) {
  mkdirSync(outDir, { recursive: true });
  const browser = await chromium.launch(process.env.PW_CHROMIUM ? { executablePath: process.env.PW_CHROMIUM } : {});
  const page = await browser.newPage({ viewport: { width: 512, height: 512 }, deviceScaleFactor: 1 });
  const files = [];
  for (let i = 0; i < list.length; i++) {
    await page.setContent(`<!doctype html><html><head><style>${FONTS}html,body{margin:0;background:transparent}svg{display:block}</style></head><body>${list[i].svg()}</body></html>`);
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(60);
    const file = join(outDir, `${String(i + 1).padStart(2, '0')}.png`);
    await page.locator('svg').screenshot({ path: file, omitBackground: true }); // 32-bit PNG
    files.push({ file, name: list[i].name });
  }
  await browser.close();
  return files;
}

export { ROUND1, render, svg, stars, glow, radial, linear, SPACE, alienHead, saucer, FONTS };

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const [, , round = 'round1', out = join(root, '..', 'store-launch', 'developer-profile', 'icons-round1')] = process.argv;
  if (round === 'round1') {
    const files = await render(ROUND1, resolve(out));
    writeFileSync(join(resolve(out), 'names.json'), JSON.stringify(files.map((f, i) => ({ n: i + 1, name: f.name })), null, 1));
    console.log(`${files.length} icons -> ${resolve(out)}`);
  }
}
