import { describe, it, expect, vi } from 'vitest';
import { ALL_DIFFICULTIES, DIFFICULTY_LABELS, DIFFICULTY_SHORT, campaignDifficulty, getCampaignPuzzle } from '../../src/engine/pool.js';
import { DIFF_MULT } from '../../src/game/session.js';
import { TIER_SONG, songFor } from '../../src/audio/music-engine.js';
import { ACHIEVEMENTS } from '../../src/data/achievements.js';
import { lineupFor } from '../../src/data/themes.js';

// Fresh module state per test (profile + storage keep in-memory caches).
async function loadProfile(stored = null) {
  vi.resetModules();
  const storage = await import('../../src/core/storage.js');
  await storage.initStorage();
  if (stored) storage.save('profile', stored);
  const profile = await import('../../src/core/profile.js');
  profile.initProfile();
  return profile;
}

const win = (extra = {}) => ({ mode: 'quick', difficulty: 'alien', won: true, ms: 2_000_000, mistakes: 0, hints: 0, revived: false, notes: 0, ...extra });

describe('ULTRA and Quantum Entanglements in the game', () => {
  it('every screen difficulty has a name, a score multiplier, a song and a lineup', () => {
    for (const d of ALL_DIFFICULTIES) {
      expect(DIFFICULTY_LABELS[d], d).toBeTruthy();
      expect(DIFFICULTY_SHORT[d], d).toBeTruthy();
      expect(DIFF_MULT[d], d).toBeGreaterThan(0);
      expect(TIER_SONG[d], d).toBeTruthy();
      for (const mode of ['quick', 'zen', 'campaign']) expect(lineupFor(mode, d), `${mode} ${d}`).toBeTruthy();
    }
    expect(DIFFICULTY_LABELS.ultra).toBe('ULTRA');
    expect(DIFFICULTY_LABELS.quantum).toBe('Quantum Entanglements');
    expect(DIFFICULTY_SHORT.quantum).toBe('Quantum');
    // A quarter more than Alien, and two and a half times Alien (the owner's ask).
    expect(DIFF_MULT.ultra).toBe(DIFF_MULT.alien * 1.25);
    expect(DIFF_MULT.quantum).toBe(DIFF_MULT.alien * 2.5);
    expect(songFor('quick', 'ultra')).toBe('abyss');
    expect(songFor('zen', 'quantum')).toBe('theremin');
    expect(lineupFor('quick', 'ultra')).toBe('sovereigns');
    expect(lineupFor('campaign', 'quantum')).toBe('entangled');
  });

  it('ULTRA opens with an Alien win, Quantum with an ULTRA win, in any mode', async () => {
    let P = await loadProfile();
    expect(['easy', 'medium', 'hard', 'alien'].every(P.isDifficultyOpen)).toBe(true);
    expect(P.isDifficultyOpen('ultra')).toBe(false);
    expect(P.isDifficultyOpen('quantum')).toBe(false);
    P.recordResult(win({ won: false }));
    expect(P.isDifficultyOpen('ultra')).toBe(false);
    P.recordResult(win({ mode: 'zen', zen: true }));
    expect(P.isDifficultyOpen('ultra')).toBe(true);
    expect(P.isDifficultyOpen('quantum')).toBe(false);
    P.recordResult(win({ mode: 'duel', difficulty: 'ultra' }));
    expect(P.isDifficultyOpen('quantum')).toBe(true);

    // An old save (four difficulties) loads with empty ULTRA and Quantum stats, and its Alien wins count.
    P = await loadProfile({ stats: { byDiff: { alien: { won: 4, played: 6 } } } });
    expect(P.getProfile().stats.byDiff.ultra).toMatchObject({ played: 0, won: 0 });
    expect(P.getProfile().stats.byDiff.quantum).toMatchObject({ played: 0, won: 0 });
    expect(P.isDifficultyOpen('ultra')).toBe(true);
    expect(P.isDifficultyOpen('quantum')).toBe(false);
  });

  it('ULTRA and Quantum wins keep their own stats and earn their achievements', async () => {
    const P = await loadProfile();
    const r1 = P.recordResult(win({ difficulty: 'ultra' }));
    expect(P.getProfile().stats.byDiff.ultra).toMatchObject({ played: 1, won: 1, perfect: 1 });
    expect(r1.achievements.map((a) => a.id)).toEqual(expect.arrayContaining(['void-crown', 'no-help']));
    const r2 = P.recordResult(win({ difficulty: 'quantum', mistakes: 1 }));
    const ids = r2.achievements.map((a) => a.id);
    expect(ids).toContain('entangled');
    expect(ids).not.toContain('observer');
    const r3 = P.recordResult(win({ difficulty: 'quantum' }));
    expect(r3.achievements.map((a) => a.id)).toContain('observer');
    expect(ACHIEVEMENTS.filter((a) => ['void-crown', 'entangled', 'observer'].includes(a.id))).toHaveLength(3);
  });

  it('the last two campaign sectors climb Alien → ULTRA → Quantum with real puzzles of that band', () => {
    expect(Array.from({ length: 9 }, (_, l) => campaignDifficulty(10, l))).toEqual(['alien', 'alien', ...Array(7).fill('ultra')]);
    expect(Array.from({ length: 9 }, (_, l) => campaignDifficulty(11, l))).toEqual([...Array(3).fill('ultra'), ...Array(6).fill('quantum')]);
    for (const [s, l, d] of [[10, 2, 'ultra'], [11, 8, 'quantum']]) {
      const p = getCampaignPuzzle(s, l);
      expect(p.difficulty).toBe(d);
      expect(p.id.startsWith(`${d}:`)).toBe(true);
    }
  });
});
