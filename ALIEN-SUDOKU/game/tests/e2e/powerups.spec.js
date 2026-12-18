import { test, expect } from '@playwright/test';

// Power-ups: earned tech (game/powerups.js). The tray, aiming Probe Scan and Glyph Radar,
// Force Shield, the welcome gift and the Salvage Crate after a win.

const OWNED = { probe: 2, radar: 2, shield: 1, freeze: 1, warp: 1, sweep: 1 };
const PROFILE = { settings: { seenTutorial: true, seenHintTip: true }, powerups: { inv: OWNED, welcomeGiven: true, welcomeSeen: true } };

const errorsOf = (page) => {
  const errors = [];
  page.on('pageerror', (e) => errors.push(e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  return errors;
};

async function open(page, profile = PROFILE) {
  await page.addInitScript((p) => {
    if (!sessionStorage.getItem('seeded')) {
      localStorage.setItem('alien-sudoku:profile', JSON.stringify(p));
      sessionStorage.setItem('seeded', '1');
    }
  }, profile);
  await page.goto('/#e2e');
  await expect(page.locator('.screen-menu')).toBeVisible();
}

async function startQuick(page, diff = 'easy') {
  await page.locator('.menu-quick').click();
  await page.locator(`.diff-option.diff-${diff}`).click();
  await expect(page.locator('.screen-play')).toBeVisible();
}

const owned = (page) => page.evaluate(() => JSON.parse(localStorage.getItem('alien-sudoku:profile')).powerups.inv);
const tray = (page) => page.locator('.pu-tray');
const row = (page, id) => page.locator(`.pu-row[data-pu="${id}"]`);

async function pick(page, id) {
  await page.locator('.tool-power').click();
  await expect(tray(page)).toBeVisible();
  await row(page, id).locator('.pu-use').click();
  await expect(tray(page)).toHaveCount(0);
}

async function solveAll(page) {
  const { board, solution } = await page.evaluate(() => ({ board: window.__alienSession.board.slice(), solution: window.__alienSession.solution.slice() }));
  for (let i = 0; i < 81; i++) {
    if (board[i]) continue;
    await page.locator(`.cell[data-i="${i}"]`).dispatchEvent('pointerdown');
    await page.locator(`.glyph-btn[data-v="${solution[i]}"]`).click();
  }
}

test('power-ups: the tray, Probe Scan, Glyph Radar and Force Shield on a real puzzle', async ({ page }) => {
  const errors = errorsOf(page);
  await open(page);
  await startQuick(page, 'medium');
  // The Power button sits right after Hint, with the number owned.
  await expect(page.locator('.tools > :nth-child(5).tool-power')).toBeVisible();
  await expect(page.locator('.pu-badge')).toHaveText('8');

  // The tray: six kinds, owned counts, one line each, the limit for this puzzle.
  await page.locator('.tool-power').click();
  await expect(tray(page)).toBeVisible();
  await expect(page.locator('.pu-row')).toHaveCount(6);
  await expect(row(page, 'probe')).toContainText('Probe Scan');
  await expect(row(page, 'probe').locator('.pu-count')).toHaveText('×2');
  await expect(page.locator('.pu-meter')).toContainText('3 of 3 left');
  // The timer waits while the tray is open.
  const t0 = await page.evaluate(() => window.__alienSession.elapsedMs);
  await page.waitForTimeout(800);
  expect(await page.evaluate(() => window.__alienSession.elapsedMs)).toBe(t0);
  await page.locator('.pu-tray .modal-x').click();

  // Probe Scan: aim, cancel (nothing used), aim again, tap a box.
  await pick(page, 'probe');
  await expect(page.locator('.pu-aim')).toBeVisible();
  await page.locator('.pu-aim-cancel').click();
  await expect(page.locator('.pu-aim')).toBeHidden();
  expect((await owned(page)).probe).toBe(2);
  await pick(page, 'probe');
  const target = await page.evaluate(() => {
    const s = window.__alienSession;
    for (let b = 0; b < 9; b++) {
      const r0 = Math.floor(b / 3) * 3, c0 = (b % 3) * 3;
      const cells = [0, 1, 2, 9, 10, 11, 18, 19, 20].map((k) => (r0 * 9 + c0) + k).filter((c) => !s.board[c]);
      if (cells.length >= 2) return { b, cell: cells[0], cells };
    }
    return null;
  });
  await page.locator(`.cell[data-i="${target.cell}"]`).dispatchEvent('pointerdown');
  await expect(page.locator('.pu-aim')).toBeHidden();
  await expect(page.locator('.status-line')).toContainText('Probe Scan');
  const notes = await page.evaluate((cells) => cells.map((i) => ({ notes: window.__alienSession.notes[i], answer: window.__alienSession.solution[i] })), target.cells);
  for (const n of notes) {
    expect(n.notes).toBeGreaterThan(0);
    expect(n.notes & (1 << (n.answer - 1))).toBeTruthy(); // never leaves out the true glyph
  }
  await expect(page.locator(`.cell[data-i="${target.cell}"] .notes-grid`)).toBeVisible();
  expect((await owned(page)).probe).toBe(1);

  // Glyph Radar: pick a glyph; its possible cells light up until the next move.
  await pick(page, 'radar');
  await expect(page.locator('.palette.pu-aim-radar')).toBeVisible();
  const v = await page.evaluate(() => { const s = window.__alienSession; return [1, 2, 3, 4, 5, 6, 7, 8, 9].find((g) => s.remaining(g) > 0); });
  await page.locator(`.glyph-btn[data-v="${v}"]`).click();
  const lit = await page.evaluate(() => window.__alienSession.radarCells().length);
  expect(lit).toBeGreaterThan(0);
  await expect(page.locator('.cell.radar')).toHaveCount(lit);
  await expect(page.locator('.status-line')).toContainText('Glyph Radar');

  // Force Shield: armed, then a wrong glyph bounces off without costing a try.
  await pick(page, 'shield');
  await expect(page.locator('.pu-shield-ind')).toBeVisible();
  await expect(page.locator('.cell.radar')).toHaveCount(lit); // arming is not a move
  const { i, wrong } = await page.evaluate(() => {
    const s = window.__alienSession;
    const k = s.board.findIndex((x) => !x);
    return { i: k, wrong: (s.solution[k] % 9) + 1 };
  });
  await page.locator(`.cell[data-i="${i}"]`).dispatchEvent('pointerdown');
  await page.locator(`.glyph-btn[data-v="${wrong}"]`).click();
  await expect(page.locator('.status-line')).toContainText('bounced off');
  expect(await page.evaluate(() => window.__alienSession.mistakes)).toBe(0);
  await expect(page.locator('.pu-shield-ind')).toBeHidden();
  await expect(page.locator('.cell.radar')).toHaveCount(0); // the move ended the radar

  // Three used: the limit for this puzzle.
  await page.locator('.tool-power').click();
  await expect(page.locator('.pu-meter')).toContainText('All 3 used');
  await expect(page.locator('.pu-use:not([disabled])')).toHaveCount(0);
  await page.locator('.pu-tray .modal-x').click();
  // The next wrong glyph costs a try again.
  await page.locator(`.glyph-btn[data-v="${wrong}"]`).click();
  expect(await page.evaluate(() => window.__alienSession.mistakes)).toBe(1);
  expect(await owned(page)).toEqual({ ...OWNED, probe: 1, radar: 1, shield: 0 });
  expect(errors).toEqual([]);
});

test('power-ups: a 3-star win opens a Salvage Crate with 2 power-ups', async ({ page }) => {
  test.setTimeout(120_000);
  const errors = errorsOf(page);
  await open(page);
  await startQuick(page, 'easy');
  const before = Object.values(await owned(page)).reduce((a, b) => a + b, 0);
  await solveAll(page);
  await expect(page.locator('.win-modal')).toBeVisible();
  const crate = page.locator('.win-modal .crate-reveal');
  await expect(crate).toBeVisible();
  await expect(crate).toContainText('Salvage Crate');
  await expect(crate.locator('.crate-item')).toHaveCount(2);
  await expect(crate).toContainText('3-star bonus');
  const after = Object.values(await owned(page)).reduce((a, b) => a + b, 0);
  expect(after).toBe(before + 2);
  expect(errors).toEqual([]);
});

test('power-ups: the welcome gift arrives once, an armed shield survives a resume, Esc cancels aiming', async ({ page, isMobile }) => {
  const errors = errorsOf(page);
  await open(page, { settings: { seenTutorial: true, seenHintTip: true } });
  await startQuick(page, 'easy');
  await page.locator('.tool-power').click();
  await expect(page.locator('.pu-welcome')).toContainText('Welcome gift');
  await expect(row(page, 'probe').locator('.pu-count')).toHaveText('×2');
  await expect(row(page, 'shield').locator('.pu-count')).toHaveText('×1');
  await expect(row(page, 'sweep')).toHaveClass(/pu-none/);
  await expect(row(page, 'sweep').locator('.pu-use')).toBeDisabled();
  await row(page, 'shield').locator('.pu-use').click();
  await expect(page.locator('.pu-shield-ind')).toBeVisible();
  // Leave and continue: still armed, and the gift isn't given again.
  await page.locator('.topbar .icon-btn[aria-label="Back to menu"]').click();
  await page.locator('.menu-continue').click();
  await expect(page.locator('.screen-play')).toBeVisible();
  await expect(page.locator('.pu-shield-ind')).toBeVisible();
  expect(await page.evaluate(() => window.__alienSession.pu.shield)).toBe(true);
  await page.locator('.tool-power').click();
  await expect(page.locator('.pu-welcome')).toHaveCount(0);
  await expect(row(page, 'shield').locator('.pu-use')).toHaveText('Armed');
  if (!isMobile) {
    // Keyboard: the tray opens focused on a usable power-up; Esc backs out of aiming.
    await expect(row(page, 'probe').locator('.pu-use')).toBeFocused();
    await page.keyboard.press('Enter');
    await expect(page.locator('.pu-aim')).toBeVisible();
    await page.keyboard.press('Escape');
    await expect(page.locator('.pu-aim')).toBeHidden();
    await expect(page.locator('.status-line')).toContainText('Nothing was used');
    await expect(page.locator('.modal-overlay')).toHaveCount(0);
    expect((await owned(page)).probe).toBe(2);
  } else {
    await page.locator('.pu-tray .modal-x').click();
  }
  expect(errors).toEqual([]);
});
