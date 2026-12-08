import { test, expect } from '@playwright/test';

// Hints 1.5.0: the Hint button in every mode, the Supply Drop, the mock store (?store=mock)
// and mock rewarded ads (?ads=mock). Both mocks exist only in the web build with #e2e.

const MOCKS = '/?store=mock&ads=mock#e2e';
const PROFILE = { settings: { seenTutorial: true, seenHintTip: true } };

const errorsOf = (page) => {
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  return errors;
};

async function open(page, url = MOCKS, profile = PROFILE) {
  await page.addInitScript((p) => {
    if (!sessionStorage.getItem('seeded')) {
      localStorage.setItem('alien-sudoku:profile', JSON.stringify(p));
      sessionStorage.setItem('seeded', '1');
    }
  }, profile);
  await page.goto(url);
  await expect(page.locator('.screen-menu')).toBeVisible();
}

async function startQuick(page, diff = 'easy', mode = 'quick') {
  await page.locator(mode === 'zen' ? '.menu-zen' : '.menu-quick').click();
  await page.locator(`.diff-option.diff-${diff}`).click();
  await expect(page.locator('.screen-play')).toBeVisible();
}

const badge = (page) => page.locator('.hint-badge');
const hintBtn = (page) => page.locator('.tools .tool-hint');
const sessionVal = (page, fn) => page.evaluate(fn);

/** Tap Hint and wait until the hint has landed (the button is debounced for 0.9 s). */
async function useHint(page) {
  const before = await sessionVal(page, () => window.__alienSession.hints);
  await hintBtn(page).click();
  await expect.poll(() => sessionVal(page, () => window.__alienSession.hints)).toBe(before + 1);
  await expect(hintBtn(page)).toBeEnabled();
}

/** Fill every empty cell with the right glyph through the UI. */
async function solveAll(page) {
  const { board, solution } = await page.evaluate(() => ({ board: window.__alienSession.board.slice(), solution: window.__alienSession.solution.slice() }));
  for (let i = 0; i < 81; i++) {
    if (board[i]) continue;
    await page.locator(`.cell[data-i="${i}"]`).dispatchEvent('pointerdown');
    await page.locator(`.glyph-btn[data-v="${solution[i]}"]`).click();
  }
}

test('the Hint button sits in the same toolbar spot in every mode, with the right badge', async ({ page }) => {
  const errors = errorsOf(page);
  await open(page);
  const check = async (expected) => {
    await expect(page.locator('.tools > :nth-child(4) .tool-hint')).toBeVisible();
    await expect(badge(page)).toHaveText(expected);
    await page.locator('.topbar .icon-btn[aria-label="Back to menu"]').click();
    await expect(page.locator('.screen-menu')).toBeVisible();
  };
  await startQuick(page, 'easy');
  await check('3');
  await startQuick(page, 'medium', 'zen');
  await check('∞');
  await page.locator('.menu-daily').click();
  await page.locator('.daily-card .btn-primary').click();
  await expect(page.locator('.screen-play')).toBeVisible();
  await check('3');
  await page.locator('.menu-campaign').click();
  await page.locator('.sector-card').first().click();
  await page.locator('.level-node').first().click();
  await expect(page.locator('.screen-play')).toBeVisible();
  await check('3');
  await page.locator('.menu-duel').click();
  await page.locator('.duel-start').click();
  await expect(page.locator('.screen-play .rival')).toBeVisible();
  await check('3');
  expect(errors).toEqual([]);
});

