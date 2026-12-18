/* ============================================================
   Player profile: settings, campaign progress, daily streak,
   stats, achievements, unlocked symbol sets, and the saved
   in-progress game. Everything persists through storage.js.
   ============================================================ */

import { load, save, remove, clearAll } from './storage.js';
import { emit } from './events.js';
import { ACHIEVEMENTS } from '../data/achievements.js';
import { SECTORS, STARTER_SETS, OLD_SET_KEYS, levelKey, starsFor, LEVELS_PER_SECTOR } from '../data/sectors.js';
import { SYMBOL_SETS } from '../data/symbols.js';
import { todayStr, addDays } from './time.js';
import { KEEP_ON_RESET } from './hint-bank.js';
import { newlyUnlocked, resolveChoice, CLASSIC } from '../data/species.js';
import { emptyInventory, normalizeInventory, addToInventory, takeFromInventory, rollWinRewards, WELCOME_GIFT } from '../game/powerups.js';
import { activeHoliday, eventId, isHoliday, HOLIDAY_WINS } from '../data/holidays.js';

const PROFILE_KEY = 'profile';
const SAVED_GAME_KEY = 'saved-game';
export const DIFFS = ['easy', 'medium', 'hard', 'alien', 'ultra', 'quantum'];
/**
 * ULTRA and Quantum Entanglements open with one win at the difficulty below them, in any mode
 * (winsAt). Nothing is stored per unlock, so a save that already has the win finds them open.
 * The campaign's last two sectors use them whatever this says (sectors open by progress).
 */
export const DIFFICULTY_GATE = { ultra: 'alien', quantum: 'ultra' };

export const DEFAULT_SETTINGS = {
  sfx: true,
  sfxVolume: 0.8,
  music: true,
  musicVolume: 0.6,
  haptics: true,
  symbolSet: 'encounters',
  sectorSymbols: true,     // campaign uses each sector's own symbol set
  difficultyAliens: true,  // quick/zen/daily use each difficulty's lineup (soft -> gnarly)
  easyPalette: 'moonstone', // Easy difficulty colors (data/themes.js EASY_PALETTES)
  lineups: {},             // per difficulty: 'classic' (or missing) or a new species key (data/species.js)
  highlightPeers: true,
  highlightSame: true,
  constellation: true,
  showTimer: true,
  autoRemoveNotes: true,
  inputMode: 'cell',       // 'cell' = tap cell then glyph; 'glyph' = arm a glyph then tap cells
  reduceMotion: false,
  graphics: 'auto',        // 'auto' | 'low' | 'medium' | 'high' | 'ultra' (ui/graphics.js)
  renderScale: 'auto',     // 'auto' | 1 | 0.75 | 0.5: resolution of the animated star field and sparks
  frameCap: 'auto',        // 'auto' | 30 | 60 | 120: frame rate of those animations
  bgMotion: true,          // slow drift of the space backdrop
  glowEffects: true,       // glow pulses and frosted-glass blur
  cosmos: 'full',          // 'full' | 'calm' | 'off': the living cosmos behind the menus (ui/cosmos.js)
  tiltParallax: false,     // phones: the sky shifts a few pixels with device tilt (ui/tilt.js)
  textSize: 'auto',        // 'auto' (follow the phone) | 1 | 1.15 | 1.3 | 1.5 (platform/textsize.js)
  crashReports: true,      // send crash reports when Sentry / Crashlytics are set up (platform/crash.js)
  quickDifficulty: 'medium',
  tries: 25,               // mistakes allowed per puzzle: 3, 5, 10 or 25
  seenTutorial: false,
  seenHintTip: false,      // the one-time tip pointing at the Hint button (play.js)
  duel: null,              // Alien Duel setup (see DUEL_DEFAULTS in game/rival.js)
};

const emptyDuelStats = () => ({ played: 0, won: 0, streak: 0, bestStreak: 0, flawless: 0, lightning: 0, byRival: {} });
// zenDuelWins: Zen and Duel wins at this difficulty. They stay out of the stats above (won, played...)
// but count toward the difficulty's new species (winsAt).
const emptyDiffStats = () => ({ played: 0, won: 0, perfect: 0, bestMs: null, totalWinMs: 0, streak: 0, bestStreak: 0, bestScore: 0, zenDuelWins: 0 });

