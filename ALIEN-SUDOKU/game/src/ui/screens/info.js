/* Stats, Achievements and How-to-play screens. */
import { h, icon, clear } from '../dom.js';
import { getProfile, totalStars, currentStreak, DIFFS } from '../../core/profile.js';
import { RIVALS, RIVAL_ORDER } from '../../game/rival.js';
import { ACHIEVEMENTS } from '../../data/achievements.js';
import { MAX_STARS } from '../../data/sectors.js';
import { SYMBOL_SETS, SYMBOL_SET_ORDER } from '../../data/symbols.js';
import { formatTime, formatDuration } from '../../core/time.js';
import { topbar } from './campaign.js';
import { sfx } from '../../audio/audio.js';
import { settings } from '../../core/profile.js';
import { DIFFICULTY_SHORT } from '../../engine/pool.js';

const DIFF_LABEL = DIFFICULTY_SHORT;

// ---------------- Stats ----------------
export const statsScreen = {
  id: 'stats',
  keepSong: true,
  banner: true,
  bg: 'space/pillars-green.webp',
  create(params, nav) {
    const p = getProfile();
    let tab = params.tab || 'overview';
    const body = h('div', { class: 'stats-body' });
    const tabs = h('div', { class: 'tabs', role: 'tablist' });

    const tabDefs = [['overview', 'Overview'], ...DIFFS.map((d) => [d, DIFF_LABEL[d]]), ['duel', 'Duel']];
    function renderTabs() {
      clear(tabs);
      for (const [k, label] of tabDefs) {
        tabs.appendChild(h('button', {
          class: `tab${tab === k ? ' active' : ''}`, type: 'button', role: 'tab', 'aria-selected': String(tab === k),
          onclick: () => { sfx.tap(); tab = k; renderTabs(); renderBody(); },
        }, label));
      }
    }

    function renderBody() {
      clear(body);
      if (tab === 'overview') {
        const t = p.stats.totals;
        const wins = DIFFS.reduce((n, d) => n + p.stats.byDiff[d].won, 0) + t.zenWins;
        const played = DIFFS.reduce((n, d) => n + p.stats.byDiff[d].played, 0) + t.zenPlayed;
        body.append(statGrid([
          ['Puzzles won', wins],
          ['Puzzles played', played],
          ['Time decoding', formatDuration(t.playMs)],
          ['Campaign stars', `${totalStars()} / ${MAX_STARS}`],
          ['Daily streak', `${currentStreak()} (best ${p.daily.bestStreak})`],
          ['Dailies decoded', Object.keys(p.daily.completed).length],
          ['Achievements', `${Object.keys(p.achievements).length} / ${ACHIEVEMENTS.length}`],
          ['Zen puzzles', t.zenWins],
          ['Best combo', t.bestCombo ? `×${t.bestCombo}` : '—'],
          ['Notes pencilled', t.notes],
          ['Hints used', t.hints],
          ['Glyphs rejected', t.mistakes],
          ['Symbol sets', `${p.unlockedSets.filter((k) => SYMBOL_SET_ORDER.includes(k)).length} / ${SYMBOL_SET_ORDER.length}`],
        ]));
      } else if (tab === 'duel') {
        const d = p.stats.duel;
        const rate = d.played ? Math.round((d.won / d.played) * 100) : 0;
        const rows = [...RIVAL_ORDER, 'custom'].filter((id) => d.byRival[id]?.played).map((id) => {
          const r = d.byRival[id];
          return [id === 'custom' ? 'Custom rivals' : RIVALS[id].name, `${r.won} won of ${r.played}${r.bestMs != null ? ` · best ${formatTime(r.bestMs)}` : ''}`];
        });
        body.append(
          h('div', { class: 'winrate', style: { '--rate': `${rate}%` } },
            h('span', { class: 'winrate-num' }, `${rate}%`), h('small', {}, 'duels won')),
          statGrid([
            ['Duels played', d.played],
            ['Duels won', d.won],
            ['Win streak', `${d.streak} (best ${d.bestStreak})`],
            ['Flawless wins', d.flawless],
            ...rows,
          ]));
      } else {
        const s = p.stats.byDiff[tab];
        const rate = s.played ? Math.round((s.won / s.played) * 100) : 0;
        body.append(
          h('div', { class: 'winrate', style: { '--rate': `${rate}%` } },
            h('span', { class: 'winrate-num' }, `${rate}%`), h('small', {}, 'win rate')),
          statGrid([
            ['Played', s.played],
            ['Won', s.won],
            ['Perfect wins', s.perfect],
            ['Best time', formatTime(s.bestMs)],
            ['High score', s.bestScore ? s.bestScore.toLocaleString() : '—'],
            ['Average time', s.won ? formatTime(s.totalWinMs / s.won) : '—'],
            ['Win streak', `${s.streak} (best ${s.bestStreak})`],
          ]));
      }
    }
    renderTabs();
    renderBody();

    const el = h('div', { class: 'page' }, topbar('Stats', 'Your decoding record', nav), h('div', { class: 'page-body' }, tabs, body));
    return { el };
  },
};