test('hints count down free → shop; the shop pauses the timer; the free claim is used at once', async ({ page }) => {
  const errors = errorsOf(page);
  await open(page);
  await startQuick(page, 'easy');
  for (const left of ['2', '1', '0']) {
    await useHint(page);
    await expect(badge(page)).toHaveText(left);
  }
  await expect(page.locator('.status-line')).not.toHaveText('');
  // Out of hints: Hint opens the Supply Drop.
  await hintBtn(page).click();
  await expect(page.locator('.supply-drop')).toBeVisible();
  await expect(page.locator('.sd-row')).toHaveCount(5);
  const t0 = await sessionVal(page, () => window.__alienSession.elapsedMs);
  await page.waitForTimeout(1200);
  expect(await sessionVal(page, () => window.__alienSession.elapsedMs)).toBe(t0);
  // Claim: the sheet closes and the hint is used right away.
  await page.getByRole('button', { name: 'Claim 1 free hint' }).click();
  await expect(page.locator('.supply-drop')).toHaveCount(0);
  await expect.poll(() => sessionVal(page, () => window.__alienSession.hints)).toBe(4);
  await expect(badge(page)).toHaveText('0');
  // The claim is once per game.
  await page.locator('.hint-plus').click();
  await expect(page.locator('.sd-free button')).toHaveText('Claimed');
  await expect(page.locator('.sd-free button')).toBeDisabled();
  await page.locator('.supply-drop .modal-x').click();
  // The timer runs again.
  const t1 = await sessionVal(page, () => window.__alienSession.elapsedMs);
  await expect.poll(() => sessionVal(page, () => window.__alienSession.elapsedMs), { timeout: 4000 }).toBeGreaterThan(t1);
  expect(errors).toEqual([]);
});

test('each pack adds the right amount to the Hint Bank, and the bank is spent after free hints', async ({ page }) => {
  const errors = errorsOf(page);
  await open(page);
  await startQuick(page, 'easy');
  await page.locator('.hint-plus').click();
  await expect(page.locator('.sd-hints_3 button')).toHaveText('$1.99');
  await expect(page.locator('.sd-hints_10')).toContainText('Best value');
  await page.getByRole('button', { name: 'Buy 3 hints for $1.99' }).click();
  await expect(page.locator('.sd-bank b')).toHaveText('3');
  await page.getByRole('button', { name: 'Buy 5 hints for $2.99' }).click();
  await expect(page.locator('.sd-bank b')).toHaveText('8');
  await page.getByRole('button', { name: 'Buy 10 hints for $4.99' }).click();
  await expect(page.locator('.sd-bank b')).toHaveText('18');
  await expect(badge(page)).toHaveText('21');
  // The store reported each purchase twice (mock listener): still 18.
  await page.waitForTimeout(300);
  await expect(page.locator('.sd-bank b')).toHaveText('18');
  await page.locator('.supply-drop .modal-x').click();
  for (let k = 0; k < 4; k++) await useHint(page);
  expect(await sessionVal(page, () => window.__alienHints.state)).toMatchObject({ freeUsed: 3, bankUsed: 1 });
  await expect(badge(page)).toHaveText('17');
  // Bought hints carry to the next puzzle.
  await page.locator('.topbar .icon-btn[aria-label="Back to menu"]').click();
  await page.locator('.menu-quick').click();
  await page.locator('.diff-option.diff-medium').click();
  await page.getByRole('button', { name: 'Start new' }).click();
  await expect(badge(page)).toHaveText('20');
  expect(errors).toEqual([]);
});

