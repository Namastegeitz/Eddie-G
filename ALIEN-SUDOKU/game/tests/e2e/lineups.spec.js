/* The lineups above Alien (Void Sovereigns, The Entangled) draw on a real board in their own
   theme, and their board effects stay still for Reduce motion. The difficulties may not be in
   the menus yet, so the lineup is forced through the saved settings, as tools/preview/lineups.mjs does. */
import { test, expect } from '@playwright/test';

for (const key of ['sovereigns', 'entangled']) {
  test(`${key}: a real board in its own theme, still under Reduce motion`, async ({ browser }) => {
    test.skip(test.info().project.name !== 'phone', 'runs once, in the phone project');
    const ctx = await browser.newContext({ viewport: { width: 412, height: 915 }, reducedMotion: 'reduce' });
    const page = await ctx.newPage();
    const errors = [];
    page.on('pageerror', (e) => errors.push(e.message));
    page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
    await page.addInitScript((k) => localStorage.setItem('alien-sudoku:profile', JSON.stringify({
      settings: { seenTutorial: true, difficultyAliens: false, symbolSet: k }, unlockedSets: [k],
    })), key);
    await page.goto('/#e2e');
    await page.locator('.menu-quick').click();
    await page.locator('.diff-option.diff-alien').click();
    await expect(page.locator('.screen-play')).toBeVisible();
    await expect(page.locator('html')).toHaveAttribute('data-theme', key);

    const i = await page.evaluate(() => window.__alienSession.board.findIndex((v) => v !== 0));
    await expect(page.locator(`.cell[data-i="${i}"] use`)).toHaveAttribute('href', new RegExp(`^#gl-${key}-[1-9]$`));
    // Every glyph of the lineup is in the sprite and actually paints something.
    const boxes = await page.evaluate((k) => {
      const NS = 'http://www.w3.org/2000/svg';
      const svg = document.createElementNS(NS, 'svg');
      svg.setAttribute('viewBox', '0 0 64 64');
      svg.style.cssText = 'position:fixed;left:0;top:0;width:64px;height:64px';
      document.body.append(svg);
      const areas = Array.from({ length: 9 }, (_, n) => {
        const use = document.createElementNS(NS, 'use');
        use.setAttribute('href', `#gl-${k}-${n + 1}`);
        svg.append(use);
        const b = use.getBBox();
        use.remove();
        return b.width * b.height;
      });
      svg.remove();
      return areas;
    }, key);
    for (const area of boxes) expect(area).toBeGreaterThan(400);

    const anim = await page.evaluate(() => {
      const wrap = document.querySelector('.board-wrap');
      return [getComputedStyle(wrap, '::before').animationName, getComputedStyle(wrap, '::after').animationName];
    });
    expect(anim).toEqual(['none', 'none']);
    expect(errors).toEqual([]);
    await ctx.close();
  });
}