function defaultProfile() {
  return {
    version: 1,
    createdAt: Date.now(),
    settings: { ...DEFAULT_SETTINGS, lineups: {} },
    campaign: { levels: {} },               // "s-l" -> { stars, bestMs }
    daily: { completed: {}, streak: 0, bestStreak: 0, lastStreakDate: null },
    stats: {
      byDiff: Object.fromEntries(DIFFS.map((d) => [d, emptyDiffStats()])),
      totals: { notes: 0, hints: 0, mistakes: 0, playMs: 0, zenWins: 0, zenPlayed: 0, gamesStarted: 0, bestCombo: 0, encounters: 0 },
      duel: emptyDuelStats(),
    },
    achievements: {},                        // id -> unlocked timestamp
    playerName: '',                          // the answer to the visitors' "Who are you?"
    lastAnswer: '',
    unlockedSets: [...STARTER_SETS],
    powerups: defaultPowerups(),             // see "Power-ups" at the end of this file
    holidays: defaultHolidays(),             // see "Holidays" at the end of this file
  };
}

let profile = null;

/** Merge a stored profile over defaults so new fields always exist. */
function hydrate(stored) {
  const base = defaultProfile();
  if (!stored || typeof stored !== 'object') return base;
  const p = { ...base, ...stored };
  p.settings = { ...base.settings, ...(stored.settings || {}) };
  const picks = p.settings.lineups;
  p.settings.lineups = picks && typeof picks === 'object' && !Array.isArray(picks) ? { ...picks } : {};
  p.campaign = { ...base.campaign, ...(stored.campaign || {}) };
  p.daily = { ...base.daily, ...(stored.daily || {}) };
  p.stats = {
    byDiff: Object.fromEntries(DIFFS.map((d) => [d, { ...emptyDiffStats(), ...(stored.stats?.byDiff?.[d] || {}) }])),
    totals: { ...base.stats.totals, ...(stored.stats?.totals || {}) },
    duel: { ...emptyDuelStats(), ...(stored.stats?.duel || {}), byRival: { ...(stored.stats?.duel?.byRival || {}) } },
  };
  p.achievements = { ...(stored.achievements || {}) };
  p.powerups = hydratePowerups(stored.powerups);
  p.holidays = hydrateHolidays(stored.holidays);
  const migrate = (k) => OLD_SET_KEYS[k] || k;
  p.unlockedSets = Array.from(new Set([...STARTER_SETS, ...(stored.unlockedSets || []).map(migrate)])).filter((k) => SYMBOL_SETS[k]);
  p.settings.symbolSet = migrate(p.settings.symbolSet);
  syncUnlocks(p);
  // A kept holiday crew is a lineup the player may pick too (data/holidays.js).
  const usable = (k) => p.unlockedSets.includes(k) || p.holidays.kept.includes(k);
  if (!SYMBOL_SETS[p.settings.symbolSet] || !usable(p.settings.symbolSet)) p.settings.symbolSet = 'encounters';
  return p;
}

/** Lineups earned in the campaign, recomputed from progress (safe after any change to the rules). */
function syncUnlocks(p) {
  const done = (s, l) => !!p.campaign.levels[levelKey(s, l)];
  for (const sec of SECTORS) {
    const reached = sec.id === 0 || done(sec.id - 1, LEVELS_PER_SECTOR - 1);
    if (reached && sec.unlocksSet && !p.unlockedSets.includes(sec.unlocksSet)) p.unlockedSets.push(sec.unlocksSet);
    if (sec.rewardSet && done(sec.id, LEVELS_PER_SECTOR - 1) && !p.unlockedSets.includes(sec.rewardSet)) p.unlockedSets.push(sec.rewardSet);
  }
}

export function initProfile() {
  profile = hydrate(load(PROFILE_KEY));
  persist();
  return profile;
}

export function getProfile() { return profile; }
export function persist() { save(PROFILE_KEY, profile); }

// ---------------- Settings ----------------
export function settings() { return profile.settings; }

export function setSetting(key, value) {
  if (profile.settings[key] === value) return;
  profile.settings[key] = value;
  persist();
  emit('settings', { key, value });
}

// ---------------- New species (lineup per difficulty) ----------------
/** Wins at a difficulty in any mode: Quick Play, Campaign and Daily (stats) plus Zen and Duel. */
export function winsAt(difficulty) {
  const s = profile.stats.byDiff[difficulty];
  return s ? (s.won || 0) + (s.zenDuelWins || 0) : 0;
}

