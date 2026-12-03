/* Frame times per Deep Field tier (dev server on :5179):
   node tools/preview/tiers.mjs [WxH] [preset]
   Live animation for 4 s per tier and renderer; prints drawn fps and main-thread ms per frame.
   On a machine without a GPU (SwiftShader) these numbers are CPU-bound and much slower than
   a phone's GPU: use them to compare tiers, not to promise frame rates. */
import { chromium } from 'playwright';
const [vp = '412x915', preset = 'full'] = process.argv.slice(2);
const [w, h] = vp.split('x').map(Number);
const browser = await chromium.launch({ executablePath: process.env.PW_CHROMIUM || undefined, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const rows = [];
for (const gl of ['1', '0']) {
  for (const tier of ['low', 'medium', 'high', 'ultra']) {
    const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 2 });
    await page.goto(`http://127.0.0.1:5179/tools/preview/deepfield.html?preset=${preset}&seed=bench&tier=${tier}&gl=${gl}`);
    await page.waitForFunction(() => window.__df && window.__df.state().atlasReady, null, { timeout: 60000 });
    const r = await page.evaluate(async () => {
      const df = window.__df;
      await new Promise((res) => setTimeout(res, 800));
      const work = [];
      for (let i = 0; i < 30; i++) { const a = performance.now(); df.step(1 / 60); work.push(performance.now() - a); }
      work.sort((a, b) => a - b);
      const f0 = df.state().frames, t0 = performance.now();
      await new Promise((res) => setTimeout(res, 4000));
      const fps = ((df.state().frames - f0) * 1000) / (performance.now() - t0);
      return { kind: df.state().kind, fps: +fps.toFixed(1), workMs: +work[15].toFixed(2), frameMs: +(1000 / Math.max(fps, 0.1)).toFixed(1) };
    });
    rows.push({ tier, ...r });
    await page.close();
  }
}
await browser.close();
console.table(rows);
