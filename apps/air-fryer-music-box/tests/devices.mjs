// Phone checks: the app on emulated iPhones, Android phones and tablets,
// played with real touch taps; the artifact build inside a locked-down
// (sandboxed) frame like the one claude.ai shows it in; and two phones
// sharing one Claude account's saved tunes.
//   node scripts/build_single.mjs && node tests/devices.mjs
import { createRequire } from 'node:module';
import { mkdirSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { serve } from './serve.mjs';

const require = createRequire(import.meta.url);
const { chromium, devices } = require('playwright');
const app = join(dirname(fileURLToPath(import.meta.url)), '..');
const out = join(app, 'tests/output');
mkdirSync(out, { recursive: true });
if (!existsSync(join(app, 'dist/artifact/index.html'))) throw new Error('run node scripts/build_single.mjs first');

let pass = 0, fail = 0;
const check = (name, ok, detail = '') => { if (ok) pass++; else { fail++; console.log(`FAIL ${name}${detail !== '' ? ': ' + detail : ''}`); } };
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const srv = await serve(app);
const browser = await chromium.launch({ args: ['--autoplay-policy=no-user-gesture-required'] });

// ---------------------------------------------------------------- phones and tablets
const PHONES = ['iPhone SE', 'iPhone 13', 'iPhone 15 Pro Max', 'Pixel 7', 'Galaxy S9+', 'Galaxy S8', 'iPad Mini', 'Galaxy Tab S4', 'iPhone 13 landscape', 'Pixel 7 landscape'];
for (const name of PHONES) {
  const d = devices[name];
  if (!d) { check(`${name}: known device`, false); continue; }
  const ctx = await browser.newContext({ ...d });
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto(srv.url + 'dist/artifact/index.html');
  await page.waitForSelector('.k');
  await wait(1300);
  const key = page.locator('.k').nth(2);
  await key.tap();
  check(`${name}: a tap plays a key`, await key.evaluate((e) => e.classList.contains('on')));
  check(`${name}: sound is running`, await page.evaluate(() => window.__afmb.audio.ready && window.__afmb.audio.ctx.state === 'running'));
  const m = await page.evaluate(() => ({
    sw: document.documentElement.scrollWidth, iw: innerWidth, ih: innerHeight,
    keys: document.querySelector('.k:last-child').getBoundingClientRect().bottom,
    tabs: document.querySelector('.tabs').getBoundingClientRect().bottom,
    small: [...document.querySelectorAll('.fn, .nt, .note, .tabs button, select, .b')].filter((e) => e.offsetParent && parseFloat(getComputedStyle(e).fontSize) < 13).length,
    targets: [...document.querySelectorAll('.k, .oct, .b, .tabs button, select')].filter((e) => e.offsetParent).map((e) => e.getBoundingClientRect()).filter((r) => r.height < 40 || r.width < 40).length
  }));
  check(`${name}: no sideways scroll`, m.sw <= m.iw, `${m.sw} > ${m.iw}`);
  check(`${name}: whole board on the first screen`, m.keys <= m.ih, `${m.keys} > ${m.ih}`);
  if (m.ih >= 700) check(`${name}: tabs on the first screen`, m.tabs <= m.ih, `${m.tabs} > ${m.ih}`);
  check(`${name}: no text under 13px`, m.small === 0, String(m.small));
  check(`${name}: buttons big enough to tap`, m.targets === 0, String(m.targets));
  await page.locator('[data-tab=learn]').tap();
  await page.locator('#learnstart').tap();
  await page.locator('.k').nth(0).tap();
  check(`${name}: Learn works by touch`, (await page.evaluate(() => window.__afmb.lesson && window.__afmb.lesson.pos)) === 1);
  await page.locator('[data-tab=songs]').tap();
  await page.locator('[data-song=mary]').tap();
  await wait(500);
  check(`${name}: songs play by touch`, (await page.getAttribute('[data-song=mary]', 'aria-pressed')) === 'true');
  // two fingers at once (song stopped and lights out first, board scrolled into view)
  await page.locator('[data-song=mary]').tap();
  await page.evaluate(() => window.scrollTo(0, 0));
  await wait(900);
  const [a, b] = [await page.locator('.k').nth(0).boundingBox(), await page.locator('.k').nth(4).boundingBox()];
  const cdp = await ctx.newCDPSession(page);
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: a.x + a.width / 2, y: a.y + a.height / 3, id: 1 }, { x: b.x + b.width / 2, y: b.y + b.height / 3, id: 2 }] });
  await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  check(`${name}: two fingers play a chord`, await page.evaluate(() => [0, 4].every((i) => document.querySelectorAll('.k')[i].classList.contains('on'))));
  check(`${name}: no errors`, errors.length === 0, errors.join(' | '));
  await page.screenshot({ path: join(out, 'device-' + name.replace(/\W+/g, '-').toLowerCase() + '.png') });
  await ctx.close();
}

