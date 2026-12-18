/* ============================================================
   Power-ups: salvaged alien tech, earned by playing.

   No purchases, no ads. They give insight, protection or tempo,
   never a free answer (hints place answers; power-ups don't):
     Probe Scan     common    one 3x3 box gets its true candidate notes
     Glyph Radar    common    every empty cell where a glyph can still go lights up
     Force Shield   uncommon  the next wrong glyph bounces off (no try lost, no star lost)
     Chrono Freeze  uncommon  the puzzle clock stops for 60 s
                              (Alien Duel: Stasis Field, the rival freezes for 20 s)
     Warp Combo     uncommon  45 s of double score; the combo window doesn't run out
     Quantum Sweep  rare      every note on the board corrected at once

   Candidates come from the board as it is (only correct glyphs ever
   stay on it): the engine's basic candidates, narrowed by its sound
   elimination techniques (pointing, pairs, wings...). The solution
   is never read, so a scan can't reveal anything the board doesn't
   already imply.

   This file: the catalog, drop odds, crates, the inventory shape,
   the per-puzzle state shape and PowerupManager (no DOM, no storage).
   The effects on a puzzle live in GameSession (game/session.js); the
   inventory is kept in the profile save (core/profile.js).
   ============================================================ */

import { computeCandidates } from '../engine/sudoku.js';
import { TECHNIQUES, findStepByTechnique } from '../engine/logic.js';

export const POWERUP_ORDER = ['probe', 'radar', 'shield', 'freeze', 'warp', 'sweep'];

export const POWERUPS = {
  probe: { id: 'probe', name: 'Probe Scan', rarity: 'common', target: 'box', desc: 'Tap a 3×3 box: its empty cells get their true notes.' },
  radar: { id: 'radar', name: 'Glyph Radar', rarity: 'common', target: 'glyph', desc: 'Pick a glyph: see every cell where it can still go.' },
  shield: { id: 'shield', name: 'Force Shield', rarity: 'uncommon', desc: 'Your next wrong glyph bounces off. No try, no star lost.' },
  freeze: { id: 'freeze', name: 'Chrono Freeze', rarity: 'uncommon', desc: 'The puzzle clock stops for 60 seconds.' },
  warp: { id: 'warp', name: 'Warp Combo', rarity: 'uncommon', desc: '45 seconds of double score; your combo never runs out.' },
  sweep: { id: 'sweep', name: 'Quantum Sweep', rarity: 'rare', desc: 'Every note on the board corrected at once.' },
};
/** Chrono Freeze in Alien Duel. */
export const STASIS = { id: 'freeze', icon: 'stasis', name: 'Stasis Field', rarity: 'uncommon', desc: 'Your rival freezes for 20 seconds.' };

export const RARITY_LABEL = { common: 'Common', uncommon: 'Uncommon', rare: 'Rare' };
export const MAX_PER_PUZZLE = 3;
export const FREEZE_MS = 60_000;
export const STASIS_MS = 20_000;
export const WARP_MS = 45_000;
export const MAX_OWNED = 99;
/** Never shown in Zen: there are no tries, no clock and no score to protect or boost. */
export const ZEN_HIDDEN = ['shield', 'freeze', 'warp'];

/**
 * Drop odds per difficulty, in percent (common / uncommon / rare). Harder puzzles tilt
 * toward rarer tech. A new difficulty only needs a row here; an unknown one uses BASE_ODDS.
 */
export const BASE_ODDS = Object.freeze({ common: 60, uncommon: 35, rare: 5 });
export const DROP_ODDS = Object.freeze({
  easy: BASE_ODDS,
  medium: Object.freeze({ common: 56, uncommon: 37, rare: 7 }),
  hard: Object.freeze({ common: 51, uncommon: 39, rare: 10 }),
  alien: Object.freeze({ common: 45, uncommon: 41, rare: 14 }),
  ultra: Object.freeze({ common: 40, uncommon: 43, rare: 17 }),
  quantum: Object.freeze({ common: 35, uncommon: 45, rare: 20 }),
});
export const oddsFor = (difficulty) => DROP_ODDS[difficulty] || BASE_ODDS;

/** The one-time welcome gift (every player, new and existing): 2 of each common, 1 of each uncommon. */
export const WELCOME_GIFT = Object.freeze({ probe: 2, radar: 2, shield: 1, freeze: 1, warp: 1 });
/** Daily streak lengths that earn a bonus crate, each time they are reached. */
export const STREAK_CRATES = [3, 7];

const byRarity = (r) => POWERUP_ORDER.filter((id) => POWERUPS[id].rarity === r);

