#!/usr/bin/env node
/* Preview of the top difficulty lineups: each lineup's nine glyphs with their names, and a
   real puzzle in its theme at phone size (the real app, its real CSS), on one picture.

   Needs the app served (dev server or `vite preview`):
     npx vite --port 5179 --strictPort
     PW_CHROMIUM=/opt/pw-browsers/chromium node tools/preview/lineups.mjs <out.png> [lineups...] [--url=http://127.0.0.1:5179/]
   Lineups default to: sovereigns entangled.

   The phone shot forces the lineup through the saved settings (difficultyAliens off +
   symbolSet) and starts Quick Play on the lineup's own difficulty when the picker offers it
   (DIFFICULTY_LINEUP), else on Alien, so it works before the difficulty is in the menus.
   A new species (data/species.js) is shot the way players get it: enough wins at its
   difficulty, picked in settings.lineups, and a Quick Play puzzle at that difficulty.
   Species waves: node tools/preview/lineups.mjs <out.png> pixelpests jellyreef tinkerbots */

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from '@playwright/test';
import { SYMBOL_SETS, spriteMarkup } from '../../src/data/glyphs/index.js';
import { THEMES, DIFFICULTY_LINEUP } from '../../src/data/themes.js';
import { speciesDifficulty, SPECIES_WINS } from '../../src/data/species.js';

const root = join(dirname(fileURLToPath(import.meta.url)), '..', '..');
const args = process.argv.slice(2);
const opt = (k, d) => (args.find((a) => a.startsWith(`--${k}=`)) || `--${k}=${d}`).slice(k.length + 3);
const [out, ...rest] = args.filter((a) => !a.startsWith('--'));
if (!out) { console.error('usage: node tools/preview/lineups.mjs <out.png> [lineups...] [--url=...]'); process.exit(1); }
const keys = rest.length ? rest : ['sovereigns', 'entangled'];
const url = opt('url', 'http://127.0.0.1:5179/');
const PHONE = { width: 412, height: 915 };
const DIFF_OF = Object.fromEntries(Object.entries(DIFFICULTY_LINEUP).map(([d, k]) => [k, d]));
const diffOf = (k) => DIFF_OF[k] || speciesDifficulty(k);

const browser = await chromium.launch({ executablePath: process.env.PW_CHROMIUM || undefined });
const logs = [];

/** The real play screen in one lineup's theme, as a PNG (2x). */
async function phoneShot(key) {
  const ctx = await browser.newContext({ viewport: PHONE, deviceScaleFactor: 2, isMobile: true, hasTouch: true });
  const page = await ctx.newPage();
  page.on('pageerror', (e) => logs.push(`${key}: ${e.message}`));
  const species = speciesDifficulty(key);
  const wins = SPECIES_WINS[SPECIES_WINS.length - 1];
  await page.addInitScript((p) => localStorage.setItem('alien-sudoku:profile', JSON.stringify(p)), species
    ? { settings: { seenTutorial: true, seenHintTip: true, graphics: 'high', lineups: { [species]: key } }, stats: { byDiff: { [species]: { played: wins, won: wins } } } }
    : { settings: { seenTutorial: true, seenHintTip: true, graphics: 'high', difficultyAliens: false, symbolSet: key }, unlockedSets: [key] });
  await page.goto(`${url}?webgl=0#e2e`);
  await page.waitForSelector('.screen-menu');
  await page.locator('.menu-quick').click();
  await page.waitForSelector('.diff-option');
  const own = page.locator(`.diff-option.diff-${diffOf(key)}`);
  await (diffOf(key) && (await own.count()) ? own : page.locator('.diff-option.diff-alien')).click();
  await page.waitForSelector('.screen-play');
  await page.evaluate(() => document.fonts.ready);
  // Place a few correct glyphs, then select a given one so its twins light up.
  const { board, solution } = await page.evaluate(() => ({ board: window.__alienSession.board.slice(), solution: window.__alienSession.solution.slice() }));
  const empties = board.map((v, i) => (v ? -1 : i)).filter((i) => i >= 0);
  for (const i of empties.filter((_, n) => n % 6 === 2).slice(0, 7)) {
    await page.locator(`.cell[data-i="${i}"]`).dispatchEvent('pointerdown');
    await page.locator(`.glyph-btn[data-v="${solution[i]}"]`).click();
  }
  const given = board.findIndex((v, i) => v && i > 30);
  await page.locator(`.cell[data-i="${given}"]`).dispatchEvent('pointerdown');
  await page.evaluate(() => { if (window.__alienSession) window.__alienSession.elapsedMs = 754000; });
  await page.waitForTimeout(900);
  const png = await page.screenshot();
  await ctx.close();
  return png.toString('base64');
}

