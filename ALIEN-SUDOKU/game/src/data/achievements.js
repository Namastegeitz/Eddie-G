/* Achievement definitions. `check(ctx)` gets
   { profile, result } where result is the just-finished game (or null when
   evaluating after a non-game event such as unlocking a symbol set). */

import { SECTORS, LEVELS_PER_SECTOR, MAX_STARS, chapterSectors, chapterMaxStars, levelKey } from './sectors.js';
import { SYMBOL_SET_ORDER } from './glyphs/index.js';

const MIN = 60_000;
const won = (r) => r && r.won && !r.duelOnly; // duelOnly: a duel result, not a solved puzzle
const duel = (p) => p.stats.duel || { won: 0, bestStreak: 0, flawless: 0, lightning: 0, byRival: {} };
const clean = (r) => won(r) && r.mistakes === 0 && r.hints === 0;
const totalWins = (p) => Object.values(p.stats.byDiff).reduce((n, d) => n + d.won, 0) + p.stats.totals.zenWins;
const totalStars = (p) => Object.values(p.campaign.levels).reduce((n, l) => n + (l.stars || 0), 0);
const sectorDone = (p, s) => {
  for (let l = 0; l < LEVELS_PER_SECTOR; l++) if (!p.campaign.levels[levelKey(s, l)]) return false;
  return true;
};
// Chapter 1's goals stay chapter 1's (six sectors, 162 stars) now that chapter 2 exists, so
// players who earned them keep a goal they really met; chapter 2 brings its own.
const chapterDone = (p, c) => chapterSectors(c).every((s) => sectorDone(p, s.id));
const chapterStars = (p, c) => chapterSectors(c).reduce((n, s) => {
  for (let l = 0; l < LEVELS_PER_SECTOR; l++) n += p.campaign.levels[levelKey(s.id, l)]?.stars || 0;
  return n;
}, 0);