/** The new species the player picked for a difficulty, if it is unlocked; null means classic. */
export function isDifficultyOpen(difficulty) {
  const below = DIFFICULTY_GATE[difficulty];
  return !below || winsAt(below) > 0;
}

export function chosenLineup(difficulty) {
  return resolveChoice(difficulty, profile.settings.lineups?.[difficulty], winsAt(difficulty));
}

/** Pick the lineup for a difficulty: 'classic' or one of its new species. */
export function setLineupChoice(difficulty, key) {
  const next = { ...(profile.settings.lineups || {}) };
  if (!key || key === CLASSIC) delete next[difficulty];
  else next[difficulty] = key;
  setSetting('lineups', next);
}

// ---------------- Symbol sets ----------------
export function isSetUnlocked(key) { return profile.unlockedSets.includes(key); }

function unlockSet(key, unlocked) {
  if (!key || isSetUnlocked(key)) return;
  profile.unlockedSets.push(key);
  unlocked.push(key);
}

// ---------------- Campaign ----------------
export function levelRecord(sector, level) { return profile.campaign.levels[levelKey(sector, level)] || null; }

export function isLevelUnlocked(sector, level) {
  if (sector === 0 && level === 0) return true;
  if (level > 0) return !!levelRecord(sector, level - 1);
  return isSectorUnlocked(sector);
}

export function isSectorUnlocked(sector) {
  if (sector === 0) return true;
  return !!levelRecord(sector - 1, LEVELS_PER_SECTOR - 1);
}

export function sectorStars(sector) {
  let n = 0;
  for (let l = 0; l < LEVELS_PER_SECTOR; l++) n += levelRecord(sector, l)?.stars || 0;
  return n;
}

export function totalStars() {
  return Object.values(profile.campaign.levels).reduce((n, l) => n + (l.stars || 0), 0);
}

/** The next campaign level the player hasn't finished, for "Continue campaign". */
export function nextCampaignLevel() {
  for (const s of SECTORS) {
    for (let l = 0; l < LEVELS_PER_SECTOR; l++) {
      if (!levelRecord(s.id, l)) return isLevelUnlocked(s.id, l) ? { sector: s.id, level: l } : null;
    }
  }
  return null;
}

// ---------------- Daily ----------------
export function dailyRecord(date) { return profile.daily.completed[date] || null; }

/** Current streak, counting only if it's still alive (finished today or yesterday). */
export function currentStreak() {
  const d = profile.daily;
  if (!d.lastStreakDate) return 0;
  const today = todayStr();
  if (d.lastStreakDate === today || d.lastStreakDate === addDays(today, -1)) return d.streak;
  return 0;
}

// ---------------- Results ----------------
/**
 * Record a finished (won or lost) game.
 * result: { mode: 'quick'|'campaign'|'daily'|'zen'|'duel', difficulty, won, ms, mistakes, hints (= hintsUsed),
 *           revived, notes, sector?, level?, date?, abandoned? }
 * Returns { stars, newBest, prevBest, achievements: [def], unlockedSets: [key], newSpecies: [key], streak,
 *           holiday: null | { key, wins, kept, justKept } (a win while a holiday event is on) }.
 */