// ---------------------------------------------------------------- sound on phones
{
  // iPhone: the silent-switch workaround (a looping second of silence) starts on the first tap
  const ctx = await browser.newContext({ ...devices['iPhone 13'] });
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto(srv.url + 'dist/artifact/index.html');
  await page.waitForSelector('.k');
  await page.locator('.k').nth(0).tap();
  await wait(300);
  check('iPhone: silent-switch workaround playing after the first tap', await page.evaluate(() => { const t = window.__afmb.audio.tag; return !!t && !t.paused && t.loop; }));
  await page.evaluate(() => { Object.defineProperty(document, 'hidden', { configurable: true, get: () => true }); document.dispatchEvent(new Event('visibilitychange')); });
  check('iPhone: it stops while the page is hidden', await page.evaluate(() => window.__afmb.audio.tag.paused));
  await page.evaluate(() => { Object.defineProperty(document, 'hidden', { configurable: true, get: () => false }); document.dispatchEvent(new Event('visibilitychange')); });
  await wait(200);
  check('iPhone: and starts again when it comes back', await page.evaluate(() => !window.__afmb.audio.tag.paused));
  // a stuck sound engine (as after a phone call) is rebuilt on the next tap
  const before = await page.evaluate(async () => { const a = window.__afmb.audio; const c = a.ctx; await c.suspend(); c.resume = () => Promise.resolve(); window.__oldCtx = c; return c.state; });
  await page.locator('.k').nth(2).tap();
  await wait(900);
  check('stuck sound is restarted after a tap', before === 'suspended' && await page.evaluate(() => window.__afmb.audio.ctx !== window.__oldCtx && window.__afmb.audio.ctx.state === 'running'));
  await page.locator('.k').nth(3).tap();
  check('and keys play again', await page.locator('.k').nth(3).evaluate((e) => e.classList.contains('on')));
  // lots of fast taps never leave more than 16 notes ringing
  for (let i = 0; i < 40; i++) await page.locator('.k').nth(i % 8).dispatchEvent('pointerdown', { pointerId: 1 });
  check('at most 16 notes ring at once', await page.evaluate(() => { const a = window.__afmb.audio; return a.notes.filter((n) => n.end > a.now + 0.1).length <= 16; }));
  check('iPhone sound: no errors', errors.length === 0, errors.join(' | '));
  await ctx.close();
  // Android: no workaround needed (it would put a media notification up)
  const ctx2 = await browser.newContext({ ...devices['Pixel 7'] });
  const p2 = await ctx2.newPage();
  await p2.goto(srv.url + 'dist/artifact/index.html');
  await p2.waitForSelector('.k');
  await p2.locator('.k').nth(0).tap();
  check('Android: no silent-audio workaround', await p2.evaluate(() => !window.__afmb.audio.tag));
  await ctx2.close();
}

