// Browser check of the sign-up page against Code.gs running on stand-in Google services.
// node store-launch/testers/test/page-e2e.mjs [screenshotDir]
// The fake endpoint answers like Apps Script: a 302 to a second URL that serves the JSON
// with Access-Control-Allow-Origin: *, on a different port (cross-origin like the real thing).
import http from 'node:http';
import { readFileSync, mkdirSync, existsSync } from 'node:fs';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import assert from 'node:assert/strict';
import { loadScript } from './gas-stubs.mjs';

const require = createRequire(import.meta.url);
const { chromium, devices } = require('playwright');
const here = dirname(fileURLToPath(import.meta.url));
const shots = process.argv[2];
if (shots) mkdirSync(shots, { recursive: true });

const s = loadScript({ props: { REWARD_CODE: 'TESTCODE-77', OWNER_EMAIL: 'owner@example.com', DRY_RUN: 'false' } });
s.ctx.setup();

const pending = new Map();
let redirectCors = true; // real Apps Script (as far as we know) sends ACAO on its 302 too; false tests the page's fallback
let n = 0;
const api = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://x');
  if (url.pathname === '/echo') {
    const body = pending.get(url.searchParams.get('id')) || '{}';
    res.writeHead(200, { 'content-type': 'application/json', 'access-control-allow-origin': '*' });
    return res.end(body);
  }
  if (req.method === 'OPTIONS') { res.writeHead(405); return res.end(); } // Apps Script has no preflight answer
  let raw = '';
  req.on('data', (c) => { raw += c; });
  req.on('end', () => {
    const e = { parameter: Object.fromEntries(url.searchParams), postData: raw ? { contents: raw, type: req.headers['content-type'] } : undefined };
    const out = req.method === 'POST' ? s.ctx.doPost(e) : s.ctx.doGet(e);
    const id = String(++n);
    pending.set(id, out.content);
    res.writeHead(302, redirectCors ? { location: `/echo?id=${id}`, 'access-control-allow-origin': '*' } : { location: `/echo?id=${id}` });
    res.end();
  });
});

const page = readFileSync(join(here, '../signup/index.html'), 'utf8');
const siteImg = join(here, '../../../builds/site/img/icon-192.png');
const site = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://x');
  if (url.pathname === '/alien-sudoku/testers/' || url.pathname === '/closed/') {
    const endpoint = url.pathname === '/closed/' ? '' : `http://127.0.0.1:${api.address().port}/exec`;
    res.writeHead(200, { 'content-type': 'text/html' });
    return res.end(page.replace("const ENDPOINT = '';", `const ENDPOINT = '${endpoint}';`));
  }
  if (url.pathname.endsWith('icon-192.png') && existsSync(siteImg)) { res.writeHead(200, { 'content-type': 'image/png' }); return res.end(readFileSync(siteImg)); }
  res.writeHead(404); res.end();
});

await new Promise((r) => api.listen(0, '127.0.0.1', r));
await new Promise((r) => site.listen(0, '127.0.0.1', r));
const base = `http://127.0.0.1:${site.address().port}/alien-sudoku/testers/`;

const browser = await chromium.launch();
const ctx = await browser.newContext({ ...devices['Pixel 7'] });
const p = await ctx.newPage();
const errors = [];
p.on('pageerror', (e) => errors.push(String(e)));
p.on('console', (m) => { if (m.type() === 'error' && !/favicon|404/.test(m.text())) errors.push(m.text()); });
const snap = async (name) => { if (shots) await p.screenshot({ path: join(shots, `${name}.png`), fullPage: true }); };
const email = 'nova@example.com';

