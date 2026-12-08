/* ============================================================
   HintManager: one set of hint rules for every mode.

   Three pots, spent in this order:
     1. free   — hints_free_per_game (3) a game, plus the shop's
                 free claim (hints_free_claim_per_game, 1)
     2. ad     — earned by rewarded ads in this game (up to
                 hints_ads_per_game, 10); they end with the game
     3. bank   — bought hints; carried to every game, never expire
   Zen keeps its unlimited hints (hints_zen_unlimited, on by default).

   The per-game counters are a plain object (`state`) that lives in
   the saved game, so quitting and resuming never resets them. The
   Daily Transmission keeps its counters per date as well
   (core/hint-bank.js dailyHints), so replaying a day never resets them.
   No DOM, no storage: easy to unit-test.
   ============================================================ */

export const HINT_CONFIG_DEFAULTS = Object.freeze({
  hints_free_per_game: 3,
  hints_free_claim_per_game: 1,
  hints_ads_per_game: 10,
  hints_ads_enabled: true,
  hints_shop_enabled: true,
  hints_zen_unlimited: true,
});

/** A new puzzle's counters. */
export const newHintState = () => ({ freeUsed: 0, claimed: 0, adsWatched: 0, adHints: 0, bankUsed: 0, used: 0, adTokens: [] });

/** Counters for a game saved before 1.5.0 (only `hints` was kept): the first 3 were free, the rest came from ads. */
export function hintStateFromLegacy(hintsUsed = 0, freePerGame = HINT_CONFIG_DEFAULTS.hints_free_per_game) {
  const s = newHintState();
  s.used = hintsUsed;
  s.freeUsed = Math.min(hintsUsed, freePerGame);
  s.adsWatched = Math.max(0, hintsUsed - freePerGame);
  return s;
}

/** Fill in missing fields (saves from older builds, hand-edited data). */
export function normalizeHintState(s) {
  const base = newHintState();
  if (!s || typeof s !== 'object') return base;
  const n = (v) => (Number.isFinite(v) && v > 0 ? Math.floor(v) : 0);
  return {
    freeUsed: n(s.freeUsed), claimed: n(s.claimed), adsWatched: n(s.adsWatched), adHints: n(s.adHints),
    bankUsed: n(s.bankUsed), used: n(s.used), adTokens: Array.isArray(s.adTokens) ? s.adTokens.slice(-20) : [],
  };
}

/** Coerce Remote Config values (numbers can arrive as strings) and keep them sane. */
export function hintConfig(raw = {}) {
  const c = { ...HINT_CONFIG_DEFAULTS, ...raw };
  const int = (v, def, max) => { const x = Math.floor(Number(v)); return Number.isFinite(x) && x >= 0 ? Math.min(x, max) : def; };
  const bool = (v, def) => (typeof v === 'boolean' ? v : v === 'true' ? true : v === 'false' ? false : def);
  return {
    free: int(c.hints_free_per_game, 3, 81),
    claim: int(c.hints_free_claim_per_game, 1, 10),
    ads: int(c.hints_ads_per_game, 10, 50),
    adsEnabled: bool(c.hints_ads_enabled, true),
    shopEnabled: bool(c.hints_shop_enabled, true),
    zenUnlimited: bool(c.hints_zen_unlimited, true),
  };
}

export const HINT_COOLDOWN_MS = 450;
/** A clock that only moves forward (wall-clock changes can't block or skip the double-tap guard). */
const monotonicNow = () => (typeof performance !== 'undefined' ? performance.now() : Date.now());

export class HintManager {
  /**
   * @param {object}   o
   * @param {object}   o.state    per-game counters (mutated in place; save it with the game)
   * @param {object}   o.bank     { balance(): number, spend(n): boolean }
   * @param {Function} [o.config] () => raw Remote Config values
   * @param {boolean}  [o.zen]    Zen mode
   * @param {Function} [o.now]    clock for the double-tap guard
   * @param {Function} [o.onChange] called after every change (save the game, refresh the badge)
   */
  constructor({ state, bank, config = () => HINT_CONFIG_DEFAULTS, zen = false, now = monotonicNow, onChange = null }) {
    this.state = state;
    this.bank = bank;
    this.config = config;
    this.zen = zen;
    this.now = now;
    this.onChange = onChange;
    this.lastTakeAt = -Infinity;
  }

  get cfg() { return hintConfig(this.config()); }
  get unlimited() { return this.zen && this.cfg.zenUnlimited; }

  get freeLeft() { const c = this.cfg; return Math.max(0, c.free + Math.min(this.state.claimed, c.claim) - this.state.freeUsed); }
  get adLeft() { return this.state.adHints; }
  get bankLeft() { return Math.max(0, this.bank.balance()); }
  /** What the badge shows: hints usable right now. */
  get available() { return this.unlimited ? Infinity : this.freeLeft + this.adLeft + this.bankLeft; }

  get shopEnabled() { return this.cfg.shopEnabled; }
  /** The shop's free hint, once per game. */
  get canClaim() { return this.shopEnabled && this.state.claimed < this.cfg.claim; }
  get claimed() { return this.state.claimed >= this.cfg.claim; }
  get adsEnabled() { return this.cfg.adsEnabled; }
  get adsCap() { return this.cfg.ads; }
  get adsLeft() { return Math.max(0, this.cfg.ads - this.state.adsWatched); }

  /** Claim the free hint. True when it was granted. */
  claim() {
    if (!this.canClaim) return false;
    this.state.claimed++;
    this._changed();
    return true;
  }

  /**
   * One ad watched to the end. `token` identifies the ad (one grant per ad, even if the
   * reward event fires twice). True when a hint was granted.
   */
  earnAdHint(token) {
    if (!this.adsEnabled || this.adsLeft <= 0) return false;
    if (token != null && this.state.adTokens.includes(token)) return false;
    if (token != null) this.state.adTokens = [...this.state.adTokens, token].slice(-20);
    this.state.adsWatched++;
    this.state.adHints++;
    this._changed();
    return true;
  }

  /**
   * Take one hint: free → ad → bank. Returns the pot it came from ('unlimited'|'free'|'ad'|'bank'),
   * or null when none is left or a second tap came within HINT_COOLDOWN_MS.
   */
  take() {
    const t = this.now();
    if (t - this.lastTakeAt < HINT_COOLDOWN_MS) return null;
    let pot = null;
    if (this.unlimited) pot = 'unlimited';
    else if (this.freeLeft > 0) { this.state.freeUsed++; pot = 'free'; }
    else if (this.state.adHints > 0) { this.state.adHints--; pot = 'ad'; }
    else if (this.bankLeft > 0 && this.bank.spend(1)) { this.state.bankUsed++; pot = 'bank'; }
    if (!pot) return null;
    this.lastTakeAt = t;
    this.state.used++;
    this._changed();
    return pot;
  }

  /** Give back a hint taken for nothing (no cell to fill). */
  refund(pot) {
    if (!pot) return;
    if (pot === 'free') this.state.freeUsed = Math.max(0, this.state.freeUsed - 1);
    else if (pot === 'ad') this.state.adHints++;
    else if (pot === 'bank') { this.bank.refund?.(1); this.state.bankUsed = Math.max(0, this.state.bankUsed - 1); }
    this.state.used = Math.max(0, this.state.used - 1);
    this.lastTakeAt = -Infinity;
    this._changed();
  }

  _changed() { this.onChange?.(this); }
}
