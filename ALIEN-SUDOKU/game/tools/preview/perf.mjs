/* Frame cost of the Deep Field in the real app: node tools/preview/perf.mjs [query] [WxH] [chromium flags: gpu|plain] */
import { chromium } from 'playwright';
const [query = '', vp = '412x915', flags = 'plain'] = process.argv.slice(2);
const [w, h] = vp.split('x').map(Number);
const args = flags === 'gpu' ? ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] : [];
const browser = await chromium.launch({ executablePath: process.env.PW_CHROMIUM || undefined, args });
const page = await browser.newPage({ viewport: { width: w, height: h } });
const logs = [];
page.on('console', (m) => logs.push(`${m.type()}: ${m.text()}`));
await page.addInitScript(() => localStorage.setItem('alien-sudoku:profile', JSON.stringify({ settings: { seenTutorial: true } })));
await page.goto(`http://127.0.0.1:5179/${query}#e2e`);
await page.waitForFunction(() => window.__alienCosmos?.state().atlasReady, null, { timeout: 30000 });
const r = await page.evaluate(async () => {
  const df = window.__alienCosmos;
  const times = [];
  for (let i = 0; i < 20; i++) { const a = performance.now(); df.step(1 / 60); times.push(performance.now() - a); }
  times.sort((a, b) => a - b);
  const f0 = df.state().frames;
  await new Promise((res) => setTimeout(res, 3000));
  return { median: times[10].toFixed(1), max: times[19].toFixed(1), fps: ((df.state().frames - f0) / 3).toFixed(1), state: df.state() };
});
console.log(JSON.stringify(r));
console.log(logs.filter((l) => !l.startsWith('debug')).slice(0, 8).join('\n'));
await browser.close();
