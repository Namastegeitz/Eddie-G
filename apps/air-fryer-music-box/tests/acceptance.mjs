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
import { spawnSync } from 'node:child_process';
import { durationOf } from '../js/render.js';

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
for (let i = 0; i < 4; i++) await page.click('#octdown');
check('octave down to 2', (await S()).octave === 2 && await page.locator('#octdown').isDisabled() && (await page.locator('.k .nt').first().textContent()) === 'C2');
for (let i = 0; i < 3; i++) await page.keyboard.press('x');
check('back to octave 5', (await S()).octave === 5);
// Buttons slider
const setButtons = async (n) => { await page.fill('#keycount', String(n)); await page.dispatchEvent('#keycount', 'input'); };
check('slider starts at 8 buttons', (await page.inputValue('#keycount')) === '8' && (await page.textContent('#keycountout')) === '8');
await setButtons(16);
check('slider: 16 buttons on the board', (await page.$$('.k')).length === 16 && (await S()).keys === 16 && (await page.textContent('#keycountout')) === '16');
check('slider: extra buttons get air-fryer names', (await page.locator('.k .fn').nth(8).textContent()) === 'Fries' && (await page.locator('.k .fn').nth(15).textContent()) === 'Bacon');
check('slider: extra buttons carry on up the scale', (await page.locator('.k .nt').nth(8).textContent()) === 'D6' && (await page.locator('.k .nt').nth(15).textContent()) === 'D7');
check('display shows the button count', (await lit()) === litOf(' 16'));
const cols = await page.evaluate(() => getComputedStyle(document.getElementById('keys')).gridTemplateColumns.split(' ').length);
check('16 buttons in 6 columns on a phone', cols === 6, String(cols));
await press(15);
check('button 16 plays D7', await page.locator('.k').nth(15).evaluate((e) => e.classList.contains('on')) && (await lit()) === litOf('d7 '));
await page.keyboard.press('q');
check('keyboard Q plays button 13', await page.locator('.k').nth(12).evaluate((e) => e.classList.contains('on')));
await setButtons(24);
check('24 buttons: octave moves down so every note fits', (await S()).octave === 4 && await page.locator('#octup').isDisabled() && (await page.$$('.k')).length === 24);
await page.keyboard.press('Backslash');
check('keyboard backslash plays button 24', await page.locator('.k').nth(23).evaluate((e) => e.classList.contains('on')));
await setButtons(4);
check('4 buttons', (await page.$$('.k')).length === 4);
await wait(400);
await page.keyboard.press('7');
check('keys past the last button do nothing', (await page.$$('.k.on')).length === 0);
await setButtons(8);
await page.keyboard.press('x');
check('back to 8 buttons, octave 5', (await S()).keys === 8 && (await S()).octave === 5 && (await page.$$('.k')).length === 8);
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
check('saved toast', /Saved “Recording 1” in Saved files/.test(await page.textContent('#toastmsg')));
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

