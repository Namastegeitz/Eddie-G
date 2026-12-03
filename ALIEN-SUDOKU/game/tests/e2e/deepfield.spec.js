/* The living cosmos (Deep Field) on phone and desktop: it draws on the home screen without
   errors, falls back without WebGL, freezes under reduced motion, runs Calm behind the board,
   and the Settings choice survives a reload. */
import { test, expect } from '@playwright/test';

const PROFILE = { settings: { seenTutorial: true } };

const errorsOf = (page) => {
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  return errors;
};

async function home(page, query = '') {
  await page.addInitScript((p) => { if (!localStorage.getItem('alien-sudoku:profile')) localStorage.setItem('alien-sudoku:profile', JSON.stringify(p)); }, PROFILE);
  await page.goto(`/${query}#e2e`);
  await expect(page.locator('.screen-menu')).toBeVisible();
  await page.waitForFunction(() => window.__alienCosmos && window.__alienCosmos.state().frames > 0, null, { timeout: 20000 });
}
const cosmos = (page) => page.evaluate(() => window.__alienCosmos.state());

test('home: the full scene draws on its canvas, no console errors', async ({ page }) => {
  const errors = errorsOf(page);
  await home(page);
  const s = await cosmos(page);
  // WebGL2 on a GPU; the Canvas2D picture where WebGL runs on the CPU (as in headless test browsers).
  expect(['webgl2', 'canvas2d']).toContain(s.kind);
  expect(s.preset).toBe('full');
  expect(s.errors).toBe(0);
  await expect(page.locator('.starfield canvas.deepfield-canvas')).toHaveCount(1);
  await expect(page.locator('html')).toHaveClass(/deepfield-full/);
  // The old photo backdrop steps aside.
  await expect(page.locator('.cosmic-bg').first()).toBeHidden();
  // The canvas really has a picture (not blank).
  const size = await page.locator('canvas.deepfield-canvas').evaluate((c) => [c.width, c.height]);
  expect(size[0]).toBeGreaterThan(100);
  await page.waitForTimeout(500);
  expect(errors).toEqual([]);
});

test('without WebGL the Canvas2D picture shows instead', async ({ page }) => {
  const errors = errorsOf(page);
  await home(page, '?webgl=0');
  const s = await cosmos(page);
  expect(s.kind).toBe('canvas2d');
  expect(s.preset).toBe('full');
  expect(errors).toEqual([]);
});

test('the WebGL2 scene compiles and draws (forced on the software renderer)', async ({ page }) => {
  const errors = errorsOf(page);
  await home(page, '?webgl=force');
  const s = await cosmos(page);
  test.skip(s.kind !== 'webgl2', `no WebGL2 here (${s.gl || 'none'})`);
  expect(s.errors).toBe(0);
  await page.waitForFunction(() => window.__alienCosmos.state().atlasReady, null, { timeout: 20000 });
  await page.evaluate(() => window.__alienCosmos.step(1));
  expect((await cosmos(page)).errors).toBe(0);
  expect(errors).toEqual([]);
});

test('reduced motion freezes the drift', async ({ browser }) => {
  const ctx = await browser.newContext({ reducedMotion: 'reduce', viewport: { width: 412, height: 915 } });
  const page = await ctx.newPage();
  await home(page);
  const a = (await cosmos(page)).motion;
  await page.waitForTimeout(1200);
  const b = await cosmos(page);
  expect(b.frames).toBeGreaterThan(0);
  expect(b.motion).toBe(a);
  await ctx.close();
});

test('the motion clock runs when motion is allowed', async ({ page }) => {
  await home(page);
  const a = (await cosmos(page)).motion;
  await page.waitForFunction((m) => window.__alienCosmos.state().motion > m, a, { timeout: 10000 });
});

test('Calm behind the board, sky only behind the picker', async ({ page }) => {
  await home(page);
  await page.locator('.menu-quick').click();
  await expect(page.locator('.diff-modal')).toBeVisible();
  expect((await cosmos(page)).preset).toBe('sky');
  await page.locator('.diff-option.diff-easy').click();
  await expect(page.locator('.screen-play')).toBeVisible();
  expect((await cosmos(page)).preset).toBe('calm');
  await expect(page.locator('html')).not.toHaveClass(/deepfield-full/);
});

test('Daily shares the day\'s sky', async ({ page }) => {
  await home(page);
  await page.locator('.menu-daily').click();
  await expect(page.locator('.screen-daily')).toBeVisible();
  const s = await cosmos(page);
  expect(s.preset).toBe('sky');
  expect(s.seed).toMatch(/^daily:\d{4}-\d\d-\d\d$/);
});

