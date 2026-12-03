/* Screenshot the Deep Field preview page (needs a dev server: npx vite --port 5179).
   node tools/preview/shoot.mjs <out.png> <width>x<height>[@dpr] "<query>" [seconds] */
import { chromium } from 'playwright';

const [out, vp = '412x915@2', query = 'preset=full&seed=preview-1', seconds = '6'] = process.argv.slice(2);
const [, w, h, d] = /^(\d+)x(\d+)(?:@([\d.]+))?$/.exec(vp);
const browser = await chromium.launch({ executablePath: process.env.PW_CHROMIUM || undefined, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const page = await browser.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: +(d || 1) });
const logs = [];
page.on('console', (m) => logs.push(`${m.type()}: ${m.text()}`));
page.on('pageerror', (e) => logs.push(`pageerror: ${e.message}`));
await page.goto(`http://127.0.0.1:5179/tools/preview/deepfield.html?still=1&${query}`);
await page.waitForFunction(() => window.__df && window.__df.state().atlasReady, null, { timeout: 30000 }).catch(() => logs.push('atlas not ready'));
const t0 = Date.now();
const timing = await page.evaluate(async (secs) => {
  const df = window.__df;
  const times = [];
  for (let i = 0; i < 4; i++) { const a = performance.now(); df.step(Number(secs) / 4); times.push(performance.now() - a); }
  return { times, state: df.state() };
}, seconds);
await page.screenshot({ path: out });
console.log(JSON.stringify({ ms: Date.now() - t0, ...timing }));
if (logs.length) console.log(logs.join('\n'));
await browser.close();
