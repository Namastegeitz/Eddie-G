#!/usr/bin/env node
/* Checks that a build sends crash reports to Sentry the way the privacy policy says, without
   sending anything to Sentry for real (requests to *.ingest.*sentry.io are caught and answered here).

     node tools/sentry-check.mjs [url]     default http://localhost:4173/ (npm run build && npm run preview)
     (in the cloud session: PW_CHROMIUM=/opt/pw-browsers/chromium, as for the browser tests)

   Passes when:
     1. opening the game sends nothing to Sentry (no session pings);
     2. an error sends one crash report with the release, no user and no IP address;
     3. with Settings > Privacy & data > Send crash reports off, an error sends nothing.
   Works on the live site too: node tools/sentry-check.mjs https://namastegeitz.github.io/Eddie-G/alien-sudoku/play/ */
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const url = process.argv[2] || 'http://localhost:4173/';
const MARK = 'sentry-check test error (ignore)';

async function run(browser, { crashReports }) {
  const context = await browser.newContext({ viewport: { width: 390, height: 844 } });
  const page = await context.newPage();
  if (crashReports === false) {
    await page.addInitScript(() => {
      if (!localStorage.getItem('alien-sudoku:profile')) {
        localStorage.setItem('alien-sudoku:profile', JSON.stringify({ settings: { seenTutorial: true, crashReports: false } }));
      }
    });
  }
  const sent = [];
  await page.route(/ingest\.([a-z]+\.)?sentry\.io/, async (route) => {
    sent.push(route.request().postData() || '');
    await route.fulfill({ status: 200, body: '{}' });
  });
  await page.goto(url, { waitUntil: 'load' });
  await page.waitForTimeout(4000);
  const onLaunch = sent.length;
  await page.evaluate((m) => setTimeout(() => { throw new Error(m); }, 0), MARK);
  for (let i = 0; i < 16 && !sent.some((b) => b.includes(MARK)); i++) await page.waitForTimeout(500);
  await page.waitForTimeout(crashReports === false ? 2000 : 500);
  await context.close();
  const items = sent.flatMap((b) => {
    const lines = b.split('\n');
    const out = [];
    for (let i = 1; i < lines.length; i += 2) {
      try { out.push({ type: JSON.parse(lines[i]).type, payload: JSON.parse(lines[i + 1] || '{}') }); } catch { /* not JSON */ }
    }
    return out;
  });
  return { onLaunch, sent, items };
}

const problems = [];
const browser = await chromium.launch(process.env.PW_CHROMIUM ? { executablePath: process.env.PW_CHROMIUM } : {});
try {
  const on = await run(browser, { crashReports: true });
  if (on.onLaunch) problems.push(`opening the game sent ${on.onLaunch} request(s) to Sentry (${on.items.map((i) => i.type).join(', ')})`);
  const events = on.items.filter((i) => i.type === 'event' && JSON.stringify(i.payload).includes(MARK));
  if (events.length !== 1) problems.push(`an error sent ${events.length} crash reports (expected 1)`);
  else {
    const ev = events[0].payload;
    if (!/^alien-sudoku@\d/.test(ev.release || '')) problems.push(`release is "${ev.release}"`);
    if (ev.user && Object.keys(ev.user).length) problems.push(`report has user data: ${JSON.stringify(ev.user)}`);
    if (ev.sdk?.settings?.infer_ip !== 'never') problems.push('report lets Sentry store the IP address (infer_ip is not "never")');
    console.log(`crash report ok: release ${ev.release}, environment ${ev.environment}, platform ${ev.tags?.platform}`);
  }
  if (on.sent.some((b) => /ip_address/.test(b))) problems.push('a request carried an ip_address');
  const off = await run(browser, { crashReports: false });
  if (off.sent.length) problems.push(`with crash reports off, ${off.sent.length} request(s) still went to Sentry`);
  else console.log('crash reports off: nothing sent');
} finally {
  await browser.close();
}
if (problems.length) {
  console.log(`FAIL ${url}\n - ${problems.join('\n - ')}`);
  process.exit(1);
}
console.log(`ok ${url}: no launch pings, one report per error, nothing when switched off`);
