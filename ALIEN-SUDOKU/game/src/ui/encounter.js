/* ============================================================
   The visitors. When the player runs out of tries, an alien ship
   rises from the distant horizon, flies up in front of them and
   asks, telepathically: "Who are you?" The player answers (their
   name or one of three replies), the visitors reply, and offer a
   gift of more tries or a fresh start.

   playEncounter(opts) resolves to { choice, name, answer } where
   choice is 'gift' | 'retry' | 'new' | 'menu'.
   ============================================================ */

import { h } from './dom.js';
import { SHIP_SVG } from '../data/ship-svg.js';
import { encounterSfx, duckMusic } from '../audio/audio.js';
import { haptic } from '../platform/native.js';
import { setBannerVisible } from '../platform/ads.js';
import { settings } from '../core/profile.js';

let open = false;
export const isEncounterOpen = () => open;

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

const QUICK_ANSWERS = [
  { id: 'friend', label: 'A friend from Earth' },
  { id: 'decoder', label: 'A decoder of your signal' },
  { id: 'unknown', label: 'I… don’t know' },
];

/** What the visitors say, by mood: soft (Easy) → normal → hostile → gnarly (Alien). */
const VOICE = {
  soft: {
    question: 'Who are you?',
    thought: 'You ponder in wonder…',
    known: (n) => `${n}! You came back! We missed you.`,
    named: (n) => `${n}! What a lovely name. We like you already.`,
    friend: 'A friend! We hoped you would say that.',
    decoder: 'Ooh, a decoder! Our glyphs like you.',
    unknown: 'That’s okay. Nobody knows at first.',
    gift: 'Here, a little gift. Keep going!',
    noGift: 'We already gave you a gift. Try again!',
  },
  // Star Cadets (Medium in Campaign, Daily and Quick Play): polite, raised on Earth's '80s and '90s broadcasts.
  cadet: {
    question: 'Who are you?',
    thought: 'You ponder in wonder…',
    known: (n) => `${n}! The Cadet Corps salutes you. Welcome back.`,
    named: (n) => `${n}. Excellent name. Logging it in the academy files.`,
    friend: 'A friend from Earth! Just like on the broadcasts.',
    decoder: 'A fellow decoder! Totally radical.',
    unknown: 'No sweat. Our instructors say nobody knows at first.',
    gift: 'Regulation says we can share a few tries. Here you go.',
    noGift: 'We already shared our tries. Rewind and try again.',
  },
  normal: {
    question: 'Who are you?',
    thought: 'You ponder in wonder…',
    known: (n) => `${n}. We remember you.`,
    named: (n) => `${n}… we have heard your mind decoding our signal.`,
    friend: 'A friend… we have waited a long time for one.',
    decoder: 'Then you are the one who reads our glyphs.',
    unknown: 'Neither do we. That is why we search the stars.',
    gift: 'Take our gift, and keep decoding.',
    noGift: 'We have helped you once. Begin again.',
  },
  hostile: {
    question: 'WHO ARE YOU?',
    thought: 'You ponder in wonder… and dread.',
    known: (n) => `${n}. You again.`,
    named: (n) => `${n}. We will remember that name.`,
    friend: 'Friends do not fail our signal.',
    decoder: 'Then decode faster, human.',
    unknown: 'Then you are nothing to us. Yet.',
    gift: 'Take these tries. Do not waste them.',
    noGift: 'No more mercy. Begin again.',
  },
  gnarly: {
    question: 'WHO… ARE… YOU?',
    thought: 'You ponder in wonder… and terror.',
    known: (n) => `${n}… you came back to us.`,
    named: (n) => `${n}… we can taste your name.`,
    friend: 'Friend? We have no friends. Only snacks.',
    decoder: 'Decode us… before we decode you.',
    unknown: 'Then we will find out for you.',
    gift: 'More tries… so the hunt lasts longer.',
    noGift: 'The feast is over. Begin again.',
  },
  // Void Sovereigns (ULTRA): crowned overlords, regal and cold.
  sovereign: {
    question: 'WHO DARES APPROACH THE THRONE?',
    thought: 'You ponder in wonder… and awe.',
    known: (n) => `${n}. The court remembers you.`,
    named: (n) => `${n}. We shall carve it in the dark between stars.`,
    friend: 'Sovereigns have subjects, not friends. Kneel, and we may allow it.',
    decoder: 'Then decode, mortal. The crown is watching.',
    unknown: 'Then you are a pawn. Pawns may still cross the board.',
    gift: 'A royal favor: more tries. Do not disgrace the court.',
    noGift: 'The court grants one favor. Begin again.',
  },
  // The Entangled (Quantum Entanglements): two places at once, finishing each other's thoughts.
  entangled: {
    question: 'Who are you? …who were you? …who will you be?',
    thought: 'You ponder in wonder… in two places at once.',
    known: (n) => `${n}. We met you before. Or after. Both.`,
    named: (n) => `${n}… and also ${n}, somewhere else. We like both of you.`,
    friend: 'A friend. And, in another branch, a stranger. We chose this branch.',
    decoder: 'Then you see us both ways at once. Rare.',
    unknown: 'Good. Not knowing keeps every answer open.',
    gift: 'These tries exist now. Observe them before they collapse.',
    noGift: 'That chance has collapsed. Begin again.',
  },
};

