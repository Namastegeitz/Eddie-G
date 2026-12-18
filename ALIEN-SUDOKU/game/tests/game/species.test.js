import { describe, it, expect, vi } from 'vitest';
import {
  CLASSIC, SPECIES, SPECIES_WINS, SPECIES_KEYS, speciesFor, hasSpecies, isSpecies, speciesDifficulty,
  winsNeeded, isUnlockedAt, newlyUnlocked, resolveChoice, unlockProgressText, diffName,
} from '../../src/data/species.js';
import { LINEUPS, SYMBOL_SETS, SYMBOL_SET_ORDER, SPECIES_SETS, spriteMarkup } from '../../src/data/glyphs/index.js';
import { THEMES, EASY_LINEUPS, EASY_PALETTES, easyTheme, lineupFor } from '../../src/data/themes.js';
import { LOOK_SETS } from '../../src/game/rival.js';
import { CHARACTER_LINEUPS } from '../../src/scene/deepfield/seed.js';

describe('new species: the unlock rule', () => {
  it('Easy gets Bloomlings, Puff Drifters and Moonmallows, after 3, 10 and 25 wins', () => {
    expect(SPECIES).toEqual({ easy: ['bloomlings', 'puffdrifters', 'moonmallows'] });
    expect(SPECIES_WINS).toEqual([3, 10, 25]);
    expect(['bloomlings', 'puffdrifters', 'moonmallows'].map(winsNeeded)).toEqual([3, 10, 25]);
    expect(winsNeeded(CLASSIC)).toBe(0);
    expect(winsNeeded('softies')).toBe(Infinity);
  });

  it('unlocks at exactly the threshold, never before', () => {
    expect([0, 2, 3, 9, 10, 24, 25, 99].map((w) => speciesFor('easy').filter((k) => isUnlockedAt(k, w)).length))
      .toEqual([0, 0, 1, 1, 2, 2, 3, 3]);
    expect(isUnlockedAt(CLASSIC, 0)).toBe(true);
  });

  it('reports what a win newly unlocks (one step or several at once)', () => {
    expect(newlyUnlocked('easy', 2, 3)).toEqual(['bloomlings']);
    expect(newlyUnlocked('easy', 3, 4)).toEqual([]);
    expect(newlyUnlocked('easy', 9, 10)).toEqual(['puffdrifters']);
    expect(newlyUnlocked('easy', 24, 25)).toEqual(['moonmallows']);
    expect(newlyUnlocked('easy', 0, 30)).toEqual(['bloomlings', 'puffdrifters', 'moonmallows']);
    expect(newlyUnlocked('medium', 2, 3)).toEqual([]);
    expect(newlyUnlocked(undefined, 2, 3)).toEqual([]);
  });

  it('a choice only plays when it belongs to the difficulty and is unlocked; anything else is classic', () => {
    expect(resolveChoice('easy', 'bloomlings', 3)).toBe('bloomlings');
    expect(resolveChoice('easy', 'bloomlings', 2)).toBe(null);
    expect(resolveChoice('easy', 'moonmallows', 24)).toBe(null);
    expect(resolveChoice('easy', 'moonmallows', 25)).toBe('moonmallows');
    expect(resolveChoice('easy', CLASSIC, 99)).toBe(null);
    expect(resolveChoice('easy', 'softies', 99)).toBe(null);
    expect(resolveChoice('medium', 'bloomlings', 99)).toBe(null);
    expect(resolveChoice('easy', undefined, 99)).toBe(null);
  });

  it('progress text counts down the wins still needed', () => {
    expect(unlockProgressText('bloomlings', 0)).toBe('Win 3 more Easy puzzles');
    expect(unlockProgressText('puffdrifters', 3)).toBe('Win 7 more Easy puzzles');
    expect(unlockProgressText('moonmallows', 24)).toBe('Win 1 more Easy puzzle');
    expect(unlockProgressText('moonmallows', 25)).toBe(null);
  });

  it('is generic over difficulties: rows only for those with new species, names for the coming ones', () => {
    expect(['easy', 'medium', 'hard', 'alien', 'ultra', 'quantum'].filter(hasSpecies)).toEqual(['easy']);
    expect(speciesFor('ultra')).toEqual([]);
    expect(speciesDifficulty('puffdrifters')).toBe('easy');
    expect(isSpecies('moonmallows')).toBe(true);
    expect(isSpecies('softies')).toBe(false);
    expect(diffName('quantum')).toBe('Quantum Entanglements');
    expect(diffName('ultra')).toBe('ULTRA');
    expect(diffName('someday')).toBe('Someday');
  });
});

