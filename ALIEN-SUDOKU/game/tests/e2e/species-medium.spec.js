/* New species, wave 2: the Medium row in Settings (Pixel Pests, Jelly Reef, Tinker Bots),
   locked ones counting Medium wins, a pick playing every Medium puzzle in its own theme,
   and the note when the third Medium win unlocks the first one. */
import { test, expect } from '@playwright/test';

const errorsOf = (page) => {
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  return errors;
};

/** Start with a profile that already has some Medium wins (as an older save would). */
async function openWithMediumWins(page, won) {
  await page.addInitScript((p) => {
    if (!localStorage.getItem('alien-sudoku:profile')) localStorage.setItem('alien-sudoku:profile', JSON.stringify(p));
  }, { settings: { seenTutorial: true, seenHintTip: true }, stats: { byDiff: { medium: { played: won, won } } } });
  await page.goto('/#e2e');
  await expect(page.locator('.screen-menu')).toBeVisible();
}

async function start(page, menuBtn, diff) {
  await page.locator(menuBtn).click();
  await page.locator(`.diff-option.diff-${diff}`).click();
  await expect(page.locator('.screen-play')).toBeVisible();
}

async function backToMenu(page) {
  await page.locator('.topbar .icon-btn[aria-label="Back to menu"]').click();
  await expect(page.locator('.screen-menu')).toBeVisible();
  await page.evaluate(() => localStorage.removeItem('alien-sudoku:saved-game'));
}

/** Glyph set (lineup key) drawn in the first given cell. */
async function boardLineup(page) {
  const i = await page.evaluate(() => window.__alienSession.board.findIndex((v) => v !== 0));
  const href = await page.locator(`.cell[data-i="${i}"] use`).getAttribute('href');
  return /^#gl-([a-z]+)-/.exec(href)[1];
}

const row = (page, d) => page.locator(`.species-row[data-difficulty="${d}"]`);
const card = (page, name, d = 'medium') => row(page, d).locator('.species-card', { hasText: name });

async function openSettings(page) {
  await page.locator('.icon-tile', { hasText: 'Settings' }).click();
  await expect(row(page, 'medium')).toBeVisible();
}
async function leaveSettings(page) {
  await page.locator('.topbar .icon-btn[aria-label="Back"]').click();
  await expect(page.locator('.screen-menu')).toBeVisible();
}