function statGrid(rows) {
  return h('div', { class: 'stat-grid' }, rows.map(([label, value]) =>
    h('div', { class: 'stat-cell' }, h('small', {}, label), h('b', {}, String(value)))));
}

// ---------------- Achievements ----------------
export const achievementsScreen = {
  id: 'achievements',
  keepSong: true,
  banner: true,
  bg: 'space/nebula-pink.webp',
  create(params, nav) {
    const p = getProfile();
    const got = ACHIEVEMENTS.filter((a) => p.achievements[a.id]).length;
    const el = h('div', { class: 'page' },
      topbar('Achievements', `${got} of ${ACHIEVEMENTS.length} unlocked`, nav),
      h('div', { class: 'page-body' },
        h('div', { class: 'ach-progress' }, h('span', { style: { width: `${(got / ACHIEVEMENTS.length) * 100}%` } })),
        h('div', { class: 'ach-grid' }, ACHIEVEMENTS.map((a) => {
          const when = p.achievements[a.id];
          return h('div', { class: `ach-card${when ? ' got' : ''}` },
            h('span', { class: 'ach-ico' }, when ? a.icon : icon('lock')),
            h('span', { class: 'ach-text' },
              h('b', {}, a.name),
              h('small', {}, a.desc),
              when ? h('small', { class: 'ach-date' }, new Date(when).toLocaleDateString()) : null));
        }))));
    return { el };
  },
};

