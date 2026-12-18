/* Alien holidays (data/holidays.js): the menu banner, the holiday Daily, "Play the event",
   keeping a crew with 3 event wins, picking a kept crew in Settings, and the Remote Config
   switch. The clock is fixed inside Frostlight Festival (Dec 15 – 30) and the event is also
   forced with ?holiday=frostlight (the #e2e test hook). */
import { test, expect } from '@playwright/test';

const DAY = new Date('2026-12-24T12:00:00'); // a Thursday: the Daily is Hard
const errorsOf = (page) => {
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  return errors;
};

async function open(page, { profile = {}, query = '?holiday=frostlight', date = DAY } = {}) {
  await page.clock.setFixedTime(date);
  await page.addInitScript((p) => {
    if (!localStorage.getItem('alien-sudoku:profile')) localStorage.setItem('alien-sudoku:profile', JSON.stringify(p));
  }, { ...profile, settings: { seenTutorial: true, seenHintTip: true, ...(profile.settings || {}) } });
  await page.goto(`/${query}#e2e`);
  await expect(page.locator('.screen-menu')).toBeVisible();
}

/** Glyph set (lineup key) drawn in the first given cell. */
async function boardLineup(page) {
  const i = await page.evaluate(() => window.__alienSession.board.findIndex((v) => v !== 0));
  const href = await page.locator(`.cell[data-i="${i}"] use`).getAttribute('href');
  return /^#gl-([a-z]+)-/.exec(href)[1];
}

async function solve(page) {
  const { board, solution } = await page.evaluate(() => ({ board: window.__alienSession.board.slice(), solution: window.__alienSession.solution.slice() }));
  for (let i = 0; i < 81; i++) {
    if (board[i]) continue;
    await page.locator(`.cell[data-i="${i}"]`).dispatchEvent('pointerdown');
    await page.locator(`.glyph-btn[data-v="${solution[i]}"]`).click();
  }
  await expect(page.locator('.win-modal')).toBeVisible({ timeout: 5000 });
}

const stored = (page, key) => page.evaluate((k) => JSON.parse(localStorage.getItem(`alien-sudoku:${k}`) || 'null'), key);

test('banner on the menu, and the Daily plays the same puzzle in the holiday look', async ({ page }) => {
  const errors = errorsOf(page);
  await open(page);
  const banner = page.locator('.holiday-banner');
  await expect(banner).toBeVisible();
  await expect(banner).toHaveAttribute('data-holiday', 'frostlight');
  await expect(banner.locator('.hb-name')).toHaveText('Frostlight Festival');
  await expect(banner.locator('.hb-meta')).toHaveText('7 days left · 0/3 to keep the crew');
  await expect(banner).toHaveAttribute('aria-label', 'Frostlight Festival · 7 days left · 0/3 to keep the crew');
  await expect(banner.getByRole('button', { name: 'Play the event' })).toBeVisible();
  await expect(banner.locator('.hb-glyph use')).toHaveAttribute('href', /^#gl-frostlight-/);
  // The home sky is the holiday's (living cosmos), with its star-snow.
  await expect.poll(() => page.evaluate(() => window.__alienCosmos?.recipe?.()?.holiday ?? null)).toBe('frostlight');
  expect(await page.evaluate(() => window.__alienCosmos.recipe().snow)).toBe(true);

  await page.locator('.menu-daily').click();
  await expect(page.locator('.screen-daily')).toBeVisible();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'frostlight');
  await expect.poll(() => page.evaluate(() => window.__alienCosmos.recipe().holiday)).toBe('frostlight');
  await expect(page.locator('.daily-holiday')).toHaveText("Frostlight Festival: today's signal arrives with the Frostlings.");
  await page.getByRole('button', { name: "Play today's signal" }).click();
  await expect(page.locator('.screen-play')).toBeVisible();
  expect(await boardLineup(page)).toBe('frostlight');
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'frostlight');
  await expect(page.locator('.screen-play .eyebrow').first()).toHaveText('Daily Transmission');
  const daily = await page.evaluate(() => ({ id: window.__alienSession.puzzleId, date: window.__alienSession.date, holiday: window.__alienSession.holiday, difficulty: window.__alienSession.difficulty }));
  expect(daily).toMatchObject({ date: '2026-12-24', holiday: 'frostlight', difficulty: 'hard' });

  // Same day with the holidays switch off: the same puzzle, the everyday look.
  await page.evaluate(() => localStorage.removeItem('alien-sudoku:saved-game'));
  await page.goto('/?holiday=frostlight&rc=holidays_enabled:false#e2e');
  await expect(page.locator('.screen-menu')).toBeVisible();
  await expect(page.locator('.holiday-banner')).toHaveCount(0);
  await page.locator('.menu-daily').click();
  await expect(page.locator('html')).not.toHaveAttribute('data-theme', 'frostlight');
  await expect(page.locator('.daily-holiday')).toHaveCount(0);
  await page.getByRole('button', { name: "Play today's signal" }).click();
  await expect(page.locator('.screen-play')).toBeVisible();
  expect(await page.evaluate(() => window.__alienSession.puzzleId)).toBe(daily.id);
  expect(await boardLineup(page)).toBe('hostile');
  await expect(page.locator('.screen-play .eyebrow').first()).toHaveText('Daily Transmission');
  expect(errors).toEqual([]);
});