/** A random source: a function returning 0..1, or anything with next() (engine/rng.js). */
const draw = (rng) => (typeof rng === 'function' ? rng() : rng && typeof rng.next === 'function' ? rng.next() : Math.random());

export function rollRarity(difficulty, rng = Math.random) {
  const o = oddsFor(difficulty);
  const total = o.common + o.uncommon + o.rare;
  const r = draw(rng) * total;
  if (r < o.rare) return 'rare';
  if (r < o.rare + o.uncommon) return 'uncommon';
  return 'common';
}

/** One random power-up for a crate. */
export function rollPowerup(difficulty, rng = Math.random) {
  const pool = byRarity(rollRarity(difficulty, rng));
  return pool[Math.min(pool.length - 1, Math.floor(draw(rng) * pool.length))];
}

/**
 * What a win earns. Every win: a Salvage Crate with 1 power-up (2 for a 3-star win).
 * The first 3 stars on a campaign level: +1. A daily streak reaching 3 or 7 days: +1 crate.
 * @param {object} o
 * @param {string} o.difficulty
 * @param {number} o.stars          0..3 (0 where there are no stars: Zen, a lost race)
 * @param {boolean} [o.firstThreeStar]
 * @param {number|null} [o.streak]  the daily streak this win just reached, or null
 * @returns {{ id: string, reason: 'win'|'three-star'|'first-three-star'|'streak' }[]}
 */
export function rollWinRewards({ difficulty, stars = 0, firstThreeStar = false, streak = null }, rng = Math.random) {
  const out = [{ id: rollPowerup(difficulty, rng), reason: 'win' }];
  if (stars >= 3) out.push({ id: rollPowerup(difficulty, rng), reason: 'three-star' });
  if (firstThreeStar) out.push({ id: rollPowerup(difficulty, rng), reason: 'first-three-star' });
  if (streak != null && STREAK_CRATES.includes(streak)) out.push({ id: rollPowerup(difficulty, rng), reason: 'streak', streak });
  return out;
}

// ---------------- Inventory (owned power-ups) ----------------
export const emptyInventory = () => Object.fromEntries(POWERUP_ORDER.map((id) => [id, 0]));

export function normalizeInventory(inv) {
  const out = emptyInventory();
  if (!inv || typeof inv !== 'object') return out;
  for (const id of POWERUP_ORDER) {
    const n = Math.floor(Number(inv[id]));
    out[id] = Number.isFinite(n) && n > 0 ? Math.min(n, MAX_OWNED) : 0;
  }
  return out;
}

/** Add items ({ id: n } or [{ id }]) to an inventory in place. Returns what was really added. */
export function addToInventory(inv, items) {
  const add = Array.isArray(items) ? items.reduce((m, it) => { m[it.id] = (m[it.id] || 0) + 1; return m; }, {}) : items || {};
  const got = {};
  for (const [id, n] of Object.entries(add)) {
    if (!POWERUPS[id] || !(n > 0)) continue;
    const before = inv[id] || 0;
    inv[id] = Math.min(MAX_OWNED, before + Math.floor(n));
    if (inv[id] > before) got[id] = inv[id] - before;
  }
  return got;
}

/** Take one from an inventory in place. True when there was one. */
export function takeFromInventory(inv, id) {
  if (!POWERUPS[id] || !(inv[id] > 0)) return false;
  inv[id]--;
  return true;
}

// ---------------- Per-puzzle state (saved with the game) ----------------
/** used: ids spent this puzzle; shield: armed; blocked: wrong glyphs the shield stopped;
 *  freezeMs / warpMs / stasisMs: time left; radar: the glyph lit up until the next move (0 = off). */
export const newPowerState = () => ({ used: [], shield: false, blocked: 0, freezeMs: 0, warpMs: 0, stasisMs: 0, radar: 0 });

export function normalizePowerState(s) {
  const base = newPowerState();
  if (!s || typeof s !== 'object') return base;
  const ms = (v, max) => (Number.isFinite(v) && v > 0 ? Math.min(Math.round(v), max) : 0);
  return {
    used: Array.isArray(s.used) ? s.used.filter((id) => POWERUPS[id]).slice(0, MAX_PER_PUZZLE) : [],
    shield: !!s.shield,
    blocked: Number.isFinite(s.blocked) && s.blocked > 0 ? Math.floor(s.blocked) : 0,
    freezeMs: ms(s.freezeMs, FREEZE_MS),
    warpMs: ms(s.warpMs, WARP_MS),
    stasisMs: ms(s.stasisMs, STASIS_MS),
    radar: Number.isInteger(s.radar) && s.radar >= 1 && s.radar <= 9 ? s.radar : 0,
  };
}

