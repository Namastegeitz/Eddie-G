/* ULTRA and Quantum Entanglements: locked in the picker until a win one level below,
   then a real board in their own lineup, with their own stats tab and Duel buttons. */
import { test, expect } from '@playwright/test';

const errorsOf = (page) => {
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  return errors;
};

/** Open the menu with a profile that already has these wins (as an older save would). */
async function openWith(page, byDiff = {}) {
  await page.addInitScript((p) => {
    if (!localStorage.getItem('alien-sudoku:profile')) localStorage.setItem('alien-sudoku:profile', JSON.stringify(p));
  }, { settings: { seenTutorial: true, seenHintTip: true }, stats: { byDiff } });
  await page.goto('/#e2e');
  await expect(page.locator('.screen-menu')).toBeVisible();
}

test('a new player sees ULTRA and Quantum locked, and a locked row starts nothing', async ({ page }) => {
  const errors = errorsOf(page);
  await openWith(page);
  await page.locator('.menu-quick').click();
  await expect(page.locator('.diff-option')).toHaveCount(6);
  const ultra = page.locator('.diff-option.diff-ultra');
  const quantum = page.locator('.diff-option.diff-quantum');
  await expect(ultra).toHaveClass(/locked/);
  await expect(ultra).toContainText('win an Alien puzzle');
  await expect(quantum).toHaveClass(/locked/);
  await expect(quantum).toContainText('win an ULTRA puzzle');
  await expect(quantum.locator('.diff-name')).toContainText('Quantum Entanglements');
  await ultra.click({ force: true }); // aria-disabled: Playwright would wait for it to enable
  await expect(page.locator('.diff-modal')).toBeVisible();
  await expect(page.locator('.screen-play')).toHaveCount(0);
  expect(errors).toEqual([]);
});

test('an Alien win opens ULTRA: the Void Sovereigns board, chip and title', async ({ page }) => {
  const errors = errorsOf(page);
  await openWith(page, { alien: { played: 1, won: 1 } });
  await page.locator('.menu-quick').click();
  await expect(page.locator('.diff-option.diff-ultra')).not.toHaveClass(/locked/);
  await expect(page.locator('.diff-option.diff-ultra .diff-lineup')).toContainText('Void Sovereigns');
  await expect(page.locator('.diff-option.diff-quantum')).toHaveClass(/locked/);
  await page.locator('.diff-option.diff-ultra').click();
  await expect(page.locator('.screen-play')).toBeVisible();
  await expect(page.locator('.diff-chip')).toHaveText('ULTRA');
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'sovereigns');
  expect(await page.evaluate(() => window.__alienSession?.difficulty)).toBe('ultra');
  expect(errors).toEqual([]);
});

test('an ULTRA win opens Quantum Entanglements, its stats tab and both Duel buttons', async ({ page }) => {
  const errors = errorsOf(page);
  await openWith(page, { alien: { played: 2, won: 1 }, ultra: { played: 1, won: 1 } });
  await page.locator('.menu-quick').click();
  await page.locator('.diff-option.diff-quantum').click();
  await expect(page.locator('.screen-play')).toBeVisible();
  await expect(page.locator('.diff-chip')).toHaveText('Quantum');
  await expect(page.locator('.screen-play')).toContainText('Quantum Entanglements');
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'entangled');

  await page.locator('.topbar .icon-btn[aria-label="Back to menu"]').click();
  await expect(page.locator('.screen-menu')).toBeVisible();
  await page.evaluate(() => localStorage.removeItem('alien-sudoku:saved-game'));
  await page.locator('.menu-icons button', { hasText: 'Stats' }).click();
  await page.getByRole('tab', { name: 'ULTRA' }).click();
  await expect(page.locator('.stats-body')).toContainText('1');
  await expect(page.getByRole('tab', { name: 'Quantum' })).toBeVisible();

  await page.locator('.topbar .icon-btn').first().click();
  await page.locator('.menu-duel').click();
  await expect(page.locator('.duel-diff')).toHaveCount(6);
  await page.locator('.duel-diff.diff-quantum').click();
  await expect(page.locator('.duel-summary')).toContainText('a Quantum puzzle');
  expect(errors).toEqual([]);
});