// ---------------------------------------------------------------- recorder: taps + a song, then files
await page.selectOption('#voice', 'bell');
await page.click('#rec');
await wait(300);
check('Rec shows the time', /Stop 0:0\d/.test(await page.textContent('#rec')));
await press(0);
await wait(200);
await press(4);
await page.selectOption('#voice', 'box');
await page.click('[data-tab=songs]');
await page.click('[data-song=buns]');
await wait(1800);
await page.click('[data-song=buns]');
await page.click('#rec');
const recd = (await S()).tunes[0];
check('recording has the taps and the song', recd.name === 'Recording 2' && recd.events.length >= 5, String(recd.events.length));
check('each recorded note keeps its sound', recd.events[0].v === 3 && recd.events[recd.events.length - 1].v === 0, JSON.stringify(recd.events.slice(0, 3)));
check('song notes keep their length', recd.events.some((e) => e.d && e.d !== 200));
await page.click('[data-tab=tunes]');
const opts = await page.$$eval('.tune >> nth=0 >> [data-fmt] option', (os) => os.map((o) => o.value));
check('formats offered: MP4 video, MP4 sound, MP3, WAV', opts.join() === 'mp4v,mp4a,mp3,wav', opts.join());
const fdir = join(out, 'files');
mkdirSync(fdir, { recursive: true });
const got = {};
for (const fmt of opts) {
  await page.selectOption('.tune >> nth=0 >> [data-fmt]', fmt);
  const [dl] = await Promise.all([page.waitForEvent('download', { timeout: 60000 }), page.click('.tune >> nth=0 >> [data-act=download]')]);
  const name = dl.suggestedFilename();
  const path = join(fdir, fmt + '-' + name);
  await dl.saveAs(path);
  got[fmt] = { name, path };
}
check('file names', got.mp4v?.name === 'Recording 2.mp4' && got.mp4a?.name === 'Recording 2.m4a' && got.mp3?.name === 'Recording 2.mp3' && got.wav?.name === 'Recording 2.wav', JSON.stringify(Object.values(got).map((g) => g.name)));
check('saved message', /Saved Recording 2\.wav/.test(await page.textContent('.tune >> nth=0 >> .filemsg')));
const probe = (f) => { const r = spawnSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration,format_name:stream=codec_type,codec_name,width,height,channels', '-of', 'json', f], { encoding: 'utf8' }); return r.status === 0 ? JSON.parse(r.stdout) : null; };
const expect = durationOf((await S()).tunes[0]);
const near = (p) => Math.abs(+p.format.duration - expect) < 0.35;
const pv = probe(got.mp4v.path), pa = probe(got.mp4a.path), p3 = probe(got.mp3.path), pw = probe(got.wav.path);
const v = pv?.streams.find((s) => s.codec_type === 'video'), a = pv?.streams.find((s) => s.codec_type === 'audio');
check('MP4 video: H.264 720x720 with sound', v?.codec_name === 'h264' && v.width === 720 && v.height === 720 && ['aac', 'opus'].includes(a?.codec_name) && near(pv), JSON.stringify(pv));
check('MP4 sound only: no picture', pa && /mp4|m4a/.test(pa.format.format_name) && pa.streams.length === 1 && ['aac', 'opus'].includes(pa.streams[0].codec_name) && near(pa), JSON.stringify(pa));
check('MP3', p3?.streams[0].codec_name === 'mp3' && p3.streams[0].channels === 2 && near(p3), JSON.stringify(p3));
check('WAV', pw?.streams[0].codec_name === 'pcm_s16le' && near(pw), JSON.stringify(pw));
// the video shows the board: key 1 (Power) glows blue when it's played, copper when not
const px = (t, x, y) => { const r = spawnSync('ffmpeg', ['-v', 'error', '-ss', String(t), '-i', got.mp4v.path, '-frames:v', '1', '-vf', `crop=2:2:${x}:${y},scale=1:1`, '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], { maxBuffer: 1 << 20 }); return r.status === 0 ? [...r.stdout] : null; };
const before = px(0.2, 120, 372), during = px(0.4 + 0.05, 120, 372);
check('video: key lights up when played', before && during && during[2] > during[0] && before[0] > before[2], JSON.stringify({ before, during }));
const silentWav = spawnSync('ffmpeg', ['-hide_banner', '-i', got.wav.path, '-af', 'volumedetect', '-f', 'null', '-'], { encoding: 'utf8' });
const maxDb = Number((/max_volume: (-?[\d.]+) dB/.exec(silentWav.stderr) || [])[1]);
check('the file has sound in it', maxDb > -20 && maxDb <= 0, String(maxDb));
const [zipDl] = await Promise.all([page.waitForEvent('download', { timeout: 60000 }), page.click('#downloadall')]);
const zipPath = join(fdir, zipDl.suggestedFilename());
await zipDl.saveAs(zipPath);
const zr = spawnSync('python3', ['-c', 'import zipfile,sys,json; z=zipfile.ZipFile(sys.argv[1]); print(json.dumps([z.testzip(), z.namelist()]))', zipPath], { encoding: 'utf8' });
const zl = zr.status === 0 ? JSON.parse(zr.stdout) : null;
check('Download all: a ZIP of every recording as MP3', zipDl.suggestedFilename() === 'Air Fryer Music Box - 3 recordings.zip' && zl && zl[0] === null && zl[1].length === 3 && zl[1].every((n) => n.endsWith('.mp3')), JSON.stringify(zl));

// ---------------------------------------------------------------- learn
await page.click('[data-tab=learn]');
await setButtons(5);
await page.selectOption('#learnsong', 'lullaby');
await page.click('#learnstart');
check('Learn adds buttons a song needs', (await S()).keys === 8 && (await page.$$('.k')).length === 8 && /Buttons set to 8/.test(await page.textContent('#toastmsg')));
await page.click('#learnstop');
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
check('keyboard labels', (await page.locator('.k .fn').first().textContent()) === '1' && (await page.locator('.k .nt').first().textContent()) === 'C5' && (await page.locator('.k .fn').nth(7).textContent()) === '8');
await page.fill('#volume', '40');
await page.dispatchEvent('#volume', 'input');
await page.selectOption('#scale', 'blues');
await page.uncheck('#boottest');
await wait(400);
await page.reload();
await page.waitForSelector('.k');
const s2 = await S();
check('settings survive a reload', s2.labels === 'keys' && s2.volume === 40 && s2.scale === 'blues' && !s2.bootTest && s2.tab === 'settings');
check('recordings and stars survive a reload', s2.tunes.length === 3 && s2.stars.buns === 2 && s2.tunes[0].events[0].v === 3);
check('no 8.8.8. when turned off', (await lit()) === '0g,1g,2g');
// tabs by keyboard
await page.focus('#t-settings');
await page.keyboard.press('ArrowRight');
check('arrow keys move between tabs', (await page.getAttribute('#t-songs', 'aria-selected')) === 'true');
// reset needs two taps
await page.click('[data-tab=settings]');
await page.click('#reset');
check('reset asks first', (await S()).tunes.length === 3 && /Tap again/.test(await page.textContent('#reset')));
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
