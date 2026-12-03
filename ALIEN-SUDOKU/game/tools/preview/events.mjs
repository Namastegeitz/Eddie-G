/* Force every scene event and screenshot it: node tools/preview/events.mjs <out.png> <WxH@dpr> "<query>" */
import { chromium } from 'playwright';
const [out, vp = '412x915@2', query = 'preset=full&seed=preview-2'] = process.argv.slice(2);
const [, w, h, d] = /^(\d+)x(\d+)(?:@([\d.]+))?$/.exec(vp);
const browser = await chromium.launch({ executablePath: process.env.PW_CHROMIUM || undefined, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const page = await browser.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: +(d || 1) });
page.on('pageerror', (e) => console.log(`pageerror: ${e.message}`));
await page.goto(`http://127.0.0.1:5179/tools/preview/deepfield.html?still=1&${query}`);
await page.waitForFunction(() => window.__df && window.__df.state().atlasReady, null, { timeout: 30000 });
const ev = await page.evaluate(() => {
  const df = window.__df;
  df.step(1);
  for (const k of ['peek', 'ship', 'constellation']) df.force(k);
  df.step(0.2);
  df.step(2.4);
  df.force('shoot');
  df.step(0.35);
  return df.events();
});
console.log(JSON.stringify(ev));
await page.screenshot({ path: out });
await browser.close();