try {
  await p.goto(base + '?ref=facebook');
  await p.waitForSelector('#v-form.on');
  await snap('1-form');
  await p.fill('#email', email);
  await p.click('#submit');
  await p.waitForSelector('#form-msg .msg.err');
  assert.match(await p.textContent('#form-msg'), /Android/);
  await p.fill('#firstName', 'Nova');
  await p.check('#android');
  await p.check('#consent');
  await p.click('#submit');
  await p.waitForSelector('#v-sent.on');
  await snap('2-check-email');
  const confirmMail = s.mailTo(email)[0];
  assert.match(confirmMail.subject, /Confirm/);
  assert.equal(s.rows()[0][5], 'facebook', 'the ?ref= source is stored');
  const token = s.tokenFrom(confirmMail, 'confirm');

  await p.goto(base + '?confirm=' + token);
  await p.waitForSelector('#v-confirmed.on');
  assert.match(await p.textContent('#v-confirmed'), /Become a tester/);
  assert.ok((await p.textContent('.day14')).trim().length > 5);
  await snap('3-confirmed');
  assert.match(s.mailTo(email)[1].subject, /You're in/);

  s.advanceDays(7); s.ctx.dailyRun();
  await p.goto(base + '?checkin=' + token);
  await p.waitForSelector('#v-checkin.on');
  assert.equal(s.rows()[0][13], '', 'opening the link alone does not check in');
  await snap('4-checkin');
  await p.click('#checkin-btn');
  await p.waitForSelector('#v-checked.on');
  assert.match(await p.textContent('#v-checked'), /Keep the game installed until/);
  await snap('5-checked');

  s.advanceDays(7); s.ctx.dailyRun();
  assert.ok(s.mailTo(email).some((m) => /Premium code/.test(m.subject) && m.body.includes('TESTCODE-77')));
  const html = await p.content();
  assert.ok(!html.includes('TESTCODE-77'), 'the page never sees the code');

  await p.goto(base + '?unsub=' + token);
  await p.waitForSelector('#v-unsub.on');
  await p.click('#unsub-btn');
  await p.waitForSelector('#v-unsubbed.on');

  await p.goto(base + '?confirm=not-a-token');
  await p.waitForSelector('#v-error.on');
  await p.goto(base + '?confirm=00000000-0000-4000-8000-000000000000');
  await p.waitForSelector('#v-error.on');
  assert.match(await p.textContent('#error-text'), /expired/);

  await p.goto(base);
  await p.fill('#email', email); await p.check('#android'); await p.check('#consent');
  await p.click('#submit');
  await p.waitForSelector('#v-sent.on');
  assert.equal(s.mailTo(email).filter((m) => /Confirm/.test(m.subject)).length, 2, 'rejoining after unsubscribing asks to confirm again');

  // Fallback: the redirect blocks reading the reply. The request still lands and the page still moves on.
  redirectCors = false;
  const e2 = 'strict@example.com';
  await p.goto(base);
  await p.fill('#email', e2); await p.check('#android'); await p.check('#consent');
  await p.click('#submit');
  await p.waitForSelector('#v-sent.on');
  const t2 = s.tokenFrom(s.mailTo(e2)[0], 'confirm');
  await p.goto(base + '?confirm=' + t2);
  await p.waitForSelector('#v-confirmed.on');
  assert.match(s.mailTo(e2)[1].subject, /You're in/, 'confirm worked without a readable reply');
  s.advanceDays(7);
  await p.goto(base + '?checkin=' + t2);
  await p.click('#checkin-btn');
  await p.waitForSelector('#v-checked.on');
  assert.notEqual(s.rows().find((r) => r[0] === e2)[13], '', 'check-in stored');
  redirectCors = true;
  errors.length = 0; // the blocked replies log console errors by design

  await p.goto(`http://127.0.0.1:${site.address().port}/closed/`);
  await p.waitForSelector('#v-form.on');
  assert.equal(await p.isDisabled('#submit'), true);
  assert.match(await p.textContent('#submit'), /open very soon/);

  assert.deepEqual(errors, []);
  console.log('page e2e: all checks passed');
} finally {
  await browser.close();
  api.close(); site.close();
}
