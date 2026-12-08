/* ============================================================
   Ads (Google AdMob) — iOS and Android only.
   Web, PWA and desktop builds have no ads; every call here is a
   no-op there and rewarded actions are simply granted.

   Placements:
   - Banner: bottom of the screen on menus and during play.
   - Interstitial: only at a natural break (after a finished
     puzzle, when leaving the result screen), frequency capped.
   - Rewarded (not rewarded interstitial): optional — "Watch an ad"
     hints in the Supply Drop (1 hint per ad watched to the end) and
     the visitors' second chance after losing all tries.

   Ad unit IDs are Google's public TEST units in development builds.
   Real IDs come only from a production build's env vars (see
   .env.example and docs/ADS.md); VITE_ADS_TEST=1 forces test units.

   Rewarded ads are granted on the SDK's reward event only, never on
   close: the plugin's showRewardVideoAd() promise settles only when
   the reward is earned (never on an early close), so the flow below
   listens to the Rewarded / Dismissed / FailedToShow events instead.

   Tests: the web build with #e2e and ?ads=mock plays a fake rewarded
   ad (window.__alienMockAd = { mode: 'complete' | 'early' | 'fail' }).
   ============================================================ */

import { remote } from './remote.js';
import { isNative, platform } from './native.js';
import { emit } from '../core/events.js';
import { setAudioSuspended } from '../audio/audio.js';

const env = import.meta.env || {};

const TEST_UNITS = {
  android: {
    banner: 'ca-app-pub-3940256099942544/6300978111',
    interstitial: 'ca-app-pub-3940256099942544/1033173712',
    rewarded: 'ca-app-pub-3940256099942544/5224354917',
  },
  ios: {
    banner: 'ca-app-pub-3940256099942544/2934735716',
    interstitial: 'ca-app-pub-3940256099942544/4411468910',
    rewarded: 'ca-app-pub-3940256099942544/1712485313',
  },
};

function unitsFor(p) {
  const P = p === 'ios' ? 'IOS' : 'ANDROID';
  const t = TEST_UNITS[p] || TEST_UNITS.android;
  // Real units only in a release (production) build; development builds always use Google's test units.
  const real = (k) => (env.PROD && !env.VITE_ADS_TEST ? env[`VITE_ADMOB_${P}_${k}`] : '') || '';
  return {
    banner: real('BANNER') || t.banner,
    interstitial: real('INTERSTITIAL') || t.interstitial,
    rewarded: real('REWARDED') || t.rewarded,
  };
}

const UNITS = unitsFor(platform);
export const USING_TEST_ADS = Object.values(UNITS).some((id) => id.startsWith('ca-app-pub-3940256099942544/'));

// Frequency caps
const INTERSTITIAL_MIN_GAP_MS = 3 * 60_000;
const INTERSTITIAL_EVERY_N_GAMES = 2;

const state = {
  AdMob: null,
  mod: null,
  ready: false,
  bannerWanted: false,
  bannerShown: false,
  bannerHeight: 0,
  interstitialLoaded: false,
  rewardedLoaded: false,
  rewardedLoading: false,
  rewardedFailed: false,
  adOpen: false,
  lastInterstitialAt: Date.now(), // no interstitial in the first minutes of a session
  gamesSinceInterstitial: 0,
  privacyOptionsRequired: false,
};

export const adsSupported = isNative && (platform === 'ios' || platform === 'android');

// Fake rewarded ads for end-to-end tests (web build only, never on a phone).
const MOCK_ADS = !isNative && typeof location !== 'undefined' && location.hash.includes('e2e') && /[?&]ads=mock\b/.test(location.search);

/** Can this build show rewarded ads at all (real or the test mock)? */
export const rewardedSupported = adsSupported || MOCK_ADS;

/** True while a full-screen ad covers the game (the play screen must not auto-pause then). */
export const adOnScreen = () => state.adOpen;

/** 'ready' | 'loading' | 'failed' | 'off' — what the "Watch an ad" row shows. */
export function rewardedStatus() {
  if (!rewardedSupported || remote('disable_ads') || remote('disable_rewarded')) return 'off';
  if (state.rewardedLoaded) return 'ready';
  if (state.rewardedFailed && !state.rewardedLoading) return 'failed';
  return 'loading';
}
const statusChanged = () => emit('rewarded-status', rewardedStatus());

function setBannerInset(h) {
  state.bannerHeight = h;
  document.documentElement.style.setProperty('--ad-h', `${h}px`);
  document.documentElement.classList.toggle('has-banner', h > 0);
}

