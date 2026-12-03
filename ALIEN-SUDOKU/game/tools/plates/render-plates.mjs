/* The six sector backdrops, rendered by the game's own Deep Field engine (no photos, so no
   third-party rights). Writes every cut ui/background.js asks for into public/space/:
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
const HIDE = { x: 0, y: 0, r: 0 };
const PLATES = ['moon-planet', 'ringed-planet', 'nebula-pink', 'pillars-green', 'galaxy-spiral', 'star-cluster'];
const CASTS = {
  'moon-planet': { moon: { x: 0.7, y: 0.5, r: 0.3 }, giant: { x: 0.14, y: 0.17, r: 0.05 }, extra: false },
  'ringed-planet': { giant: { x: 0.64, y: 0.5, r: 0.2 }, moon: { x: 0.15, y: 0.22, r: 0.05 } },
  'nebula-pink': { giant: HIDE, moon: { x: 0.87, y: 0.15, r: 0.045 } },
  'pillars-green': { giant: HIDE, moon: HIDE },
  'galaxy-spiral': { giant: HIDE, moon: { x: 0.12, y: 0.15, r: 0.04 }, extra: false, swirl: { x: 0.6, y: 0.48, size: 0.26, tilt: 0.42, angle: -0.35, dir: 1 } },
  'star-cluster': { giant: { x: 0.18, y: 0.72, r: 0.07 }, moon: HIDE, extra: false },
};
// How far each plate leans into its sector's colors (the live sky uses 0.4), and the seeds
// picked by eye for the nebula sectors (their gas is the picture).
const MIX = { 'nebula-pink': 1, 'pillars-green': 1 };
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
  for (const [sector, name] of PLATES.entries()) {
    if (only.length && !only.includes(name)) continue;
    const shots = {};
    for (const cut of CUTS) {
      const page = await browser.newPage({ viewport: { width: cut.w / 2, height: cut.h / 2 }, deviceScaleFactor: 2 });
      const errors = [];
      page.on('pageerror', (e) => errors.push(e.message));
      await page.goto(`http://127.0.0.1:5191/tools/preview/deepfield.html?still=1&rm=1&tier=ultra&preset=plate&seed=${SEED[name] || `plate:${name}`}&sector=${sector}&mix=${MIX[name] ?? 0.85}&cast=${encodeURIComponent(JSON.stringify(CASTS[name]))}`);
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