test('the banner fits a 360x640 phone without pushing the main buttons down', async ({ browser }) => {
  test.skip(test.info().project.name !== 'desktop', 'runs once, in the desktop project');
  const boxes = async (query, date) => {
    const ctx = await browser.newContext({ viewport: { width: 360, height: 640 }, isMobile: true, hasTouch: true });
    const page = await ctx.newPage();
    await open(page, { query, date });
    const out = await page.evaluate(() => Object.fromEntries(['.holiday-banner', '.menu-campaign', '.menu-daily', '.menu-quick', '.hb-play', '.hb-name', '.hb-meta'].map((s) => {
      const e = document.querySelector(s);
      if (!e) return [s, null];
      const r = e.getBoundingClientRect();
      return [s, { top: r.top, bottom: r.bottom, left: r.left, right: r.right, clipped: e.scrollWidth > e.clientWidth + 1 }];
    })));
    await ctx.close();
    return out;
  };
  const plain = await boxes('', new Date('2026-11-14T12:00:00'));
  const event = await boxes('?holiday=frostlight', DAY);
  expect(plain['.holiday-banner']).toBe(null);
  for (const s of ['.menu-campaign', '.menu-daily', '.menu-quick']) {
    expect(event[s].bottom).toBeLessThanOrEqual(640);
    expect(event[s].top).toBeLessThanOrEqual(plain[s].top + 1);
  }
  expect(event['.holiday-banner'].right).toBeLessThanOrEqual(360);
  expect(event['.hb-play'].right).toBeLessThanOrEqual(event['.holiday-banner'].right);
  expect(event['.hb-name'].clipped).toBe(false);
});

test('"Play the event": Quick Play at the last difficulty in the holiday crew, kept through a resume', async ({ page }) => {
  const errors = errorsOf(page);
  await open(page, { profile: { settings: { quickDifficulty: 'hard' } } });
  await page.locator('.holiday-banner').getByRole('button', { name: 'Play the event' }).click();
  await expect(page.locator('.screen-play')).toBeVisible();
  expect(await page.evaluate(() => ({ mode: window.__alienSession.mode, difficulty: window.__alienSession.difficulty, holiday: window.__alienSession.holiday })))
    .toEqual({ mode: 'quick', difficulty: 'hard', holiday: 'frostlight' });
  expect(await boardLineup(page)).toBe('frostlight');
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'frostlight');
  await expect(page.locator('.screen-play .eyebrow').first()).toHaveText('Quick Play · Frostlight');

  // Place one right glyph so the game is saved, then come back to it.
  const i = await page.evaluate(() => window.__alienSession.board.findIndex((v) => v === 0));
  const v = await page.evaluate((k) => window.__alienSession.solution[k], i);
  await page.locator(`.cell[data-i="${i}"]`).dispatchEvent('pointerdown');
  await page.locator(`.glyph-btn[data-v="${v}"]`).click();
  await page.locator('.topbar .icon-btn[aria-label="Back to menu"]').click();
  await expect(page.locator('.screen-menu')).toBeVisible();
  expect((await stored(page, 'saved-game')).holiday).toBe('frostlight');
  await page.reload();
  await expect(page.locator('.screen-menu')).toBeVisible();
  await expect(page.locator('.menu-continue')).toContainText('Quick Play · Frostlight · Hard');
  await page.locator('.menu-continue').click();
  await expect(page.locator('.screen-play')).toBeVisible();
  expect(await boardLineup(page)).toBe('frostlight');
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'frostlight');
  expect(errors).toEqual([]);
});