describe('new species: the lineups', () => {
  const ids = (markup) => [...markup.matchAll(/\bid="([^"]+)"/g)].map((m) => m[1]);
  const refs = (markup) => [...markup.matchAll(/url\(#([^)]+)\)/g)].map((m) => m[1]);
  const PREFIX = { bloomlings: 'blm-', puffdrifters: 'pfd-', moonmallows: 'mml-' };

  it('each has 9 named aliens, 9 colors and 9 glyphs, all names unique', () => {
    const all = [];
    for (const k of SPECIES_KEYS) {
      const L = LINEUPS[k];
      expect(L.key).toBe(k);
      expect(L.names).toHaveLength(9);
      expect(L.colors).toHaveLength(9);
      expect(L.symbols).toHaveLength(9);
      for (const c of L.colors) expect(c).toMatch(/^#[0-9A-F]{6}$/i);
      all.push(...L.names);
    }
    expect(new Set(all).size).toBe(27);
    expect(LINEUPS.bloomlings.names).toContain('Toadstool Tot');
    expect(LINEUPS.puffdrifters.names).toContain('Skywhale');
    expect(LINEUPS.moonmallows.names).toContain('Cupcake Saucer');
  });

  it('keeps every id in its own prefix, and every gradient it uses exists', () => {
    for (const k of SPECIES_KEYS) {
      const L = LINEUPS[k];
      const markup = L.defs + L.symbols.join('');
      const own = ids(markup);
      expect(own.length).toBeGreaterThan(0);
      for (const id of own) expect(id.startsWith(PREFIX[k]), `${k}: ${id}`).toBe(true);
      for (const r of refs(markup)) expect(own, `${k}: url(#${r})`).toContain(r);
    }
    const sprite = spriteMarkup();
    for (const k of SPECIES_KEYS) for (let i = 1; i <= 9; i++) expect(sprite).toContain(`id="gl-${k}-${i}"`);
    expect(new Set(ids(sprite)).size).toBe(ids(sprite).length);
    expect(sprite).not.toContain('<!--');
    expect(sprite).not.toMatch(/<\/script/i);
  });

  it('take the Easy colors like the Soft Visitors, with their own names', () => {
    expect(EASY_LINEUPS).toEqual(['softies', 'bloomlings', 'puffdrifters', 'moonmallows']);
    expect(SPECIES_SETS.map((k) => SYMBOL_SETS[k].name)).toEqual(['Bloomlings', 'Puff Drifters', 'Moonmallows']);
    for (const k of SPECIES_KEYS) {
      expect(THEMES[k]).toMatchObject({ style: 'neutral', palette: 'moonstone', rgb: EASY_PALETTES.moonstone.rgb });
      expect(THEMES[k].mood).toBeTruthy();
      expect(easyTheme('sand', k)).toMatchObject({ name: SYMBOL_SETS[k].name, palette: 'sand', light: true, rgb: EASY_PALETTES.sand.rgb });
    }
    expect(easyTheme('sand')).toMatchObject({ name: 'Soft Visitors', tagline: 'Friendly visitors · Sand' });
  });

  it('change nothing else: classic map, symbol-set count, Duel looks and the living cosmos', () => {
    expect(['easy', 'medium', 'hard', 'alien'].map((d) => lineupFor('quick', d))).toEqual(['creatures', 'cadets', 'hostile', 'gnarly']);
    expect(['easy', 'medium', 'hard', 'alien'].map((d) => lineupFor('zen', d))).toEqual(['softies', 'creatures', 'hostile', 'gnarly']);
    expect(SYMBOL_SET_ORDER).toHaveLength(10);
    for (const k of SPECIES_KEYS) {
      expect(SYMBOL_SET_ORDER).not.toContain(k);
      expect(LOOK_SETS).not.toContain(k);
      expect(CHARACTER_LINEUPS).not.toContain(k);
    }
  });
});

describe('new species: which lineup a game plays', () => {
  async function load(stored) {
    vi.resetModules();
    const storage = await import('../../src/core/storage.js');
    await storage.initStorage();
    if (stored) storage.save('profile', stored);
    const P = await import('../../src/core/profile.js');
    P.initProfile();
    const G = await import('../../src/ui/glyphs.js');
    return { P, G };
  }
  const MODES = ['quick', 'campaign', 'daily', 'zen', 'duel'];

  it('Classic by default: every mode keeps today\'s lineups', async () => {
    const { P, G } = await load({ stats: { byDiff: { easy: { won: 40, played: 40 } } } });
    expect(P.settings().lineups).toEqual({});
    expect(MODES.map((mode) => G.setKeyFor({ mode, difficulty: 'easy' }))).toEqual(['creatures', 'creatures', 'creatures', 'softies', 'softies']);
  });

  it('a picked species plays every Easy game, in every mode, and nothing else changes', async () => {
    const { P, G } = await load({ stats: { byDiff: { easy: { won: 12, played: 15 } } } });
    P.setLineupChoice('easy', 'puffdrifters');
    expect(MODES.map((mode) => G.setKeyFor({ mode, difficulty: 'easy' }))).toEqual(Array(5).fill('puffdrifters'));
    expect(G.difficultyLineup('daily', 'easy')).toBe('puffdrifters');
    expect(MODES.map((mode) => G.setKeyFor({ mode, difficulty: 'medium' }))).toEqual(['cadets', 'cadets', 'cadets', 'creatures', 'creatures']);
    // Campaign levels at Easy (the first sector's first levels) follow the pick too.
    expect(G.lineupForLevel(0, 0)).toBe('puffdrifters');
    // With difficulty aliens off, the player's own lineup plays everywhere, as before.
    P.setSetting('difficultyAliens', false);
    P.setSetting('sectorSymbols', false);
    expect(G.setKeyFor({ mode: 'quick', difficulty: 'easy' })).toBe('encounters');
  });

  it('a locked or unknown pick plays Classic', async () => {
    const { P, G } = await load({ settings: { lineups: { easy: 'moonmallows', medium: 'bloomlings' } }, stats: { byDiff: { easy: { won: 24 } } } });
    expect(G.setKeyFor({ mode: 'quick', difficulty: 'easy' })).toBe('creatures');
    expect(G.setKeyFor({ mode: 'quick', difficulty: 'medium' })).toBe('cadets');
    P.recordResult({ mode: 'quick', difficulty: 'easy', won: true, ms: 100_000, mistakes: 0, hints: 0 });
    expect(G.setKeyFor({ mode: 'quick', difficulty: 'easy' })).toBe('moonmallows');
  });
});
