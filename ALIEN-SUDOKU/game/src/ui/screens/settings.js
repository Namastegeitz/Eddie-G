/* Settings screen. */
import { h, icon } from '../dom.js';
import { settings, setSetting, isSetUnlocked, resetEverything, DIFFS, winsAt, chosenLineup, setLineupChoice } from '../../core/profile.js';
import { SYMBOL_SETS, SYMBOL_SET_ORDER } from '../../data/symbols.js';
import { SECTORS } from '../../data/sectors.js';
import { THEMES, EASY_PALETTES, EASY_PALETTE_ORDER, lineupFor } from '../../data/themes.js';
import { CLASSIC, SPECIES_WINS, speciesFor, hasSpecies, winsNeeded, unlockProgressText, diffName } from '../../data/species.js';
import { topbar } from './campaign.js';
import { HOLIDAYS, HOLIDAY_KEYS, holidaysEnabled, collectText } from '../../data/holidays.js';
import { isHolidayKept } from '../../core/profile.js';
import { confirmModal, toast } from '../modal.js';
import { sfx, music, TIER_SONG, STORY_SONG, onMusicChange, audioStatus, testSound } from '../../audio/audio.js';

/** [label, song id] for the theme song list. Medium has two: the Star Cadets' song and the Zen/Duel one. */
const SONG_ROWS = [
  ['Easy', TIER_SONG.easy],
  ['Medium', STORY_SONG.medium],
  ['Medium · Zen & Duel', TIER_SONG.medium],
  ['Hard', TIER_SONG.hard],
  ['Alien', TIER_SONG.alien],
  ['ULTRA', TIER_SONG.ultra],
  ['Quantum Entanglements', TIER_SONG.quantum],
];
import { appVersion, isNative, isElectron } from '../../platform/native.js';
import { privacyOptionsAvailable, showPrivacyOptions, adsSupported } from '../../platform/ads.js';
import { openPrivacyPolicy } from '../privacy.js';
import { openReportAd } from '../report-ad.js';
import { on } from '../../core/events.js';
import { autoLevel, gfx } from '../graphics.js';
import { tiltSupported } from '../tilt.js';
import { crashReportingAvailable, recentErrors } from '../../platform/crash.js';
import { canOpenStorePage, openStorePage } from '../../platform/review.js';
import { PUBLISHER } from '../../data/publisher.js';
import { platform } from '../../platform/native.js';

/** A difficulty's classic aliens: the Quick Play lineup, plus the Zen & Duel one when it differs. */
function classicLineups(d) {
  const quick = lineupFor('quick', d);
  const zen = lineupFor('zen', d);
  return quick === zen ? [quick] : [quick, zen];
}

function unlockHint(key) {
  const reach = SECTORS.find((s) => s.unlocksSet === key);
  if (reach) return `Reach ${reach.name}`;
  const finish = SECTORS.find((s) => s.rewardSet === key);
  return finish ? `Finish ${finish.name}` : 'Locked';
}

