/* ============================================================
   Paid hint packs (consumable in-app products).

   One BillingAdapter interface, three implementations:
   - RevenueCat (@revenuecat/purchases-capacitor) on iOS and Android,
     when the build has its public SDK key (VITE_REVENUECAT_IOS_KEY /
     VITE_REVENUECAT_ANDROID_KEY in .env, never in source).
   - A mock store for end-to-end tests (web build, #e2e + ?store=mock).
   - None: web, desktop and builds without a key. Paid packs hide;
     free hints and the free claim stay.

   Adapter: {
     name,
     products(ids)  → [{ id, price }]          price = the store's localized string
     purchase(id)   → { status: 'purchased'|'pending'|'cancelled'|'failed', tx?, message? }
     transactions() → [{ id, token, productId, date }]   every confirmed one-time purchase
     onChange(cb)                               the store saw new transactions
   }

   Hints are added to the bank only after the store confirms the
   purchase, and only once per purchase (core/hint-bank.js ledger).
   RevenueCat finishes (iOS) and consumes (Android) each purchase
   after its server has recorded it, so a pack can be bought again;
   set the three products as "Consumable" in the RevenueCat
   dashboard (store-launch/iap-setup.md).
   Pending payments are granted when they complete, even on a later
   launch: every start (and every store update) compares the store's
   transactions with the ledger and grants what's missing.
   ============================================================ */

import { isNative, platform } from './native.js';
import { hintBank } from '../core/hint-bank.js';
import { emit } from '../core/events.js';

export const HINT_PACKS = Object.freeze([
  { id: 'hints_3', hints: 3 },
  { id: 'hints_5', hints: 5 },
  { id: 'hints_10', hints: 10, best: true },
]);
const PACK = Object.fromEntries(HINT_PACKS.map((p) => [p.id, p]));
export const packById = (id) => PACK[id] || null;

const env = import.meta.env || {};
const MOCK_STORE = !isNative && typeof location !== 'undefined' && location.hash.includes('e2e') && /[?&]store=mock\b/.test(location.search);

const state = {
  adapter: null,
  status: 'off',      // 'off' | 'loading' | 'ready' | 'error'
  products: {},       // id -> { id, price }
  busy: false,
  started: null,
};

/** Can this build sell hint packs at all? (Decided at build time: platform + key, or the test mock.) */
export function billingSupported() {
  if (MOCK_STORE) return true;
  if (!isNative) return false;
  return !!revenueCatKey();
}

function revenueCatKey() {
  if (platform === 'ios') return env.VITE_REVENUECAT_IOS_KEY || '';
  if (platform === 'android') return env.VITE_REVENUECAT_ANDROID_KEY || '';
  return '';
}

export const billingStatus = () => state.status;
export const packPrice = (id) => state.products[id]?.price || null;
export const purchaseInProgress = () => state.busy;

/** Ledger keys for one transaction: id, purchase token, and product + purchase second. */
export function txKeys(tx) {
  const sec = tx.date ? Math.round(Date.parse(tx.date) / 1000) : null;
  return [tx.id, tx.token, Number.isFinite(sec) ? `${tx.productId}@${sec}` : null].filter(Boolean);
}

/** Grant every confirmed pack the ledger hasn't seen. Returns the hints added. */
export function grantTransactions(txs, bank = hintBank) {
  let added = 0;
  for (const tx of txs || []) {
    const pack = PACK[tx.productId];
    if (!pack) continue;
    if (bank.grant({ ids: txKeys(tx), productId: tx.productId, hints: pack.hints })) added += pack.hints;
  }
  return added;
}

/** Start the store (once, at boot): products, then grant anything unfinished. Never throws. */
export function initBilling() {
  if (state.started) return state.started;
  state.started = (async () => {
    if (!billingSupported()) return;
    state.status = 'loading';
    emit('billing', state.status);
    try {
      state.adapter = MOCK_STORE ? mockAdapter() : await revenueCatAdapter(revenueCatKey());
      state.adapter.onChange((txs) => announce(grantTransactions(txs)));
      await reconcile();
      await refreshProducts();
    } catch (err) {
      console.warn('[billing] init failed', err);
      state.status = 'error';
      emit('billing', state.status);
    }
  })();
  return state.started;
}

/** (Re)load prices; called again when the Supply Drop opens after a failure. */
export async function refreshProducts() {
  if (!state.adapter) return;
  try {
    const list = await state.adapter.products(HINT_PACKS.map((p) => p.id));
    state.products = Object.fromEntries(list.filter((p) => PACK[p.id] && p.price).map((p) => [p.id, p]));
    state.status = Object.keys(state.products).length ? 'ready' : 'error';
  } catch (err) {
    console.warn('[billing] products failed', err);
    state.status = 'error';
  }
  emit('billing', state.status);
}

/** Compare the store's transactions with the ledger; grant what's missing (pending payments that completed). */
export async function reconcile() {
  if (!state.adapter) return 0;
  try {
    const added = grantTransactions(await state.adapter.transactions());
    announce(added);
    return added;
  } catch (err) {
    console.warn('[billing] reconcile failed', err);
    return 0;
  }
}

function announce(added) {
  if (added > 0) emit('hints-arrived', added);
}

const FRIENDLY = {
  network: "Couldn't reach the store. Check your connection and try again.",
  generic: 'The purchase did not go through. You were not charged.',
};

/**
 * Buy one pack. Resolves to { status, added, message }:
 *   purchased — store confirmed; `added` hints are in the bank
 *   pending   — payment pending; the hints arrive when it completes
 *   cancelled — the player backed out; nothing changed
 *   failed    — nothing changed; `message` says why in plain words
 */
