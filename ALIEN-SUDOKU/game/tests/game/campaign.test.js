import { describe, it, expect } from 'vitest';
import { statSync, existsSync } from 'node:fs';
import { SECTORS, CHAPTERS, chapterSectors, chapterMaxStars, MAX_STARS, TOTAL_LEVELS, levelKey } from '../../src/data/sectors.js';
import { CAMPAIGN, CAMPAIGN_RAMP, campaignDifficulty, campaignChapter } from '../../src/engine/pool.js';
import { THEMES } from '../../src/data/themes.js';
import { SYMBOL_SETS } from '../../src/data/glyphs/index.js';
import { SECTOR_PALETTES } from '../../src/scene/deepfield/palettes.js';
import { makeRecipe } from '../../src/scene/deepfield/seed.js';
import { featureParams, FEATURE_KINDS } from '../../src/scene/deepfield/features.js';

const LABEL = { easy: 'Easy', medium: 'Medium', hard: 'Hard', alien: 'Alien', ultra: 'ULTRA', quantum: 'Quantum' };

describe('campaign sectors and chapters', () => {
  it('two chapters of six sectors, in the order of the story', () => {
    expect(SECTORS.map((s) => s.name)).toEqual([
      'Lunar Outpost', 'Ring Belt', 'Pink Nebula', 'Emerald Pillars', 'Spiral Arm', 'Cluster Core',
      'Frost Comet Field', 'Ember Moon', 'Tidal Ocean World', 'Storm Giant', 'Crystal Asteroid Belt', 'The Dark Gate',
    ]);
    SECTORS.forEach((s, i) => expect(s.id).toBe(i));
    expect(CHAPTERS.map((c) => c.count)).toEqual(CAMPAIGN.chapters);
    expect(SECTORS.length).toBe(CAMPAIGN.sectors);
    expect(CAMPAIGN_RAMP.length).toBe(SECTORS.length);
    for (const c of CHAPTERS) {
      expect(chapterSectors(c.id).map((s) => s.chapter)).toEqual(Array(6).fill(c.id));
      expect(chapterMaxStars(c.id)).toBe(162);
    }
    for (const s of SECTORS) expect(campaignChapter(s.id)).toBe(s.chapter);
    expect(TOTAL_LEVELS).toBe(108);
    expect(MAX_STARS).toBe(324);
    // Saves key levels by 'sector-level': chapter 2 never collides with chapter 1.
    expect(levelKey(6, 0)).toBe('6-0');
  });

  it('each sector shows the difficulty range it really has', () => {
    for (const s of SECTORS) {
      const first = LABEL[campaignDifficulty(s.id, 0)], last = LABEL[campaignDifficulty(s.id, 8)];
      expect(s.range, s.name).toBe(first === last ? first : `${first} → ${last}`);
    }
  });

  it('chapter 2 sectors use existing lineups, a backdrop of their own and a sky palette', () => {
    const bgs = new Set();
    for (const s of SECTORS) {
      expect(THEMES[s.symbolSet], s.name).toBeTruthy();
      expect(SYMBOL_SETS[s.symbolSet], s.name).toBeTruthy();
      expect(s.blurb.length).toBeGreaterThan(40);
      bgs.add(s.bg);
    }
    expect(bgs.size).toBe(SECTORS.length);
    expect(SECTOR_PALETTES.length).toBe(SECTORS.length);
    expect(new Set(SECTOR_PALETTES.map((p) => p.id)).size).toBe(SECTORS.length);
    for (const s of SECTORS) expect(makeRecipe('x', { sector: s.id }).sector).toBe(s.id);
    // Only chapter 1 unlocks lineups; nothing in chapter 2 changes the Settings lineup rules.
    for (const s of chapterSectors(1)) { expect(s.unlocksSet).toBeUndefined(); expect(s.rewardSet).toBeUndefined(); }
  });

  it('every backdrop exists in all five cuts, each under 300 KB', () => {
    for (const s of SECTORS) {
      const base = s.bg.replace(/\.webp$/, '');
      for (const cut of ['', '.sd', '.tall', '.tall-sd', '.card']) {
        const file = new URL(`../../public/${base}${cut}.webp`, import.meta.url);
        expect(existsSync(file), `${base}${cut}.webp`).toBe(true);
        expect(statSync(file).size, `${base}${cut}.webp`).toBeLessThan(300 * 1024);
      }
    }
  });
});

describe('chapter 2 backdrop set pieces', () => {
  const casts = {
    comets: { kind: 'comets', comets: [{ x: 0.36, y: 0.24, r: 0.0065, angle: 28, len: 0.7 }] },
    ember: { kind: 'ember', moon: { x: 0.66, y: 0.56, r: 0.4 }, moonlet: { x: 0.2, y: 0.3, r: 0.06 } },
    ocean: { kind: 'ocean', planet: { x: 0.42, top: 0.56, r: 0.85 }, moons: [{ x: 0.78, y: 0.22, r: 0.09 }] },
    storm: { kind: 'storm', planet: { x: 0.5, top: 0.12, r: 1.6 }, eye: { x: 0.58, y: 0.6, r: 0.42 }, bolts: [{ x: 0.3, y: 0.5, size: 0.1, angle: 80 }] },
    crystals: { kind: 'crystals', belt: { x0: 0, y0: 0.8, x1: 1, y1: 0.3, width: 0.3 }, star: { x: 0.1, y: 0.1, r: 0.05 }, count: 60, prism: { x: 0.6, y: 0.4, len: 0.4 } },
    gate: { kind: 'gate', star: { x: 0.6, xTall: 0.5, y: 0.5, r: 0.24 }, ring: { w: 0.4, wTall: 0.47, h: 0.95, open: 0.3, tilt: -0.18, height: 0.12 } },
  };

  it('every kind packs finite uniforms; no feature draws nothing', () => {
    for (const [kind, f] of Object.entries(casts)) {
      const p = featureParams(f, 2816, 1536);
      expect(p.kind, kind).toBe(FEATURE_KINDS[kind]);
      expect([...p.P, ...p.R].every(Number.isFinite), kind).toBe(true);
    }
    expect(featureParams(null, 100, 100).kind).toBe(0);
    expect(featureParams({ kind: 'nope' }, 100, 100).kind).toBe(0);
  });

  it('the belt caps its rocks at 48, smallest first, and is the same every render', () => {
    const a = featureParams(casts.crystals, 2816, 1536), b = featureParams(casts.crystals, 2816, 1536);
    expect(a.rn).toBe(48);
    expect([...a.R]).toEqual([...b.R]);
    for (let i = 1; i < a.rn; i++) expect(a.R[i * 4 + 2]).toBeGreaterThanOrEqual(a.R[(i - 1) * 4 + 2]);
  });

  it('upright cuts center the gate and keep the ring inside the picture', () => {
    const W = 1728, H = 2304;
    const { P } = featureParams(casts.gate, W, H);
    expect(P[0]).toBe(W / 2);
    expect(P[0] - P[2]).toBeGreaterThan(0);
    expect(P[0] + P[2]).toBeLessThan(W);
  });

  it('a set piece rides in the recipe, and swirl: false hides the disk', () => {
    const r = makeRecipe('plate', { sector: 9, cast: { swirl: false, feature: casts.storm } });
    expect(r.sector).toBe(9);
    expect(r.feature).toEqual(casts.storm);
    expect(r.swirl.size).toBeLessThan(0.001);
    expect(makeRecipe('plate', { sector: 9 }).feature).toBeNull();
  });
});