// ---------------------------------------------------------------- lots of buttons on small screens
for (const name of ['iPhone SE', 'Galaxy S8', 'Pixel 7', 'iPad Mini', 'iPhone 13 landscape']) {
  for (const n of [16, 24]) {
    const ctx = await browser.newContext({ ...devices[name] });
    const page = await ctx.newPage();
    const errors = [];
    page.on('pageerror', (e) => errors.push(e.message));
    await page.goto(srv.url + 'dist/artifact/index.html');
    await page.waitForSelector('.k');
    await page.evaluate((v) => { const s = document.getElementById('keycount'); s.value = String(v); s.dispatchEvent(new Event('input', { bubbles: true })); }, n);
    await wait(150);
    const m = await page.evaluate(() => {
      const ks = [...document.querySelectorAll('.k')].map((e) => e.getBoundingClientRect());
      const sv = [...document.querySelectorAll('.k svg')].map((e) => e.getBoundingClientRect());
      return {
        count: ks.length, sw: document.documentElement.scrollWidth, iw: innerWidth,
        minW: Math.min(...ks.map((r) => r.width)), minH: Math.min(...ks.map((r) => r.height)), minSvg: Math.min(...sv.map((r) => r.width)),
        overlap: ks.some((a, i) => ks.some((b, j) => i < j && a.left < b.right - 1 && b.left < a.right - 1 && a.top < b.bottom - 1 && b.top < a.bottom - 1)),
        slider: document.getElementById('keycount').getBoundingClientRect().height
      };
    });
    const tag = `${name}, ${n} buttons`;
    check(`${tag}: all on the board`, m.count === n);
    check(`${tag}: no sideways scroll`, m.sw <= m.iw, `${m.sw} > ${m.iw}`);
    check(`${tag}: every button big enough to tap`, m.minW >= 44 && m.minH >= 44, JSON.stringify(m));
    check(`${tag}: buttons don't overlap`, !m.overlap);
    check(`${tag}: slider easy to grab`, m.slider >= 36, String(m.slider));
    const last = page.locator('.k').nth(n - 1);
    await last.scrollIntoViewIfNeeded();
    await last.tap();
    check(`${tag}: last button plays by touch`, await last.evaluate((e) => e.classList.contains('on')));
    check(`${tag}: no errors`, errors.length === 0, errors.join(' | '));
    if (n === 24) await page.screenshot({ path: join(out, 'device-24-' + name.replace(/\W+/g, '-').toLowerCase() + '.png') });
    await ctx.close();
  }
}

// ---------------------------------------------------------------- inside a sandboxed frame (like claude.ai)
{
  const ctx = await browser.newContext({ ...devices['iPhone 13'] });
  const saves = [];
  await ctx.exposeFunction('__save', (name, size) => { saves.push({ name, size }); return 'ok'; });
  await ctx.addInitScript(`(() => {
    if (!/artifact/.test(location.href) && location.origin !== 'null') return;
    const downloads = { async save({ filename, data }) { await window.__save(filename, data.size ?? data.byteLength ?? data.length); return { status: 'saved' }; } };
    window.claude = { use: async (n) => (n === 'downloads' ? downloads : null) };
  })();`);
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto(srv.url + 'tests/serve.mjs'); // any same-origin page to host the frame
  await page.setContent(`<html><head><meta name="viewport" content="width=device-width, initial-scale=1"></head><body style="margin:0"><iframe id="f" sandbox="allow-scripts allow-forms" src="${srv.url}dist/artifact/index.html" style="border:0;width:100vw;height:100vh"></iframe></body></html>`);
  const f = page.frameLocator('#f');
  await f.locator('.k').first().waitFor();
  const frame = page.frames().find((x) => x.url().includes('artifact'));
  frame.on?.('pageerror', (e) => errors.push(e.message));
  check('sandboxed frame: no browser storage there', await frame.evaluate(() => { try { localStorage.getItem('x'); return false; } catch { return true; } }));
  await f.locator('.k').nth(5).tap();
  check('sandboxed frame: keys play', await f.locator('.k').nth(5).evaluate((e) => e.classList.contains('on')));
  await f.locator('#rec').tap();
  for (const k of [0, 2, 4]) { await f.locator('.k').nth(k).tap(); await wait(80); }
  await f.locator('#rec').tap();
  await f.locator('[data-tab=tunes]').tap();
  check('sandboxed frame: recording works', /3 notes/.test(await f.locator('.tune').first().textContent()));
  await f.locator('.tune [data-act=share]').first().tap();
  await wait(300);
  const code = await f.locator('.codebox textarea').first().inputValue().catch(() => '');
  check('sandboxed frame: no clipboard, so the code is shown to copy', /^AFMB1-/.test(code), code.slice(0, 12));
  // downloads go through Claude's download prompt (faked here); only MP4 one by one, MP3s in the ZIP
  const opts = await f.locator('.tune >> nth=0 >> [data-fmt] option').evaluateAll((os) => os.map((o) => o.value));
  check('artifact: offers MP4 video and MP4 sound', opts.join() === 'mp4v,mp4a', opts.join());
  await f.locator('.tune >> nth=0 >> [data-act=download]').tap();
  await f.locator('.tune >> nth=0 >> .filemsg', { hasText: 'Saved' }).waitFor({ timeout: 60000 });
  await f.locator('.tune >> nth=0 >> [data-fmt]').selectOption('mp4a');
  await f.locator('.tune >> nth=0 >> [data-act=download]').tap();
  await f.locator('.tune >> nth=0 >> .filemsg', { hasText: 'Saved Recording 1.mp4' }).waitFor({ timeout: 60000 });
  await f.locator('#downloadall').tap();
  await f.locator('#allmsg', { hasText: 'Saved' }).waitFor({ timeout: 60000 });
  check('artifact: MP4 video saved through Claude', saves[0] && saves[0].name === 'Recording 1.mp4' && saves[0].size > 20000, JSON.stringify(saves[0]));
  check('artifact: MP4 sound saved as .mp4 (Claude allows mp4)', saves[1] && saves[1].name === 'Recording 1.mp4' && saves[1].size < saves[0].size, JSON.stringify(saves[1]));
  check('artifact: Download all saves a ZIP', saves[2] && saves[2].name === 'Air Fryer Music Box - 1 recording.zip' && saves[2].size > 1000, JSON.stringify(saves[2]));
  check('artifact: only allowed file types', saves.every((s) => /\.(mp4|webm|zip)$/.test(s.name)));
  await f.locator('[data-tab=settings]').tap();
  check('sandboxed frame: QR code shown', await f.locator('svg.qr').isVisible());
  check('sandboxed frame: says tunes stay on this device', /on this device/.test(await f.locator('#cloudmsg').textContent()));
  check('sandboxed frame: no errors', errors.length === 0, errors.join(' | '));
  await page.screenshot({ path: join(out, 'device-sandboxed-frame.png') });
  await ctx.close();
}

