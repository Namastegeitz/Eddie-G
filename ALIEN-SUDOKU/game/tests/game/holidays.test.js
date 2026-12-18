import { describe, it, expect, vi } from 'vitest';
import { existsSync, statSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  HOLIDAYS, HOLIDAY_KEYS, HOLIDAY_WINS, activeHoliday, holidayOn, holidayWindow, holidayDaysLeft, daysLeftText,
  eventId, holidayDates, collectText, progressText, holidayOverride,
} from '../../src/data/holidays.js';
import {
  LINEUPS, HOLIDAY_SETS, HOLIDAY_LINEUPS, SYMBOL_SETS, SYMBOL_SET_ORDER, DIFFICULTY_ONLY_SETS, SPECIES_SETS, spriteMarkup,
} from '../../src/data/glyphs/index.js';
import { THEMES, DIFFICULTY_LINEUP, STORY_LINEUP } from '../../src/data/themes.js';
import { LOOK_SETS } from '../../src/game/rival.js';
import { makeRecipe, cargoPool, refKey, CHARACTER_LINEUPS, PEEKER_LINEUPS } from '../../src/scene/deepfield/seed.js';
import { HOLIDAY_PALETTES, nebulaColors } from '../../src/scene/deepfield/palettes.js';
import { createScene } from '../../src/scene/deepfield/scene.js';
import { layout } from '../../src/scene/deepfield/layout.js';
import { DF_TIERS } from '../../src/scene/deepfield/tiers.js';

const on = (date) => activeHoliday(date, { enabled: true, override: null })?.key ?? null;

