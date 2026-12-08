/* ============================================================
   "Supply Drop": the hint shop sheet.

   Top to bottom: the free hint (once per game), the three paid
   packs (iOS / Android only, the store's own localized prices),
   "Watch an ad" (+1 hint, up to 10 a game), then the Hint Bank
   balance and Close. Every grant goes through the HintManager
   (per-game pots) or the Hint Bank (bought hints).

   The caller pauses the game timer while the sheet is open.
   ============================================================ */

import { h, icon, clear } from './dom.js';
import { openModal, toast } from './modal.js';
import { on } from '../core/events.js';
import { hintBank } from '../core/hint-bank.js';
import { HINT_PACKS, billingSupported, billingStatus, packPrice, buyPack, refreshProducts, purchaseInProgress } from '../platform/billing.js';
import { rewardedStatus, preloadRewardedAd, playRewardedAd } from '../platform/ads.js';
import { sfx } from '../audio/audio.js';
import { haptic } from '../platform/native.js';
import { track } from '../platform/analytics.js';

const plural = (n) => `${n} ${n === 1 ? 'hint' : 'hints'}`;

/**
 * @param {object} o
 * @param {import('../game/hint-manager.js').HintManager} o.manager
 * @param {'empty'|'shop'} o.reason  'empty': opened by Hint with nothing left; a grant closes the
 *                                   sheet and uses the hint. 'shop': opened with "+"; stays open.
 * @param {(source) => void} [o.onGranted]
 * @param {(why) => void} [o.onClose]
 */