export async function buyPack(id) {
  const pack = PACK[id];
  if (!pack || !state.adapter || !state.products[id]) return { status: 'failed', added: 0, message: 'This pack is not available right now.' };
  if (state.busy) return { status: 'failed', added: 0, message: 'A purchase is already in progress.' };
  state.busy = true;
  emit('billing', state.status);
  try {
    const res = await state.adapter.purchase(id);
    if (res.status === 'purchased') {
      hintBank.clearPending(id);
      let added = grantTransactions(res.tx ? [res.tx] : []);
      if (res.all) added += grantTransactions(res.all);
      announceLater();
      return { status: 'purchased', added };
    }
    if (res.status === 'pending') { hintBank.addPending(id); return { status: 'pending', added: 0 }; }
    if (res.status === 'cancelled') return { status: 'cancelled', added: 0 };
    return { status: 'failed', added: 0, message: res.network ? FRIENDLY.network : FRIENDLY.generic };
  } catch (err) {
    console.warn('[billing] purchase failed', err);
    return { status: 'failed', added: 0, message: FRIENDLY.generic };
  } finally {
    state.busy = false;
    emit('billing', state.status);
  }
}

// A purchase can also complete other pending ones; check the full list once it settles.
function announceLater() { setTimeout(() => { reconcile(); }, 1500); }

// ---------------- RevenueCat ----------------
async function revenueCatAdapter(apiKey) {
  const { Purchases, PRODUCT_CATEGORY, PURCHASES_ERROR_CODE } = await import('@revenuecat/purchases-capacitor');
  await Purchases.configure({ apiKey });
  const raw = {};
  const mapTx = (t) => ({ id: t.transactionIdentifier, token: t.purchaseToken || null, productId: t.productIdentifier, date: t.purchaseDate });
  return {
    name: 'revenuecat',
    async products(ids) {
      const { products } = await Purchases.getProducts({ productIdentifiers: ids, type: PRODUCT_CATEGORY.NON_SUBSCRIPTION });
      for (const p of products) raw[p.identifier] = p;
      return products.map((p) => ({ id: p.identifier, price: p.priceString }));
    },
    async purchase(id) {
      try {
        const r = await Purchases.purchaseStoreProduct({ product: raw[id] });
        return {
          status: 'purchased',
          tx: r.transaction ? mapTx(r.transaction) : null,
          all: (r.customerInfo?.nonSubscriptionTransactions || []).map(mapTx),
        };
      } catch (e) {
        if (e?.userCancelled || e?.code === PURCHASES_ERROR_CODE.PURCHASE_CANCELLED_ERROR) return { status: 'cancelled' };
        if (e?.code === PURCHASES_ERROR_CODE.PAYMENT_PENDING_ERROR) return { status: 'pending' };
        const network = e?.code === PURCHASES_ERROR_CODE.NETWORK_ERROR || e?.code === PURCHASES_ERROR_CODE.OFFLINE_CONNECTION_ERROR;
        return { status: 'failed', network, message: e?.message };
      }
    },
    async transactions() {
      const { customerInfo } = await Purchases.getCustomerInfo();
      return (customerInfo?.nonSubscriptionTransactions || []).map(mapTx);
    },
    onChange(cb) {
      Purchases.addCustomerInfoUpdateListener((info) => cb((info?.nonSubscriptionTransactions || []).map(mapTx))).catch(() => {});
    },
  };
}

// ---------------- Mock store (tests) ----------------
// window.__alienMockStore = { next: 'success' | 'pending' | 'cancel' | 'fail' | 'offline', completePending({ closed }), state() }
// Kept in localStorage (outside the game's keys) so "pending, granted on a later launch" can be tested across reloads.
function mockAdapter() {
  const KEY = 'alien-sudoku-test:mock-store';
  const PRICES = { hints_3: '$1.99', hints_5: '$2.99', hints_10: '$4.99' };
  const read = () => { try { return JSON.parse(localStorage.getItem(KEY)) || { txs: [], pending: [], n: 0 }; } catch { return { txs: [], pending: [], n: 0 }; } };
  const write = (s) => localStorage.setItem(KEY, JSON.stringify(s));
  const listeners = [];
  const control = window.__alienMockStore || (window.__alienMockStore = {});
  control.state = read;
  // { closed: true }: the payment cleared while the game was closed (no live store update).
  control.completePending = ({ closed = false } = {}) => {
    const s = read();
    s.txs.push(...s.pending);
    s.pending = [];
    write(s);
    if (!closed) listeners.forEach((cb) => cb(s.txs));
  };
  const newTx = (productId) => {
    const s = read();
    s.n++;
    write(s);
    return { id: `mock-tx-${s.n}-${Date.now()}`, token: null, productId, date: new Date(Date.now() + s.n * 1000).toISOString() };
  };
  return {
    name: 'mock',
    async products(ids) { return ids.map((id) => ({ id, price: PRICES[id] })); },
    async purchase(id) {
      await new Promise((r) => setTimeout(r, 120));
      const next = control.next || 'success';
      control.next = null;
      if (next === 'cancel') return { status: 'cancelled' };
      if (next === 'fail') return { status: 'failed' };
      if (next === 'offline') return { status: 'failed', network: true };
      const tx = newTx(id);
      const s = read();
      if (next === 'pending') { s.pending.push(tx); write(s); return { status: 'pending' }; }
      s.txs.push(tx);
      write(s);
      // A store listener may report the same purchase again: the ledger must ignore it.
      setTimeout(() => listeners.forEach((cb) => cb(read().txs)), 50);
      return { status: 'purchased', tx, all: read().txs };
    },
    async transactions() { return read().txs; },
    onChange(cb) { listeners.push(cb); },
  };
}