export const settingsScreen = {
  id: 'settings',
  keepSong: true,
  banner: true,
  bg: null,
  create(params, nav) {
    const s = settings();

    const toggle = (key, label, sub) => h('label', { class: 'set-row' },
      h('span', { class: 'set-text' }, h('span', {}, label), sub ? h('small', {}, sub) : null),
      h('input', { class: 'switch', type: 'checkbox', role: 'switch', checked: !!s[key], onchange: (e) => { setSetting(key, e.target.checked); sfx.tap(); } }));

    const slider = (key, label) => h('label', { class: 'set-row' },
      h('span', { class: 'set-text' }, h('span', {}, label)),
      h('input', { class: 'slider', type: 'range', min: 0, max: 100, step: 5, value: Math.round((s[key] ?? 0.8) * 100),
        oninput: (e) => setSetting(key, Number(e.target.value) / 100), onchange: () => sfx.place() }));

    const setGrid = h('div', { class: 'set-grid', role: 'radiogroup', 'aria-label': 'Symbol set' });
    function renderSets() {
      setGrid.replaceChildren(...SYMBOL_SET_ORDER.map((k) => {
        const set = SYMBOL_SETS[k];
        const t = THEMES[k];
        const unlocked = isSetUnlocked(k);
        const active = settings().symbolSet === k;
        return h('button', {
          class: `set-card${active ? ' active' : ''}${unlocked ? '' : ' locked'}`,
          style: {
            '--card-c1': `rgb(${t.rgb.c1})`,
            background: `radial-gradient(circle at 30% 20%, rgba(${t.rgb.c2}, 0.28), transparent 60%), linear-gradient(160deg, ${t.cellUser}, ${t.bg})`,
            fontFamily: t.font,
            color: t.text,
            '--card-dim': t.textDim,
          },
          type: 'button', role: 'radio', 'aria-checked': String(active),
          'aria-label': `${set.name}${unlocked ? '' : `, locked: ${unlockHint(k)}`}`,
          onclick: () => {
            if (!unlocked) { sfx.reject(); toast(`${set.name}: ${unlockHint(k)} in the campaign to unlock.`); return; }
            setSetting('symbolSet', k);
            sfx.select();
            renderSets();
          },
        },
        h('span', { class: 'set-preview', html: set.svgs.join('') }),
        h('span', { class: 'set-name', style: { color: `rgb(${t.rgb.c1})` } }, unlocked ? set.name : h('span', {}, icon('lock'), ` ${set.name}`)),
        h('small', {}, unlocked ? t.tagline : unlockHint(k)));
      }));
    }
    renderSets();

    // Holiday aliens (data/holidays.js): a crew kept during its event becomes a lineup the player
    // can pick ("your lineup", settings.symbolSet). Crews not kept yet say when to collect them;
    // with the holidays switch off only kept crews show.
    const holidayGrid = h('div', { class: 'set-grid holiday-grid', role: 'radiogroup', 'aria-label': 'Holiday aliens' });
    const holidayRow = h('div', { class: 'set-row holiday-row' },
      h('span', { class: 'set-text' }, h('span', {}, 'Holiday aliens'),
        h('small', {}, 'Win 3 puzzles during a holiday event to keep its crew. A kept crew can be your lineup: it plays when "Each difficulty brings its own aliens" is off, and greets you on the home screen.')),
      holidayGrid);
    function renderHolidays() {
      const shown = HOLIDAY_KEYS.filter((k) => isHolidayKept(k) || holidaysEnabled());
      holidayRow.hidden = !shown.length;
      holidayGrid.replaceChildren(...shown.map((k) => {
        const set = SYMBOL_SETS[k];
        const t = THEMES[k];
        const kept = isHolidayKept(k);
        const active = settings().symbolSet === k;
        return h('button', {
          class: `set-card holiday-card${active ? ' active' : ''}${kept ? '' : ' locked'}`,
          'data-holiday': k,
          style: {
            '--card-c1': `rgb(${t.rgb.c1})`,
            background: `radial-gradient(circle at 30% 20%, rgba(${t.rgb.c2}, 0.28), transparent 60%), linear-gradient(160deg, ${t.cellUser}, ${t.bg})`,
            fontFamily: t.font,
            color: t.text,
            '--card-dim': t.textDim,
          },
          type: 'button', role: 'radio', 'aria-checked': String(active),
          'aria-label': `${set.name}, ${HOLIDAYS[k].name}${kept ? '' : `, locked: ${collectText(k)}`}`,
          onclick: () => {
            if (!kept) { sfx.reject(); toast(`${set.name}: ${collectText(k)}.`); return; }
            setSetting('symbolSet', k);
            sfx.select();
          },
        },
        h('span', { class: 'set-preview', html: set.svgs.join('') }),
        h('span', { class: 'set-name', style: { color: `rgb(${t.rgb.c1})` } }, kept ? set.name : h('span', {}, icon('lock'), ` ${set.name}`)),
        h('small', {}, kept ? `${HOLIDAYS[k].name} · ${t.mood}` : collectText(k)));
      }));
    }
    renderHolidays();
    const offHolidays = on('settings', ({ key }) => { if (key === 'symbolSet') { renderSets(); renderHolidays(); } });

    // Easy difficulty colors: neutral schemes only.
    const easyRow = h('div', { class: 'easy-palettes', role: 'radiogroup', 'aria-label': 'Easy difficulty colors' });
    function renderEasy() {
      const cur = settings().easyPalette;
      easyRow.replaceChildren(...EASY_PALETTE_ORDER.map((k) => {
        const p = EASY_PALETTES[k];
        const on = cur === k;
        return h('button', {
          class: `easy-swatch${on ? ' on' : ''}`, type: 'button', role: 'radio', 'aria-checked': String(on),
          'aria-label': `${p.name}: ${p.blurb}`, title: `${p.name}: ${p.blurb}`,
          style: { '--sw-bg': p.bg, '--sw-cell': p.cellBg, '--sw-accent': `rgb(${p.rgb.c1})`, '--sw-text': p.text },
          onclick: () => { setSetting('easyPalette', k); sfx.select(); renderEasy(); renderSets(); },
        },
        h('span', { class: 'easy-swatch-art', 'aria-hidden': 'true' }, h('i'), h('i'), h('i'), h('i')),
        h('small', {}, p.name));
      }));
    }
    renderEasy();

    // New species: which aliens play at each difficulty (a row once a difficulty has more than its classic lineup).
    const speciesRows = h('div', { class: 'species-rows' });
    function speciesCard(d, key, wins, active) {
      const classic = key === CLASSIC;
      const lineups = classic ? classicLineups(d) : [key];
      const t = THEMES[lineups[0]];
      const set = SYMBOL_SETS[lineups[0]];
      const name = classic ? 'Classic' : set.name;
      const need = winsNeeded(key);
      const unlocked = wins >= need;
      const on = active === key;
      const progress = unlockProgressText(key, wins);
      const preview = lineups.flatMap((k) => SYMBOL_SETS[k].svgs.slice(0, 4 / lineups.length));
      const sub = classic
        ? lineups.map((k, i) => (i ? `Zen & Duel: ${SYMBOL_SETS[k].name}` : SYMBOL_SETS[k].name)).join(' · ')
        : unlocked ? t.mood || t.tagline : progress;
      return h('button', {
        class: `species-card${on ? ' active' : ''}${unlocked ? '' : ' locked'}`,
        type: 'button', role: 'radio', 'aria-checked': String(on), dataset: { lineup: key },
        'aria-label': `${name}${unlocked ? '' : `, locked: ${progress}`}`,
        style: {
          '--card-c1': `rgb(${t.rgb.c1})`, '--card-dim': t.textDim, color: t.text,
          background: `radial-gradient(circle at 30% 20%, rgba(${t.rgb.c2}, 0.24), transparent 60%), linear-gradient(160deg, ${t.cellUser}, ${t.bg})`,
        },
        onclick: () => {
          if (!unlocked) { sfx.reject(); toast(`${progress} to unlock the ${name}.`); return; }
          setLineupChoice(d, key);
          sfx.select();
          renderSpecies();
        },
      },
      h('span', { class: 'species-preview', html: preview.join('') }),
      h('span', { class: 'species-name', style: { color: `rgb(${t.rgb.c1})` } }, unlocked ? null : icon('lock'), name),
      h('small', {}, sub),
      unlocked ? null : h('span', { class: 'species-meter', 'aria-hidden': 'true', style: { '--fill': `${Math.round((Math.min(wins, need) / need) * 100)}%` } }));
    }
    function renderSpecies() {
      const off = settings().difficultyAliens === false;
      speciesRows.replaceChildren(...DIFFS.filter(hasSpecies).map((d) => {
        const wins = winsAt(d);
        const active = chosenLineup(d) || CLASSIC;
        const label = diffName(d);
        return h('div', { class: `set-row species-row${off ? ' is-off' : ''}`, dataset: { difficulty: d } },
          h('span', { class: 'set-text' },
            h('span', {}, `${label} aliens`),
            h('small', {}, off
              ? 'Used when each difficulty brings its own aliens (below).'
              : `Your pick plays every ${label} puzzle, in every mode. New species join after ${SPECIES_WINS.join(', ').replace(/, (\d+)$/, ' and $1')} ${label} wins (you have ${wins}).`)),
          h('div', { class: 'species-picks', role: 'radiogroup', 'aria-label': `${label} aliens` },
            [CLASSIC, ...speciesFor(d)].map((k) => speciesCard(d, k, wins, active))));
      }));
    }
    renderSpecies();
    const offSpecies = on('settings', ({ key }) => { if (key === 'difficultyAliens' || key === 'easyPalette') renderSpecies(); });

    const triesSel = h('select', { class: 'select', 'aria-label': 'Tries per puzzle', onchange: (e) => setSetting('tries', Number(e.target.value)) },
      [[25, '25 · Explorer'], [10, '10 · Relaxed'], [5, '5 · Focused'], [3, '3 · Classic']].map(([v, label]) =>
        h('option', { value: String(v), selected: (s.tries || 25) === v }, label)));

    // Theme songs: tap one to hear it right here.
    const musicToggle = toggle('music', 'Theme music', 'A theme song for each difficulty');
    const songList = h('div', { class: 'song-list', role: 'group', 'aria-label': 'Theme songs' });
    function renderSongs(playing = music.current) {
      songList.replaceChildren(...SONG_ROWS.map(([label, id]) => {
        const on = playing === id;
        return h('button', {
          class: `song-row${on ? ' on' : ''}`, type: 'button', 'aria-pressed': String(on),
          'aria-label': `${label} theme: ${music.songName(id)}${on ? ', playing' : ', tap to play'}`,
          onclick: () => {
            if (!settings().music) {
              setSetting('music', true);
              const box = musicToggle.querySelector('input');
              if (box) box.checked = true;
            }
            music.play(id);
          },
        },
        h('span', { class: 'song-eq', 'aria-hidden': 'true' }, h('i'), h('i'), h('i')),
        h('span', { class: 'song-text' }, h('small', {}, label), h('span', {}, music.songName(id))),
        h('span', { class: 'song-state' }, on ? 'Playing' : 'Play'));
      }));
    }
    renderSongs();
    const offMusic = onMusicChange((id) => renderSongs(id));

    const soundStatus = h('p', { class: 'set-note', 'aria-live': 'polite' });
    const soundCheck = h('div', { class: 'sound-check' },
      h('button', {
        class: 'btn btn-ghost', type: 'button',
        onclick: () => {
          testSound();
          setTimeout(() => {
            const st = audioStatus();
            soundStatus.textContent = st === 'running'
              ? `Sound is on${music.current ? `, now playing ${music.songName(music.current)}` : ''}. If you still hear nothing, turn up the device volume.`
              : `Sound is ${st}. Tap anywhere in the game, then try again. Some in-app browsers block sound; if so, open the game in Safari or Chrome.`;
          }, 350);
        },
      }, 'Test sound'),
      soundStatus);

    const inputSel = h('select', { class: 'select', onchange: (e) => setSetting('inputMode', e.target.value) },
      h('option', { value: 'cell', selected: s.inputMode === 'cell' }, 'Cell first (tap cell, then glyph)'),
      h('option', { value: 'glyph', selected: s.inputMode === 'glyph' }, 'Glyph first (pick glyph, then tap cells)'));

    // ---- Graphics ----
    const GFX_LABEL = { low: 'Low', medium: 'Medium', high: 'High', ultra: 'Ultra' };
    const parseOpt = (v) => (v === 'auto' || Number.isNaN(Number(v)) ? v : Number(v));
    const select = (key, label, sub, options) => h('label', { class: 'set-row' },
      h('span', { class: 'set-text' }, h('span', {}, label), sub),
      h('select', { class: 'select', 'aria-label': label, dataset: { setting: key }, onchange: (e) => { setSetting(key, parseOpt(e.target.value)); sfx.tap(); } },
        options.map(([v, text]) => h('option', { value: String(v), selected: String(s[key] ?? 'auto') === String(v) }, text))));
    const autoNote = h('small', { class: 'gfx-auto-note' });
    const renderAutoNote = () => {
      const lvl = autoLevel();
      autoNote.textContent = settings().graphics === 'auto' || !settings().graphics
        ? `Auto picks the level for this device${lvl ? `: now ${GFX_LABEL[lvl]}` : ''}, and steps down if the game starts to stutter.`
        : 'Lower levels draw fewer effects and save battery.';
    };
    renderAutoNote();
    const offGfx = on('graphics', renderAutoNote);
    const tiltRow = toggle('tiltParallax', 'Tilt parallax', 'The sky shifts a little as you tilt your device. Asks for motion access on iPhone and iPad');
    // If motion access is refused, the setting turns itself off again: keep the switch in step.
    const offTilt = on('settings', ({ key }) => {
      if (key === 'tiltParallax') tiltRow.querySelector('input').checked = settings().tiltParallax === true;
    });
    const graphicsGroup = group('Graphics', [
      select('graphics', 'Quality', autoNote, [['auto', 'Auto'], ['low', 'Low'], ['medium', 'Medium'], ['high', 'High'], ['ultra', 'Ultra']]),
      select('cosmos', 'Living cosmos', h('small', {}, 'Full: the whole scene on the home screen, a calm sky while you play. Calm: calm everywhere. Off: the still space pictures'), [['full', 'Full'], ['calm', 'Calm'], ['off', 'Off']]),
      select('renderScale', 'Resolution', h('small', {}, 'Sharpness of the animated stars and sparks'), [['auto', 'Auto'], [1, '100%'], [0.75, '75%'], [0.5, '50%']]),
      select('frameCap', 'Frame rate', h('small', {}, 'For the animated background. Higher is smoother, lower saves battery'), [['auto', 'Auto'], [30, '30 fps'], [60, '60 fps'], [120, '120 fps']]),
      toggle('bgMotion', 'Background motion', 'The space backdrop drifts slowly'),
      toggle('glowEffects', 'Glow and blur effects', 'Pulsing glows and frosted-glass panels'),
      tiltSupported() ? tiltRow : null,
    ].filter(Boolean));

    // ---- Feedback ----
    const sendFeedback = () => {
      const where = isElectron ? 'desktop' : isNative ? platform : 'web';
      const errors = recentErrors();
      const body = [
        'What happened, or what would you like to see?', '', '', '',
        '---',
        `Alien Protocol ${appVersion()} · ${where} · graphics ${gfx().tier}`,
        `Screen ${window.innerWidth}x${window.innerHeight} @${window.devicePixelRatio || 1}x · ${navigator.userAgent}`,
        ...(errors.length ? ['Recent errors:', ...errors] : []),
      ].join('\n');
      if (PUBLISHER.supportEmail) {
        window.location.href = `mailto:${PUBLISHER.supportEmail}?subject=${encodeURIComponent('Alien Protocol feedback')}&body=${encodeURIComponent(body)}`;
      } else if (PUBLISHER.website) {
        window.open(`${PUBLISHER.website}support.html`, '_blank', 'noopener');
      }
    };

    const el = h('div', { class: 'page' },
      topbar('Settings', null, nav),
      h('div', { class: 'page-body settings' },
        group('Glyph lineup & theme', [
          setGrid,
          holidayRow,
          h('div', { class: 'set-row easy-row' },
            h('span', { class: 'set-text' }, h('span', {}, 'Easy colors'), h('small', {}, 'The board and screens for Easy puzzles in Zen Mode, and for the new Easy species')),
            easyRow),
          speciesRows,
          toggle('difficultyAliens', 'Each difficulty brings its own aliens', 'Campaign, Daily & Quick Play: Easy Alien Creatures · Medium Star Cadets · Hard Hostile Visitors · Alien Gnarly Horde · ULTRA Void Sovereigns · Quantum The Entangled. Zen & Alien Duel: Easy Soft Visitors, the rest the same.'),
          toggle('sectorSymbols', 'Otherwise, campaign uses each sector\'s lineup', 'Only when difficulty aliens are off. Off = always use your lineup.'),
        ]),
        group('Sound', [
          toggle('sfx', 'Sound effects'),
          slider('sfxVolume', 'Effects volume'),
          musicToggle,
          slider('musicVolume', 'Music volume'),
          songList,
          soundCheck,
          isNative ? toggle('haptics', 'Vibration', 'Haptic feedback on taps and mistakes') : null,
        ]),
        group('Board', [
          h('label', { class: 'set-row' },
            h('span', { class: 'set-text' }, h('span', {}, 'Tries per puzzle'), h('small', {}, 'Wrong glyphs you can make before the visitors arrive. Applies to new puzzles.')),
            triesSel),
          h('label', { class: 'set-row' }, h('span', { class: 'set-text' }, h('span', {}, 'Input style')), inputSel),
          toggle('highlightPeers', 'Highlight row, column and box'),
          toggle('highlightSame', 'Highlight matching glyphs'),
          toggle('constellation', 'Constellation lines', 'Connect matching glyphs on the board'),
          toggle('autoRemoveNotes', 'Auto-clear notes', 'Placing a glyph removes it from nearby notes'),
          toggle('showTimer', 'Show timer'),
          toggle('reduceMotion', 'Reduce motion', 'Calmer animations and background'),
          select('textSize', 'Text size', h('small', {}, isNative ? 'Auto follows your phone\'s text size' : 'Menus and labels; the board scales with the screen'),
            [['auto', 'Auto'], [1, '100%'], [1.15, '115%'], [1.3, '130%'], [1.5, '150%']]),
        ]),
        graphicsGroup,
        group('Privacy & data', [
          adsSupported ? h('p', { class: 'set-note' }, 'Alien Protocol is free and shows ads from Google AdMob. Rewarded videos are always optional.') : null,
          h('button', { class: 'btn btn-ghost btn-wide', type: 'button', onclick: () => openPrivacyPolicy() }, 'Privacy policy'),
          privacyOptionsAvailable() ? h('button', { class: 'btn btn-ghost btn-wide', type: 'button', onclick: () => showPrivacyOptions() }, 'Ad privacy choices') : null,
          adsSupported ? h('button', { class: 'btn btn-ghost btn-wide', type: 'button', onclick: () => openReportAd() }, 'Report an ad') : null,
          crashReportingAvailable() ? toggle('crashReports', 'Send crash reports', 'If the game crashes, a report with no personal data helps us fix it') : null,
          (PUBLISHER.supportEmail || PUBLISHER.website) ? h('button', { class: 'btn btn-ghost btn-wide settings-feedback', type: 'button', onclick: () => sendFeedback() }, 'Send feedback or report a bug') : null,
          isNative && canOpenStorePage() ? h('button', { class: 'btn btn-ghost btn-wide', type: 'button', onclick: () => openStorePage() }, 'Rate Alien Protocol') : null,
          h('button', {
            class: 'btn btn-danger btn-wide', type: 'button',
            onclick: async () => {
              const ok = await confirmModal({ title: 'Reset all progress?', message: 'Campaign stars, daily streak, stats, achievements and unlocked symbol sets will be erased. This cannot be undone.', confirmLabel: 'Erase everything', danger: true });
              if (!ok) return;
              await resetEverything();
              toast('Progress reset.');
              nav.reset('menu');
            },
          }, 'Reset all progress'),
        ]),
        h('div', { class: 'about' },
          h('b', {}, 'Alien Protocol'),
          h('small', {}, `Version ${appVersion()}${isElectron ? ' · desktop' : isNative ? '' : ' · web'}`),
          h('small', {}, 'Space photography, glyph art and synthesized music from the original Alien Glyph Sudoku. Fonts: Orbitron and Space Grotesk (SIL Open Font License).'))));
    return { el, destroy: () => { offMusic(); offGfx(); offTilt(); offSpecies(); offHolidays(); } };
  },
};

function group(title, rows) {
  return h('section', { class: 'set-group' }, h('h2', {}, title), h('div', { class: 'set-rows' }, rows));
}