function replyFor({ answer, name, known, voice }) {
  if (answer === 'name') {
    return known && known.toLowerCase() === name.toLowerCase() ? voice.known(name) : voice.named(name);
  }
  return voice[answer] || voice.unknown;
}

/** Distant hills and the glow of the horizon. */
const HORIZON_SVG = `<svg viewBox="0 0 1200 220" preserveAspectRatio="none" aria-hidden="true">
  <defs><linearGradient id="ench-land" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#0b0718"/><stop offset="100%" stop-color="#020106"/></linearGradient></defs>
  <path d="M0 120 C120 90 200 118 300 104 C420 86 470 60 560 74 C640 86 700 112 790 100 C900 84 960 54 1060 70 C1120 80 1170 96 1200 92 L1200 220 L0 220 Z" fill="url(#ench-land)"/>
  <path d="M0 120 C120 90 200 118 300 104 C420 86 470 60 560 74 C640 86 700 112 790 100 C900 84 960 54 1060 70 C1120 80 1170 96 1200 92" fill="none" stroke="#7fe9ff" stroke-opacity="0.35" stroke-width="1.5" vector-effect="non-scaling-stroke"/>
  <path d="M0 150 C160 128 260 150 380 140 C520 128 600 148 720 142 C860 134 980 150 1200 136 L1200 220 L0 220 Z" fill="#020106"/>
</svg>`;

/** Write a telepathic line one letter at a time. */
async function speak(el, text, { fast = false } = {}) {
  el.textContent = '';
  el.classList.add('speaking');
  const letters = [...text];
  // Letters are grouped into words so lines only wrap between words.
  let i = 0;
  text.split(' ').forEach((word, w) => {
    if (w > 0) { el.appendChild(document.createTextNode(' ')); i++; }
    const wordEl = h('span', { class: 'tw' });
    for (const ch of word) {
      wordEl.appendChild(h('span', { class: 'tl', style: { animationDelay: `${fast ? 0 : i * 55}ms, ${i * 120}ms` } }, ch));
      i++;
    }
    el.appendChild(wordEl);
  });
  el.setAttribute('aria-label', text);
  if (!fast) {
    for (let i = 0; i < letters.length; i += 3) {
      encounterSfx.letter();
      await wait(165);
    }
  }
}

/**
 * @param {object} o
 * @param {string} o.knownName   name the player gave before ('' if none)
 * @param {boolean} o.canGift    the visitors can still give extra tries
 * @param {number} o.giftTries   how many tries the gift restores
 * @param {boolean} o.giftNeedsAd  gift is a rewarded video (mobile)
 * @param {boolean} o.allowNew   offer "New signal"
 * @param {string} [o.tone]      'soft' | 'normal' | 'cadet' | 'hostile' | 'gnarly' | 'sovereign' | 'entangled' (follows the game's lineup)
 * @param {(choice) => Promise<boolean>} [o.beforeChoice]  e.g. play the rewarded ad; false keeps the panel open
 */
