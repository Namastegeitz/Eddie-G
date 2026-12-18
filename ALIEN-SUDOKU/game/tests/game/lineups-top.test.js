/* The two lineups above Alien: Void Sovereigns (ULTRA) and The Entangled (Quantum Entanglements). */
import { describe, it, expect } from 'vitest';
import { readFileSync } from 'node:fs';
import { THEMES, DIFFICULTY_LINEUP, STORY_LINEUP, lineupFor } from '../../src/data/themes.js';
import { LINEUPS, SYMBOL_SETS, SYMBOL_SET_ORDER, DIFFICULTY_ONLY_SETS, spriteMarkup } from '../../src/data/glyphs/index.js';
import { LOOK_SETS } from '../../src/game/rival.js';

const SPEC = {
  sovereigns: {
    prefix: 'sov-', name: 'Void Sovereigns', difficulty: 'ultra',
    names: ['Star Eater', 'Void Emperor', 'Nebula Wyrm', 'Singularity Seer', 'Eclipse Warden', 'Pulsar Knight', 'Dark Matter Djinn', 'Comet Hydra', 'Gravity Colossus'],
  },
  entangled: {
    prefix: 'ent-', name: 'The Entangled', difficulty: 'quantum',
    names: ['Twin Spin', 'Probability Wisp', 'Superposition Sprite', 'Wave-Particle Wraith', 'Tunneling Ghost', 'Uncertainty Eye', 'Entangled Pair', 'Qubit Moth', 'Paradox Cat'],
  },
};

const idsIn = (markup) => [...markup.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]);
const refsIn = (markup) => [...markup.matchAll(/(?:url\(#|href="#)([^)"]+)/g)].map((m) => m[1]);

/** Every tag is closed in order (no DOM in the unit tests, so a small tag stack). */
function wellFormed(markup) {
  const stack = [];
  for (const [, close, name, selfClose] of markup.matchAll(/<(\/?)([a-zA-Z]+)\b[^>]*?(\/?)>/g)) {
    if (selfClose) continue;
    if (!close) stack.push(name);
    else if (stack.pop() !== name) return false;
  }
  return stack.length === 0;
}

describe.each(Object.entries(SPEC))('%s lineup', (key, spec) => {
  const L = LINEUPS[key];

  it('has nine named aliens, nine distinct colours and nine glyphs', () => {
    expect(L.key).toBe(key);
    expect(L.names).toEqual(spec.names);
    expect(L.colors).toHaveLength(9);
    for (const c of L.colors) expect(c).toMatch(/^#[0-9A-F]{6}$/);
    expect(new Set(L.colors).size).toBe(9);
    expect(L.symbols).toHaveLength(9);
    for (const body of L.symbols) expect(body.length).toBeGreaterThan(200);
    expect(SYMBOL_SETS[key]).toMatchObject({ key, name: spec.name, names: spec.names });
    expect(SYMBOL_SETS[key].svgs).toHaveLength(9);
  });

  it(`keeps every id in its own ${spec.prefix} namespace, and every reference resolves inside the lineup`, () => {
    const all = L.defs + L.symbols.join('');
    const ids = idsIn(all);
    expect(ids.length).toBeGreaterThan(10);
    for (const id of ids) expect(id.startsWith(spec.prefix), id).toBe(true);
    for (const ref of refsIn(all)) expect(ids, `#${ref}`).toContain(ref);
  });

  it('is well-formed SVG with nothing that breaks the inline sprite', () => {
    expect(wellFormed(L.defs)).toBe(true);
    L.symbols.forEach((body, i) => expect(wellFormed(body), `${key} ${i + 1}`).toBe(true));
    expect(L.defs + L.symbols.join('')).not.toMatch(/<!--|<\/script|<script|\son\w+=/i);
  });

  it(`is the ${spec.difficulty} lineup in every mode`, () => {
    expect(DIFFICULTY_LINEUP[spec.difficulty]).toBe(key);
    expect(STORY_LINEUP[spec.difficulty]).toBe(key);
    for (const mode of ['campaign', 'daily', 'quick', 'zen', 'duel', undefined]) expect(lineupFor(mode, spec.difficulty)).toBe(key);
  });

  it('has a full theme like the other difficulty lineups, in a font the game ships', () => {
    const t = THEMES[key];
    for (const k of Object.keys(THEMES.hostile)) expect(t, k).toHaveProperty(k);
    expect(t.name).toBe(spec.name);
    for (const k of ['c1', 'c2', 'c3', 'c4', 'panel', 'deep']) expect(t.rgb[k]).toMatch(/^\d{1,3}, \d{1,3}, \d{1,3}$/);
    for (const k of ['bg', 'cellBg', 'cellFixed', 'cellUser']) expect(t[k]).toMatch(/^#[0-9a-f]{6}$/);
    const family = /^'([^']+)'/.exec(t.font)[1];
    const main = readFileSync(new URL('../../src/main.js', import.meta.url), 'utf8');
    expect(main).toContain(`@fontsource/${family.toLowerCase().replace(/ /g, '-')}/`);
    expect(t.hero).toBeGreaterThanOrEqual(1);
    expect(t.hero).toBeLessThanOrEqual(9);
  });

  it('stays out of the Settings picker, the symbol-set count and Duel looks', () => {
    expect(DIFFICULTY_ONLY_SETS).toContain(key);
    expect(SYMBOL_SET_ORDER).not.toContain(key);
    expect(LOOK_SETS).not.toContain(key);
  });
});

describe('the whole glyph sprite', () => {
  it('has no id twice across all lineups', () => {
    const ids = Object.values(LINEUPS).flatMap((L) => idsIn(L.defs + L.symbols.join('')));
    const twice = ids.filter((id, i) => ids.indexOf(id) !== i);
    expect(twice).toEqual([]);
  });

  it('carries the new glyphs, and the picker and its count stay as they were', () => {
    const markup = spriteMarkup();
    for (const key of Object.keys(SPEC)) expect(markup).toContain(`id="gl-${key}-9"`);
    expect(SYMBOL_SET_ORDER).toHaveLength(10);
    expect(DIFFICULTY_ONLY_SETS).toEqual(['cadets', 'sovereigns', 'entangled']);
  });
});
