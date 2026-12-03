import { describe, it, expect } from 'vitest';
import { makeRecipe, createSequencer, dateKey, cargoPool, refKey } from '../../src/scene/deepfield/seed.js';
import { createAvgWatch, stepDown, dprFor, DF_TIERS, TIER_ORDER, PRESETS } from '../../src/scene/deepfield/tiers.js';
import { layout, skyWedge } from '../../src/scene/deepfield/layout.js';

describe('Deep Field seeds', () => {
  it('the same daily seed gives the same sky, another day another sky', () => {
    const day = `daily:${dateKey(new Date(2026, 11, 3))}`;
    expect(day).toBe('daily:2026-12-03');
    const a = makeRecipe(day);
    const b = makeRecipe(day);
    expect(JSON.stringify(a)).toBe(JSON.stringify(b));
    const next = makeRecipe('daily:2026-12-04');
    expect(next.beamKey).not.toBe(a.beamKey);
    expect(JSON.stringify(next.nebula)).not.toBe(JSON.stringify(a.nebula));
  });

  it('a sector or a tint is kept in the recipe', () => {
    for (let s = 0; s < 6; s++) expect(makeRecipe('x', { sector: s }).sector).toBe(s);
    const tinted = makeRecipe('x', { tint: ['255, 40, 60', '120, 0, 20'] });
    expect(tinted.tint).toEqual(['255, 40, 60', '120, 0, 20']);
    expect(tinted.nebula.ha).not.toEqual(makeRecipe('x').nebula.ha);
  });

  it('the beam carries 8-14 different sprites and a real 3x3 box (all nine glyphs)', () => {
    for (let i = 0; i < 30; i++) {
      const r = makeRecipe(`t${i}`);
      expect(r.cargo.length).toBeGreaterThanOrEqual(8);
      expect(r.cargo.length).toBeLessThanOrEqual(14);
      expect(new Set(r.cargo.map(refKey)).size).toBe(r.cargo.length);
      expect([...r.grid.digits].sort().join('')).toBe('123456789');
      expect(r.grid.cells[4].n).toBe(r.grid.digits[4]);
    }
    // Characters turn up more often than runes and planets.
    const pool = cargoPool();
    expect(pool.filter((p) => p.set === 'creatures').length).toBeGreaterThan(pool.filter((p) => p.set === 'planets').length);
  });

  it('never shows the same beam set twice in a row, also across launches', () => {
    let stored = null;
    // A "random" source stuck on one value would give the same seed every visit.
    const seq = createSequencer({ random: () => 0.42, recall: () => stored, remember: (k) => { stored = k; } });
    let prev = null;
    for (let i = 0; i < 12; i++) {
      const r = seq.next();
      expect(r.beamKey).not.toBe(prev);
      prev = r.beamKey;
    }
    // A new launch remembers the last set.
    const again = createSequencer({ random: () => 0.42, recall: () => stored, remember: (k) => { stored = k; } });
    expect(again.next().beamKey).not.toBe(prev);
  });
});

describe('Deep Field tiers', () => {
  it('steps down one tier when the 120-frame average passes 20 ms', () => {
    const watch = createAvgWatch();
    let fired = false;
    for (let i = 0; i < 119; i++) fired = watch(24) || fired;
    expect(fired).toBe(false);
    expect(watch(24)).toBe(true);
    // A smooth run does not.
    const ok = createAvgWatch();
    let any = false;
    for (let i = 0; i < 600; i++) any = ok(16.7) || any;
    expect(any).toBe(false);
  });

  it('ignores pauses and tab switches', () => {
    const watch = createAvgWatch();
    let fired = false;
    for (let i = 0; i < 240; i++) fired = watch(i % 2 ? 16 : 900) || fired;
    expect(fired).toBe(false);
  });

  it('goes High -> Medium -> Low -> still picture, only on Auto', () => {
    expect(stepDown('ultra', true)).toBe('high');
    expect(stepDown('high', true)).toBe('medium');
    expect(stepDown('medium', true)).toBe('low');
    expect(stepDown('low', true)).toBe('static');
    expect(stepDown('high', false)).toBe(null);
  });

  it('caps the pixel ratio at 2 / 1.5 / 1', () => {
    expect(dprFor('high', 3)).toBe(2);
    expect(dprFor('ultra', 3.5)).toBe(2);
    expect(dprFor('medium', 3)).toBe(1.5);
    expect(dprFor('low', 3)).toBe(1);
    expect(dprFor('high', 1)).toBe(1);
  });

  it('every tier has what the renderer needs; calm is darker, slower, and has no shooting stars', () => {
    for (const t of TIER_ORDER) for (const k of ['stars', 'nearStars', 'shootEvery', 'dprCap', 'nebulaScale', 'octaves', 'fps']) expect(DF_TIERS[t][k]).toBeDefined();
    expect(DF_TIERS.low.stars).toBeLessThan(DF_TIERS.high.stars);
    expect(PRESETS.calm.bright).toBeCloseTo(0.35);
    expect(PRESETS.calm.speed).toBeCloseTo(0.25);
    expect(PRESETS.calm.shooters).toBe(false);
    expect(PRESETS.calm.near).toBe(false);
    expect(PRESETS.sky.fg).toBe(false);
  });
});

describe('Deep Field layout', () => {
  it('keeps the UFO below the notch and in the page’s hero spot', () => {
    const L = layout(412, 915, { safeTop: 40 });
    expect(L.ufo.y - L.ufo.r * 0.45).toBeGreaterThan(40);
    const A = layout(412, 915, { anchor: { x: 0, y: 60, w: 412, h: 120 } });
    expect(A.ufo.y - A.ufo.r * 0.45).toBeGreaterThanOrEqual(60);
    expect(A.ufo.y + A.ufo.r * 0.2).toBeLessThanOrEqual(180);
  });

  it('the sky wedge covers every corner of the screen', () => {
    for (const [W, H] of [[412, 915], [1180, 820], [360, 640], [1920, 1080]]) {
      const L = layout(W, H, { poleX: 0.4 });
      const w = skyWedge(L);
      for (const [x, y] of [[0, 0], [W, 0], [0, H], [W, H]]) {
        const a = Math.atan2(x - L.pole.x, y - L.pole.y);
        expect(a).toBeGreaterThanOrEqual(w.start);
        expect(a).toBeLessThanOrEqual(w.start + w.width);
        expect(Math.hypot(x - L.pole.x, y - L.pole.y)).toBeLessThanOrEqual(w.rmax);
      }
    }
  });
});

describe('tilt parallax', () => {
  it('turns degrees from the resting angle into -1..1, for each screen rotation', async () => {
    const { tiltFromAngles } = await import('../../src/ui/tilt.js');
    const rest = { beta: 40, gamma: 0 };
    expect(tiltFromAngles(40, 0, rest)).toEqual({ x: 0, y: 0 });
    expect(tiltFromAngles(40, 9, rest).x).toBeCloseTo(0.5);
    expect(tiltFromAngles(80, -60, rest)).toEqual({ x: -1, y: 1 });
    const turned = tiltFromAngles(40, 9, rest, 90);
    expect(turned.x).toBeCloseTo(0);
    expect(turned.y).toBeCloseTo(-0.5);
  });
});