/** Consent → (iOS) tracking prompt → SDK init → preload. Never throws. */
export async function initAds() {
  if (!adsSupported || state.ready) return;
  try {
    state.mod = await import('@capacitor-community/admob');
    const { AdMob, AdmobConsentStatus, BannerAdPluginEvents, InterstitialAdPluginEvents, RewardAdPluginEvents } = state.mod;
    state.AdMob = AdMob;

    let consent = await AdMob.requestConsentInfo();
    if (consent.isConsentFormAvailable && consent.status === AdmobConsentStatus.REQUIRED) {
      consent = await AdMob.showConsentForm();
    }
    state.privacyOptionsRequired = consent.privacyOptionsRequirementStatus === 'REQUIRED';
    if (!consent.canRequestAds) return;

    if (platform === 'ios') {
      try {
        const t = await AdMob.trackingAuthorizationStatus();
        if (t.status === 'notDetermined') await AdMob.requestTrackingAuthorization();
      } catch { /* ignore */ }
    }

    // Ads suitable for a general audience with parental guidance; the game is not child-directed.
    await AdMob.initialize({ maxAdContentRating: 'ParentalGuidance', tagForChildDirectedTreatment: false, tagForUnderAgeOfConsent: false });

    await AdMob.addListener(BannerAdPluginEvents.SizeChanged, (size) => setBannerInset(size?.height > 0 ? size.height : 0));
    await AdMob.addListener(BannerAdPluginEvents.FailedToLoad, () => setBannerInset(0));
    await AdMob.addListener(InterstitialAdPluginEvents.Dismissed, () => { state.interstitialLoaded = false; preloadInterstitial(); });
    await AdMob.addListener(InterstitialAdPluginEvents.FailedToShow, () => { state.interstitialLoaded = false; preloadInterstitial(); });
    await AdMob.addListener(RewardAdPluginEvents.Dismissed, () => { state.rewardedLoaded = false; statusChanged(); preloadRewarded(); });

    state.ready = true;
    preloadInterstitial();
    preloadRewarded();
    statusChanged();
    if (state.bannerWanted) showBanner();
    emit('ads-ready');
  } catch (err) {
    console.warn('[ads] init failed', err);
  }
}

async function preloadInterstitial() {
  if (!state.ready || state.interstitialLoaded) return;
  try { await state.AdMob.prepareInterstitial({ adId: UNITS.interstitial }); state.interstitialLoaded = true; }
  catch { state.interstitialLoaded = false; setTimeout(preloadInterstitial, 60_000); }
}

let retryTimer = null;
async function preloadRewarded() {
  if (MOCK_ADS) return mockPreload();
  if (!state.ready || state.rewardedLoaded || state.rewardedLoading) return;
  state.rewardedLoading = true;
  statusChanged();
  try {
    await state.AdMob.prepareRewardVideoAd({ adId: UNITS.rewarded });
    state.rewardedLoaded = true;
    state.rewardedFailed = false;
  } catch {
    state.rewardedLoaded = false;
    state.rewardedFailed = true;
    clearTimeout(retryTimer);
    retryTimer = setTimeout(preloadRewarded, 30_000);
  }
  state.rewardedLoading = false;
  statusChanged();
}

/** Load a rewarded ad if none is ready (game start, Supply Drop opened). */
export function preloadRewardedAd() {
  if (rewardedStatus() === 'off') return;
  if (state.rewardedFailed && !state.rewardedLoading) state.rewardedFailed = false;
  preloadRewarded();
}

async function showBanner() {
  if (!state.ready || state.bannerShown) return;
  const { BannerAdSize, BannerAdPosition } = state.mod;
  try {
    state.bannerShown = true;
    await state.AdMob.showBanner({
      adId: UNITS.banner,
      adSize: BannerAdSize.ADAPTIVE_BANNER,
      position: BannerAdPosition.BOTTOM_CENTER,
      margin: 0,
    });
  } catch { state.bannerShown = false; setBannerInset(0); }
}

/** Screens call this: true on menus/play, false on full-screen moments. */
export async function setBannerVisible(visible) {
  state.bannerWanted = visible;
  if (!adsSupported || !state.ready) return;
  try {
    if (visible) {
      if (!state.bannerShown) await showBanner();
      else { await state.AdMob.resumeBanner(); }
    } else if (state.bannerShown) {
      await state.AdMob.hideBanner();
      setBannerInset(0);
    }
  } catch { /* ignore */ }
}

/** Count a finished puzzle toward the interstitial cap. */
export function noteGameFinished() { state.gamesSinceInterstitial++; }

/** Show an interstitial if the caps allow. Resolves when it's closed (or skipped). */
export async function maybeShowInterstitial() {
  if (!state.ready || !state.interstitialLoaded) return false;
  if (remote('disable_interstitials')) return false;
  if (state.gamesSinceInterstitial < INTERSTITIAL_EVERY_N_GAMES) return false;
  if (Date.now() - state.lastInterstitialAt < INTERSTITIAL_MIN_GAP_MS) return false;
  try {
    await state.AdMob.showInterstitial();
    state.lastInterstitialAt = Date.now();
    state.gamesSinceInterstitial = 0;
    state.interstitialLoaded = false;
    return true;
  } catch { return false; }
}

/**
 * Play the loaded rewarded ad. `onReward(token)` runs once, on the reward event (the player
 * watched to the end), even when the close event never comes or comes first. Game audio is
 * muted while the ad shows. Resolves when the ad is gone:
 *   'earned'      — the reward was given
 *   'closed'      — closed before the end (no reward)
 *   'failed'      — the ad could not be shown
 *   'unavailable' — no ad was loaded
 */
