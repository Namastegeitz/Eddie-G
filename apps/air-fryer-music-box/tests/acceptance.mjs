// Plays the app in a real browser (Chromium via Playwright) and checks every feature.
//   node tests/acceptance.mjs            the source folder
//   node tests/acceptance.mjs dist/www   the built web/phone folder
// Screenshots go to tests/output/.
import { createRequire } from 'node:module';
import { mkdirSync, existsSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { serve } from './serve.mjs';
import { litSegments } from '../js/segments.js';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const app = join(dirname(fileURLToPath(import.meta.url)), '..');
const dir = process.argv[2] ? resolve(process.argv[2]) : app;
const out = join(app, 'tests/output');
mkdirSync(out, { recursive: true });

let pass = 0, fail = 0;
const check = (name, ok, detail = '') => { if (ok) pass++; else { fail++; console.log(`FAIL ${name}${detail !== '' ? ': ' + detail : ''}`); } };
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

const srv = await serve(dir);
const browser = await chromium.launch({ args: ['--autoplay-policy=no-user-gesture-required'] });
const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, permissions: ['clipboard-read', 'clipboard-write'] });
const page = await ctx.newPage();
const errors = [];
page.on('pageerror', (e) => errors.push(e.message));
page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });

const lit = () => page.$$eval('#lcd .sg.on', (els) => els.map((e) => e.dataset.id).sort().join());
const litOf = (str) => [...litSegments(str)].sort().join();
const S = () => page.evaluate(() => window.__afmb.state);
const keyDown = (i) => page.locator('.k').nth(i).dispatchEvent('pointerdown', { pointerId: 1, isPrimary: true });
const up = () => page.evaluate(() => window.dispatchEvent(new PointerEvent('pointerup', { pointerId: 1 })));
const press = async (i) => { await keyDown(i); await up(); };

// ---------------------------------------------------------------- start
await page.goto(srv.url);
await page.waitForSelector('.k');
check('8 keys', (await page.$$('.k')).length === 8);
check('start shows 8.8.8.', (await lit()).split(',').length === 24);
await wait(1350);
check('then ---', (await lit()) === '0g,1g,2g');
check('fryer labels', (await page.locator('.k .fn').first().textContent()) === 'Power' && (await page.locator('.k .nt').first().textContent()) === 'C5');

// ---------------------------------------------------------------- keys
await press(2);
check('tapped key lights', await page.locator('.k').nth(2).evaluate((e) => e.classList.contains('on')));
check('display shows E5', (await lit()) === litOf('E5 '));
check('sound started', await page.evaluate(() => window.__afmb.audio.ready));
await page.keyboard.press('a');
check('keyboard A plays key 1', await page.locator('.k').nth(0).evaluate((e) => e.classList.contains('on')));
await page.keyboard.press('x');
check('X goes up an octave', (await S()).octave === 6 && (await page.locator('.k .nt').first().textContent()) === 'C6');
check('octave + disabled at top', await page.locator('#octup').isDisabled());
await page.click('#octdown');
await page.click('#octdown');
check('octave down to 4', (await S()).octave === 4 && await page.locator('#octdown').isDisabled());
await page.keyboard.press('x');
// slide a finger across two keys
await keyDown(4);
await page.locator('.k').nth(5).dispatchEvent('pointerover', { pointerId: 1 });
check('sliding plays the next key', await page.locator('.k').nth(5).evaluate((e) => e.classList.contains('on')));
await up();

// ---------------------------------------------------------------- sound bar
await page.selectOption('#scale', 'minor');
check('minor scale relabels keys', (await page.locator('.k .nt').nth(2).textContent()) === 'E♭5');
for (const v of ['buzz', 'beep', 'bell', 'chip', 'box']) {
  await page.selectOption('#voice', v);
  await press(0);
}
check('voices switch without errors', (await S()).voice === 'box' && errors.length === 0, errors.join(' | '));

