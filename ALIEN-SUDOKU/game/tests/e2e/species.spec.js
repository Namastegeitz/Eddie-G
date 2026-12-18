/* New species: the Settings picker (which aliens play at each difficulty), locked
   lineups with their progress, and the note when a win unlocks one. */
import { test, expect } from '@playwright/test';

const errorsOf = (page) => {
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  return errors;
};

/** Start with a profile that already has some Easy wins (as an older save would). */
async function openWithEasyWins(page, won) {
  await page.addInitScript((p) => {
    if (!localStorage.getItem('alien-sudoku:profile')) localStorage.setItem('alien-sudoku:profile', JSON.stringify(p));
  }, { settings: { seenTutorial: true, seenHintTip: true }, stats: { byDiff: { easy: { played: won, won } } } });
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

const card = (page, name) => page.locator('.species-row[data-difficulty="easy"] .species-card', { hasText: name });

test('species picker: Classic by default, locked ones show their progress, a pick plays every Easy mode', async ({ page }) => {
  const errors = errorsOf(page);
  await openWithEasyWins(page, 4);
  await page.locator('.icon-tile', { hasText: 'Settings' }).click();
  // Easy and Medium have new species so far: a row each, Classic plus three (Medium: species-medium.spec.js).
  await expect(page.locator('.species-row')).toHaveCount(2);
  await expect(page.locator('.species-row[data-difficulty="easy"] .species-name')).toHaveText(['Classic', 'Bloomlings', 'Puff Drifters', 'Moonmallows']);
  await expect(page.locator('.species-row[data-difficulty="easy"]')).toContainText('you have 4');
  await expect(card(page, 'Classic')).toHaveAttribute('aria-checked', 'true');
  await expect(card(page, 'Bloomlings')).not.toHaveClass(/locked/);
  await expect(card(page, 'Puff Drifters')).toHaveClass(/locked/);
  await expect(card(page, 'Puff Drifters')).toContainText('Win 6 more Easy puzzles');
  await expect(card(page, 'Moonmallows')).toContainText('Win 21 more Easy puzzles');
  // A locked one says what it needs and changes nothing.
  await card(page, 'Puff Drifters').click();
  await expect(page.locator('.toast', { hasText: 'Win 6 more Easy puzzles to unlock the Puff Drifters.' })).toBeVisible();
  await expect(card(page, 'Classic')).toHaveAttribute('aria-checked', 'true');
  await card(page, 'Bloomlings').click();
  await expect(card(page, 'Bloomlings')).toHaveAttribute('aria-checked', 'true');
  await expect(card(page, 'Classic')).toHaveAttribute('aria-checked', 'false');
  await page.locator('.topbar .icon-btn[aria-label="Back"]').click();

  // Quick Play Easy: the Bloomlings, in the Easy colors.
  await page.locator('.menu-quick').click();
  await expect(page.locator('.diff-option.diff-easy .diff-lineup')).toContainText('Bloomlings');
  await expect(page.locator('.diff-option.diff-medium .diff-lineup')).toContainText('Star Cadets');
  await page.locator('.diff-option.diff-easy').click();
  await expect(page.locator('.screen-play')).toBeVisible();
  expect(await boardLineup(page)).toBe('bloomlings');
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'bloomlings');
  await expect(page.locator('html')).toHaveAttribute('data-style', 'neutral');
  expect(await page.evaluate(() => getComputedStyle(document.documentElement).getPropertyValue('--c1-rgb').trim())).toBe('125, 211, 196');
  await backToMenu(page);
  // Zen Easy too; Medium keeps its own aliens.
  await start(page, '.menu-zen', 'easy');
  expect(await boardLineup(page)).toBe('bloomlings');
  await backToMenu(page);
  await start(page, '.menu-quick', 'medium');
  expect(await boardLineup(page)).toBe('cadets');
  await backToMenu(page);

  // The pick is saved.
  await page.reload();
  await expect(page.locator('.screen-menu')).toBeVisible();
  await page.locator('.icon-tile', { hasText: 'Settings' }).click();
  await expect(card(page, 'Bloomlings')).toHaveAttribute('aria-checked', 'true');
  // Back to Classic: today's Easy aliens again.
  await card(page, 'Classic').click();
  await page.locator('.topbar .icon-btn[aria-label="Back"]').click();
  await start(page, '.menu-quick', 'easy');
  expect(await boardLineup(page)).toBe('creatures');
  expect(errors).toEqual([]);
});

test('species unlock: the third Easy win unlocks the Bloomlings, with a note on the result card', async ({ page }) => {
  test.setTimeout(120_000); // one full solve
  const errors = errorsOf(page);
  await openWithEasyWins(page, 2);
  await start(page, '.menu-quick', 'easy');
  const { board, solution } = await page.evaluate(() => ({ board: window.__alienSession.board.slice(), solution: window.__alienSession.solution.slice() }));
  for (let i = 0; i < 81; i++) {
    if (board[i]) continue;
    await page.locator(`.cell[data-i="${i}"]`).dispatchEvent('pointerdown');
    await page.locator(`.glyph-btn[data-v="${solution[i]}"]`).click();
  }
  await expect(page.locator('.win-modal')).toBeVisible({ timeout: 5000 });
  await expect(page.locator('.toast', { hasText: 'New species unlocked: Bloomlings! Pick them for Easy in Settings.' })).toBeVisible({ timeout: 5000 });
  await expect(page.locator('.toast .toast-glyph use')).toHaveAttribute('href', '#gl-bloomlings-1');
  await page.getByRole('button', { name: 'Menu', exact: true }).click();
  await page.locator('.icon-tile', { hasText: 'Settings' }).click();
  await expect(card(page, 'Bloomlings')).not.toHaveClass(/locked/);
  await expect(card(page, 'Puff Drifters')).toContainText('Win 7 more Easy puzzles');
  expect(errors).toEqual([]);
});