test('pending, cancelled and offline purchases', async ({ page }) => {
  const errors = errorsOf(page);
  await open(page);
  await startQuick(page, 'easy');
  await page.locator('.hint-plus').click();
  await page.evaluate(() => { window.__alienMockStore.next = 'cancel'; });
  await page.getByRole('button', { name: 'Buy 5 hints for $2.99' }).click();
  await expect(page.locator('.toast').last()).toContainText('Purchase cancelled');
  await page.evaluate(() => { window.__alienMockStore.next = 'offline'; });
  await page.getByRole('button', { name: 'Buy 5 hints for $2.99' }).click();
  await expect(page.locator('.toast').last()).toContainText("Couldn't reach the store");
  await expect(page.locator('.sd-bank b')).toHaveText('0');
  // Pending: nothing yet, "Payment pending" on the row.
  await page.evaluate(() => { window.__alienMockStore.next = 'pending'; });
  await page.getByRole('button', { name: 'Buy 5 hints for $2.99' }).click();
  await expect(page.locator('.sd-hints_5')).toContainText('Payment pending');
  await expect(page.locator('.sd-bank b')).toHaveText('0');
  await page.locator('.supply-drop .modal-x').click();
  // Later launch: the payment cleared while the game was closed; the start-up check grants it once.
  await page.evaluate(() => window.__alienMockStore.completePending({ closed: true }));
  await page.reload();
  await expect(page.locator('.toast').filter({ hasText: 'arrived in the Hint Bank' })).toBeVisible();
  await page.locator('.menu-continue').click();
  await expect(badge(page)).toHaveText('8');
  await page.reload();
  await page.locator('.menu-continue').click();
  await expect(badge(page)).toHaveText('8');
  expect(await page.evaluate(() => JSON.parse(localStorage.getItem('alien-sudoku:hint-bank')).pending)).toEqual([]);
  // Pending that clears while playing: granted on the store's update, announced on the play screen.
  await page.locator('.hint-plus').click();
  await page.evaluate(() => { window.__alienMockStore.next = 'pending'; });
  await page.getByRole('button', { name: 'Buy 3 hints for $1.99' }).click();
  await expect(page.locator('.sd-hints_3')).toContainText('Payment pending');
  await page.evaluate(() => window.__alienMockStore.completePending());
  await expect(page.locator('.sd-bank b')).toHaveText('8');
  await expect(page.locator('.sd-hints_3')).not.toContainText('Payment pending');
  await expect(page.locator('.toast').filter({ hasText: 'Your 3 hints have arrived' })).toBeVisible();
  expect(errors).toEqual([]);
});

test('watch an ad: +1 hint after the message; closed early grants nothing; the count goes down', async ({ page }) => {
  const errors = errorsOf(page);
  await open(page);
  await startQuick(page, 'easy');
  await page.locator('.hint-plus').click();
  await expect(page.locator('.sd-ad')).toContainText('10 of 10 ads left this game');
  await page.locator('.sd-ad button').click();
  await expect(page.locator('.sd-confirm')).toContainText('Watch a short ad to get 1 hint.');
  const t0 = await sessionVal(page, () => window.__alienSession.elapsedMs);
  await page.getByRole('button', { name: 'Play the ad' }).click();
  await expect(page.locator('.mock-ad')).toBeVisible();
  await expect(page.locator('.mock-ad')).toHaveCount(0);
  await expect(badge(page)).toHaveText('4');
  await expect(page.locator('.sd-ad')).toContainText('9 of 10 ads left this game');
  expect(await sessionVal(page, () => window.__alienSession.elapsedMs)).toBe(t0); // timer held during sheet + ad
  // Closed early.
  await page.evaluate(() => { window.__alienMockAd = { mode: 'early' }; });
  await page.locator('.sd-ad button').click();
  await page.getByRole('button', { name: 'Play the ad' }).click();
  await expect(page.locator('.toast').last()).toContainText('Watch to the end to earn the hint.');
  await expect(badge(page)).toHaveText('4');
  await expect(page.locator('.sd-ad')).toContainText('9 of 10 ads left this game');
  // A reward event that fires twice still gives one hint.
  await page.evaluate(() => { window.__alienMockAd = { mode: 'complete', doubleReward: true }; });
  await page.locator('.sd-ad button').click();
  await page.getByRole('button', { name: 'Play the ad' }).click();
  await expect(page.locator('.sd-ad')).toContainText('8 of 10 ads left this game');
  await expect(badge(page)).toHaveText('5');
  // Load failure.
  await page.evaluate(() => { window.__alienMockAd = { load: 'fail', mode: 'fail' }; });
  await page.locator('.sd-ad button').click();
  await page.getByRole('button', { name: 'Play the ad' }).click();
  await expect(page.locator('.sd-ad')).toContainText('No ads right now, try again soon.');
  await expect(page.locator('.sd-ad button')).toBeDisabled();
  // Ad hints are spent after free hints, and end with the game.
  await page.locator('.supply-drop .modal-x').click();
  for (let k = 0; k < 4; k++) await useHint(page);
  expect(await sessionVal(page, () => window.__alienHints.state)).toMatchObject({ freeUsed: 3, adHints: 1, adsWatched: 2 });
  expect(await page.evaluate(() => window.__alienEvents.map((e) => e.name))).toEqual(expect.arrayContaining(['shop_opened', 'ad_hint_earned', 'ad_closed_early', 'hint_used']));
  expect(errors).toEqual([]);
});

