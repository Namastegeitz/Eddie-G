/* ============================================================
   The power-up tray: the six kinds of salvaged alien tech, how
   many the player owns, one line on what each does, and Use.
   Ones the player has none of are greyed. Earned by playing only
   (Salvage Crates from wins): nothing here is sold.

   The caller pauses the game timer while the tray is open, and
   gets onPick(id) after the tray closes (Probe Scan and Glyph
   Radar then wait for a box or a glyph on the board).
   ============================================================ */

import { h, clear } from './dom.js';
import { openModal } from './modal.js';
import { on } from '../core/events.js';
import { puIcon } from './powerup-icons.js';
import { RARITY_LABEL, MAX_PER_PUZZLE, WELCOME_GIFT, POWERUPS } from '../game/powerups.js';
import { welcomeGiftUnseen, markWelcomeGiftSeen } from '../core/profile.js';

/** Short words for why Use is off. */
const BLOCKED = {
  none: 'None',
  limit: 'Limit',
  active: 'Active',
  full: 'Done',
  done: 'Done',
  'race-over': 'Over',
  over: 'Over',
};

/** "2 Probe Scans, 2 Glyph Radars and 1 each of ..." for the welcome note. */
function giftText() {
  const two = Object.entries(WELCOME_GIFT).filter(([, n]) => n === 2).map(([id]) => `${POWERUPS[id].name}s`);
  const one = Object.entries(WELCOME_GIFT).filter(([, n]) => n === 1).map(([id]) => POWERUPS[id].name);
  return `2 ${two.join(', 2 ')}, a ${one.slice(0, -1).join(', a ')} and a ${one[one.length - 1]}`;
}

/**
 * @param {object} o
 * @param {import('../game/powerups.js').PowerupManager} o.manager
 * @param {(id: string) => void} o.onPick   after the tray closed
 * @param {(why) => void} [o.onClose]
 */
export function openPowerTray({ manager, onPick, onClose }) {
  const unsubs = [];
  let picked = null;
  const list = h('div', { class: 'pu-list', role: 'list' });
  const meter = h('div', { class: 'pu-meter', role: 'status', 'aria-live': 'polite' });
  const welcome = welcomeGiftUnseen()
    ? h('p', { class: 'pu-welcome' }, h('b', {}, 'Welcome gift: '), `${giftText()}. Win puzzles to salvage more.`)
    : null;
  if (welcome) markWelcomeGiftSeen();

  function row(p) {
    const usable = p.blocker == null;
    const none = p.count <= 0;
    const label = usable ? (p.target ? 'Aim' : 'Use') : (p.blocker === 'active' && p.id === 'shield' ? 'Armed' : BLOCKED[p.blocker] || 'Use');
    const aria = usable
      ? `Use ${p.name}, ${p.count} owned. ${p.desc}`
      : `${p.name}, ${p.count} owned: ${blockedWhy(p)}`;
    return h('div', { class: `pu-row pu-r-${p.rarity}${none ? ' pu-none' : ''}${usable ? '' : ' pu-off'}`, role: 'listitem', dataset: { pu: p.id } },
      h('span', { class: 'pu-tile', 'aria-hidden': 'true' }, puIcon(p.icon), h('span', { class: 'pu-count' }, `×${p.count}`)),
      h('span', { class: 'pu-text' },
        h('b', {}, p.name, h('span', { class: 'pu-rarity' }, RARITY_LABEL[p.rarity])),
        h('small', {}, p.desc)),
      h('button', {
        class: `btn ${usable ? 'btn-primary' : 'btn-ghost'} pu-use`, type: 'button', disabled: !usable, 'aria-label': aria,
        onclick: () => { picked = p.id; modal.close('pick'); },
      }, label));
  }

  function blockedWhy(p) {
    switch (p.blocker) {
      case 'none': return 'none owned yet. Win puzzles to salvage more.';
      case 'limit': return `${MAX_PER_PUZZLE} already used on this puzzle.`;
      case 'active': return p.id === 'shield' ? 'already armed.' : 'already running.';
      case 'full': case 'done': return 'nothing left to scan.';
      case 'race-over': return 'the race is over.';
      default: return 'not available now.';
    }
  }

  function render() {
    clear(list);
    for (const p of manager.list()) list.appendChild(row(p));
    clear(meter);
    const used = manager.usedCount;
    meter.append(
      h('span', { class: 'pu-pips', 'aria-hidden': 'true' }, Array.from({ length: MAX_PER_PUZZLE }, (_, k) => h('i', { class: k < used ? 'on' : '' }))),
      h('span', {}, used >= MAX_PER_PUZZLE ? `All ${MAX_PER_PUZZLE} used on this puzzle` : `${manager.left} of ${MAX_PER_PUZZLE} left for this puzzle`));
  }

  render();
  unsubs.push(on('powerups', () => render()));

  const modal = openModal({
    eyebrow: 'Salvaged alien tech',
    title: 'Power-ups',
    className: 'pu-tray',
    body: [welcome, meter, list, h('p', { class: 'pu-foot' }, 'Every win brings a Salvage Crate. Power-ups never cost stars.')],
    actions: [{ label: 'Close', kind: 'ghost' }],
    onClose: (why) => {
      unsubs.forEach((u) => u());
      onClose?.(why);
      if (why === 'pick' && picked) onPick?.(picked);
    },
  });
  // Focus the first usable power-up (keyboard players), else Close.
  requestAnimationFrame(() => modal.card.querySelector('.pu-use:not(:disabled)')?.focus({ preventScroll: true }));
  return modal;
}