// ---------------- Scanning ----------------
// The engine's elimination-only techniques (tier 2 and up), simplest first.
const ELIMINATIONS = Object.keys(TECHNIQUES).filter((t) => TECHNIQUES[t].tier >= 2);

/**
 * Candidate masks for every empty cell of `board`: the basic candidates, narrowed by every
 * sound elimination the engine can find (no placements are made, nothing is guessed).
 * Filled cells get 0. Never reads a solution.
 */
export function scanCandidates(board) {
  const cand = computeCandidates(board);
  for (let pass = 0; pass < 200; pass++) {
    let step = null;
    for (const t of ELIMINATIONS) {
      step = findStepByTechnique(t, board, cand);
      if (step && !step.placement && step.eliminations.length) break;
      step = null;
    }
    if (!step) break;
    for (const { idx, value } of step.eliminations) cand[idx] &= ~(1 << (value - 1));
  }
  return cand;
}

// ---------------- Remote switch ----------------
const bool = (v, def) => (typeof v === 'boolean' ? v : v === 'true' ? true : v === 'false' ? false : def);
/** Remote Config `powerups_enabled` (default true): false hides power-ups everywhere. */
export const powerupsEnabled = (raw = {}) => bool(raw?.powerups_enabled, true);

// ---------------- Per-mode catalog ----------------
/** What a power-up looks like in this puzzle (Duel turns Chrono Freeze into Stasis Field). */
export function describePowerup(id, { duel = false } = {}) {
  const base = POWERUPS[id];
  if (!base) return null;
  if (id === 'freeze' && duel) return { ...base, ...STASIS };
  return { ...base, icon: id };
}

/** The power-ups shown in this puzzle, in tray order. */
export function powerupsFor({ zen = false, duel = false } = {}) {
  return POWERUP_ORDER.filter((id) => !(zen && ZEN_HIDDEN.includes(id))).map((id) => describePowerup(id, { duel }));
}

/**
 * One puzzle's power-ups: what is owned, what can be used now, and using one
 * (the session applies the effect, the inventory pays for it).
 */
export class PowerupManager {
  /**
   * @param {object}   o
   * @param {import('./session.js').GameSession} o.session
   * @param {{ count(id): number, spend(id): boolean }} o.inventory
   * @param {Function} [o.config]   () => raw Remote Config values
   * @param {Function} [o.onChange]
   */
  constructor({ session, inventory, config = () => ({}), onChange = null }) {
    this.session = session;
    this.inventory = inventory;
    this.config = config;
    this.onChange = onChange;
  }

  get enabled() { return powerupsEnabled(this.config()); }
  get state() { return this.session.pu; }
  get usedCount() { return this.session.pu.used.length; }
  get left() { return Math.max(0, MAX_PER_PUZZLE - this.usedCount); }
  get duel() { return !!this.session.duel; }
  /** Owned power-ups that can show in this puzzle (the button's badge). */
  get owned() { return this.list().reduce((n, p) => n + p.count, 0); }

  count(id) { return Math.max(0, this.inventory.count(id) || 0); }

  /** Why a power-up can't be used right now, or null when it can. */
  blocker(id) {
    const s = this.session;
    if (!this.enabled) return 'off';
    if (!POWERUPS[id] || (s.zen && ZEN_HIDDEN.includes(id))) return 'hidden';
    if (!s.playing) return 'over';
    const why = s.powerupBlocker(id);
    // Armed, counting down or the race over says so first, even with none left.
    if (why === 'active' || why === 'race-over' || why === 'limit') return why;
    if (this.count(id) <= 0) return 'none';
    return why;
  }

  canUse(id) { return this.blocker(id) == null; }

  /** The tray's rows: every power-up shown in this mode, with its count and state. */
  list() {
    if (!this.enabled) return [];
    return powerupsFor({ zen: this.session.zen, duel: this.duel }).map((p) => ({ ...p, count: this.count(p.id), blocker: this.blocker(p.id) }));
  }

  /**
   * Use one. `target`: the box (0..8) for Probe Scan, the glyph (1..9) for Glyph Radar.
   * Returns the session's result ({ ok: true, ... }) or { ok: false, why }.
   * The power-up is only spent when its effect happened.
   */
  use(id, target) {
    const why = this.blocker(id);
    if (why) return { ok: false, why };
    const r = this.session.usePowerup(id, target);
    if (!r.ok) return r;
    // blocker() just checked that one is owned, and nothing runs in between.
    this.inventory.spend(id);
    this.onChange?.(this);
    return r;
  }
}
