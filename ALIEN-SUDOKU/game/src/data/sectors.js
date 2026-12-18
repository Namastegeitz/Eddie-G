/* Campaign: two chapters of 6 sectors x 9 transmissions. Difficulty per level comes from
   engine/pool.js (CAMPAIGN_RAMP, getCampaignPuzzle()); this file only holds presentation
   and unlock rules. Each sector is played with its own glyph lineup and theme.
   A sector opens when the one before it is cleared, across chapters too (Cluster Core opens
   Frost Comet Field). Never renumber sectors: saves key stars by 'sector-level'. */

import { THEMES } from './themes.js';

const accent = (set) => `rgb(${THEMES[set].rgb.c1})`;

export const SECTORS = [
  {
    id: 0,
    name: 'Lunar Outpost',
    blurb: 'Mission control has picked up a faint signal near the moon. Suit up and decode it with the Space Fleet.',
    bg: 'space/moon-planet.webp',
    symbolSet: 'fleet',
    accent: accent('fleet'),
    range: 'Easy',
  },
  {
    id: 1,
    name: 'Ring Belt',
    blurb: 'The signal bounces between the planets. Follow it across the solar system.',
    bg: 'space/ringed-planet.webp',
    symbolSet: 'planets',
    accent: accent('planets'),
    range: 'Easy → Medium',
  },
  {
    id: 2,
    name: 'Pink Nebula',
    blurb: 'Saucers, tic-tacs and black triangles. The visitors are close now.',
    bg: 'space/nebula-pink.webp',
    symbolSet: 'encounters',
    accent: accent('encounters'),
    range: 'Medium',
  },
  {
    id: 3,
    name: 'Emerald Pillars',
    blurb: 'Behind the dust columns live the creatures who sent the message. They want to meet you.',
    bg: 'space/pillars-green.webp',
    symbolSet: 'creatures',
    accent: accent('creatures'),
    range: 'Medium → Hard',
    unlocksSet: 'creatures',
  },
  {
    id: 4,
    name: 'Spiral Arm',
    blurb: 'Galaxies, black holes and supernovas become letters. Only skilled decoders get this far.',
    bg: 'space/galaxy-spiral.webp',
    symbolSet: 'cosmos',
    accent: accent('cosmos'),
    range: 'Hard',
  },
  {
    id: 5,
    name: 'Cluster Core',
    blurb: 'The source of the transmission: the builders of the pyramids. Their oldest secrets are written here.',
    bg: 'space/star-cluster.webp',
    symbolSet: 'ancient',
    accent: accent('ancient'),
    range: 'Hard → Alien',
    unlocksSet: 'ancient',
    rewardSet: 'mixed',
  },
  // ---- Chapter 2: Beyond the Core
  {
    id: 6,
    name: 'Frost Comet Field',
    blurb: 'The builders left a trail past the Core: a field of frozen comets. The signal sleeps in the ice. Mind the shards.',
    bg: 'space/frost-comets.webp',
    symbolSet: 'fleet',
    accent: accent('fleet'),
    range: 'Medium → Hard',
  },
  {
    id: 7,
    name: 'Ember Moon',
    blurb: 'A moon that never cooled. Rivers of lava glow under a sulfur sky, and the next message is burned into the rock.',
    bg: 'space/ember-moon.webp',
    symbolSet: 'hostile',
    accent: accent('hostile'),
    range: 'Hard',
  },
  {
    id: 8,
    name: 'Tidal Ocean World',
    blurb: 'A planet of endless water under twin moons. Its tides rise and fall to the rhythm of the signal.',
    bg: 'space/tidal-ocean.webp',
    symbolSet: 'encounters',
    accent: accent('encounters'),
    range: 'Hard → Alien',
  },
  {
    id: 9,
    name: 'Storm Giant',
    blurb: 'Dive into the eye of a storm bigger than Earth. Lightning carries the code from cloud to cloud.',
    bg: 'space/storm-giant.webp',
    symbolSet: 'planets',
    accent: accent('planets'),
    range: 'Alien',
  },
  {
    id: 10,
    name: 'Crystal Asteroid Belt',
    blurb: 'Crystal rocks catch the starlight and split it into every color. Somewhere in the glitter, the builders hid their key.',
    bg: 'space/crystal-belt.webp',
    symbolSet: 'cosmos',
    accent: accent('cosmos'),
    range: 'Alien → ULTRA',
  },
  {
    id: 11,
    name: 'The Dark Gate',
    blurb: 'A ring older than the stars around it, circling a dying red sun. The last transmission waits on the other side.',
    bg: 'space/dark-gate.webp',
    symbolSet: 'ancient',
    accent: accent('ancient'),
    range: 'ULTRA → Quantum',
  },
];

/** The campaign's chapters: consecutive runs of sectors (pool.js CAMPAIGN.chapters has the sizes). */
export const CHAPTERS = [
  { id: 0, name: 'The Signal', first: 0, count: 6, blurb: 'Follow a faint signal from the Moon to the heart of a star cluster.' },
  { id: 1, name: 'Beyond the Core', first: 6, count: 6, blurb: 'The builders left a road past the Core. It ends at a gate.' },
];
for (const c of CHAPTERS) for (let i = c.first; i < c.first + c.count; i++) SECTORS[i].chapter = c.id;
/** The sectors of a chapter. */
export const chapterSectors = (chapter) => SECTORS.slice(CHAPTERS[chapter].first, CHAPTERS[chapter].first + CHAPTERS[chapter].count);

export const LEVELS_PER_SECTOR = 9;
export const TOTAL_LEVELS = SECTORS.length * LEVELS_PER_SECTOR;
export const MAX_STARS = TOTAL_LEVELS * 3;
/** Stars a chapter holds (its sectors x 9 levels x 3): 162 each. */
export const chapterMaxStars = (chapter) => CHAPTERS[chapter].count * LEVELS_PER_SECTOR * 3;

/** Symbol sets available from the start. The rest unlock by reaching a sector. */
export const STARTER_SETS = ['encounters', 'fleet', 'planets', 'cosmos', 'softies', 'hostile', 'gnarly'];

/** Lineup keys from before the redesign, mapped to their replacements. */
export const OLD_SET_KEYS = { alien: 'encounters', moons: 'fleet', aircraft: 'fleet', spaceships: 'creatures', galaxies: 'cosmos' };

export const levelKey = (sector, level) => `${sector}-${level}`;

/** Stars for a finished puzzle: 3 = clean, 2 = one slip, 1 = solved. */
export function starsFor({ mistakes = 0, hints = 0 }) {
  const slips = mistakes + hints;
  return slips === 0 ? 3 : slips === 1 ? 2 : 1;
}
