/* ============================================================
   Alien Protocol — boot.
   ============================================================ */

import '@fontsource/orbitron/latin-500.css';
import '@fontsource/orbitron/latin-700.css';
import '@fontsource/orbitron/latin-900.css';
import '@fontsource/space-grotesk/latin-400.css';
import '@fontsource/space-grotesk/latin-500.css';
import '@fontsource/space-grotesk/latin-700.css';
// Lineup display faces
import '@fontsource/exo-2/latin-700.css';
import '@fontsource/audiowide/latin-400.css';
import '@fontsource/fredoka/latin-600.css';
import '@fontsource/cinzel/latin-700.css';
import '@fontsource/quicksand/latin-700.css';
import '@fontsource/black-ops-one/latin-400.css';
import '@fontsource/creepster/latin-400.css';
import '@fontsource/bungee/latin-400.css';
import './styles/base.css';
import './styles/play.css';
import './styles/screens.css';
import './styles/themes.css';
import './styles/encounter.css';
import './styles/duel.css';
import './styles/graphics.css';
import './styles/deepfield.css';
import './styles/powerups.css';

import { initStorage } from './core/storage.js';
import { initProfile, settings } from './core/profile.js';
import { on, emit } from './core/events.js';
import { configureAudio, unlockAudio, setAudioSuspended, sfx, music, audioStatus } from './audio/audio.js';
import { initPlatform, hideSplash, isNative, isElectron, setHapticsEnabled } from './platform/native.js';
import { initAds } from './platform/ads.js';
import { initBilling } from './platform/billing.js';
import { initBackground } from './ui/background.js';
import { initModals, toast } from './ui/modal.js';
import { initRouter, registerScreen, reset, handleBack, refreshTheme } from './ui/router.js';
import { installGlyphSprite } from './data/symbols.js';
import { applyTheme, setEasyPalette } from './ui/theme.js';
import { initStarfield, setReducedMotion } from './ui/starfield.js';
import { initCosmos } from './ui/cosmos.js';
import { applyGraphics } from './ui/graphics.js';
import { initCrashReporting, setCrashContext } from './platform/crash.js';
import { initRemote, updateNotice, remote } from './platform/remote.js';
import { initTextSize, applyTextSize } from './platform/textsize.js';
import { showUpdateNotice } from './ui/update-notice.js';
import { menuScreen } from './ui/screens/menu.js';
import { playScreen } from './ui/screens/play.js';
import { campaignScreen, sectorScreen } from './ui/screens/campaign.js';
import { dailyScreen } from './ui/screens/daily.js';
import { statsScreen, achievementsScreen, howtoScreen } from './ui/screens/info.js';
import { settingsScreen } from './ui/screens/settings.js';
import { duelScreen } from './ui/screens/duel.js';
import { SYMBOL_SETS } from './data/symbols.js';
import { speciesDifficulty, diffName } from './data/species.js';
import { h } from './ui/dom.js';
import { THEMES } from './data/themes.js';

const GFX_KEYS = ['graphics', 'renderScale', 'frameCap', 'bgMotion', 'glowEffects'];

function applySettings() {
  const s = settings();
  configureAudio({ sfx: s.sfx, sfxVolume: s.sfxVolume, music: s.music, musicVolume: s.musicVolume });
  setHapticsEnabled(s.haptics);
  document.documentElement.classList.toggle('reduce-motion', !!s.reduceMotion);
  setReducedMotion(!!s.reduceMotion);
}