export function recordResult(result) {
  const out = { stars: 0, newBest: false, prevBest: null, newHighScore: false, achievements: [], unlockedSets: [], newSpecies: [], streak: null, holiday: null };
  const winsBefore = winsAt(result.difficulty);
  const t = profile.stats.totals;
  t.bestCombo = Math.max(t.bestCombo || 0, result.bestCombo || 0);
  t.notes += result.notes || 0;
  t.hints += result.hints || 0;
  t.mistakes += result.mistakes || 0;
  t.playMs += result.ms || 0;

  if (result.mode === 'zen') {
    t.zenPlayed++;
    if (result.won) t.zenWins++;
  } else if (result.mode !== 'duel') {
    const s = profile.stats.byDiff[result.difficulty];
    if (s) {
      s.played++;
      if (result.won) {
        s.won++;
        s.totalWinMs += result.ms;
        s.streak++;
        s.bestStreak = Math.max(s.bestStreak, s.streak);
        if (result.mistakes === 0 && result.hints === 0) s.perfect++;
        out.prevBest = s.bestMs;
        if (s.bestMs == null || result.ms < s.bestMs) { s.bestMs = result.ms; out.newBest = true; }
        if ((result.score || 0) > (s.bestScore || 0)) { out.newHighScore = (s.bestScore || 0) > 0; s.bestScore = result.score; }
      } else {
        s.streak = 0;
      }
    }
  }
  if (result.won && (result.mode === 'zen' || result.mode === 'duel') && profile.stats.byDiff[result.difficulty]) {
    profile.stats.byDiff[result.difficulty].zenDuelWins++;
  }
  out.newSpecies = newlyUnlocked(result.difficulty, winsBefore, winsAt(result.difficulty));

  if (result.won) {
    out.stars = starsFor(result);
    if (result.mode === 'campaign') {
      const key = levelKey(result.sector, result.level);
      const prev = profile.campaign.levels[key];
      profile.campaign.levels[key] = {
        stars: Math.max(prev?.stars || 0, out.stars),
        bestMs: prev?.bestMs != null ? Math.min(prev.bestMs, result.ms) : result.ms,
        hints: fewestHints(prev, result),
      };
      // Finishing the last level of a sector opens the next one and its lineup;
      // the final sector also awards the Cosmic Mix.
      if (result.level === LEVELS_PER_SECTOR - 1) {
        const next = SECTORS[result.sector + 1];
        if (next) unlockSet(next.unlocksSet, out.unlockedSets);
        unlockSet(SECTORS[result.sector]?.rewardSet, out.unlockedSets);
      }
    }
    if (result.mode === 'daily' && result.date) {
      const prev = profile.daily.completed[result.date];
      profile.daily.completed[result.date] = {
        ms: prev ? Math.min(prev.ms, result.ms) : result.ms,
        stars: Math.max(prev?.stars || 0, out.stars),
        hints: fewestHints(prev, result),
      };
      // Streaks only grow when the puzzle is finished on its own day.
      const d = profile.daily;
      if (result.date === todayStr()) {
        if (d.lastStreakDate === result.date) { /* already counted today */ }
        else if (d.lastStreakDate === addDays(result.date, -1)) d.streak++;
        else d.streak = 1;
        d.lastStreakDate = result.date;
        d.bestStreak = Math.max(d.bestStreak, d.streak);
      }
      out.streak = currentStreak();
    }
  }

  if (result.won) out.holiday = recordHolidayWin();

  out.achievements = evaluateAchievements(result);
  persist();
  if (out.unlockedSets.length) emit('sets-unlocked', out.unlockedSets);
  if (out.newSpecies.length) emit('species-unlocked', out.newSpecies);
  if (out.holiday?.justKept) emit('holiday-kept', out.holiday.key);
  return out;
}

/** Hints used in the best (fewest-hint) win of a level or day. */
function fewestHints(prev, result) {
  const n = result.hintsUsed ?? result.hints ?? 0;
  return prev?.hints != null ? Math.min(prev.hints, n) : n;
}

/** Check every locked achievement; unlock and return the new ones. */
export function evaluateAchievements(result = null) {
  const fresh = [];
  for (const a of ACHIEVEMENTS) {
    if (profile.achievements[a.id]) continue;
    let ok = false;
    try { ok = !!a.check({ profile, result }); } catch { ok = false; }
    if (ok) {
      profile.achievements[a.id] = Date.now();
      fresh.push(a);
    }
  }
  if (fresh.length) {
    persist();
    // Wins list new achievements on the result card; everything else gets a toast.
    if (!result?.won) emit('achievements', fresh);
  }
  return fresh;
}

// ---------------- Alien Duel ----------------
/**
 * Record how a duel ended, once per duel: when the player or the rival finishes
 * first (or the player gives up).
 * duel: { rival: id ('blip'|'zorp'|'vex'|'maw'|'custom'), beat: boolean, ms, speed, clean }
 * Returns the achievements it unlocked.
 */
