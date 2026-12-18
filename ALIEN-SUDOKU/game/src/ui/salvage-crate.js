/* ============================================================
   The Salvage Crate on the results card: a short, gentle
   opening (the lid lifts, the tech rises out one by one), then
   the list of what was earned. With reduced motion (the game's
   setting or the system's) it is simply shown open.
   ============================================================ */

import { h } from './dom.js';
import { puIcon, CRATE_SVG } from './powerup-icons.js';
import { describePowerup, RARITY_LABEL } from '../game/powerups.js';
import { settings } from '../core/profile.js';
import { sfx } from '../audio/audio.js';

const reasonText = (it, duel) => {
  switch (it.reason) {
    case 'three-star': return duel ? 'Flawless bonus' : '3-star bonus';
    case 'first-three-star': return 'First 3 stars here';
    case 'streak': return `${it.streak}-day streak crate`;
    default: return null;
  }
};

const reduced = () => !!settings().reduceMotion || (typeof matchMedia !== 'undefined' && matchMedia('(prefers-reduced-motion: reduce)').matches);

/**
 * @param {{ id: string, reason: string, streak?: number }[]} items
 * @param {object} [o] { duel: Alien Duel (names Chrono Freeze as it is used there) }
 */
export function crateReveal(items, { duel = false } = {}) {
  if (!items?.length) return null;
  const still = reduced();
  const defs = items.map((it) => ({ ...describePowerup(it.id, { duel }), reasonLabel: reasonText(it, duel) }));
  const summary = defs.map((d) => d.name).join(', ');
  const el = h('section', { class: `crate-reveal${still ? ' still' : ''}`, 'aria-label': `Salvage Crate: ${summary}` },
    h('div', { class: 'crate-art', html: CRATE_SVG }),
    h('div', { class: 'crate-body' },
      h('div', { class: 'crate-head' }, h('b', {}, 'Salvage Crate'), h('small', {}, `${items.length} power-up${items.length === 1 ? '' : 's'} recovered`)),
      h('ul', { class: 'crate-items' },
        defs.map((d, k) => h('li', { class: `crate-item pu-r-${d.rarity}`, style: { '--d': `${0.62 + k * 0.16}s` } },
          h('span', { class: 'crate-item-ico' }, puIcon(d.icon)),
          h('span', { class: 'crate-item-text' },
            h('b', {}, d.name),
            h('small', {}, d.reasonLabel ? `${RARITY_LABEL[d.rarity]} · ${d.reasonLabel}` : RARITY_LABEL[d.rarity])))))));
  setTimeout(() => { if (el.isConnected) sfx.achievement(); }, still ? 150 : 620);
  return el;
}