// ---------------- How to play ----------------
export const howtoScreen = {
  id: 'howto',
  keepSong: true,
  banner: true,
  bg: 'space/moon-planet.webp',
  create(params, nav) {
    const set = SYMBOL_SETS[settings().symbolSet] || SYMBOL_SETS.alien;
    const g = (v) => h('span', { class: 'inline-glyph', html: set.svgs[v - 1] });

    const miniBox = h('div', { class: 'mini-box' }, [1, 2, 3, 4, 5, 6, 7, 8, 9].map((v) =>
      h('span', { class: v === 5 ? 'empty' : '', html: v === 5 ? '?' : set.svgs[v - 1] })));

    const sections = [
      ['The rule', [
        h('p', {}, 'The board is 9 rows, 9 columns and nine 3×3 boxes. Fill every empty cell so that each of the 9 glyphs appears exactly once in every row, every column and every box.'),
        h('div', { class: 'howto-figure' }, miniBox, h('p', {}, 'This box already has eight glyphs, so the empty cell must be ', g(5), ' — the only one missing.')),
      ]],
      ['Placing glyphs', [
        h('ul', {},
          h('li', {}, 'Tap a cell, then tap a glyph in the palette. Numbers on the palette show how many of each glyph are still missing.'),
          h('li', {}, 'Prefer to pick the glyph first? Turn on “Glyph-first input” in Settings or the pause menu, then tap cells to fill them.'),
          h('li', {}, 'A wrong glyph is rejected and costs a try. You get 25 tries per puzzle (change it to 10, 5 or the classic 3 in Settings; Zen mode has no limit).'),
          h('li', {}, 'Run out of tries and the visitors arrive. Their ship rises from the horizon and asks who you are. Answer them, and they may give you a few more tries.'),
          h('li', {}, 'Tapping a placed glyph lights up every copy of it and draws a constellation between them.'),
        ),
      ]],
      ['Tools', [
        h('ul', {},
          h('li', {}, h('b', {}, 'Notes: '), 'pencil small candidate glyphs into a cell. Placing a glyph clears it from notes in the same row, column and box.'),
          h('li', {}, h('b', {}, 'Undo: '), 'step back through your moves (mistakes still count).'),
          h('li', {}, h('b', {}, 'Hint: '), 'decodes one cell and tells you why it works: a wrong glyph first, else the empty cell you selected, else the easiest one. Every puzzle has 3 free hints; the ', h('b', {}, '+'), ' next to Hint opens the Supply Drop (a free hint once per puzzle, ad hints and, on phones, hint packs that stay in your Hint Bank). Hints lower your star rating.'),
          h('li', {}, h('b', {}, 'Pause menu: '), 'fill in all notes automatically, clear notes or restart.'),
        ),
      ]],
      ['Score & combos', [
        h('ul', {},
          h('li', {}, 'Every correct glyph scores points. Harder puzzles are worth more (Medium ×1.5, Hard ×2, Alien ×3).'),
          h('li', {}, 'Place glyphs within 8 seconds of each other to build a combo: each step adds +10%, up to +90%. A mistake or a hint resets it.'),
          h('li', {}, 'Finishing a row, column or box adds a bonus, and solving the puzzle adds a finish bonus for speed and for a clean (no mistakes, no hints) solve.'),
        ),
      ]],
      ['Lineups & themes', [
        h('p', {}, 'Each lineup is a set of 9 glyphs with its own colors, font and board style: Close Encounters, Space Fleet, Planets, Deep Cosmos, Alien Creatures, Ancient Mysteries and the Cosmic Mix. Every glyph has its own color, so you can spot it at a glance. Tap a placed glyph to see its name.'),
        h('p', {}, 'Each difficulty brings its own aliens. In the Campaign, the Daily Transmission and Quick Play: Easy has the playful Alien Creatures, Medium the Star Cadets (polite academy recruits raised on Earth\'s \'80s and \'90s broadcasts), Hard the Hostile Visitors, and Alien the Gnarly Horde. Past Alien, ULTRA brings the crowned Void Sovereigns and Quantum Entanglements brings The Entangled (win an Alien puzzle to open ULTRA, then an ULTRA puzzle to open Quantum). In Zen Mode and Alien Duel, Easy has the friendly Soft Visitors (in calm colors you can pick in Settings > Easy colors) and the rest are the same. You can turn this off in Settings.'),
        h('p', {}, 'Change lineup in Settings. Each campaign sector is played with its own lineup; Alien Creatures, Ancient Mysteries and the Cosmic Mix are unlocked in the campaign.'),
      ]],
      ['Modes', [
        h('ul', {},
          h('li', {}, h('b', {}, 'Campaign: '), 'two chapters of 6 sectors × 9 transmissions of rising difficulty. Earn up to 3 stars each and unlock new symbol sets.'),
          h('li', {}, h('b', {}, 'Daily Transmission: '), 'one puzzle a day, the same for everyone. Keep your streak going.'),
          h('li', {}, h('b', {}, 'Quick Play: '), 'a fresh puzzle at the difficulty you choose.'),
          h('li', {}, h('b', {}, 'Zen: '), 'no lives, no clock, unlimited hints.'),
          h('li', {}, h('b', {}, 'Alien Duel: '), 'race a computer rival on the same puzzle. First to fill every cell wins.'),
        ),
      ]],
      ['Alien Duel', [
        h('ul', {},
          h('li', {}, 'Pick a rival, from the rookie Cadet Xel to The Maw, then make it yours: rename it, change its look, and set its speed, accuracy and play style.'),
          h('li', {}, 'Your rival solves the same puzzle on its own board. The bars show who is ahead; tap the rival or its small board to see where it has been.'),
          h('li', {}, 'Too hard? Give yourself a head start, slow your rival down, or let it keep pace with you so every race is close.'),
          h('li', {}, 'If your rival finishes first you can still finish the puzzle, or ask for a rematch. Your record against each rival is in Stats, under Duel.'),
        ),
      ]],
      ['Keyboard (computer)', [
        h('div', { class: 'keys' },
          key('Arrows / WASD', 'move'), key('1–9', 'place glyph'), key('Backspace / 0', 'erase'),
          key('N', 'notes on/off'), key('U / Ctrl+Z', 'undo'), key('H', 'hint'), key('P / Esc', 'pause')),
      ]],
    ];

    const el = h('div', { class: 'page' },
      topbar('How to play', 'Decoder training', nav),
      h('div', { class: 'page-body howto' }, sections.map(([title, content]) =>
        h('section', { class: 'howto-section' }, h('h2', {}, title), content)),
      h('button', { class: 'btn btn-primary btn-wide', type: 'button', onclick: () => nav.back() }, icon('check'), h('span', {}, 'Got it'))));
    return { el };
  },
};

function key(k, what) {
  return h('div', { class: 'key-row' }, h('kbd', {}, k), h('span', {}, what));
}
