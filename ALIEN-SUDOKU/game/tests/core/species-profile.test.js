import { describe, it, expect, vi } from 'vitest';

// Fresh module state per test (profile + storage keep in-memory caches).
async function loadProfile(stored = null) {
  vi.resetModules();
  const storage = await import('../../src/core/storage.js');
  await storage.initStorage();
  if (stored) storage.save('profile', stored);
  const profile = await import('../../src/core/profile.js');
  const events = await import('../../src/core/events.js');
  profile.initProfile();
  return { ...profile, ...events, storage };
}

const win = (extra = {}) => ({ mode: 'quick', difficulty: 'easy', won: true, ms: 200_000, mistakes: 0, hints: 0, revived: false, notes: 0, ...extra });

describe('new species in the profile', () => {
  it('counts Easy wins in every mode: Quick, Campaign and Daily from the stats, plus Zen and Duel', async () => {
    const P = await loadProfile();
    P.recordResult(win());
    P.recordResult(win({ mode: 'campaign', sector: 0, level: 0 }));
    P.recordResult(win({ mode: 'daily', date: '2026-01-05' }));
    P.recordResult(win({ mode: 'zen', zen: true }));
    P.recordResult(win({ mode: 'duel' }));
    P.recordResult(win({ won: false }));
    P.recordResult(win({ mode: 'zen', won: false }));
    P.recordResult(win({ difficulty: 'medium' }));
    expect(P.winsAt('easy')).toBe(5);
    expect(P.winsAt('medium')).toBe(1);
    expect(P.winsAt('quantum')).toBe(0);
    // Zen and Duel still stay out of the difficulty stats.
    expect(P.getProfile().stats.byDiff.easy).toMatchObject({ won: 3, played: 4, zenDuelWins: 2 });
    expect(P.getProfile().stats.totals.zenWins).toBe(1);
  });

  it('the 3rd, 10th and 25th Easy win each unlock the next species, once, with an event', async () => {
    const P = await loadProfile();
    const heard = [];
    P.on('species-unlocked', (keys) => heard.push(...keys));
    const unlockedAt = {};
    for (let n = 1; n <= 30; n++) {
      const res = P.recordResult(win({ mode: n % 3 === 0 ? 'zen' : 'quick' }));
      if (res.newSpecies.length) unlockedAt[n] = res.newSpecies;
    }
    expect(unlockedAt).toEqual({ 3: ['bloomlings'], 10: ['puffdrifters'], 25: ['moonmallows'] });
    expect(heard).toEqual(['bloomlings', 'puffdrifters', 'moonmallows']);
    // Losses and other difficulties unlock nothing.
    expect(P.recordResult(win({ difficulty: 'hard' })).newSpecies).toEqual([]);
  });

  it('the 3rd, 10th and 25th Medium win, in any mode, unlock Pixel Pests, Jelly Reef and Tinker Bots', async () => {
    const P = await loadProfile();
    const heard = [];
    P.on('species-unlocked', (keys) => heard.push(...keys));
    const modes = ['quick', 'campaign', 'daily', 'zen', 'duel'];
    const unlockedAt = {};
    for (let n = 1; n <= 30; n++) {
      const mode = modes[n % modes.length];
      const extra = mode === 'campaign' ? { sector: 1, level: 0 } : mode === 'daily' ? { date: `2026-02-${String(n).padStart(2, '0')}` } : mode === 'zen' ? { zen: true } : {};
      const res = P.recordResult(win({ difficulty: 'medium', mode, ...extra }));
      if (res.newSpecies.length) unlockedAt[n] = res.newSpecies;
      // A Medium loss in between unlocks nothing.
      P.recordResult(win({ won: false, difficulty: 'medium' }));
    }
    expect(unlockedAt).toEqual({ 3: ['pixelpests'], 10: ['jellyreef'], 25: ['tinkerbots'] });
    expect(heard).toEqual(['pixelpests', 'jellyreef', 'tinkerbots']);
    expect(P.winsAt('medium')).toBe(30);
    expect(P.winsAt('easy')).toBe(0);
  });

  it('Easy and Medium count their own wins', async () => {
    const P = await loadProfile({ stats: { byDiff: { easy: { played: 40, won: 40 }, medium: { played: 2, won: 2 } } } });
    expect(P.recordResult(win()).newSpecies).toEqual([]);
    expect(P.recordResult(win({ difficulty: 'medium', mode: 'duel' })).newSpecies).toEqual(['pixelpests']);
    P.setLineupChoice('medium', 'pixelpests');
    P.setLineupChoice('medium', 'jellyreef');
    expect(P.chosenLineup('medium')).toBe(null);
    P.setLineupChoice('medium', 'bloomlings');
    expect(P.chosenLineup('medium')).toBe(null);
    P.setLineupChoice('medium', 'pixelpests');
    expect(P.chosenLineup('medium')).toBe('pixelpests');
    expect(P.chosenLineup('easy')).toBe(null);
  });

  it('a veteran save gets its species at once, from the wins it already has', async () => {
    const P = await loadProfile({ settings: { symbolSet: 'planets' }, stats: { byDiff: { easy: { played: 14, won: 12 } } } });
    expect(P.winsAt('easy')).toBe(12);
    expect(P.settings().lineups).toEqual({});
    expect(P.chosenLineup('easy')).toBe(null);
    P.setLineupChoice('easy', 'bloomlings');
    expect(P.chosenLineup('easy')).toBe('bloomlings');
    P.setLineupChoice('easy', 'puffdrifters');
    expect(P.chosenLineup('easy')).toBe('puffdrifters');
    // Still locked (25 wins): the pick is kept but Classic plays until it unlocks.
    P.setLineupChoice('easy', 'moonmallows');
    expect(P.chosenLineup('easy')).toBe(null);
    P.setLineupChoice('easy', 'classic');
    expect(P.settings().lineups).toEqual({});
  });

  it('the pick is saved, survives a reload, and old or broken values load as Classic', async () => {
    let P = await loadProfile({ stats: { byDiff: { easy: { won: 3 } } } });
    P.setLineupChoice('easy', 'bloomlings');
    const saved = P.storage.load('profile');
    expect(saved.settings.lineups).toEqual({ easy: 'bloomlings' });
    P = await loadProfile(saved);
    expect(P.chosenLineup('easy')).toBe('bloomlings');
    P = await loadProfile({ settings: { lineups: ['bloomlings'] }, stats: { byDiff: { easy: { won: 30 } } } });
    expect(P.settings().lineups).toEqual({});
    expect(P.chosenLineup('easy')).toBe(null);
    const { DEFAULT_SETTINGS } = P;
    expect(DEFAULT_SETTINGS.lineups).toEqual({});
  });

  it('Reset clears the picks with the wins', async () => {
    const P = await loadProfile({ stats: { byDiff: { easy: { won: 10 } } } });
    P.setLineupChoice('easy', 'puffdrifters');
    await P.resetEverything();
    expect(P.winsAt('easy')).toBe(0);
    expect(P.settings().lineups).toEqual({});
    expect(P.chosenLineup('easy')).toBe(null);
  });
});