// ---------------------------------------------------------------- songs
await page.selectOption('#scale', 'major');
const lenBefore = await page.locator('[data-song=twinkle] .len').textContent();
await page.click('[data-song=twinkle]');
check('song plays', (await page.getAttribute('[data-song=twinkle]', 'aria-pressed')) === 'true');
await wait(900);
check('song lights keys', (await page.$$('.k.on')).length >= 1);
check('song progress moves', Number(await page.locator('[data-song=twinkle]').evaluate((e) => e.style.getPropertyValue('--p'))) > 0);
await page.click('[data-song=twinkle]');
check('tap again stops', (await page.getAttribute('[data-song=twinkle]', 'aria-pressed')) === 'false');
await page.fill('#speed', '150');
await page.dispatchEvent('#speed', 'input');
const lenAfter = await page.locator('[data-song=twinkle] .len').textContent();
check('speed shortens songs', lenBefore === '0:26' && lenAfter === '0:17', `${lenBefore} -> ${lenAfter}`);
check('display shows the speed', (await lit()) === litOf('150'));
await page.fill('#speed', '100');
await page.dispatchEvent('#speed', 'input');
await page.check('#loop');
await page.click('[data-song=buns]');
await wait(5600); // Hot Cross Buns is 8.7 s; loop means it is still going after that
await wait(3400);
check('loop keeps playing', (await page.getAttribute('[data-song=buns]', 'aria-pressed')) === 'true');
await page.keyboard.press('Escape');
check('Esc stops', (await page.getAttribute('[data-song=buns]', 'aria-pressed')) === 'false');
await page.uncheck('#loop');

// ---------------------------------------------------------------- record
await page.click('#rec');
check('recording', (await page.getAttribute('#rec', 'aria-pressed')) === 'true' && await page.locator('#recled').evaluate((e) => e.classList.contains('on')));
for (const k of [0, 4, 7]) { await press(k); await wait(150); }
await page.click('#rec');
check('recording saved', (await S()).tunes.length === 1 && (await S()).tunes[0].events.length === 3);
check('saved toast', /Saved “Tune 1”/.test(await page.textContent('#toastmsg')));
await page.click('#toastbtn'); // "Show"
check('toast Show opens My tunes', !(await page.isHidden('#p-tunes')));
check('tune listed', /3 notes/.test(await page.textContent('.tune')));
await page.click('.tune [data-act=play]');
check('tune plays', (await page.textContent('.tune [data-act=play]')) === 'Stop');
await wait(1400);
check('tune ends', (await page.textContent('.tune [data-act=play]')) === 'Play');
await page.click('.tune [data-act=rename]');
await page.fill('.tune input', '  Kitchen   jam ');
await page.keyboard.press('Enter');
check('rename', (await page.textContent('.tune strong')) === 'Kitchen jam');
await page.click('.tune [data-act=share]');
const code = await page.evaluate(() => navigator.clipboard.readText());
check('copy code', /^AFMB1-[\w-]+$/.test(code), code.slice(0, 20));
await page.click('#importbox summary');
await page.fill('#code', 'Here you go: ' + code + ' enjoy');
await page.click('#importbtn');
check('import from code', (await S()).tunes.length === 2 && /Added “Kitchen jam”/.test(await page.textContent('#importmsg')));
await page.fill('#code', 'AFMB1-nonsense!!');
await page.click('#importbtn');
check('bad code explained', /damaged/.test(await page.textContent('#importmsg')));
await page.click('.tune >> nth=0 >> [data-act=delete]');
check('delete', (await S()).tunes.length === 1);
await page.click('#toastbtn');
check('undo delete', (await S()).tunes.length === 2);
await page.click('#rec');
await page.click('#rec');
check('empty recording not saved', (await S()).tunes.length === 2 && /Nothing was recorded/.test(await page.textContent('#toastmsg')));

// ---------------------------------------------------------------- learn
await page.click('[data-tab=learn]');
await page.selectOption('#learnsong', 'buns');
await page.click('#learnstart');
const keys = await page.evaluate(() => window.__afmb.lesson.keys);
check('lesson lights first key', await page.locator('.k').nth(keys[0]).evaluate((e) => e.classList.contains('next')));
await wait(800);
check('display shows the note to play', (await lit()) === litOf('E5 '));
const wrong = (keys[0] + 3) % 8;
await press(wrong);
check('wrong key is a miss', (await page.evaluate(() => window.__afmb.lesson.misses)) === 1 && /1 miss/.test(await page.textContent('#lessonmsg')));
check('wrong key shows Err', (await lit()) === litOf('Err'));
for (const k of keys) { await press(k); await wait(30); }
check('lesson done', /Done: 17 notes, 1 miss/.test(await page.textContent('#lessonmsg')), await page.textContent('#lessonmsg'));
check('stars saved', (await S()).stars.buns === 2);
check('stars listed', (await page.locator('#starlist li', { hasText: 'Hot Cross Buns' }).textContent()).includes('★★☆'));
check('stars on the song list', (await page.textContent('[data-song=buns] small')).includes('★★'));
await page.click('#learndemo');
check('hear it first', (await page.getAttribute('#learndemo', 'aria-pressed')) === 'true');
await page.click('#learndemo');