export function recordDuel(duel) {
  const d = profile.stats.duel;
  const r = d.byRival[duel.rival] || (d.byRival[duel.rival] = { played: 0, won: 0, bestMs: null });
  d.played++;
  r.played++;
  if (duel.beat) {
    d.won++;
    r.won++;
    d.streak++;
    d.bestStreak = Math.max(d.bestStreak, d.streak);
    if (duel.ms != null && (r.bestMs == null || duel.ms < r.bestMs)) r.bestMs = duel.ms;
    if (duel.clean) d.flawless++;
    if (duel.speed >= 5) d.lightning++;
  } else {
    d.streak = 0;
  }
  persist();
  // A win shows its achievements on the result card (no toast), like any other win.
  return evaluateAchievements(duel.beat ? { won: true, duelOnly: true } : null);
}
export function duelStats() { return profile.stats.duel; }

// ---------------- The visitors ----------------
export function playerName() { return profile.playerName || ''; }

/** Remember how the player answered "Who are you?". */
export function recordEncounter({ name, answer }) {
  const clean = String(name || '').replace(/\s+/g, ' ').trim().slice(0, 24);
  if (clean) profile.playerName = clean;
  profile.lastAnswer = answer || (clean ? 'name' : '');
  profile.stats.totals.encounters = (profile.stats.totals.encounters || 0) + 1;
  persist();
  return evaluateAchievements(null);
}

export function countGameStarted() {
  profile.stats.totals.gamesStarted++;
  persist();
}

// ---------------- Saved game ----------------
export function loadSavedGame() { return load(SAVED_GAME_KEY); }
export function storeSavedGame(snapshot) { save(SAVED_GAME_KEY, snapshot); }
export function clearSavedGame() { remove(SAVED_GAME_KEY); }

// ---------------- Reset ----------------
export async function resetEverything() {
  const keepSettings = { ...profile.settings, seenTutorial: true, seenHintTip: true };
  const keepPowerups = powerupsAfterReset(profile.powerups);
  await clearAll({ keep: KEEP_ON_RESET }); // bought hints survive a reset
  profile = defaultProfile();
  profile.settings = { ...profile.settings, ...keepSettings, symbolSet: 'encounters', lineups: {} };
  profile.powerups = keepPowerups;
  persist();
  emit('profile-reset');
}

// ============================================================
// Power-ups: earned by playing (rules and odds in game/powerups.js).
// The owned power-ups and the one-time welcome gift flag live here,
// in the profile save. Reset clears earned power-ups but remembers
// that the welcome gift was given (it is once per player).
// ============================================================
function defaultPowerups() {
  return { v: 1, inv: emptyInventory(), welcomeGiven: false, welcomeSeen: false, earned: 0, used: 0 };
}

function hydratePowerups(stored) {
  const base = defaultPowerups();
  if (!stored || typeof stored !== 'object') return base;
  const n = (v) => (Number.isFinite(v) && v > 0 ? Math.floor(v) : 0);
  return {
    ...base,
    inv: normalizeInventory(stored.inv),
    welcomeGiven: !!stored.welcomeGiven,
    welcomeSeen: !!stored.welcomeSeen,
    earned: n(stored.earned),
    used: n(stored.used),
  };
}

function powerupsAfterReset(prev) {
  const p = defaultPowerups();
  if (prev?.welcomeGiven) { p.welcomeGiven = true; p.welcomeSeen = true; }
  return p;
}

function pups() {
  if (!profile.powerups || !profile.powerups.inv) profile.powerups = hydratePowerups(profile.powerups);
  return profile.powerups;
}

/** How many of a power-up the player owns. */
export function powerupCount(id) { return pups().inv[id] || 0; }
/** Every owned power-up: { probe: 2, ... } (a copy). */
export function powerupInventory() { return { ...pups().inv }; }

/** Take one (it was used). True when there was one. */
export function spendPowerup(id) {
  const p = pups();
  if (!takeFromInventory(p.inv, id)) return false;
  p.used++;
  persist();
  emit('powerups', { spent: id });
  return true;
}

/** Add power-ups ([{ id }] or { id: n }). Returns what was really added ({ id: n }). */
export function grantPowerups(items, { earned = true } = {}) {
  const p = pups();
  const got = addToInventory(p.inv, items);
  const n = Object.values(got).reduce((a, b) => a + b, 0);
  if (!n) return got;
  if (earned) p.earned += n;
  persist();
  emit('powerups', { granted: got });
  return got;
}

/** The inventory the play screen hands to PowerupManager. */
export const powerupStore = { count: powerupCount, spend: spendPowerup };

/**
 * The one-time welcome gift (2 of each common, 1 of each uncommon), for new and existing
 * players alike. Returns the gift the first time, null after that.
 */
