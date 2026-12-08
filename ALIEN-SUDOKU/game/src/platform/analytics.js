/* ============================================================
   Analytics hooks: OFF.

   The privacy policy promises no analytics, so these events go
   nowhere in every build. They mark the moments worth counting
   (hint_used, shop_opened, pack_bought, ad_hint_earned,
   ad_closed_early) so turning on Firebase Analytics later is one
   change here, plus a privacy-policy and Data safety update
   (see store-launch/iap-setup.md, "Analytics").

   End-to-end tests (#e2e) can read the events from
   window.__alienEvents.
   ============================================================ */

const TEST = typeof location !== 'undefined' && location.hash.includes('e2e');

export function track(name, params = {}) {
  if (TEST) (window.__alienEvents || (window.__alienEvents = [])).push({ name, ...params });
}