// ---------------------------------------------------------------- two phones, one Claude account
{
  const store = new Map(); // the account's folder, kept here in the test
  const calls = [];
  const fake = `(() => {
    const call = (op, id, body) => window.__db(op, id, body ? JSON.stringify(body) : null);
    const col = (path) => ({
      path,
      async get() { const rows = JSON.parse(await call('list', path)); return { docs: rows.map(([id, b]) => ({ id, exists: true, data: () => b })), size: rows.length, empty: !rows.length }; },
      doc(id) { return { id, path: path + '/' + id, async get() { return { id, exists: false, data: () => undefined }; }, async set(b) { await call('set', path + '/' + id, b); }, async delete() { await call('del', path + '/' + id); } }; }
    });
    const db = { collection: col, doc() { throw new Error('unused'); } };
    const user = { async id() { return 'viewer123'; }, async isOwner() { return true; } };
    window.claude = { use: async (n) => (n === 'db' ? db : n === 'user' ? user : null) };
  })();`;
  const phone = async (dev) => {
    const ctx = await browser.newContext({ ...devices[dev] });
    await ctx.exposeFunction('__db', (op, path, body) => {
      calls.push(op + ' ' + path);
      if (op === 'list') return JSON.stringify([...store].filter(([p]) => p.startsWith(path + '/')).map(([p, b]) => [p.slice(path.length + 1), b]));
      if (op === 'set') store.set(path, JSON.parse(body));
      if (op === 'del') store.delete(path);
      return 'ok';
    });
    await ctx.addInitScript(fake);
    const page = await ctx.newPage();
    await page.goto(srv.url + 'dist/artifact/index.html');
    await page.waitForSelector('.k');
    await page.waitForFunction(() => window.__afmb.cloud);
    return { ctx, page };
  };
  const A = await phone('Pixel 7');
  check('account: connects', calls.includes('list data/users/viewer123'));
  await A.page.locator('[data-tab=settings]').tap();
  check('account: says tunes follow you', /Claude account/.test(await A.page.textContent('#cloudmsg')));
  await A.page.selectOption('#voice', 'chip');
  await A.page.locator('#rec').tap();
  for (const k of [7, 4, 2, 0]) { await A.page.locator('.k').nth(k).tap(); await wait(90); }
  await A.page.locator('#rec').tap();
  await wait(700);
  check('account: tune saved to the account', [...store.keys()].some((k) => k.startsWith('data/users/viewer123/tune-')));
  check('account: settings saved to the account', store.get('data/users/viewer123/settings')?.voice === 'chip');
  const B = await phone('iPhone 13');
  await B.page.locator('[data-tab=tunes]').tap();
  check('account: the other phone has the tune', /4 notes/.test(await B.page.textContent('#tunelist')));
  check('account: the other phone has the sound setting', (await B.page.inputValue('#voice')) === 'chip');
  await B.page.locator('.tune [data-act=delete]').first().tap();
  await wait(700);
  check('account: delete on one phone removes it from the account', ![...store.keys()].some((k) => k.includes('/tune-')));
  await A.ctx.close();
  await B.ctx.close();
}

console.log(`${pass} passed, ${fail} failed`);
await browser.close();
await srv.close();
process.exit(fail ? 1 : 0);