export function openSupplyDrop({ manager, reason = 'shop', onGranted, onClose }) {
  const unsubs = [];
  let adConfirm = false;
  let adBusy = false;
  let modal = null;
  track('shop_opened', { reason });

  if (billingSupported() && billingStatus() === 'error') refreshProducts();
  preloadRewardedAd();

  const list = h('div', { class: 'sd-list', role: 'list' });
  const bankEl = h('div', { class: 'sd-bank', role: 'status', 'aria-live': 'polite' });
  const intro = h('p', { class: 'modal-text sd-intro' },
    reason === 'empty' ? 'Out of hints for this puzzle. The mothership can drop more:' : 'Extra hints for this puzzle, and bought hints for every puzzle after it.');

  const granted = (source, n, msg) => {
    sfx.achievement?.();
    haptic('success');
    toast(msg || `+${plural(n)}`, { kind: 'success', icon: '💡' });
    if (reason === 'empty' && manager.available > 0) { modal?.close('granted'); onGranted?.(source); }
    else render();
  };

  function row({ key, ico, title, sub, tag, btn, extra }) {
    return h('div', { class: `sd-row sd-${key}`, role: 'listitem' },
      h('span', { class: 'sd-tile', 'aria-hidden': 'true' }, icon(ico)),
      h('span', { class: 'sd-text' },
        h('b', {}, title, tag ? h('span', { class: 'sd-tag' }, tag) : null),
        sub ? h('small', {}, sub) : null),
      btn,
      extra || null);
  }

  function button(label, aria, onClick, { disabled = false, kind = 'primary' } = {}) {
    return h('button', { class: `btn btn-${kind} sd-btn`, type: 'button', 'aria-label': aria, disabled, onclick: onClick }, label);
  }

  // ---- Free hint ----
  function freeRow() {
    const claimed = manager.claimed;
    return row({
      key: 'free', ico: 'gift', title: '1 hint', tag: 'FREE', sub: claimed ? 'Claimed for this puzzle' : 'Once per puzzle',
      btn: button(claimed ? 'Claimed' : 'Claim', claimed ? 'Free hint already claimed for this puzzle' : 'Claim 1 free hint', () => {
        if (!manager.claim()) return;
        granted('claim', 1, '+1 free hint');
      }, { disabled: !manager.canClaim, kind: claimed ? 'ghost' : 'primary' }),
    });
  }

  // ---- Paid packs ----
  function packRows() {
    if (!billingSupported()) return [];
    const status = billingStatus();
    const busy = purchaseInProgress();
    const pending = hintBank.pending().map((p) => p.productId);
    return HINT_PACKS.map((p) => {
      const price = packPrice(p.id);
      const label = price || (status === 'loading' ? '…' : 'Unavailable');
      const isPending = pending.includes(p.id);
      return row({
        key: `pack sd-${p.id}`, ico: 'crate', title: plural(p.hints), tag: p.best ? 'Best value' : null,
        sub: isPending ? 'Payment pending' : 'Kept in your Hint Bank',
        btn: button(label, price ? `Buy ${plural(p.hints)} for ${price}` : `${plural(p.hints)}: ${label}`, () => buy(p), { disabled: !price || busy }),
      });
    });
  }

  async function buy(p) {
    sfx.tap?.();
    const res = await buyPack(p.id);
    if (res.status === 'purchased') {
      track('pack_bought', { pack: p.id });
      granted('pack', p.hints, `+${plural(p.hints)} in your Hint Bank`);
    } else if (res.status === 'pending') {
      toast('Payment pending. Your hints arrive as soon as it clears.', { duration: 4200 });
      render();
    } else if (res.status === 'cancelled') {
      toast('Purchase cancelled. Nothing was charged.');
      render();
    } else {
      toast(res.message || 'The purchase did not go through.', { kind: 'error', duration: 4200 });
      render();
    }
  }

  // ---- Watch an ad ----
  function adRow() {
    const status = rewardedStatus();
    if (status === 'off' || !manager.adsEnabled) return null;
    const left = manager.adsLeft;
    const cap = manager.adsCap;
    const leftText = `${left} of ${cap} ads left this game`;
    if (adConfirm && left > 0) {
      return row({
        key: 'ad sd-confirm', ico: 'ad', title: 'Watch an ad', sub: 'Watch a short ad to get 1 hint.',
        btn: h('span', { class: 'sd-pair' },
          button('Not now', 'Not now', () => { adConfirm = false; render(); }, { kind: 'ghost' }),
          button('Play', 'Play the ad', () => watch(), { disabled: status !== 'ready' || adBusy })),
      });
    }
    let label = 'Watch';
    let sub = leftText;
    let disabled = false;
    if (left <= 0) { label = 'Used up'; sub = 'No more ads this game'; disabled = true; }
    else if (adBusy) { label = 'Playing…'; disabled = true; }
    else if (status === 'loading') { label = 'Loading…'; disabled = true; }
    else if (status === 'failed') { label = 'Watch'; sub = 'No ads right now, try again soon.'; disabled = true; }
    return row({
      key: 'ad', ico: 'ad', title: 'Watch an ad', tag: '+1 hint', sub,
      btn: button(label, `Watch an ad for 1 hint. ${sub}`, () => { adConfirm = true; render(); }, { disabled }),
    });
  }

  async function watch() {
    if (adBusy) return;
    adBusy = true;
    adConfirm = false;
    render();
    let earned = false;
    const res = await playRewardedAd({ onReward: (token) => { earned = manager.earnAdHint(token) || earned; } });
    adBusy = false;
    if (res === 'earned' && earned) {
      track('ad_hint_earned', { left: manager.adsLeft });
      granted('ad', 1, '+1 hint');
    } else if (res === 'closed') {
      track('ad_closed_early');
      toast('Watch to the end to earn the hint.');
      render();
    } else if (res !== 'earned') {
      toast('No ads right now, try again soon.');
      render();
    } else render();
  }

  function render() {
    clear(list);
    for (const r of [freeRow(), ...packRows(), adRow()]) if (r) list.appendChild(r);
    clear(bankEl);
    bankEl.append(icon('vault'), h('span', {}, 'Hint Bank: '), h('b', {}, String(hintBank.balance())));
    const pending = hintBank.pending().length;
    if (pending) bankEl.append(h('small', {}, ` · ${pending} pending`));
  }

  render();
  for (const ev of ['billing', 'rewarded-status', 'hint-bank']) unsubs.push(on(ev, () => { if (!adBusy) render(); }));

  modal = openModal({
    eyebrow: 'Incoming from the mothership',
    title: 'Supply Drop',
    className: 'supply-drop',
    body: [h('div', { class: 'sd-beam', 'aria-hidden': 'true' }), intro, list, bankEl],
    actions: [{ label: 'Close', kind: 'ghost' }],
    onClose: (why) => { unsubs.forEach((u) => u()); onClose?.(why); },
  });
  return modal;
}
