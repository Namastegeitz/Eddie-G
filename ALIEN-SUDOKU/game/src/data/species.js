/* ============================================================
   New alien species: extra lineups for a difficulty. The player
   picks which lineup plays at each difficulty in Settings; "classic"
   (the default) keeps the original map in themes.js (lineupFor).

   A difficulty's new lineups unlock one by one after SPECIES_WINS
   wins at that difficulty, in any mode (core/profile.js winsAt).
   Nothing is stored: unlocks follow from the win counts, so players
   with old saves get theirs at once.

   Released one difficulty per update: add a difficulty here with its
   three lineups (glyph modules in glyphs/, themes in themes.js) and the
   Settings picker shows its row. Wave 1 = Easy, wave 2 = Medium.
   ============================================================ */

export const CLASSIC = 'classic';

/** Wins at a difficulty that unlock its 1st, 2nd and 3rd new lineup. */
export const SPECIES_WINS = [3, 10, 25];

/** New lineups per difficulty, in unlock order. */
export const SPECIES = {
  easy: ['bloomlings', 'puffdrifters', 'moonmallows'],
  medium: ['pixelpests', 'jellyreef', 'tinkerbots'],
};

export const SPECIES_KEYS = Object.values(SPECIES).flat();

/** Names for the progress text ("Win 7 more Easy puzzles"). */
const DIFF_NAME = { easy: 'Easy', medium: 'Medium', hard: 'Hard', alien: 'Alien', ultra: 'ULTRA', quantum: 'Quantum Entanglements' };
export const diffName = (d) => DIFF_NAME[d] || (d ? d[0].toUpperCase() + d.slice(1) : '');

export const speciesFor = (difficulty) => SPECIES[difficulty] || [];
/** A difficulty gets a row in the Settings picker once it has more than its classic lineup. */
export const hasSpecies = (difficulty) => speciesFor(difficulty).length > 0;
export const isSpecies = (key) => SPECIES_KEYS.includes(key);
export const speciesDifficulty = (key) => Object.keys(SPECIES).find((d) => SPECIES[d].includes(key)) || null;

/** Wins at its difficulty a lineup needs: 0 for classic, Infinity for anything unknown. */
export function winsNeeded(key) {
  if (key === CLASSIC) return 0;
  const d = speciesDifficulty(key);
  return d ? SPECIES_WINS[SPECIES[d].indexOf(key)] ?? Infinity : Infinity;
}

export const isUnlockedAt = (key, wins) => (Number(wins) || 0) >= winsNeeded(key);

/** The new lineups that a win count going from `before` to `after` unlocks. */
export const newlyUnlocked = (difficulty, before, after) =>
  speciesFor(difficulty).filter((k) => before < winsNeeded(k) && after >= winsNeeded(k));

/**
 * The lineup a player's choice plays at a difficulty, or null for classic:
 * anything unknown, from another difficulty or not unlocked yet falls back to classic.
 */
export function resolveChoice(difficulty, choice, wins) {
  return speciesFor(difficulty).includes(choice) && isUnlockedAt(choice, wins) ? choice : null;
}

/** "Win 7 more Easy puzzles" (or null once unlocked). */
export function unlockProgressText(key, wins) {
  const left = winsNeeded(key) - (Number(wins) || 0);
  if (left <= 0 || !Number.isFinite(left)) return null;
  return `Win ${left} more ${diffName(speciesDifficulty(key))} ${left === 1 ? 'puzzle' : 'puzzles'}`;
}