const font = (fam, file) => `@font-face { font-family: '${fam}'; font-weight: 700; src: url(data:font/woff2;base64,${readFileSync(join(root, 'node_modules/@fontsource', file)).toString('base64')}) format('woff2'); }`;
const FONTS = font('Cinzel', 'cinzel/files/cinzel-latin-700-normal.woff2') + font('Orbitron', 'orbitron/files/orbitron-latin-700-normal.woff2')
  + font('Bungee', 'bungee/files/bungee-latin-400-normal.woff2') + font('Quicksand', 'quicksand/files/quicksand-latin-700-normal.woff2')
  + font('Audiowide', 'audiowide/files/audiowide-latin-400-normal.woff2');

function column(key, shot) {
  const t = THEMES[key];
  const set = SYMBOL_SETS[key];
  const diff = diffOf(key) ? `${diffOf(key).toUpperCase()}${DIFF_OF[key] ? '' : ' · NEW SPECIES'}` : '';
  const tiles = set.svgs.map((svg, i) => `<div class="tile" style="background:${t.cellBg};border-color:rgba(${t.rgb.c1},.35)">
      <div class="big">${svg}</div><div class="nm" style="color:${t.text}"><span class="sw" style="background:${set.colors[i]}"></span>${i + 1}. ${set.names[i]}</div></div>`).join('');
  const strip = set.svgs.map((svg) => `<span class="s32">${svg}</span>`).join('');
  return `<section class="col" style="--c1:rgb(${t.rgb.c1});background:linear-gradient(180deg, rgba(${t.rgb.panel},.95), ${t.bg})">
    <div class="eyebrow" style="color:rgb(${t.rgb.c1})">${diff}</div>
    <h2 style="font-family:${t.font};color:${t.text}">${t.name}</h2>
    <p style="color:${t.textDim}">${t.tagline}${t.mood ? `<br><b style="color:rgb(${t.rgb.c1})">${t.mood}</b>` : ''}</p>
    <div class="grid">${tiles}</div>
    <div class="strip" style="background:${t.cellBg}">${strip}<small style="color:${t.textDim}">32 px</small></div>
    <img class="phone" src="data:image/png;base64,${shot}" width="${PHONE.width}" height="${PHONE.height}">
  </section>`;
}

const shots = {};
for (const k of keys) {
  if (!SYMBOL_SETS[k] || !THEMES[k]) { console.error(`unknown lineup ${k}`); continue; }
  shots[k] = await phoneShot(k);
}
const html = `<!doctype html><html><head><meta charset="utf-8"><style>${FONTS}
  body { margin: 0; padding: 18px; background: #030205; font: 13px system-ui, sans-serif; display: flex; gap: 18px; align-items: flex-start; width: max-content; }
  .col { width: 440px; padding: 16px 14px 14px; border-radius: 16px; border: 1px solid var(--c1); }
  .eyebrow { font: 700 11px/1 Orbitron, system-ui; letter-spacing: .3em; }
  h2 { margin: 6px 0 2px; font-size: 24px; letter-spacing: .06em; } p { margin: 0 0 12px; }
  .grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; }
  .tile { border: 1px solid; border-radius: 10px; padding: 6px 4px 5px; display: flex; flex-direction: column; align-items: center; gap: 3px; }
  .big .gsvg { width: 92px; height: 92px; display: block; }
  .nm { font-size: 11.5px; display: flex; align-items: center; gap: 5px; white-space: nowrap; }
  .sw { width: 9px; height: 9px; border-radius: 50%; flex: none; }
  .strip { display: flex; align-items: center; gap: 9px; margin: 10px 0 12px; padding: 8px 10px; border-radius: 10px; }
  .s32 .gsvg { width: 32px; height: 32px; display: block; } .strip small { margin-left: auto; }
  .phone { display: block; margin: 0 auto; border-radius: 18px; border: 2px solid #222; }
</style></head><body>${spriteMarkup()}${keys.filter((k) => shots[k]).map((k) => column(k, shots[k])).join('')}</body></html>`;
const ctx = await browser.newContext({ viewport: { width: 1000, height: 1000 }, deviceScaleFactor: 2 });
const page = await ctx.newPage();
await page.setContent(html);
await page.evaluate(() => document.fonts.ready);
await page.screenshot({ path: out, fullPage: true });
await browser.close();
console.log(out);
if (logs.length) console.log(logs.join('\n'));
