/* ============================================================
   Hint Bank: bought hints, kept on this device.

   - balance: hints bought and not used yet. Never expires.
   - ledger: every store transaction already granted, by its
     transaction id, purchase token and "product@second" key, so a
     purchase is never granted twice (restart, retry, a listener
     firing twice, the same purchase seen through two routes).
   - pending: packs whose payment is pending ("Payment pending"),
     cleared when the store confirms them.
   Stored under its own key, which Settings → Reset all progress
   keeps: bought hints are never wiped with the game progress.

   The Daily Transmission's hint counters are kept here too, per
   date, so replaying a day never hands out fresh free hints.
   ============================================================ */

import { load, save } from './storage.js';
import { emit } from './events.js';
import { normalizeHintState } from '../game/hint-manager.js';

export const BANK_KEY = 'hint-bank';
export const DAILY_HINTS_KEY = 'hint-days';
/** Keys Settings → Reset all progress must keep. */
export const KEEP_ON_RESET = [BANK_KEY, DAILY_HINTS_KEY];
const DAILY_KEEP_DAYS = 70; // the Daily calendar replays the last two months

const emptyBank = () => ({ v: 1, balance: 0, bought: 0, ledger: [], pending: [] });

/**
 * A bank over any load/save pair (tests pass a Map). The default export uses core/storage.js.
 */
export function createHintBank({ read = () => load(BANK_KEY), write = (v) => save(BANK_KEY, v), notify = (d) => emit('hint-bank', d) } = {}) {
  let data = null;
  const get = () => {
    if (!data) {
      const s = read();
      data = { ...emptyBank(), ...(s && typeof s === 'object' ? s : {}) };
      data.balance = Math.max(0, Math.floor(Number(data.balance) || 0));
      data.ledger = Array.isArray(data.ledger) ? data.ledger : [];
      data.pending = Array.isArray(data.pending) ? data.pending : [];
    }
    return data;
  };
  const commit = (detail) => { write(get()); notify({ balance: get().balance, ...detail }); };
  const keysOf = (ids) => (Array.isArray(ids) ? ids : [ids]).filter((k) => k != null && k !== '').map(String);

  return {
    balance: () => get().balance,
    bought: () => get().bought,
    spend(n = 1) {
      const d = get();
      if (d.balance < n) return false;
      d.balance -= n;
      commit({ spent: n });
      return true;
    },
    refund(n = 1) { get().balance += n; commit({ refunded: n }); },
    /** True when any of these ids was granted already. */
    isGranted(ids) { const l = get().ledger; return keysOf(ids).some((k) => l.includes(k)); },
    /**
     * Add a confirmed purchase. `ids`: every id the store gave for it. Returns false (and adds
     * nothing) when it was granted before.
     */
    grant({ ids, productId, hints }) {
      const keys = keysOf(ids);
      const d = get();
      if (!keys.length || !(hints > 0) || keys.some((k) => d.ledger.includes(k))) return false;
      d.ledger.push(...keys);
      d.balance += hints;
      d.bought += hints;
      d.pending = d.pending.filter((p) => p.productId !== productId);
      commit({ granted: hints, productId });
      return true;
    },
    pending: () => get().pending.slice(),
    addPending(productId) {
      const d = get();
      if (!d.pending.some((p) => p.productId === productId)) d.pending.push({ productId, at: Date.now() });
      commit({ pending: productId });
    },
    clearPending(productId) {
      const d = get();
      const before = d.pending.length;
      d.pending = d.pending.filter((p) => p.productId !== productId);
      if (d.pending.length !== before) commit({});
    },
    /** Forget the cached copy (tests, storage reloaded). */
    reload() { data = null; },
  };
}

export const hintBank = createHintBank();

// ---------------- Daily Transmission counters ----------------
/** The counters already used on this date (null when the day was never played). */
export function dailyHintState(date) {
  if (!date) return null;
  const all = load(DAILY_HINTS_KEY) || {};
  return all[date] ? normalizeHintState(all[date]) : null;
}

export function storeDailyHintState(date, state) {
  if (!date) return;
  const all = load(DAILY_HINTS_KEY) || {};
  all[date] = normalizeHintState(state);
  const keys = Object.keys(all).sort();
  while (keys.length > DAILY_KEEP_DAYS) delete all[keys.shift()];
  save(DAILY_HINTS_KEY, all);
}