test('Medium species: a row of their own, locked ones count Medium wins, a pick plays every Medium mode in its own theme', async ({ page }) => {
  test.setTimeout(150_000);
  const errors = errorsOf(page);
  await openWithMediumWins(page, 11);
  await openSettings(page);
  await expect(page.locator('.species-row')).toHaveCount(2);
  expect(await page.locator('.species-row').evaluateAll((rows) => rows.map((r) => r.dataset.difficulty))).toEqual(['easy', 'medium']);
  await expect(row(page, 'medium').locator('.species-name')).toHaveText(['Classic', 'Pixel Pests', 'Jelly Reef', 'Tinker Bots']);
  await expect(row(page, 'medium')).toContainText('Medium aliens');
  await expect(row(page, 'medium')).toContainText('Your pick plays every Medium puzzle, in every mode. New species join after 3, 10 and 25 Medium wins (you have 11).');
  // Classic Medium names both lineups it plays today.
  await expect(card(page, 'Classic')).toContainText('Star Cadets · Zen & Duel: Alien Creatures');
  await expect(card(page, 'Classic')).toHaveAttribute('aria-checked', 'true');
  await expect(card(page, 'Pixel Pests')).toContainText('Bugs, glitches and cartridges');
  await expect(card(page, 'Jelly Reef')).not.toHaveClass(/locked/);
  await expect(card(page, 'Tinker Bots')).toHaveClass(/locked/);
  await expect(card(page, 'Tinker Bots')).toContainText('Win 14 more Medium puzzles');
  await expect(card(page, 'Tinker Bots')).toHaveAttribute('aria-label', 'Tinker Bots, locked: Win 14 more Medium puzzles');
  // Medium wins don't count for Easy.
  await expect(card(page, 'Bloomlings', 'easy')).toContainText('Win 3 more Easy puzzles');
  // A locked one says what it needs and changes nothing.
  await card(page, 'Tinker Bots').click();
  await expect(page.locator('.toast', { hasText: 'Win 14 more Medium puzzles to unlock the Tinker Bots.' })).toBeVisible();
  await expect(card(page, 'Classic')).toHaveAttribute('aria-checked', 'true');
  await card(page, 'Jelly Reef').click();
  await expect(card(page, 'Jelly Reef')).toHaveAttribute('aria-checked', 'true');
  await expect(card(page, 'Classic')).toHaveAttribute('aria-checked', 'false');
  await expect(card(page, 'Classic', 'easy')).toHaveAttribute('aria-checked', 'true');
  await leaveSettings(page);

  // Quick Play Medium: the Jelly Reef, in its own theme; Easy keeps its aliens.
  await page.locator('.menu-quick').click();
  await expect(page.locator('.diff-option.diff-medium .diff-lineup')).toHaveText('Jelly Reef · Jellies, shells and stingers');
  await expect(page.locator('.diff-option.diff-easy .diff-lineup')).toContainText('Alien Creatures');
  await page.locator('.diff-option.diff-medium').click();
  await expect(page.locator('.screen-play')).toBeVisible();
  expect(await boardLineup(page)).toBe('jellyreef');
  await expect(page.locator('.glyph-btn use[href^="#gl-jellyreef-"]')).toHaveCount(9);
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'jellyreef');
  await expect(page.locator('html')).toHaveAttribute('data-style', 'reef');
  expect(await page.evaluate(() => getComputedStyle(document.documentElement).getPropertyValue('--c1-rgb').trim())).toBe('64, 236, 214');
  // Every alien of the lineup paints in the tray.
  for (let v = 1; v <= 9; v++) {
    const box = await page.locator(`.glyph-btn[data-v="${v}"] svg`).boundingBox();
    expect(box && box.width > 10 && box.height > 10, `glyph ${v}`).toBe(true);
  }
  await backToMenu(page);
  // Zen Medium too (Classic there would be the Alien Creatures); Easy stays Classic.
  await start(page, '.menu-zen', 'medium');
  expect(await boardLineup(page)).toBe('jellyreef');
  await backToMenu(page);
  await start(page, '.menu-quick', 'easy');
  expect(await boardLineup(page)).toBe('creatures');
  await backToMenu(page);

  // Pixel Pests: its own arcade theme.
  await openSettings(page);
  await card(page, 'Pixel Pests').click();
  await expect(card(page, 'Pixel Pests')).toHaveAttribute('aria-checked', 'true');
  await leaveSettings(page);
  await start(page, '.menu-quick', 'medium');
  expect(await boardLineup(page)).toBe('pixelpests');
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'pixelpests');
  await expect(page.locator('html')).toHaveAttribute('data-style', 'pixel');
  await backToMenu(page);

  // The pick is saved; back to Classic gives today's Medium aliens in every mode.
  await page.reload();
  await expect(page.locator('.screen-menu')).toBeVisible();
  await openSettings(page);
  await expect(card(page, 'Pixel Pests')).toHaveAttribute('aria-checked', 'true');
  await card(page, 'Classic').click();
  await leaveSettings(page);
  await start(page, '.menu-quick', 'medium');
  expect(await boardLineup(page)).toBe('cadets');
  await backToMenu(page);
  await start(page, '.menu-zen', 'medium');
  expect(await boardLineup(page)).toBe('creatures');
  expect(errors).toEqual([]);
});