// ---------------------------------------------------------------- settings + saving
await page.click('[data-tab=settings]');
await page.check('input[name=labels][value=keys]');
check('number labels', (await page.locator('.k .fn').first().textContent()) === '1' && (await page.locator('.k .nt').first().textContent()) === 'A');
await page.fill('#volume', '40');
await page.dispatchEvent('#volume', 'input');
await page.selectOption('#scale', 'blues');
await page.uncheck('#boottest');
await wait(400);
await page.reload();
await page.waitForSelector('.k');
const s2 = await S();
check('settings survive a reload', s2.labels === 'keys' && s2.volume === 40 && s2.scale === 'blues' && !s2.bootTest && s2.tab === 'settings');
check('tunes and stars survive a reload', s2.tunes.length === 2 && s2.stars.buns === 2);
check('no 8.8.8. when turned off', (await lit()) === '0g,1g,2g');
// tabs by keyboard
await page.focus('#t-settings');
await page.keyboard.press('ArrowRight');
check('arrow keys move between tabs', (await page.getAttribute('#t-songs', 'aria-selected')) === 'true');
// reset needs two taps
await page.click('[data-tab=settings]');
await page.click('#reset');
check('reset asks first', (await S()).tunes.length === 2 && /Tap again/.test(await page.textContent('#reset')));
await page.click('#reset');
check('reset erases tunes and stars', (await S()).tunes.length === 0 && Object.keys((await S()).stars).length === 0 && (await S()).labels === 'keys');

// ---------------------------------------------------------------- offline
const swOk = await page.evaluate(async () => { if (!navigator.serviceWorker) return false; await navigator.serviceWorker.ready; return true; });
check('service worker ready', swOk);
await ctx.setOffline(true);
await page.reload();
await page.waitForSelector('.k', { timeout: 5000 }).catch(() => {});
check('opens offline', (await page.$$('.k')).length === 8);
check('fonts work offline', await page.evaluate(() => document.fonts.check('700 20px "Barlow Semi Condensed"')));
await ctx.setOffline(false);
check('no errors', errors.length === 0, errors.join(' | '));

// ---------------------------------------------------------------- sizes
for (const [w, h, name] of [[360, 640, 'phone-small'], [390, 844, 'phone'], [430, 932, 'phone-large'], [820, 1180, 'tablet'], [1280, 800, 'desktop'], [844, 390, 'phone-sideways']]) {
  const p = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
  p.on('pageerror', (e) => errors.push(name + ': ' + e.message));
  await p.goto(srv.url);
  await p.waitForSelector('.k');
  await wait(1300);
  const m = await p.evaluate(() => {
    const k = document.querySelector('.k:last-child').getBoundingClientRect();
    const tabs = document.querySelector('.tabs').getBoundingClientRect();
    return { sw: document.documentElement.scrollWidth, iw: innerWidth, keysBottom: k.bottom, tabsBottom: tabs.bottom, ih: innerHeight };
  });
  check(`${name}: no sideways scroll`, m.sw <= m.iw, `${m.sw} > ${m.iw}`);
  check(`${name}: all keys on the first screen`, m.keysBottom <= m.ih, `${m.keysBottom} > ${m.ih}`);
  if (h >= 700) check(`${name}: tabs on the first screen`, m.tabsBottom <= m.ih, `${m.tabsBottom} > ${m.ih}`);
  await p.screenshot({ path: join(out, `${name}.png`) });
  await p.close();
}

// ---------------------------------------------------------------- single-file build (opened from disk)
const single = join(app, 'dist/air-fryer-music-box.html');
if (existsSync(single) && !process.argv[2]) {
  const p = await browser.newPage({ viewport: { width: 390, height: 844 } });
  const errs = [];
  p.on('pageerror', (e) => errs.push(e.message));
  await p.goto('file://' + single);
  await p.waitForSelector('.k');
  await p.locator('.k').nth(3).dispatchEvent('pointerdown', { pointerId: 1 });
  check('single file: opens from disk and plays', (await p.$$('.k')).length === 8 && await p.locator('.k').nth(3).evaluate((e) => e.classList.contains('on')));
  await p.click('[data-song=ode]');
  await wait(600);
  check('single file: songs play', (await p.getAttribute('[data-song=ode]', 'aria-pressed')) === 'true');
  check('single file: fonts inline', await p.evaluate(() => document.fonts.check('700 20px "Barlow Semi Condensed"')));
  check('single file: no errors', errs.length === 0, errs.join(' | '));
  await p.close();
}

console.log(`${pass} passed, ${fail} failed`);
await browser.close();
await srv.close();
process.exit(fail ? 1 : 0);