export function giveWelcomeGift() {
  const p = pups();
  if (p.welcomeGiven) return null;
  p.welcomeGiven = true;
  addToInventory(p.inv, WELCOME_GIFT);
  persist();
  emit('powerups', { granted: { ...WELCOME_GIFT }, welcome: true });
  return { ...WELCOME_GIFT };
}
/** The tray thanks the player for the gift once. */
export function welcomeGiftUnseen() { const p = pups(); return p.welcomeGiven && !p.welcomeSeen; }
export function markWelcomeGiftSeen() {
  const p = pups();
  if (p.welcomeSeen) return;
  p.welcomeSeen = true;
  persist();
}

/** Read before recordResult(): what a win's bonus crates are measured against. */
export function powerupWinContext(result) {
  return {
    prevStars: result.mode === 'campaign' ? levelRecord(result.sector, result.level)?.stars || 0 : 0,
    lastStreakDate: profile.daily.lastStreakDate,
  };
}

/**
 * The Salvage Crate for a win, added to the inventory. Call after recordResult().
 * @param {object} result  what recordResult() got
 * @param {object} res     what recordResult() returned
 * @param {object} before  powerupWinContext(result), read before recordResult()
 * @param {object} [o]     { rng: random source, noStars: true when stars don't apply (a lost race) }
 * @returns {{ id, reason }[]} the items (empty when there was no win)
 */
export function awardWinPowerups(result, res, before, { rng = Math.random, noStars = false } = {}) {
  if (!result?.won) return [];
  const stars = result.mode === 'zen' || noStars ? 0 : res?.stars || 0;
  const firstThreeStar = result.mode === 'campaign' && stars === 3 && (before?.prevStars || 0) < 3;
  const d = profile.daily;
  const streakGrew = result.mode === 'daily' && d.lastStreakDate === result.date && before?.lastStreakDate !== result.date;
  const items = rollWinRewards({ difficulty: result.difficulty, stars, firstThreeStar, streak: streakGrew ? d.streak : null }, rng);
  grantPowerups(items);
  return items;
}

// ============================================================
// Holidays (data/holidays.js): wins during each year's event, and
// the crews kept for good (3 wins in one event, any mode). A kept
// crew can be picked as the player's lineup (settings.symbolSet).
//   holidays: { v: 1, kept: ['frostlight'], wins: { 'frostlight-2026': 2 } }
// ============================================================
function defaultHolidays() {
  return { v: 1, kept: [], wins: {} };
}

function hydrateHolidays(stored) {
  const base = defaultHolidays();
  if (!stored || typeof stored !== 'object') return base;
  const kept = Array.isArray(stored.kept) ? [...new Set(stored.kept.filter(isHoliday))] : [];
  const wins = {};
  if (stored.wins && typeof stored.wins === 'object' && !Array.isArray(stored.wins)) {
    for (const [id, n] of Object.entries(stored.wins)) {
      const m = /^([a-z]+)-(\d{4})$/.exec(id);
      if (m && isHoliday(m[1]) && Number.isFinite(n) && n > 0) wins[id] = Math.floor(n);
    }
  }
  return { ...base, kept, wins };
}

function hols() {
  if (!profile.holidays || !Array.isArray(profile.holidays.kept)) profile.holidays = hydrateHolidays(profile.holidays);
  return profile.holidays;
}

/** A win just happened: count it toward the event that is on (if any). Returns its progress or null. */
function recordHolidayWin(date = new Date()) {
  const ev = activeHoliday(date);
  if (!ev) return null;
  const h = hols();
  const id = eventId(ev.key, date);
  h.wins[id] = (h.wins[id] || 0) + 1;
  const justKept = h.wins[id] >= HOLIDAY_WINS && !h.kept.includes(ev.key);
  if (justKept) h.kept.push(ev.key);
  return { key: ev.key, wins: h.wins[id], kept: h.kept.includes(ev.key), justKept };
}

/** The holiday crews kept for good, in the order they were kept. */
export function keptHolidays() { return [...hols().kept]; }
export function isHolidayKept(key) { return hols().kept.includes(key); }
/** Wins toward a holiday's event in the year `date` belongs to, and whether its crew is kept. */
export function holidayProgress(key, date = new Date()) {
  return { wins: hols().wins[eventId(key, date)] || 0, kept: isHolidayKept(key) };
}
