// Takes the README screenshots (docs/screenshots/) at 2x pixel density.
//   node scripts/make_screenshots.mjs
import { createRequire } from 'node:module';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { mkdirSync } from 'node:fs';
import { serve } from '../tests/serve.mjs';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const out = join(root, 'docs/screenshots');
mkdirSync(out, { recursive: true });
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

const srv = await serve(root);
const browser = await chromium.launch({ args: ['--autoplay-policy=no-user-gesture-required'] });
const shot = async (w, h, name, setup) => {
  const p = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 2 });
  await p.goto(srv.url);
  await p.waitForSelector('.k');
  await wait(1300);
  await setup(p);
  await p.screenshot({ path: join(out, name) });
  await p.close();
};
const tapKey = (p, i) => p.locator('.k').nth(i).dispatchEvent('pointerdown', { pointerId: 1 });

// Phone: a song playing, keys lit
await shot(390, 844, 'phone-songs.png', async (p) => {
  await p.click('[data-song=ode]');
  await wait(2150);
});
// Phone: Learn mode, next key glowing
await shot(390, 844, 'phone-learn.png', async (p) => {
  await p.click('[data-tab=learn]');
  await p.selectOption('#learnsong', 'twinkle');
  await p.click('#learnstart');
  for (const k of [0, 0, 4, 4, 5]) { await tapKey(p, k); await wait(60); }
  await wait(900);
});
// Phone: My tunes with a recording
await shot(390, 844, 'phone-tunes.png', async (p) => {
  await p.click('#rec');
  for (const k of [0, 2, 4, 7, 4, 2, 0]) { await tapKey(p, k); await wait(120); }
  await p.click('#rec');
  await p.click('[data-tab=tunes]');
  await p.evaluate(() => { document.getElementById('toast').hidden = true; });
  await tapKey(p, 7);
  await wait(60);
});
// Desktop
await shot(1280, 800, 'desktop.png', async (p) => {
  await p.selectOption('#voice', 'bell');
  await p.click('[data-song=jingle]');
  await wait(1800);
});

await browser.close();
await srv.close();
console.log('screenshots in docs/screenshots/');
