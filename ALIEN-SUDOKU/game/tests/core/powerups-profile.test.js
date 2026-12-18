import { describe, it, expect, beforeEach, vi } from 'vitest';
import { createRng } from '../../src/engine/rng.js';

// A small localStorage, so a "restart" (fresh modules) reads what was saved before.
const mem = new Map();
globalThis.localStorage = {
  get length() { return mem.size; },
  key: (i) => [...mem.keys()][i] ?? null,
  getItem: (k) => (mem.has(k) ? mem.get(k) : null),
  setItem: (k, v) => { mem.set(k, String(v)); },
  removeItem: (k) => { mem.delete(k); },
  clear: () => mem.clear(),
};

// Fresh module state per test (profile + storage keep in-memory caches).
async function loadProfile({ stored, keep = false } = {}) {
  vi.resetModules();
  if (!keep) localStorage.clear();
  if (stored) localStorage.setItem('alien-sudoku:profile', JSON.stringify(stored));
  const storage = await import('../../src/core/storage.js');
  await storage.initStorage();
  const profile = await import('../../src/core/profile.js');
  const time = await import('../../src/core/time.js');
  profile.initProfile();
  return { ...profile, ...time, storage };
}

/** Read the context first, then record, then award (the order the play screen uses). */
const award = (P, r, o) => { const before = P.powerupWinContext(r); return P.awardWinPowerups(r, P.recordResult(r), before, o); };
const win = (extra = {}) => ({ mode: 'quick', difficulty: 'easy', won: true, ms: 200_000, mistakes: 0, hints: 0, revived: false, notes: 0, ...extra });

describe('power-ups in the profile', () => {
  let P;
  beforeEach(async () => { P = await loadProfile(); });

  it('the welcome gift comes once, for new players', () => {
    expect(P.powerupInventory()).toMatchObject({ probe: 0, radar: 0, shield: 0 });
    expect(P.giveWelcomeGift()).toEqual({ probe: 2, radar: 2, shield: 1, freeze: 1, warp: 1 });
    expect(P.giveWelcomeGift()).toBeNull();
    expect(P.powerupInventory()).toEqual({ probe: 2, radar: 2, shield: 1, freeze: 1, warp: 1, sweep: 0 });
    expect(P.welcomeGiftUnseen()).toBe(true);
    P.markWelcomeGiftSeen();
    expect(P.welcomeGiftUnseen()).toBe(false);
  });

  it('existing players (saves from before power-ups) load and get the gift once', async () => {
    P = await loadProfile({ stored: { version: 1, settings: { sfx: false }, campaign: { levels: { '0-0': { stars: 2, bestMs: 1 } } } } });
    expect(P.settings().sfx).toBe(false);
    expect(P.levelRecord(0, 0).stars).toBe(2);
    expect(P.powerupCount('probe')).toBe(0);
    expect(P.giveWelcomeGift()).not.toBeNull();
    expect(P.powerupCount('probe')).toBe(2);
    // It is saved: a restart doesn't give it again.
    const again = await loadProfile({ keep: true });
    expect(again.giveWelcomeGift()).toBeNull();
    expect(again.powerupCount('probe')).toBe(2);
  });

  it('spending and granting persist', async () => {
    P.grantPowerups({ sweep: 2, warp: 1 });
    expect(P.spendPowerup('sweep')).toBe(true);
    expect(P.spendPowerup('shield')).toBe(false);
    expect(P.powerupStore.count('sweep')).toBe(1);
    const again = await loadProfile({ keep: true });
    expect(again.powerupInventory()).toMatchObject({ sweep: 1, warp: 1 });
  });

  it('Reset progress clears earned power-ups but not the bought Hint Bank, and the gift stays given', async () => {
    const { hintBank, BANK_KEY } = await import('../../src/core/hint-bank.js');
    hintBank.grant({ ids: ['t1'], productId: 'hints_3', hints: 3 });
    P.giveWelcomeGift();
    P.grantPowerups({ sweep: 3 });
    await P.resetEverything();
    expect(Object.values(P.powerupInventory()).every((n) => n === 0)).toBe(true);
    expect(P.giveWelcomeGift()).toBeNull();
    expect(P.storage.load(BANK_KEY).balance).toBe(3);
  });

  it('a win brings a Salvage Crate: 1 power-up, 2 for 3 stars', () => {
    const one = win({ mistakes: 2 });
    let before = P.powerupWinContext(one);
    let items = P.awardWinPowerups(one, P.recordResult(one), before, { rng: createRng('a') });
    expect(items).toHaveLength(1);
    const clean = win();
    before = P.powerupWinContext(clean);
    items = P.awardWinPowerups(clean, P.recordResult(clean), before, { rng: createRng('b') });
    expect(items.map((x) => x.reason)).toEqual(['win', 'three-star']);
    expect(Object.values(P.powerupInventory()).reduce((a, b) => a + b, 0)).toBe(3);
    // A lost game earns nothing; a lost race counts as a plain win.
    const lost = win({ won: false });
    expect(award(P, lost)).toEqual([]);
    const race = win({ mode: 'duel' });
    expect(award(P, race, { noStars: true })).toHaveLength(1);
    const zen = win({ mode: 'zen' });
    expect(award(P, zen)).toHaveLength(1);
  });

  it('the first 3 stars on a campaign level add one more, only the first time', () => {
    const lvl = (extra) => win({ mode: 'campaign', sector: 0, level: 0, ...extra });
    const play = (r) => award(P, r, { rng: createRng(JSON.stringify(r)) }).map((x) => x.reason);
    expect(play(lvl({ mistakes: 1 }))).toEqual(['win']);
    expect(play(lvl())).toEqual(['win', 'three-star', 'first-three-star']);
    expect(play(lvl())).toEqual(['win', 'three-star']);
  });

  it('a daily streak of 3 and of 7 days brings a crate each time', () => {
    const base = P.todayStr();
    const day = (k) => P.addDays(base, k - 7);
    const reasons = [];
    for (let k = 1; k <= 7; k++) {
      vi.setSystemTime(new Date(`${day(k)}T12:00:00`));
      const r = win({ mode: 'daily', date: P.todayStr(), mistakes: 1 });
      reasons.push(award(P, r).map((x) => x.reason));
      // Replaying the same day doesn't count again.
      const again = win({ mode: 'daily', date: P.todayStr(), mistakes: 1 });
      expect(award(P, again)).toHaveLength(1);
    }
    vi.useRealTimers();
    expect(reasons.map((r) => r.includes('streak'))).toEqual([false, false, true, false, false, false, true]);
  });
});