test('Medium species unlock: the third Medium win unlocks the Pixel Pests, with a note on the result card', async ({ page }) => {
  test.setTimeout(150_000); // one full solve
  const errors = errorsOf(page);
  await openWithMediumWins(page, 2);
  await start(page, '.menu-quick', 'medium');
  const { board, solution } = await page.evaluate(() => ({ board: window.__alienSession.board.slice(), solution: window.__alienSession.solution.slice() }));
  for (let i = 0; i < 81; i++) {
    if (board[i]) continue;
    await page.locator(`.cell[data-i="${i}"]`).dispatchEvent('pointerdown');
    await page.locator(`.glyph-btn[data-v="${solution[i]}"]`).click();
  }
  await expect(page.locator('.win-modal')).toBeVisible({ timeout: 5000 });
  await expect(page.locator('.toast', { hasText: 'New species unlocked: Pixel Pests! Pick them for Medium in Settings.' })).toBeVisible({ timeout: 5000 });
  await expect(page.locator('.toast .toast-glyph use')).toHaveAttribute('href', '#gl-pixelpests-1');
  await page.getByRole('button', { name: 'Menu', exact: true }).click();
  await openSettings(page);
  await expect(card(page, 'Pixel Pests')).not.toHaveClass(/locked/);
  await expect(card(page, 'Jelly Reef')).toContainText('Win 7 more Medium puzzles');
  await expect(card(page, 'Bloomlings', 'easy')).toHaveClass(/locked/);
  expect(errors).toEqual([]);
});

for (const [key, style] of [['pixelpests', 'pixel'], ['jellyreef', 'reef'], ['tinkerbots', 'clockwork']]) {
  test(`${key}: a real Medium board in its own theme, every alien paints, still under Reduce motion`, async ({ browser }) => {
    test.skip(test.info().project.name !== 'phone', 'runs once, in the phone project');
    const ctx = await browser.newContext({ viewport: { width: 412, height: 915 }, reducedMotion: 'reduce' });
    const page = await ctx.newPage();
    const errors = errorsOf(page);
    await page.addInitScript((k) => localStorage.setItem('alien-sudoku:profile', JSON.stringify({
      settings: { seenTutorial: true, seenHintTip: true, lineups: { medium: k } }, stats: { byDiff: { medium: { played: 25, won: 25 } } },
    })), key);
    await page.goto('/#e2e');
    await start(page, '.menu-quick', 'medium');
    await expect(page.locator('html')).toHaveAttribute('data-theme', key);
    await expect(page.locator('html')).toHaveAttribute('data-style', style);
    expect(await boardLineup(page)).toBe(key);
    // Every glyph of the lineup is in the sprite and actually paints something.
    const areas = await page.evaluate((k) => {
      const NS = 'http://www.w3.org/2000/svg';
      const svg = document.createElementNS(NS, 'svg');
      svg.setAttribute('viewBox', '0 0 64 64');
      svg.style.cssText = 'position:fixed;left:0;top:0;width:64px;height:64px';
      document.body.append(svg);
      const out = Array.from({ length: 9 }, (_, n) => {
        const use = document.createElementNS(NS, 'use');
        use.setAttribute('href', `#gl-${k}-${n + 1}`);
        svg.append(use);
        const b = use.getBBox();
        use.remove();
        return b.width * b.height;
      });
      svg.remove();
      return out;
    }, key);
    for (const area of areas) expect(area).toBeGreaterThan(400);
    // Board effects (bubbles, the turning gear, light rays) hold still.
    const anim = await page.evaluate(() => {
      const wrap = document.querySelector('.board-wrap');
      const sky = document.querySelector('.starfield');
      return [getComputedStyle(wrap, '::before').animationName, getComputedStyle(wrap, '::after').animationName,
        sky ? getComputedStyle(sky, '::after').animationName : 'none'];
    });
    expect(anim).toEqual(['none', 'none', 'none']);
    expect(errors).toEqual([]);
    await ctx.close();
  });
}