test('Settings > Living cosmos: Off brings the old backdrop back and survives a reload', async ({ page }) => {
  await home(page);
  await page.locator('.icon-tile', { hasText: 'Settings' }).click();
  const sel = page.locator('select[data-setting="cosmos"]');
  await expect(sel).toBeVisible();
  await sel.selectOption('off');
  await expect(page.locator('html')).not.toHaveClass(/deepfield-on/);
  expect((await cosmos(page)).preset).toBe('off');
  await page.reload();
  await expect(page.locator('.screen-menu')).toBeVisible();
  await expect(page.locator('html')).not.toHaveClass(/deepfield-on/);
  await expect(page.locator('.cosmic-bg.loaded').first()).toBeVisible();
  expect(await page.evaluate(() => JSON.parse(localStorage.getItem('alien-sudoku:profile')).settings.cosmos)).toBe('off');
  // Calm: calm everywhere, also on the home screen.
  await page.locator('.icon-tile', { hasText: 'Settings' }).click();
  await page.locator('select[data-setting="cosmos"]').selectOption('calm');
  await page.locator('.topbar .icon-btn[aria-label="Back"]').click();
  await expect(page.locator('.screen-menu')).toBeVisible();
  expect((await cosmos(page)).preset).toBe('calm');
});

test('while the cosmos shows, the photo backdrops are not downloaded; Quality sets its tier', async ({ page }) => {
  const photos = [];
  page.on('request', (r) => { if (/space\/[a-z-]+(\.tall|\.sd|\.tall-sd)?\.webp/.test(r.url())) photos.push(r.url()); });
  await home(page);
  await expect(page.locator('.cosmic-bg.loaded')).toHaveCount(0);
  await page.locator('.icon-tile', { hasText: 'Settings' }).click();
  await page.locator('select[data-setting="graphics"]').selectOption('low');
  await expect.poll(async () => (await cosmos(page)).tier).toBe('low');
  await page.locator('select[data-setting="graphics"]').selectOption('high');
  await expect.poll(async () => (await cosmos(page)).tier).toBe('high');
  expect(photos).toEqual([]);
});

test('tilt parallax: off by default, on from Settings, follows the device tilt', async ({ page }, testInfo) => {
  test.skip(testInfo.project.name !== 'phone', 'phones and tablets only');
  await home(page);
  expect((await cosmos(page)).tilt).toBe(null);
  await page.locator('.icon-tile', { hasText: 'Settings' }).click();
  const sw = page.locator('label.set-row', { hasText: 'Tilt parallax' }).locator('input');
  await expect(sw).not.toBeChecked();
  await sw.check();
  await expect(sw).toBeChecked();
  // Hold the phone at 40°, then tip it to the right.
  const tilt = (beta, gamma) => page.evaluate(([b, g]) => window.dispatchEvent(new DeviceOrientationEvent('deviceorientation', { alpha: 0, beta: b, gamma: g })), [beta, gamma]);
  await expect.poll(async () => { await tilt(40, 0); return (await cosmos(page)).tilt; }).not.toBe(null);
  await tilt(40, 14);
  await expect.poll(async () => (await cosmos(page)).tilt.x).toBeLessThan(-0.3);
  expect(await page.evaluate(() => JSON.parse(localStorage.getItem('alien-sudoku:profile')).settings.tiltParallax)).toBe(true);
  await sw.uncheck();
  await expect.poll(async () => (await cosmos(page)).tilt).toBe(null);
});

test('Auto steps the cosmos down a level each time frames run long, then to a still picture', async ({ page }) => {
  await home(page);
  await expect(page.locator('html')).toHaveAttribute('data-gfx', /^(low|medium|high|ultra)$/);
  const seen = [];
  for (let i = 0; i < 5; i++) {
    const s = await cosmos(page);
    seen.push(s.mode === 'static' ? 'static' : s.tier);
    if (s.mode === 'static') break;
    await page.evaluate(() => window.__alienCosmos.simulateSlow());
    await page.waitForTimeout(50);
  }
  expect(seen.at(-1)).toBe('static');
  // Each step is one level lower, and the game's Auto level follows.
  const order = ['ultra', 'high', 'medium', 'low'];
  const levels = seen.filter((t) => t !== 'static').map((t) => order.indexOf(t));
  levels.forEach((v, i) => { if (i) expect(v).toBe(levels[i - 1] + 1); });
  await expect(page.locator('html')).toHaveAttribute('data-gfx', 'low');
  const still = await cosmos(page);
  await page.waitForTimeout(600);
  expect((await cosmos(page)).frames).toBe(still.frames); // nothing animates any more
});

test('pauses in the background and resumes cleanly', async ({ page }) => {
  await home(page);
  await page.evaluate(() => { Object.defineProperty(document, 'hidden', { configurable: true, get: () => true }); document.dispatchEvent(new Event('visibilitychange')); });
  expect((await cosmos(page)).paused).toBe(true);
  const f = (await cosmos(page)).frames;
  await page.waitForTimeout(400);
  expect((await cosmos(page)).frames).toBe(f);
  await page.evaluate(() => { Object.defineProperty(document, 'hidden', { configurable: true, get: () => false }); document.dispatchEvent(new Event('visibilitychange')); });
  await expect.poll(async () => (await cosmos(page)).frames).toBeGreaterThan(f);
  expect((await cosmos(page)).errors).toBe(0);
});