describe('alien holidays: the calendar', () => {
  it('each event runs on its own local dates, both ends included', () => {
    expect([on('2026-10-23'), on('2026-10-24'), on('2026-10-31'), on('2026-11-01'), on('2026-11-02')]).toEqual([null, 'haunted', 'haunted', 'haunted', null]);
    expect([on('2026-12-14'), on('2026-12-15'), on('2026-12-24'), on('2026-12-30')]).toEqual([null, 'frostlight', 'frostlight', 'frostlight']);
    expect([on('2027-02-08'), on('2027-02-09'), on('2027-02-14'), on('2027-02-15'), on('2027-02-16')]).toEqual([null, 'hearts', 'hearts', 'hearts', null]);
    expect([on('2026-06-15'), on('2026-03-01'), on('2026-09-30')]).toEqual([null, null, null]);
  });

  it('Comet New Year crosses the new year, and Dec 30 -> Dec 31 hands Frostlight over to it', () => {
    expect([on('2026-12-30'), on('2026-12-31'), on('2027-01-01'), on('2027-01-03'), on('2027-01-04')]).toEqual(['frostlight', 'newyear', 'newyear', 'newyear', null]);
    // Local time, to the minute.
    expect(on(new Date(2026, 11, 30, 23, 59))).toBe('frostlight');
    expect(on(new Date(2026, 11, 31, 0, 0))).toBe('newyear');
    expect(on(new Date(2027, 0, 3, 23, 59))).toBe('newyear');
    expect(on(new Date(2027, 0, 4, 0, 1))).toBe(null);
    expect(holidayWindow('newyear', '2027-01-02')).toEqual({ start: '2026-12-31', end: '2027-01-03', year: 2026 });
    expect(holidayWindow('newyear', '2026-12-31')).toEqual({ start: '2026-12-31', end: '2027-01-03', year: 2026 });
    expect(holidayWindow('newyear', '2026-12-30')).toBe(null);
    // One event's wins, whichever side of midnight on Dec 31 they came.
    expect(eventId('newyear', '2026-12-31')).toBe('newyear-2026');
    expect(eventId('newyear', '2027-01-03')).toBe('newyear-2026');
    expect(eventId('frostlight', '2026-12-20')).toBe('frostlight-2026');
    expect(eventId('frostlight', '2027-12-20')).toBe('frostlight-2027');
    // Every day of the year has at most one event.
    for (let d = new Date(2026, 0, 1, 12); d.getFullYear() === 2026; d.setDate(d.getDate() + 1)) {
      expect(HOLIDAY_KEYS.filter((k) => holidayWindow(k, d)).length).toBeLessThanOrEqual(1);
    }
    expect(holidayOn('2026-12-31').key).toBe('newyear');
  });

  it('days left count today, and the texts read plainly', () => {
    expect(holidayDaysLeft('frostlight', '2026-12-15')).toBe(16);
    expect(holidayDaysLeft('frostlight', '2026-12-24')).toBe(7);
    expect(holidayDaysLeft('frostlight', '2026-12-30')).toBe(1);
    expect(holidayDaysLeft('newyear', '2026-12-31')).toBe(4);
    expect(holidayDaysLeft('newyear', '2027-01-03')).toBe(1);
    expect(holidayDaysLeft('haunted', '2026-10-24')).toBe(9);
    expect(holidayDaysLeft(HOLIDAYS.hearts, '2027-02-14')).toBe(2);
    // A forced event outside its dates counts as just started.
    expect(holidayDaysLeft('hearts', '2026-06-01')).toBe(7);
    expect(holidayDaysLeft('newyear', '2026-06-01')).toBe(4);
    expect([daysLeftText(7), daysLeftText(2), daysLeftText(1)]).toEqual(['7 days left', '2 days left', 'Last day']);
    expect(HOLIDAY_KEYS.map(holidayDates)).toEqual(['Oct 24 – Nov 1', 'Dec 15 – 30', 'Dec 31 – Jan 3', 'Feb 9 – 15']);
    expect(collectText('frostlight')).toBe('Collect during Frostlight Festival, Dec 15 – 30');
    expect([progressText(0, false), progressText(1, false), progressText(5, false), progressText(2, true)])
      .toEqual(['0/3 to keep the crew', '1/3 to keep the crew', '3/3 to keep the crew', 'Crew kept']);
    expect(HOLIDAY_WINS).toBe(3);
  });

  it('the test hook forces an event only with #e2e, and never past the switch', () => {
    expect(holidayOverride({ hash: '#e2e', search: '?holiday=frostlight' })).toBe('frostlight');
    expect(holidayOverride({ hash: '', search: '?holiday=frostlight' })).toBe(null);
    expect(holidayOverride({ hash: '#e2e', search: '?holiday=easter' })).toBe(null);
    expect(holidayOverride(null)).toBe(null);
    expect(activeHoliday('2026-06-01', { enabled: true, override: 'hearts' }).key).toBe('hearts');
    expect(activeHoliday('2026-12-20', { enabled: true, override: 'hearts' }).key).toBe('hearts');
    expect(activeHoliday('2026-12-20', { enabled: false, override: 'hearts' })).toBe(null);
    expect(activeHoliday('2026-12-20', { enabled: false, override: null })).toBe(null);
  });

  it('Remote Config holidays_enabled (default on) turns every event off', async () => {
    vi.resetModules();
    const R = await import('../../src/platform/remote.js');
    const H = await import('../../src/data/holidays.js');
    expect(R.REMOTE_DEFAULTS.holidays_enabled).toBe(true);
    expect(H.holidaysEnabled()).toBe(true);
    expect(H.activeHoliday('2026-12-20')?.key).toBe('frostlight');
    R.overrideRemote({ holidays_enabled: false });
    expect(H.holidaysEnabled()).toBe(false);
    expect(H.activeHoliday('2026-12-20')).toBe(null);
    R.overrideRemote({ holidays_enabled: 'true', not_a_switch: 1 });
    expect(H.activeHoliday('2026-12-20')?.key).toBe('frostlight');
    expect(R.remote('not_a_switch')).toBeUndefined();
  });
});