test('3 event wins keep the crew: a note on the result card, then it can be picked in Settings', async ({ page }) => {
  test.setTimeout(150_000); // one full solve
  const errors = errorsOf(page);
  await open(page, { profile: { settings: { quickDifficulty: 'easy' }, holidays: { v: 1, kept: [], wins: { 'frostlight-2026': 2 } } } });
  await expect(page.locator('.holiday-banner .hb-meta')).toHaveText('7 days left · 2/3 to keep the crew');
  await page.locator('.holiday-banner').getByRole('button', { name: 'Play the event' }).click();
  await expect(page.locator('.screen-play')).toBeVisible();
  expect(await page.evaluate(() => window.__alienSession.difficulty)).toBe('easy');
  await solve(page);
  await expect(page.locator('.win-modal .result-holiday')).toHaveText('Crew kept: Frostlings! Pick them in Settings.');
  await expect(page.locator('.toast', { hasText: 'Holiday crew kept: Frostlings! Pick them as your lineup in Settings.' })).toBeVisible({ timeout: 5000 });
  const profile = await stored(page, 'profile');
  expect(profile.holidays).toMatchObject({ kept: ['frostlight'], wins: { 'frostlight-2026': 3 } });
  expect(profile.achievements['holiday-spirit']).toBeTruthy();
  // It counts as a Quick Play win in the stats.
  expect(profile.stats.byDiff.easy).toMatchObject({ played: 1, won: 1 });

  // "New puzzle" keeps playing the event.
  await page.getByRole('button', { name: 'New puzzle', exact: true }).click();
  await expect(page.locator('.screen-play')).toBeVisible();
  expect(await page.evaluate(() => window.__alienSession.holiday)).toBe('frostlight');
  await page.locator('.topbar .icon-btn[aria-label="Back to menu"]').click();
  await expect(page.locator('.holiday-banner .hb-meta')).toHaveText('7 days left · Crew kept');

  await page.locator('.icon-tile', { hasText: 'Settings' }).click();
  const card = (k) => page.locator(`.holiday-card[data-holiday="${k}"]`);
  await expect(page.locator('.holiday-row')).toContainText('Holiday aliens');
  await expect(card('frostlight')).not.toHaveClass(/locked/);
  await expect(card('frostlight')).toContainText('Frostlings');
  await expect(card('haunted')).toHaveClass(/locked/);
  await expect(card('haunted')).toContainText('Collect during Haunted Nebula, Oct 24 – Nov 1');
  await expect(card('newyear')).toContainText('Collect during Comet New Year, Dec 31 – Jan 3');
  await card('hearts').click();
  await expect(page.locator('.toast', { hasText: 'Sweetheart Pulsars: Collect during Pulsar Hearts, Feb 9 – 15.' })).toBeVisible();
  await expect(card('hearts')).toHaveAttribute('aria-checked', 'false');
  await card('frostlight').click();
  await expect(card('frostlight')).toHaveAttribute('aria-checked', 'true');
  expect((await stored(page, 'profile')).settings.symbolSet).toBe('frostlight');
  // Picking a regular set moves the choice off the holiday crew.
  await page.locator('.set-grid:not(.holiday-grid) .set-card').first().click();
  await expect(card('frostlight')).toHaveAttribute('aria-checked', 'false');
  await card('frostlight').click();
  await page.locator('.topbar .icon-btn[aria-label="Back"]').click();
  await expect(page.locator('.lineup-chip')).toContainText('Lineup: Frostlings');
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'frostlight');
  expect(errors).toEqual([]);
});

test('no banner when the switch is off or no event is on; kept crews stay pickable', async ({ page }) => {
  const errors = errorsOf(page);
  // Switch off, nothing kept: no banner, no Holiday aliens row.
  await open(page, { query: '?holiday=frostlight&rc=holidays_enabled:false' });
  await expect(page.locator('.holiday-banner')).toHaveCount(0);
  await page.locator('.icon-tile', { hasText: 'Settings' }).click();
  await expect(page.locator('.holiday-row')).toBeHidden();
  await page.locator('.topbar .icon-btn[aria-label="Back"]').click();

  // A crew kept in an earlier year stays usable with the switch off; locked ones are not offered.
  await page.evaluate(() => {
    const p = JSON.parse(localStorage.getItem('alien-sudoku:profile'));
    p.holidays = { v: 1, kept: ['haunted'], wins: {} };
    localStorage.setItem('alien-sudoku:profile', JSON.stringify(p));
  });
  await page.reload();
  await expect(page.locator('.screen-menu')).toBeVisible();
  await expect(page.locator('.holiday-banner')).toHaveCount(0);
  await page.locator('.icon-tile', { hasText: 'Settings' }).click();
  await expect(page.locator('.holiday-card')).toHaveCount(1);
  await page.locator('.holiday-card[data-holiday="haunted"]').click();
  await expect(page.locator('.holiday-card[data-holiday="haunted"]')).toHaveAttribute('aria-checked', 'true');

  // An ordinary day, switch on, no test hook: no event.
  await page.clock.setFixedTime(new Date('2026-11-14T12:00:00'));
  await page.goto('/#e2e');
  await expect(page.locator('.screen-menu')).toBeVisible();
  await expect(page.locator('.holiday-banner')).toHaveCount(0);
  await expect(page.locator('.lineup-chip')).toContainText('Lineup: Spooklings');
  expect(errors).toEqual([]);
});