export function playEncounter(o) {
  const reduced = settings().reduceMotion || window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;
  const tone = VOICE[o.tone] ? o.tone : 'normal';
  const voice = VOICE[tone];
  open = true;
  setBannerVisible(false);
  duckMusic(true);
  haptic('heavy');

  return new Promise((resolve) => {
    const ship = h('div', { class: 'enc-ship' }, h('div', { class: 'enc-beam' }), h('div', { class: 'enc-ship-body', html: SHIP_SVG }));
    const question = h('p', { class: 'enc-line enc-question', role: 'heading', 'aria-level': '2' });
    const thought = h('p', { class: 'enc-line enc-thought' });
    const reply = h('p', { class: 'enc-line enc-reply' });
    const panel = h('div', { class: 'enc-panel', hidden: true });
    const skip = h('button', { class: 'enc-skip', type: 'button' }, 'Skip');
    const root = h('div', { class: `encounter tone-${tone}${reduced ? ' reduced' : ''}`, role: 'dialog', 'aria-modal': 'true', 'aria-label': 'The visitors' },
      h('div', { class: 'enc-sky' }, h('div', { class: 'enc-stars enc-stars-a' }), h('div', { class: 'enc-stars enc-stars-b' })),
      h('div', { class: 'enc-horizon', html: HORIZON_SVG }),
      h('div', { class: 'enc-horizon-glow' }),
      h('div', { class: 'enc-stage' }, ship),
      h('div', { class: 'enc-voice', 'aria-live': 'polite' }, question, thought, reply),
      panel,
      skip);
    document.body.appendChild(root);

    let stopHum = () => {};
    let skipped = false;
    let finished = false;

    const onKey = (e) => {
      if (e.key === 'Escape') { e.stopImmediatePropagation(); e.preventDefault(); skipped = true; }
    };
    window.addEventListener('keydown', onKey, true);

    function finish(result) {
      if (finished) return;
      finished = true;
      window.removeEventListener('keydown', onKey, true);
      ship.classList.remove('arrive', 'hover');
      ship.classList.add('leave');
      encounterSfx.depart();
      stopHum(1.2);
      duckMusic(false);
      root.classList.add('closing');
      setTimeout(() => {
        root.remove();
        open = false;
        setBannerVisible(true);
        resolve(result);
      }, reduced ? 250 : 1300);
    }

    function showOffers({ name, answer }) {
      panel.replaceChildren();
      const btn = (label, cls, onClick, extra) => h('button', { class: `btn ${cls}`, type: 'button', onclick: onClick, ...extra }, label);
      const actions = [];
      if (o.canGift) {
        actions.push(btn(`Accept the gift · +${o.giftTries} ${o.giftTries === 1 ? 'try' : 'tries'}${o.giftNeedsAd ? ' (video)' : ''}`, 'btn-primary', async () => {
          if (o.beforeChoice && !(await o.beforeChoice('gift'))) return;
          encounterSfx.gift();
          root.classList.add('gifted');
          finish({ choice: 'gift', name, answer });
        }, { 'data-autofocus': true }));
      }
      actions.push(btn('Begin this signal again', o.canGift ? 'btn-ghost' : 'btn-primary', () => finish({ choice: 'retry', name, answer })));
      if (o.allowNew) actions.push(btn('Receive a new signal', 'btn-ghost', () => finish({ choice: 'new', name, answer })));
      actions.push(btn('Return to the menu', 'btn-ghost', () => finish({ choice: 'menu', name, answer })));
      panel.append(h('div', { class: 'enc-actions' }, actions));
      panel.hidden = false;
      panel.querySelector('.btn')?.focus({ preventScroll: true });
    }

    async function answered({ name = '', answer }) {
      panel.hidden = true;
      thought.classList.add('fade');
      encounterSfx.telepathy();
      haptic('medium');
      const known = o.knownName || '';
      await speak(reply, replyFor({ answer, name, known, voice }), { fast: reduced });
      await wait(reduced ? 0 : 700);
      const offer = h('p', { class: 'enc-line enc-offer' });
      reply.after(offer);
      await speak(offer, o.canGift ? voice.gift : voice.noGift, { fast: reduced });
      await wait(reduced ? 0 : 400);
      showOffers({ name, answer });
    }

    function showQuestion() {
      panel.replaceChildren();
      const input = h('input', {
        class: 'enc-input', type: 'text', maxlength: '24', autocomplete: 'nickname', enterkeyhint: 'send',
        placeholder: 'Tell them your name', 'aria-label': 'Your name', value: o.knownName || '',
      });
      const send = () => {
        const name = input.value.replace(/\s+/g, ' ').trim();
        if (!name) { input.focus(); input.classList.add('nudge'); setTimeout(() => input.classList.remove('nudge'), 400); return; }
        answered({ name, answer: 'name' });
      };
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); send(); } });
      panel.append(
        h('div', { class: 'enc-name-row' }, input, h('button', { class: 'btn btn-primary', type: 'button', onclick: send }, 'Answer')),
        h('div', { class: 'enc-quick' }, QUICK_ANSWERS.map((a) =>
          h('button', { class: 'enc-chip', type: 'button', onclick: () => answered({ answer: a.id }) }, a.label))));
      panel.hidden = false;
      skip.hidden = true;
      setTimeout(() => input.focus({ preventScroll: true }), 50);
    }

    // ---------- the scene ----------
    skip.addEventListener('click', () => { skipped = true; });
    (async () => {
      const t = (ms) => (skipped || reduced ? Promise.resolve() : wait(ms));
      requestAnimationFrame(() => root.classList.add('in'));
      await t(500);
      stopHum = encounterSfx.hum(3.6);
      ship.classList.add('arrive');            // a light on the horizon rises and comes closer
      await t(3900);
      ship.classList.add('hover');
      root.classList.add('beam-on');
      haptic('heavy');
      await t(500);
      encounterSfx.telepathy();
      await speak(question, voice.question, { fast: skipped || reduced });
      await t(900);
      await speak(thought, voice.thought, { fast: skipped || reduced });
      await t(700);
      if (skipped) { ship.classList.add('arrive', 'hover'); root.classList.add('beam-on', 'in'); }
      showQuestion();
    })();
  });
}