export function playRewardedAd({ onReward } = {}) {
  if (MOCK_ADS) return mockPlay(onReward);
  if (!adsSupported || !state.ready || !state.rewardedLoaded) return Promise.resolve('unavailable');
  const { AdMob } = state;
  const { RewardAdPluginEvents } = state.mod;
  const token = `ad-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 8)}`;
  return new Promise((resolve) => {
    const handles = [];
    const timers = [];
    let earned = false;
    let settled = false;
    const finish = (result) => {
      if (settled) return;
      settled = true;
      timers.forEach(clearTimeout);
      handles.forEach((hd) => { try { hd.remove(); } catch { /* ignore */ } });
      state.adOpen = false;
      setAudioSuspended(false);
      emit('ad-closed', result);
      statusChanged();
      preloadRewarded();
      resolve(result);
    };
    const reward = () => {
      if (earned) return;
      earned = true;
      try { onReward?.(token); } catch (err) { console.warn('[ads] reward handler failed', err); }
      // If the close event never arrives, don't leave the game waiting.
      timers.push(setTimeout(() => finish('earned'), 120_000));
    };
    const listen = async (ev, fn) => { try { handles.push(await AdMob.addListener(ev, fn)); } catch { /* ignore */ } };
    Promise.all([
      listen(RewardAdPluginEvents.Rewarded, reward),
      // The reward event can land just after the close: wait a moment before calling it "closed".
      listen(RewardAdPluginEvents.Dismissed, () => timers.push(setTimeout(() => finish(earned ? 'earned' : 'closed'), 700))),
      listen(RewardAdPluginEvents.FailedToShow, () => finish(earned ? 'earned' : 'failed')),
    ]).then(() => {
      state.adOpen = true;
      state.rewardedLoaded = false; // this ad is used up; the next one loads after it closes
      setAudioSuspended(true);
      emit('ad-open');
      // Resolves only when the reward is earned; rejects when the ad can't be shown.
      AdMob.showRewardVideoAd().then(reward, () => finish(earned ? 'earned' : 'failed'));
      // Nothing heard for 5 minutes: give the game back (no reward unless it was earned).
      timers.push(setTimeout(() => finish(earned ? 'earned' : 'closed'), 300_000));
    });
  });
}

/**
 * The visitors' second chance. Resolves to 'granted' (reward earned, or no ads on this
 * platform / rewarded ads switched off remotely), 'cancelled' (closed early) or 'unavailable'
 * (no ad could be loaded; the caller gives the gift anyway).
 */
export async function showRewarded() {
  if (!rewardedSupported) return 'granted';
  if (remote('disable_rewarded')) return 'granted'; // switched off remotely: give the reward without an ad
  if (!MOCK_ADS && !state.ready) return 'unavailable';
  if (!state.rewardedLoaded) {
    await preloadRewarded();
    if (!state.rewardedLoaded) return 'unavailable';
  }
  const res = await playRewardedAd();
  return res === 'earned' ? 'granted' : res === 'closed' ? 'cancelled' : 'unavailable';
}

// ---------------- Test mock ----------------
function mockPreload() {
  if (state.rewardedLoaded || state.rewardedLoading) return Promise.resolve();
  state.rewardedLoading = true;
  statusChanged();
  return new Promise((resolve) => setTimeout(() => {
    state.rewardedLoading = false;
    const failLoad = window.__alienMockAd?.load === 'fail';
    state.rewardedLoaded = !failLoad;
    state.rewardedFailed = failLoad;
    statusChanged();
    resolve();
  }, 150));
}

function mockPlay(onReward) {
  if (!state.rewardedLoaded) return Promise.resolve('unavailable');
  const mode = window.__alienMockAd?.mode || 'complete';
  const token = `mock-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 8)}`;
  state.adOpen = true;
  setAudioSuspended(true);
  emit('ad-open');
  const cover = document.createElement('div');
  cover.className = 'mock-ad';
  cover.textContent = 'Test ad';
  cover.style.cssText = 'position:fixed;inset:0;z-index:9999;display:grid;place-items:center;background:#000;color:#fff;font:700 24px system-ui';
  document.body.appendChild(cover);
  return new Promise((resolve) => setTimeout(() => {
    let result = mode === 'fail' ? 'failed' : mode === 'early' ? 'closed' : 'earned';
    if (result === 'earned') { onReward?.(token); if (window.__alienMockAd?.doubleReward) onReward?.(token); }
    cover.remove();
    state.adOpen = false;
    state.rewardedLoaded = false;
    setAudioSuspended(false);
    emit('ad-closed', result);
    statusChanged();
    mockPreload();
    resolve(result);
  }, window.__alienMockAd?.ms ?? 400));
}

export function privacyOptionsAvailable() { return adsSupported && state.privacyOptionsRequired; }

export async function showPrivacyOptions() {
  if (!state.AdMob) return;
  try { await state.AdMob.showPrivacyOptionsForm(); } catch { /* ignore */ }
}
