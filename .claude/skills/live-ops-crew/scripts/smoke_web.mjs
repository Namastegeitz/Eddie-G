#!/usr/bin/env node
// Web smoke test for a live (or freshly deployed) game page.
// Usage: node smoke_web.mjs <url> [screenshot.png]
// Loads the page on a phone-sized screen, waits a few seconds, and fails (exit 1) on an HTTP error,
// a page error, a console error or a failed request. Prints a JSON report.
// Needs Playwright with Chromium (preinstalled in Claude cloud sessions; PW_CHROMIUM overrides the path).
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
let chromium;
try { ({ chromium } = require('playwright')); } catch { ({ chromium } = require('playwright-core')); }

const [url, shot] = process.argv.slice(2);
if (!url) {
  console.error('Usage: node smoke_web.mjs <url> [screenshot.png]');
  process.exit(2);
}

const browser = await chromium.launch(process.env.PW_CHROMIUM ? { executablePath: process.env.PW_CHROMIUM } : {});
const page = await browser.newPage({ viewport: { width: 412, height: 915 } });
const errors = [];
page.on('pageerror', (e) => errors.push(`page error: ${e.message}`));
page.on('console', (m) => { if (m.type() === 'error') errors.push(`console: ${m.text()}`); });
page.on('requestfailed', (r) => errors.push(`request failed: ${r.url()} (${r.failure()?.errorText})`));

let status = 0;
const started = Date.now();
try {
  const res = await page.goto(url, { waitUntil: 'load', timeout: 45000 });
  status = res ? res.status() : 0;
  await page.waitForTimeout(4000);
  if (shot) await page.screenshot({ path: shot });
} catch (e) {
  errors.push(`load: ${e.message}`);
}
const title = await page.title().catch(() => '');
await browser.close();

const ok = status >= 200 && status < 400 && errors.length === 0;
console.log(JSON.stringify({ url, ok, status, title, load_ms: Date.now() - started, errors }, null, 2));
process.exit(ok ? 0 : 1);
