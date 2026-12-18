/* Glyph lookup helpers. Values are 1..9. */
import { SYMBOL_SETS } from '../data/symbols.js';
import { SECTORS } from '../data/sectors.js';
import { settings, chosenLineup } from '../core/profile.js';
import { lineupFor } from '../data/themes.js';
import { campaignDifficulty } from '../engine/pool.js';
import { holidaysEnabled } from '../data/holidays.js';

/**
 * The aliens of a difficulty: the new species the player picked for it in Settings
 * (every mode), else the classic lineup for the mode (themes.js lineupFor).
 */
export function difficultyLineup(mode, difficulty) {
  return chosenLineup(difficulty) || lineupFor(mode, difficulty);
}

/** Which symbol set a session should draw with right now. */
export function setKeyFor(session) {
  const s = settings();
  // An alien holiday's game (its Daily, "Play the event") plays in the holiday crew.
  if (session?.holiday && SYMBOL_SETS[session.holiday] && holidaysEnabled()) return session.holiday;
  // Each difficulty brings its own aliens; which ones depends on the mode and the player's pick.
  const byDifficulty = session && s.difficultyAliens !== false ? difficultyLineup(session.mode, session.difficulty) : null;
  if (byDifficulty) return byDifficulty;
  if (session?.mode === 'campaign' && s.sectorSymbols && session.sector != null) {
    return SECTORS[session.sector]?.symbolSet || s.symbolSet;
  }
  return s.symbolSet;
}

/** The lineup a campaign level is played with. */
export function lineupForLevel(sector, level) {
  const s = settings();
  if (s.difficultyAliens !== false) return difficultyLineup('campaign', campaignDifficulty(sector, level));
  return s.sectorSymbols ? SECTORS[sector]?.symbolSet || s.symbolSet : s.symbolSet;
}

/** The lineup (and theme) a sector is shown with: the one of its middle transmission. */
export const sectorLineup = (sector) => lineupForLevel(sector, 4);

export const glyphSvg = (setKey, v) => (SYMBOL_SETS[setKey] || SYMBOL_SETS.encounters).svgs[v - 1];
export const glyphName = (setKey, v) => (SYMBOL_SETS[setKey] || SYMBOL_SETS.encounters).names[v - 1];
export const glyphColor = (setKey, v) => (SYMBOL_SETS[setKey] || SYMBOL_SETS.encounters).colors[v - 1];
