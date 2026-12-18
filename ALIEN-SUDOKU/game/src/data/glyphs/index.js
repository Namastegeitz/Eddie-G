/* ============================================================
   Glyph lineups. Each lineup module (encounters.js, fleet.js, ...)
   exports:
     { key, names: [9], colors: [9 '#rrggbb'], defs: '<svg defs markup>',
       symbols: [9 inner-SVG strings for viewBox "0 0 64 64"] }
   All ids inside defs/symbols start with the lineup's prefix
   (e.g. "enc-"), so lineups never clash.

   The game draws a glyph with <svg><use href="#gl-<key>-<n>"/></svg>,
   so every glyph exists once in the page (installGlyphSprite) no matter
   how many cells show it.
   ============================================================ */

import encounters from './encounters.js';
import fleet from './fleet.js';
import planets from './planets.js';
import cosmos from './cosmos.js';
import creatures from './creatures.js';
import ancient from './ancient.js';
import softies from './softies.js';
import hostile from './hostile.js';
import gnarly from './gnarly.js';
import cadets from './cadets.js';
import bloomlings from './bloomlings.js';
import puffdrifters from './puffdrifters.js';
import moonmallows from './moonmallows.js';
import pixelpests from './pixelpests.js';
import jellyreef from './jellyreef.js';
import tinkerbots from './tinkerbots.js';
import sovereigns from './sovereigns.js';
import entangled from './entangled.js';
import { THEMES } from '../themes.js';
import { SPECIES_KEYS } from '../species.js';
// Holiday crews (data/holidays.js): one lineup per alien holiday, kept for good after 3 event wins.
import haunted from './haunted.js';
import frostlight from './frostlight.js';
import newyear from './newyear.js';
import hearts from './hearts.js';

export const LINEUPS = { encounters, fleet, planets, cosmos, creatures, ancient, softies, hostile, gnarly, cadets, sovereigns, entangled, bloomlings, puffdrifters, moonmallows, pixelpests, jellyreef, tinkerbots };

/** Cosmic Mix borrows the most iconic glyph of each lineup: [lineup, 1-based index]. */
export const MIXED_REFS = [
  ['encounters', 1], ['encounters', 2], ['ancient', 1], ['fleet', 1], ['creatures', 4],
  ['cosmos', 5], ['creatures', 3], ['encounters', 3], ['planets', 3],
];

/** The lineups a player can pick in Settings (and that count toward "Symbol sets x / y"). */
export const SYMBOL_SET_ORDER = ['encounters', 'softies', 'creatures', 'hostile', 'gnarly', 'fleet', 'planets', 'cosmos', 'ancient', 'mixed'];
/**
 * Lineups that only appear through the difficulty lineup (never in the picker, the stats count or Duel looks):
 * the Star Cadets (Medium in the story modes), the Void Sovereigns (ULTRA) and The Entangled (Quantum Entanglements).
 */
export const DIFFICULTY_ONLY_SETS = ['cadets', 'sovereigns', 'entangled'];
/**
 * New species (data/species.js): picked per difficulty in Settings once unlocked. Not in the
 * symbol-set picker, the "Symbol sets x / y" count, the Archivist achievement or Duel looks.
 */
export const SPECIES_SETS = SPECIES_KEYS;
/**
 * Holiday crews, one per alien holiday (same keys as data/holidays.js HOLIDAYS). They play during
 * their event (Daily and "Play the event") and, once kept, as "your lineup" in Settings. Not in the
 * symbol-set picker, the "Symbol sets x / y" count, the Archivist achievement, Duel looks, the
 * difficulty lineups or the everyday sky.
 */
export const HOLIDAY_LINEUPS = { haunted, frostlight, newyear, hearts };
export const HOLIDAY_SETS = Object.keys(HOLIDAY_LINEUPS);
Object.assign(LINEUPS, HOLIDAY_LINEUPS);

const useSvg = (id, label) =>
  `<svg class="gsvg" viewBox="0 0 64 64" role="img" aria-label="${label}"><use href="#${id}"/></svg>`;

function makeSet(key) {
  if (key === 'mixed') {
    return {
      key,
      name: THEMES.mixed.name,
      names: MIXED_REFS.map(([k, i]) => LINEUPS[k].names[i - 1]),
      colors: MIXED_REFS.map(([k, i]) => LINEUPS[k].colors[i - 1]),
      svgs: MIXED_REFS.map(([k, i]) => useSvg(`gl-${k}-${i}`, LINEUPS[k].names[i - 1])),
    };
  }
  const L = LINEUPS[key];
  return {
    key,
    name: THEMES[key].name,
    names: L.names,
    colors: L.colors,
    svgs: L.symbols.map((_, i) => useSvg(`gl-${key}-${i + 1}`, L.names[i])),
  };
}

export const SYMBOL_SETS = Object.fromEntries([...SYMBOL_SET_ORDER, ...DIFFICULTY_ONLY_SETS, ...SPECIES_SETS].map((k) => [k, makeSet(k)]));
for (const k of HOLIDAY_SETS) SYMBOL_SETS[k] = makeSet(k);

/** One hidden <svg> holding every gradient and glyph symbol. */
export function spriteMarkup() {
  let defs = '';
  let symbols = '';
  for (const [key, L] of Object.entries(LINEUPS)) {
    defs += L.defs || '';
    L.symbols.forEach((body, i) => {
      symbols += `<symbol id="gl-${key}-${i + 1}" viewBox="0 0 64 64">${body}</symbol>`;
    });
  }
  return `<svg xmlns="http://www.w3.org/2000/svg" aria-hidden="true" focusable="false" style="position:absolute;width:0;height:0;overflow:hidden"><defs>${defs}</defs>${symbols}</svg>`;
}

export function installGlyphSprite(doc = document) {
  if (doc.getElementById('glyph-sprite')) return;
  const holder = doc.createElement('div');
  holder.id = 'glyph-sprite';
  holder.setAttribute('aria-hidden', 'true');
  holder.style.cssText = 'position:absolute;width:0;height:0;overflow:hidden';
  holder.innerHTML = spriteMarkup();
  doc.body.prepend(holder);
}