test('quitting and resuming keeps the counters; replaying a Daily keeps that day\'s counters', async ({ page }) => {
  await page.clock.setFixedTime(new Date('2026-11-18T12:00:00'));
  await open(page);
  await startQuick(page, 'easy');
  await useHint(page);
  await useHint(page);
  await page.locator('.topbar .icon-btn[aria-label="Back to menu"]').click();
  await page.reload();
  await page.locator('.menu-continue').click();
  await expect(badge(page)).toHaveText('1');
  await page.locator('.topbar .icon-btn[aria-label="Back to menu"]').click();
  // Daily, Monday: two hints, then another day, then Monday again.
  await page.locator('.menu-daily').click();
  await page.getByRole('button', { name: /Monday, November 16/ }).click();
  await page.getByRole('button', { name: 'Start new' }).click();
  await expect(badge(page)).toHaveText('3');
  await useHint(page);
  await useHint(page);
  await page.locator('.topbar .icon-btn[aria-label="Back to menu"]').click();
  await page.locator('.menu-daily').click();
  await page.getByRole('button', { name: /Tuesday, November 17/ }).click();
  await page.getByRole('button', { name: 'Start new' }).click();
  await expect(badge(page)).toHaveText('3');
  await useHint(page);
  await page.locator('.topbar .icon-btn[aria-label="Back to menu"]').click();
  await page.locator('.menu-daily').click();
  await page.getByRole('button', { name: /Monday, November 16/ }).click();
  await page.getByRole('button', { name: 'Start new' }).click();
  await expect(page.locator('.screen-play')).toBeVisible();
  expect(await sessionVal(page, () => window.__alienSession.hints)).toBe(0); // a new attempt…
  await expect(badge(page)).toHaveText('1');                                 // …with the day's counters
});

test('a hint fixes the Star Cadets (Earth) board with its own glyphs; results show the hint icon', async ({ page }) => {
  const errors = errorsOf(page);
  await page.clock.setFixedTime(new Date('2026-11-18T12:00:00'));
  await open(page);
  await page.locator('.menu-daily').click();
  await page.getByRole('button', { name: /Tuesday, November 17/ }).click();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'cadets');
  await useHint(page);
  const i = await sessionVal(page, () => window.__alienSession.hinted.indexOf(true));
  await expect(page.locator(`.cell[data-i="${i}"]`)).toHaveClass(/hinted/);
  await expect(page.locator(`.cell[data-i="${i}"] use`)).toHaveAttribute('href', /^#gl-cadets-/);
  await solveAll(page);
  await expect(page.locator('.win-modal .result-hints')).toContainText('1');
  await expect(page.locator('.win-modal .result-hints .hint-ico')).toBeVisible();
  const rec = await page.evaluate(() => JSON.parse(localStorage.getItem('alien-sudoku:profile')).daily.completed['2026-11-17']);
  expect(rec.hints).toBe(1);
  expect(errors).toEqual([]);
});

test('web build without a store: no packs, no ads; free hints and the free claim stay', async ({ page }) => {
  const errors = errorsOf(page);
  await open(page, '/#e2e');
  await startQuick(page, 'easy');
  await page.locator('.hint-plus').click();
  await expect(page.locator('.sd-free')).toBeVisible();
  await expect(page.locator('.sd-pack')).toHaveCount(0);
  await expect(page.locator('.sd-ad')).toHaveCount(0);
  await expect(page.locator('.sd-bank')).toContainText('Hint Bank: 0');
  await page.locator('.supply-drop .modal-x').click();
  expect(errors).toEqual([]);
});

test('a double tap on Hint spends one hint', async ({ page, isMobile }) => {
  await open(page);
  await startQuick(page, 'easy');
  if (isMobile) { await hintBtn(page).tap(); await hintBtn(page).tap({ force: true }).catch(() => {}); }
  else await hintBtn(page).dblclick();
  await page.waitForTimeout(1200);
  expect(await sessionVal(page, () => window.__alienSession.hints)).toBe(1);
  await expect(badge(page)).toHaveText('2');
});
