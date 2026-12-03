/* Screenshot the real app with the Deep Field (needs a dev server: npx vite --port 5179).
   node tools/preview/app.mjs <outdir> <width>x<height>[@dpr] [screens...]
   screens: home, picker, daily, play, campaign, settings */
import { chromium } from 'playwright';

const [outDir, vp = '412x915@2', ...wanted] = process.argv.slice(2);
const [, w, h, d] = /^(\d+)x(\d+)(?:@([\d.]+))?$/.exec(vp);
const screens = wanted.length ? wanted : ['home', 'picker', 'play', 'daily'];
const browser = await chromium.launch({ executablePath: process.env.PW_CHROMIUM || undefined, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const page = await browser.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: +(d || 1), hasTouch: +w < 800 });
const logs = [];
page.on('console', (m) => { if (m.type() === 'error' || m.type() === 'warning') logs.push(`${m.type()}: ${m.text()}`); });
page.on('pageerror', (e) => logs.push(`pageerror: ${e.message}`));
await page.addInitScript(() => localStorage.setItem('alien-sudoku:profile', JSON.stringify({ settings: { seenTutorial: true, graphics: 'high' } })));
await page.goto('http://127.0.0.1:5179/?webgl=force#e2e');
await page.waitForSelector('.screen-menu');
const ready = () => page.waitForFunction(() => window.__alienCosmos?.state().atlasReady, null, { timeout: 30000 }).catch(() => logs.push('atlas not ready'));
const settle = async (secs = 4) => { await ready(); await page.evaluate((s) => window.__alienCosmos.step(s), secs); await page.waitForTimeout(150); };
const snap = async (name) => { await page.screenshot({ path: `${outDir}/${vp}-${name}.png` }); console.log(name, JSON.stringify(await page.evaluate(() => window.__alienCosmos?.state()))); };
for (const s of screens) {
  if (s === 'home') { await settle(); await snap('home'); }
  if (s === 'picker') { await page.locator('.menu-quick').click(); await page.waitForSelector('.diff-modal'); await settle(1); await snap('picker'); await page.keyboard.press('Escape'); await page.waitForTimeout(300); }
  if (s === 'play') { await page.locator('.menu-quick').click(); await page.locator('.diff-option').first().click(); await page.waitForSelector('.screen-play'); await page.waitForTimeout(1500); await settle(2); await snap('play'); await page.goto('http://127.0.0.1:5179/?webgl=force&r=1#e2e'); await page.waitForSelector('.screen-menu'); }
  if (s === 'daily') { await page.locator('.menu-daily').click().catch(() => {}); await page.waitForTimeout(400); await settle(2); await snap('daily'); await page.locator('.topbar .icon-btn[aria-label="Back"]').click().catch(() => {}); await page.waitForTimeout(400); }
  if (s === 'campaign') { await page.locator('.menu-campaign').click(); await page.waitForTimeout(400); await settle(2); await snap('campaign'); await page.locator('.topbar .icon-btn[aria-label="Back"]').click().catch(() => {}); await page.waitForTimeout(400); }
  if (s === 'settings') { await page.locator('.icon-tile', { hasText: 'Settings' }).click(); await page.waitForSelector('.settings'); await settle(1); await snap('settings'); await page.locator('.topbar .icon-btn[aria-label="Back"]').click(); await page.waitForTimeout(400); }
}
if (logs.length) console.log(logs.join('\n'));
await browser.close();