describe('alien holidays: the crews', () => {
  const ids = (markup) => [...markup.matchAll(/\bid="([^"]+)"/g)].map((m) => m[1]);
  const refs = (markup) => [...markup.matchAll(/url\(#([^)]+)\)/g)].map((m) => m[1]);
  const PREFIX = { haunted: 'hn-', frostlight: 'fr-', newyear: 'ny-', hearts: 'ph-' };
  // CIE76 distance between two '#RRGGBB' colors.
  const lab = (hex) => {
    const c = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((v) => (v > 0.04045 ? ((v + 0.055) / 1.055) ** 2.4 : v / 12.92));
    const f = (t) => (t > 0.008856 ? Math.cbrt(t) : 7.787 * t + 16 / 116);
    const X = (c[0] * 0.4124 + c[1] * 0.3576 + c[2] * 0.1805) / 0.95047, Y = c[0] * 0.2126 + c[1] * 0.7152 + c[2] * 0.0722, Z = (c[0] * 0.0193 + c[1] * 0.1192 + c[2] * 0.9505) / 1.08883;
    return [116 * f(Y) - 16, 500 * (f(X) - f(Y)), 200 * (f(Y) - f(Z))];
  };
  const deltaE = (a, b) => Math.hypot(...lab(a).map((v, i) => v - lab(b)[i]));

  it('one lineup per holiday, same key, with 9 named glyphs and a mood line each', () => {
    expect(HOLIDAY_SETS).toEqual(HOLIDAY_KEYS);
    const all = [];
    for (const k of HOLIDAY_KEYS) {
      const L = HOLIDAY_LINEUPS[k];
      expect(LINEUPS[k]).toBe(L);
      expect(L.key).toBe(k);
      expect(L.names).toHaveLength(9);
      expect(L.moods).toHaveLength(9);
      expect(L.symbols).toHaveLength(9);
      for (const m of L.moods) expect(m.length).toBeGreaterThan(5);
      all.push(...L.names);
      expect(SYMBOL_SETS[k].name).toBe(HOLIDAYS[k].crew);
      expect(THEMES[k]).toMatchObject({ name: HOLIDAYS[k].crew, backdrop: `space/holiday-${k}.webp` });
      expect(THEMES[k].mood).toBeTruthy();
      expect(THEMES[k].tagline).toBeTruthy();
    }
    expect(new Set(all).size).toBe(36);
    // No name clashes with any other lineup either.
    const others = Object.keys(LINEUPS).filter((k) => !HOLIDAY_KEYS.includes(k)).flatMap((k) => LINEUPS[k].names);
    for (const n of all) expect(others, n).not.toContain(n);
  });

  it('9 clearly different main colors in each lineup', () => {
    for (const k of HOLIDAY_KEYS) {
      const { colors, names } = LINEUPS[k];
      expect(colors).toHaveLength(9);
      for (const c of colors) expect(c).toMatch(/^#[0-9A-F]{6}$/);
      for (let i = 0; i < 9; i++) {
        for (let j = i + 1; j < 9; j++) expect(deltaE(colors[i], colors[j]), `${k}: ${names[i]} / ${names[j]}`).toBeGreaterThan(25);
      }
    }
  });

  it('keeps every id in its own prefix, every gradient it uses exists, and the sprite stays clean', () => {
    for (const k of HOLIDAY_KEYS) {
      const L = LINEUPS[k];
      const markup = L.defs + L.symbols.join('');
      const own = ids(markup);
      expect(own.length).toBeGreaterThan(0);
      for (const id of own) expect(id.startsWith(PREFIX[k]), `${k}: ${id}`).toBe(true);
      for (const r of refs(markup)) expect(own, `${k}: url(#${r})`).toContain(r);
      expect(markup).not.toMatch(/NaN|undefined/);
    }
    const sprite = spriteMarkup();
    for (const k of HOLIDAY_KEYS) for (let i = 1; i <= 9; i++) expect(sprite).toContain(`id="gl-${k}-${i}"`);
    expect(new Set(ids(sprite)).size).toBe(ids(sprite).length);
    expect(sprite).not.toContain('<!--');
    expect(sprite).not.toMatch(/<\/script/i);
  });

  it('stay out of the symbol-set picker and count, Duel looks, difficulty lineups and the everyday sky', () => {
    expect(SYMBOL_SET_ORDER).toHaveLength(10);
    expect(DIFFICULTY_ONLY_SETS).toEqual(['cadets', 'sovereigns', 'entangled']);
    for (const k of HOLIDAY_KEYS) {
      expect(SYMBOL_SET_ORDER).not.toContain(k);
      expect(DIFFICULTY_ONLY_SETS).not.toContain(k);
      expect(SPECIES_SETS).not.toContain(k);
      expect(LOOK_SETS).not.toContain(k);
      expect(CHARACTER_LINEUPS).not.toContain(k);
      expect(PEEKER_LINEUPS).not.toContain(k);
      expect(Object.values(DIFFICULTY_LINEUP)).not.toContain(k);
      expect(Object.values(STORY_LINEUP)).not.toContain(k);
    }
    const holidayRef = (r) => r.kind === 'glyph' && HOLIDAY_KEYS.includes(r.set);
    expect(cargoPool().some(holidayRef)).toBe(false);
    for (let i = 0; i < 40; i++) {
      const r = makeRecipe(`v:${i}`);
      expect([...r.cargo, ...r.grid.cells, r.figure, ...r.constellations].some(holidayRef)).toBe(false);
      expect(r.holiday).toBe(null);
      expect(r.snow).toBe(false);
    }
  });

  it('every holiday backdrop exists in all five cuts, each under 300 KB', () => {
    for (const k of HOLIDAY_KEYS) {
      for (const cut of ['', '.tall', '.card', '.sd', '.tall-sd']) {
        const file = fileURLToPath(new URL(`../../public/space/holiday-${k}${cut}.webp`, import.meta.url));
        expect(existsSync(file), file).toBe(true);
        expect(statSync(file).size).toBeLessThan(300 * 1024);
      }
    }
  });
});

describe('alien holidays: the event sky', () => {
  it('a holiday sky takes its palette and crew, and keeps the rest of the seed\'s sky', () => {
    for (const k of HOLIDAY_KEYS) {
      const plain = makeRecipe('daily:2026-12-20');
      const r = makeRecipe('daily:2026-12-20', { holiday: k });
      expect(r.holiday).toBe(k);
      expect(r.snow).toBe(k === 'frostlight');
      expect(r.nebula.ha).toEqual(nebulaColors(plain.sector, { holiday: k }).ha);
      expect(r.nebula.ha).not.toEqual(plain.nebula.ha);
      expect(r.extra.palette).toEqual(HOLIDAY_PALETTES[k].planet);
      expect(r.figure).toMatchObject({ kind: 'glyph', set: k });
      const crew = r.cargo.filter((c) => c.kind === 'glyph' && c.set === k).length;
      expect(crew).toBeGreaterThanOrEqual(r.cargo.length / 2);
      expect(r.cargo.length).toBe(plain.cargo.length);
      expect(new Set(r.cargo.map(refKey)).size).toBe(r.cargo.length);
      expect(r.constellations.filter((c) => c.set === k).length).toBe(2);
      // Same stars, planets and 3x3 box as the everyday sky of that seed.
      for (const f of ['starSeed', 'giant', 'moon', 'swirl', 'grid', 'peekers', 'traffic', 'sector']) expect(r[f]).toEqual(plain[f]);
    }
    expect(makeRecipe('x', { holiday: 'easter' }).holiday).toBe(null);
  });

  it('Frostlight\'s star-snow falls, and holds still under reduced motion (speed 0)', () => {
    const L = layout(412, 915, {});
    const snowy = createScene(makeRecipe('s1', { holiday: 'frostlight' }), L, DF_TIERS.medium, { random: () => 0.5 });
    const plain = createScene(makeRecipe('s1'), L, DF_TIERS.medium, { random: () => 0.5 });
    const mid = (s) => { s.build({ fg: false }); return Array.from(s.batches.mid.f.slice(0, s.batches.mid.n * 12)); };
    expect(mid(snowy).length).toBeGreaterThan(mid(plain).length);
    const still = mid(snowy);
    snowy.update(0.05, { speed: 0, events: false });
    expect(mid(snowy)).toEqual(still);
    snowy.update(0.05, { speed: 1, events: false });
    expect(mid(snowy)).not.toEqual(still);
  });
});