export const ACHIEVEMENTS = [
  { id: 'first-contact', icon: '🛸', name: 'First Contact', desc: 'Decode your first transmission.', check: ({ result }) => won(result) },
  { id: 'flawless', icon: '💎', name: 'Flawless Decoder', desc: 'Win without a single mistake or hint.', check: ({ result }) => clean(result) },
  { id: 'light-speed', icon: '⚡', name: 'Light Speed', desc: 'Win an Easy puzzle in under 4 minutes.', check: ({ result }) => won(result) && result.difficulty === 'easy' && result.ms < 4 * MIN && !result.zen },
  { id: 'warp-speed', icon: '🌠', name: 'Warp Speed', desc: 'Win a Medium puzzle in under 8 minutes.', check: ({ result }) => won(result) && result.difficulty === 'medium' && result.ms < 8 * MIN && !result.zen },
  { id: 'hyperdrive', icon: '🚀', name: 'Hyperdrive', desc: 'Win a Hard puzzle in under 15 minutes.', check: ({ result }) => won(result) && result.difficulty === 'hard' && result.ms < 15 * MIN && !result.zen },
  { id: 'alien-linguist', icon: '👽', name: 'Alien Linguist', desc: 'Win an Alien puzzle.', check: ({ result }) => won(result) && result.difficulty === 'alien' },
  { id: 'alien-ace', icon: '👑', name: 'Fluent in Alien', desc: 'Win an Alien puzzle with no mistakes or hints.', check: ({ result }) => clean(result) && result.difficulty === 'alien' },
  { id: 'no-help', icon: '🧠', name: 'No Help Needed', desc: 'Win a Hard puzzle or harder without hints.', check: ({ result }) => won(result) && result.hints === 0 && ['hard', 'alien', 'ultra', 'quantum'].includes(result.difficulty) },
  { id: 'void-crown', icon: '🔱', name: 'Crown of the Void', desc: 'Win an ULTRA puzzle.', check: ({ result }) => won(result) && result.difficulty === 'ultra' },
  { id: 'entangled', icon: '⚛️', name: 'Spooky Action', desc: 'Win a Quantum Entanglements puzzle.', check: ({ result }) => won(result) && result.difficulty === 'quantum' },
  { id: 'observer', icon: '🔭', name: 'Observer Effect', desc: 'Win a Quantum Entanglements puzzle with no mistakes or hints.', check: ({ result }) => clean(result) && result.difficulty === 'quantum' },
  { id: 'comeback', icon: '❤️‍🔥', name: 'Second Wind', desc: 'Win after using a second chance.', check: ({ result }) => won(result) && result.revived },
  { id: 'combo-10', icon: '🔗', name: 'Chain Reaction', desc: 'Reach a ×10 combo.', check: ({ result }) => (result?.bestCombo || 0) >= 10 },
  { id: 'score-5k', icon: '💯', name: 'High Scorer', desc: 'Score 5,000 points in one puzzle.', check: ({ result }) => won(result) && !result.zen && (result.score || 0) >= 5000 },
  { id: 'contact', icon: '👁️', name: 'Who Are You?', desc: 'Answer the visitors when they come for you.', check: ({ profile }) => (profile.stats.totals.encounters || 0) >= 1 },
  { id: 'night-owl', icon: '🦉', name: 'Night Owl', desc: 'Win a puzzle between midnight and 5 AM.', check: ({ result }) => won(result) && new Date().getHours() < 5 },
  { id: 'wins-10', icon: '🎖️', name: 'Decoder Cadet', desc: 'Win 10 puzzles.', check: ({ profile }) => totalWins(profile) >= 10 },
  { id: 'wins-50', icon: '🏅', name: 'Decoder Veteran', desc: 'Win 50 puzzles.', check: ({ profile }) => totalWins(profile) >= 50 },
  { id: 'wins-100', icon: '🏆', name: 'Decoder Legend', desc: 'Win 100 puzzles.', check: ({ profile }) => totalWins(profile) >= 100 },
  { id: 'notes-100', icon: '✎', name: 'Field Notes', desc: 'Pencil in 100 notes.', check: ({ profile }) => profile.stats.totals.notes >= 100 },
  { id: 'zen-10', icon: '🪷', name: 'Zen Master', desc: 'Finish 10 Zen puzzles.', check: ({ profile }) => profile.stats.totals.zenWins >= 10 },
  { id: 'daily-1', icon: '📡', name: 'Tuned In', desc: 'Finish a Daily Transmission.', check: ({ result }) => won(result) && result.mode === 'daily' },
  { id: 'streak-3', icon: '🔥', name: 'On Frequency', desc: 'Reach a 3-day daily streak.', check: ({ profile }) => profile.daily.bestStreak >= 3 },
  { id: 'streak-7', icon: '🌟', name: 'Weekly Watcher', desc: 'Reach a 7-day daily streak.', check: ({ profile }) => profile.daily.bestStreak >= 7 },
  { id: 'streak-30', icon: '🌌', name: 'Deep Space Listener', desc: 'Reach a 30-day daily streak.', check: ({ profile }) => profile.daily.bestStreak >= 30 },
  { id: 'sector-1', icon: '🌙', name: 'Outpost Secured', desc: `Clear ${SECTORS[0].name}.`, check: ({ profile }) => sectorDone(profile, 0) },
  { id: 'sector-all', icon: '🗺️', name: 'Galactic Cartographer', desc: 'Clear all six sectors of chapter 1.', check: ({ profile }) => chapterDone(profile, 0) },
  { id: 'stars-50', icon: '✨', name: 'Star Collector', desc: 'Earn 50 campaign stars.', check: ({ profile }) => totalStars(profile) >= 50 },
  { id: 'stars-all', icon: '☄️', name: 'Supernova', desc: `Earn all ${chapterMaxStars(0)} stars of chapter 1.`, check: ({ profile }) => chapterStars(profile, 0) >= chapterMaxStars(0) },
  { id: 'sector-7', icon: '❄️', name: 'Ice Breaker', desc: `Clear ${SECTORS[6].name}.`, check: ({ profile }) => sectorDone(profile, 6) },
  { id: 'chapter-2', icon: '🌀', name: 'Through the Gate', desc: 'Clear all six sectors of chapter 2.', check: ({ profile }) => chapterDone(profile, 1) },
  { id: 'stars-every', icon: '💫', name: 'Hypernova', desc: `Earn all ${MAX_STARS} campaign stars.`, check: ({ profile }) => totalStars(profile) >= MAX_STARS },
  { id: 'duel-1', icon: '🤺', name: 'First Rival', desc: 'Win an Alien Duel.', check: ({ profile }) => duel(profile).won >= 1 },
  { id: 'duel-10', icon: '⚔️', name: 'Duelist', desc: 'Win 10 Alien Duels.', check: ({ profile }) => duel(profile).won >= 10 },
  { id: 'duel-streak', icon: '🥇', name: 'Unbeaten', desc: 'Win 3 Alien Duels in a row.', check: ({ profile }) => duel(profile).bestStreak >= 3 },
  { id: 'duel-flawless', icon: '🎯', name: 'Clean Sweep', desc: 'Win an Alien Duel with no mistakes or hints.', check: ({ profile }) => duel(profile).flawless >= 1 },
  { id: 'duel-lightning', icon: '🌩️', name: 'Faster Than Light', desc: 'Beat a rival set to Lightning speed.', check: ({ profile }) => duel(profile).lightning >= 1 },
  { id: 'duel-maw', icon: '🦷', name: 'Maw Slayer', desc: 'Beat The Maw at full strength.', check: ({ profile }) => (duel(profile).byRival.maw?.won || 0) >= 1 },
  { id: 'collector', icon: '🧩', name: 'Archivist', desc: 'Unlock every symbol set.', check: ({ profile }) => SYMBOL_SET_ORDER.every((k) => profile.unlockedSets.includes(k)) },
  // Holidays (data/holidays.js): 3 wins during one event keep its crew.
  { id: 'holiday-spirit', icon: '🎉', name: 'Holiday Spirit', desc: 'Keep a holiday crew: win 3 puzzles during a holiday event.', check: ({ profile }) => (profile.holidays?.kept?.length || 0) >= 1 },
];

export const ACHIEVEMENT_BY_ID = Object.fromEntries(ACHIEVEMENTS.map((a) => [a.id, a]));