async function boot() {
  await initStorage({ native: isNative });
  initProfile();
  initCrashReporting();
  initTextSize();
  on('settings', ({ key }) => { if (key === 'textSize') applyTextSize(); });
  on('graphics', (g) => setCrashContext('graphics', g.tier));
  applySettings();
  installGlyphSprite();
  setEasyPalette(settings().easyPalette);
  applyTheme(settings().symbolSet);
  applyGraphics();
  initStarfield(document.querySelector('.starfield'));
  initCosmos(document.querySelector('.starfield'));
  on('settings', ({ key }) => { if (GFX_KEYS.includes(key)) applyGraphics(); });
  on('profile-reset', () => applyGraphics());
  on('settings', applySettings);
  on('settings', ({ key }) => { if (key === 'symbolSet' || key === 'sectorSymbols') refreshTheme(); });
  on('settings', ({ key }) => { if (key === 'easyPalette') { setEasyPalette(settings().easyPalette); refreshTheme(); } });
  on('profile-reset', () => setEasyPalette(settings().easyPalette));
  on('profile-reset', applySettings);

  initBackground();
  initModals(document.getElementById('modal-root'), document.getElementById('toast-root'));
  initRouter(document.getElementById('screen-root'));
  [menuScreen, playScreen, campaignScreen, sectorScreen, dailyScreen, statsScreen, achievementsScreen, howtoScreen, settingsScreen, duelScreen]
    .forEach(registerScreen);

  on('achievements', (list) => {
    list.forEach((a, k) => setTimeout(() => { sfx.achievement(); toast(`${a.name} — ${a.desc}`, { kind: 'achievement', icon: a.icon, duration: 3600 }); }, k * 700));
  });
  on('sets-unlocked', (keys) => keys.forEach((k) => toast(`New symbol set: ${SYMBOL_SETS[k].name}`, { kind: 'success', icon: '🧩' })));
  // A win that unlocks a new species: a note over the result card, which opens about a second after the win.
  on('species-unlocked', (keys) => keys.forEach((k, i) => setTimeout(() => toast(
    `New species unlocked: ${SYMBOL_SETS[k].name}! Pick them for ${diffName(speciesDifficulty(k))} in Settings.`,
    { kind: 'success', icon: h('span', { class: 'toast-glyph', html: SYMBOL_SETS[k].svgs[0] }), duration: 5200 }), 1400 + i * 900)));
  // The third win of an alien holiday event keeps its crew (data/holidays.js).
  on('holiday-kept', (k) => setTimeout(() => toast(
    `Holiday crew kept: ${SYMBOL_SETS[k].name}! Pick them as your lineup in Settings.`,
    { kind: 'success', icon: h('span', { class: 'toast-glyph', html: SYMBOL_SETS[k].svgs[THEMES[k].hero - 1] }), duration: 5200 }), 1400));

  await initPlatform({
    onBack: () => handleBack(),
    onPause: () => { emit('app-pause'); setAudioSuspended(true); },
    onResume: () => { setAudioSuspended(false); emit('app-resume'); },
  });

  // Desktop/web: Escape acts like the back button.
  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') { handleBack(); e.preventDefault(); }
  });

  // Audio can only start during a user gesture. On touch screens that is the finger
  // lifting (pointerup/touchend/click), not touching down, so listen to all of them.
  const unlock = () => unlockAudio();
  for (const type of ['pointerdown', 'pointerup', 'touchend', 'click', 'keydown']) {
    window.addEventListener(type, unlock, { capture: true, passive: true });
  }

  if (location.hash.includes('e2e')) { window.__alienMusic = music; window.__alienAudioStatus = audioStatus; }
  reset('menu');
  document.getElementById('boot-splash')?.classList.add('gone');
  setTimeout(() => document.getElementById('boot-splash')?.remove(), 600);
  hideSplash();

  // Native only, after the menu is on screen: remote switches (Firebase Remote Config,
  // shipped defaults when it isn't set up), any update notice, the store (hint packs:
  // grants purchases that finished while the game was closed), then ads (consent first).
  if (isNative) {
    setTimeout(async () => {
      await initRemote();
      const notice = updateNotice();
      if (notice) showUpdateNotice(notice);
      initBilling();
      if (!remote('disable_ads')) initAds();
    }, 800);
  } else {
    initBilling(); // web/desktop: no store (only the end-to-end test mock)
  }
  on('hints-arrived', (n) => { if (!document.querySelector('.screen-play')) toast(`Your ${n} ${n === 1 ? 'hint has' : 'hints have'} arrived in the Hint Bank.`, { kind: 'success', icon: '💡' }); });

  registerServiceWorker();
}

/** Offline support for the web/PWA build only. */
function registerServiceWorker() {
  if (isNative || isElectron || !('serviceWorker' in navigator)) return;
  if (!/^https?:$/.test(location.protocol)) return;
  if (import.meta.env.DEV || import.meta.env.VITE_NO_SW) return;
  import('virtual:pwa-register')
    .then(({ registerSW }) => registerSW({ immediate: true }))
    .catch(() => { /* not available in this build */ });
}

boot().catch((err) => {
  console.error(err);
  hideSplash();
  const el = document.getElementById('boot-splash');
  if (el) el.querySelector('.boot-text').textContent = 'Something went wrong starting the game. Please reload.';
  window.__alienBootError?.(String((err && (err.stack || err.message)) || err));
});
