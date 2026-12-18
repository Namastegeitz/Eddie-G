/* The sector backdrops (both chapters) and the alien holidays' backdrops, rendered by the game's own Deep Field engine (no photos,
   so no third-party rights). Writes every cut ui/background.js asks for into public/space/:
     <name>.webp          2816x1536  wide
     <name>.tall.webp     1728x2304  upright
     <name>.card.webp     1500x500   campaign cards and sector header
     <name>.sd.webp       1408x768   Low graphics
     <name>.tall-sd.webp  864x1152   Low graphics, upright
   Each file stays under 300 KB.
     node tools/plates/render-plates.mjs [outDir=public/space] [names...]
   Needs Playwright's Chromium (PW_CHROMIUM=/opt/pw-browsers/chromium on the cloud box). */
import { createServer } from 'vite';
import { chromium } from 'playwright';
import sharp from 'sharp';
import { mkdirSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';

// Sector order matches data/sectors.js and the engine's SECTOR_PALETTES. Each sector gets its
// own hero (cast: x, y share of the picture, r share of its short side, r 0 hides a body).
// Chapter 2's heroes are set pieces (cast.feature, src/scene/deepfield/features.js).
const HIDE = { x: 0, y: 0, r: 0 };
const PLATES = [
  'moon-planet', 'ringed-planet', 'nebula-pink', 'pillars-green', 'galaxy-spiral', 'star-cluster',
  'frost-comets', 'ember-moon', 'tidal-ocean', 'storm-giant', 'crystal-belt', 'dark-gate',
];
const SET = { giant: HIDE, moon: HIDE, extra: false, swirl: false }; // only the set piece
const CASTS = {
  'moon-planet': { moon: { x: 0.7, y: 0.5, r: 0.3 }, giant: { x: 0.14, y: 0.17, r: 0.05 }, extra: false },
  'ringed-planet': { giant: { x: 0.64, y: 0.5, r: 0.2 }, moon: { x: 0.15, y: 0.22, r: 0.05 } },
  'nebula-pink': { giant: HIDE, moon: { x: 0.87, y: 0.15, r: 0.045 } },
  'pillars-green': { giant: HIDE, moon: HIDE },
  'galaxy-spiral': { giant: HIDE, moon: { x: 0.12, y: 0.15, r: 0.04 }, extra: false, swirl: { x: 0.6, y: 0.48, size: 0.26, tilt: 0.42, angle: -0.35, dir: 1 } },
  'star-cluster': { giant: { x: 0.18, y: 0.72, r: 0.07 }, moon: HIDE, extra: false },
  'frost-comets': { ...SET, feature: { kind: 'comets', haze: 1, shards: 1, drift: 25, comets: [
    { x: 0.36, y: 0.24, r: 0.0065, angle: 28, len: 0.7, curve: 0.1, bright: 1 },
    { x: 0.74, y: 0.14, r: 0.0035, angle: 32, len: 0.3, curve: 0.08, bright: 0.8 },
    { x: 0.12, y: 0.6, r: 0.003, angle: 24, len: 0.24, curve: 0.1, bright: 0.65 },
    { x: 0.86, y: 0.62, r: 0.002, angle: 30, len: 0.12, curve: 0.05, bright: 0.5 },
  ] } },
  'ember-moon': { ...SET, feature: { kind: 'ember', moon: { x: 0.66, y: 0.56, r: 0.4 }, moonlet: { x: 0.2, y: 0.3, r: 0.06 }, plumes: [122, 58, 200], plumeSize: 0.3, spin: 0.6 } },
  'tidal-ocean': { ...SET, feature: { kind: 'ocean', planet: { x: 0.42, top: 0.56, r: 0.85 }, light: [0.15, 0.85, -0.5],
    moons: [{ x: 0.78, y: 0.22, r: 0.09 }, { x: 0.62, y: 0.12, r: 0.045 }], aurora: { from: -58, to: 14, height: 0.26, strength: 1.1 } } },
  'storm-giant': { ...SET, feature: { kind: 'storm', planet: { x: 0.5, top: 0.12, r: 1.6 }, eye: { x: 0.58, y: 0.6, r: 0.42, twist: 2.4 }, bolts: [
    { x: 0.38, y: 0.5, size: 0.1, angle: 70 }, { x: 0.8, y: 0.76, size: 0.09, angle: 120 }, { x: 0.5, y: 0.88, size: 0.07, angle: 20 },
    { x: 0.77, y: 0.4, size: 0.07, angle: -40 }, { x: 0.18, y: 0.66, size: 0.08, angle: 100 }, { x: 0.92, y: 0.24, size: 0.06, angle: 60 },
  ] } },
  'crystal-belt': { ...SET, feature: { kind: 'crystals', belt: { x0: -0.05, y0: 0.84, x1: 1.05, y1: 0.3, width: 0.36 }, star: { x: 0.14, y: 0.16, r: 0.05 }, count: 44,
    prism: { x: 0.66, y: 0.43, len: 0.42, spread: 0.2 },
    heroes: [{ x: 0.68, y: 0.5, r: 0.15 }, { x: 0.86, y: 0.82, r: 0.19 }, { x: 0.4, y: 0.66, r: 0.09 }] } },
  'dark-gate': { ...SET, feature: { kind: 'gate', star: { x: 0.6, xTall: 0.5, y: 0.5, r: 0.24 }, ring: { w: 0.4, wTall: 0.47, h: 0.95, open: 0.3, tilt: -0.18, height: 0.12, thick: 0.035 } } },
};
// The alien holidays' backdrops (data/holidays.js): the holiday's own sky (HOLIDAY_PALETTES),
// shown during the event when Living cosmos is Off. Frostlight's star-snow is in the picture.
const HOLIDAY_PLATES = { 'holiday-haunted': 'haunted', 'holiday-frostlight': 'frostlight', 'holiday-newyear': 'newyear', 'holiday-hearts': 'hearts' };
Object.assign(CASTS, {
  // A glowing pumpkin moon in purple gas.
  'holiday-haunted': { ...SET, feature: { kind: 'ember', moon: { x: 0.7, y: 0.42, r: 0.22 }, moonlet: { x: 0.18, y: 0.24, r: 0.035 }, plumes: [130, 60, 200], plumeSize: 0.1, spin: 0.4, haze: 0.5, embers: 0.6 } },
  // An aurora over an icy world, a small moon; the star-snow comes with the holiday (recipe.snow).
  'holiday-frostlight': { ...SET, feature: { kind: 'ocean', planet: { x: 0.42, top: 0.74, r: 0.85 }, light: [0.15, 0.85, -0.5],
    moons: [{ x: 0.8, y: 0.2, r: 0.06 }], aurora: { from: -58, to: 14, height: 0.3, strength: 1.4 } } },
  // Firework comets past a golden ringed planet.
  'holiday-newyear': { ...SET, giant: { x: 0.68, y: 0.5, r: 0.14 }, feature: { kind: 'comets', haze: 0.4, shards: 0, drift: 20, comets: [
    { x: 0.3, y: 0.22, r: 0.005, angle: 35, len: 0.3, curve: 0.12, bright: 1 },
    { x: 0.86, y: 0.16, r: 0.004, angle: 150, len: 0.22, curve: -0.1, bright: 0.85 },
    { x: 0.16, y: 0.62, r: 0.003, angle: 20, len: 0.16, curve: 0.1, bright: 0.6 },
  ] } },
  // A soft pink nebula with a small moon.
  'holiday-hearts': { giant: HIDE, moon: { x: 0.82, y: 0.18, r: 0.05 }, extra: false, swirl: false },
});

// How far each plate leans into its sector's colors (the live sky uses 0.4), and the seeds
// picked by eye for the nebula sectors (their gas is the picture).
const MIX = { 'holiday-haunted': 1, 'holiday-frostlight': 1, 'holiday-newyear': 1, 'holiday-hearts': 1, 'nebula-pink': 1, 'pillars-green': 1, 'frost-comets': 0.95, 'ember-moon': 1, 'tidal-ocean': 0.9, 'storm-giant': 0.9, 'crystal-belt': 1, 'dark-gate': 1 };
const SEED = { 'nebula-pink': 'p2', 'pillars-green': 'e1' };
const CUTS = [
  { suffix: '', w: 2816, h: 1536 },
  { suffix: '.tall', w: 1728, h: 2304 },
  { suffix: '.card', w: 1500, h: 500 },
];
const SMALL = [
  { from: '', suffix: '.sd', w: 1408, h: 768 },
  { from: '.tall', suffix: '.tall-sd', w: 864, h: 1152 },
];
const LIMIT = 300 * 1024;

const [outArg = 'public/space', ...only] = process.argv.slice(2);
const out = resolve(outArg);
mkdirSync(out, { recursive: true });

// The live sky is tuned for a dark screen under bright UI; a backdrop sits under the page's
// own dark overlay, so it is lifted and a little more saturated.
async function webpUnder(input, w, h, { flop = false } = {}) {
  for (const quality of [82, 76, 70, 64, 58, 52, 46]) {
    let img = sharp(input).resize(w, h, { fit: 'cover' }).linear(1.38, 3).modulate({ saturation: 1.18 });
    if (flop) img = img.flop();
    const buf = await img.webp({ quality, effort: 6, smartSubsample: true }).toBuffer();
    if (buf.length < LIMIT - 8 * 1024) return { buf, quality };
  }
  throw new Error(`cannot fit ${w}x${h} under ${LIMIT} bytes`);
}

const server = await createServer({ server: { port: 5191, strictPort: true, host: '127.0.0.1' }, logLevel: 'error' });
await server.listen();
const browser = await chromium.launch({ executablePath: process.env.PW_CHROMIUM || undefined, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
try {
  for (const name of [...PLATES, ...Object.keys(HOLIDAY_PLATES)]) {
    if (only.length && !only.includes(name)) continue;
    const sector = Math.max(0, PLATES.indexOf(name));
    const holiday = HOLIDAY_PLATES[name] ? `&holiday=${HOLIDAY_PLATES[name]}` : '';
    const shots = {};
    for (const cut of CUTS) {
      const page = await browser.newPage({ viewport: { width: cut.w / 2, height: cut.h / 2 }, deviceScaleFactor: 2 });
      const errors = [];
      page.on('pageerror', (e) => errors.push(e.message));
      await page.goto(`http://127.0.0.1:5191/tools/preview/deepfield.html?still=1&rm=1&tier=ultra&preset=plate&seed=${SEED[name] || `plate:${name}`}&sector=${sector}&mix=${MIX[name] ?? 0.85}&cast=${encodeURIComponent(JSON.stringify(CASTS[name]))}${holiday}`);
      await page.waitForFunction(() => window.__df && window.__df.state().atlasReady, null, { timeout: 60000 });
      const state = await page.evaluate(() => { window.__df.step(0.5); return window.__df.state(); });
      if (state.kind !== 'webgl2' || errors.length) throw new Error(`${name}${cut.suffix}: ${state.kind} ${errors.join('; ')}`);
      const png = await page.screenshot({ type: 'png' });
      await page.close();
      shots[cut.suffix] = png;
      const { buf, quality } = await webpUnder(png, cut.w, cut.h);
      writeFileSync(join(out, `${name}${cut.suffix}.webp`), buf);
      console.log(`${name}${cut.suffix}.webp  ${cut.w}x${cut.h}  ${(buf.length / 1024).toFixed(0)} KB  q${quality}`);
    }
    for (const s of SMALL) {
      const { buf, quality } = await webpUnder(shots[s.from], s.w, s.h);
      writeFileSync(join(out, `${name}${s.suffix}.webp`), buf);
      console.log(`${name}${s.suffix}.webp  ${s.w}x${s.h}  ${(buf.length / 1024).toFixed(0)} KB  q${quality}`);
    }
  }
} finally {
  await browser.close();
  await server.close();
}
