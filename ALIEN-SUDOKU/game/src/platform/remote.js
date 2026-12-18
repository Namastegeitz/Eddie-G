/* Remote switches through Firebase Remote Config (iOS and Android only).

   The defaults below ship in the app. With no Firebase project, no network or a failed
   fetch, the game behaves exactly as it does without this file. Keys (all optional, set in
   the Firebase console → Remote Config):
     disable_ads            true → no banner, interstitial or rewarded ads
     disable_interstitials  true → no between-game ads
     disable_rewarded       true → rewarded videos are skipped (the reward is given)
     min_version            e.g. "1.3.0" → players on an older version see a "new version" note
     force_below_version    e.g. "1.2.0" → older versions must update before playing
     update_message         text for those notes (optional)
     deepfield_enabled      false → the living cosmos (Deep Field) is off; the photo backdrops show
     hints_free_per_game    free hints in each game (3)
     hints_free_claim_per_game  free hints the Supply Drop gives once per game (1)
     hints_ads_per_game     rewarded ads a game can turn into hints (10)
     hints_ads_enabled      false → no "Watch an ad" hints
     hints_shop_enabled     false → no Supply Drop (no free claim, no packs, no ad hints)
     hints_zen_unlimited    false → Zen mode uses the same hint pots as every other mode
     powerups_enabled       false → no power-ups anywhere: no button, tray, effects or Salvage Crates
     holidays_enabled       false → no holiday events: no menu banner, holiday Daily look or sky, no
                            event win count (data/holidays.js); crews already kept stay usable
   Values are fetched at most every 12 hours and applied on the next launch, never mid-game. */

import { isNative, appVersion } from './native.js';
import { emit } from '../core/events.js';

const FIREBASE = typeof __FIREBASE__ !== 'undefined' && __FIREBASE__ && isNative;

export const REMOTE_DEFAULTS = Object.freeze({
  disable_ads: false,
  disable_interstitials: false,
  disable_rewarded: false,
  min_version: '',
  force_below_version: '',
  update_message: '',
  deepfield_enabled: true,
  hints_free_per_game: 3,
  hints_free_claim_per_game: 1,
  hints_ads_per_game: 10,
  hints_ads_enabled: true,
  hints_shop_enabled: true,
  hints_zen_unlimited: true,
  powerups_enabled: true,
  holidays_enabled: true,
});

let values = { ...REMOTE_DEFAULTS };

/** Set some switches by hand (unit tests, and the #e2e hook below). Unknown keys are ignored. */
export function overrideRemote(partial = {}) {
  const next = { ...values };
  for (const [key, v] of Object.entries(partial)) {
    if (!(key in REMOTE_DEFAULTS)) continue;
    const def = REMOTE_DEFAULTS[key];
    next[key] = typeof def === 'boolean' ? v === true || v === 'true' || v === '1'
      : typeof def === 'number' ? (Number.isFinite(Number(v)) ? Number(v) : def) : String(v);
  }
  values = next;
  return values;
}

// Test hook (web build with #e2e only): ?rc=holidays_enabled:false,powerups_enabled:false
if (!isNative && typeof location !== 'undefined' && String(location.hash).includes('e2e')) {
  const rc = new URLSearchParams(location.search).get('rc');
  if (rc) overrideRemote(Object.fromEntries(rc.split(',').map((kv) => kv.split(':')).filter((p) => p.length === 2)));
}

/** A switch's current value (the shipped default until a fetch succeeds). */
export function remote(key) { return values[key]; }

/** Every current value (the hint rules read theirs from here). */
export function remoteValues() { return values; }

/** -1, 0 or 1, comparing "1.2.10" with "1.2.9" correctly. Non-numbers count as 0. */
export function compareVersions(a, b) {
  const pa = String(a).split('.').map((x) => parseInt(x, 10) || 0);
  const pb = String(b).split('.').map((x) => parseInt(x, 10) || 0);
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
    const d = (pa[i] || 0) - (pb[i] || 0);
    if (d) return d < 0 ? -1 : 1;
  }
  return 0;
}

/** What to tell this version: null, { force: false, ... } or { force: true, ... }. */
export function updateNotice(v = values, current = appVersion()) {
  if (!/^\d/.test(current)) return null; // dev builds
  if (v.force_below_version && compareVersions(current, v.force_below_version) < 0) {
    return { force: true, message: v.update_message || 'This version of Alien Protocol is too old. Please update to keep playing.' };
  }
  if (v.min_version && compareVersions(current, v.min_version) < 0) {
    return { force: false, message: v.update_message || 'A new version of Alien Protocol is available, with fixes and new features.' };
  }
  return null;
}

/** True when Remote Config has no value for a key (source "static"). */
export const isUnset = (r) => !r || r.source === 0 || r.source === 'static' || r.source === 'STATIC';

/** Read the values activated last time (fast), then fetch new ones for next launch. */
export async function initRemote() {
  if (!FIREBASE) return values;
  try {
    const { FirebaseRemoteConfig } = await import('@capacitor-firebase/remote-config');
    const read = async () => {
      const next = { ...REMOTE_DEFAULTS };
      for (const [key, def] of Object.entries(REMOTE_DEFAULTS)) {
        try {
          // A key that isn't set in the console comes back from the static source (as false or
          // ''): keep the shipped default then, so default-true switches stay on.
          if (typeof def === 'boolean') { const r = await FirebaseRemoteConfig.getBoolean({ key }); next[key] = isUnset(r) ? def : !!r?.value; }
          else if (typeof def === 'number') { const r = await FirebaseRemoteConfig.getNumber({ key }); next[key] = isUnset(r) || !Number.isFinite(r?.value) ? def : r.value; }
          else { const r = await FirebaseRemoteConfig.getString({ key }); if (typeof r?.value === 'string') next[key] = r.value; }
        } catch { /* keep the default */ }
      }
      return next;
    };
    values = await read();
    emit('remote', values);
    // Fetch in the background; activated values are used from the next launch on.
    FirebaseRemoteConfig.fetchConfig({ minimumFetchIntervalInSeconds: 12 * 3600 })
      .then(() => FirebaseRemoteConfig.activate())
      .catch(() => {});
  } catch { /* keep defaults */ }
  return values;
}
