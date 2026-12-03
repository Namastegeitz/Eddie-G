/* Tilt parallax (Settings > Graphics > Tilt parallax, off by default): on phones and tablets
   the far sky and the planets shift a few pixels as the device tilts, while the ground and
   the UFO stay put. Reads the device orientation through @capacitor/motion (Web APIs; no
   native code). iOS asks the player for motion access, and only when they turn this on.
   Off under reduced motion, in Calm, and while the app is in the background. */
import { Motion } from '@capacitor/motion';
import { settings, setSetting } from '../core/profile.js';
import { on } from '../core/events.js';
import { toast } from './modal.js';

let df = null;
let handle = null;
let base = null;   // the resting angle, which follows the hand slowly
let starting = null;

const osReduced = () => window.matchMedia?.('(prefers-reduced-motion: reduce)').matches ?? false;
const wanted = () => settings().tiltParallax === true && !settings().reduceMotion && !osReduced();

/** Can this device tilt at all? (Phones and tablets; not desktops.) */
export const tiltSupported = () => typeof window !== 'undefined' && 'DeviceOrientationEvent' in window
  && (window.matchMedia?.('(pointer: coarse)').matches ?? false);

/** iOS 13+: must be asked during the tap that turned the setting on. */
function askPermission() {
  const ask = window.DeviceOrientationEvent?.requestPermission;
  if (typeof ask !== 'function') return Promise.resolve('granted');
  try { return ask.call(window.DeviceOrientationEvent); } catch { return Promise.resolve('denied'); }
}

/** Turn degrees from the resting angle into -1..1, for the screen's current rotation. */
export function tiltFromAngles(beta, gamma, rest, angle = 0) {
  const k = (v) => Math.max(-1, Math.min(1, v / 18));
  let x = k(gamma - rest.gamma), y = k(beta - rest.beta);
  if (angle === 90) [x, y] = [y, -x];
  else if (angle === 270 || angle === -90) [x, y] = [-y, x];
  else if (angle === 180) [x, y] = [-x, -y];
  return { x, y };
}

async function start() {
  if (handle || starting || !df) return;
  starting = (async () => {
    try {
      base = null;
      handle = await Motion.addListener('orientation', (e) => {
        if (e.beta == null || e.gamma == null) return;
        if (!base) base = { beta: e.beta, gamma: e.gamma };
        // The resting angle drifts toward how the device is held (a few seconds), so any
        // grip is neutral and only a change of tilt moves the sky.
        base.beta += (e.beta - base.beta) * 0.01;
        base.gamma += (e.gamma - base.gamma) * 0.01;
        const t = tiltFromAngles(e.beta, e.gamma, base, screen.orientation?.angle ?? window.orientation ?? 0);
        df.setTilt(-t.x, -t.y);
      });
    } catch (err) {
      console.warn('[tilt]', err?.message || err);
    } finally {
      starting = null;
    }
  })();
  await starting;
}

async function stop() {
  if (starting) await starting;
  const h = handle;
  handle = null;
  df?.setTilt(null);
  try { await h?.remove(); } catch { /* already gone */ }
}

function apply() { if (wanted()) start(); else stop(); }

export function initTilt(deepField) {
  df = deepField;
  if (!df) return;
  on('settings', ({ key }) => {
    if (key === 'tiltParallax' && settings().tiltParallax === true) {
      // Asked right inside the tap (iOS needs that), before anything is awaited.
      askPermission().then((r) => {
        if (r === 'granted') { apply(); return; }
        setSetting('tiltParallax', false);
        toast('Motion access was not allowed. You can allow it in your device settings.', { kind: 'info' });
      });
      return;
    }
    if (key === 'tiltParallax' || key === 'reduceMotion') apply();
  });
  on('profile-reset', apply);
  on('app-pause', stop);
  on('app-resume', apply);
  // On launch, only if it was already on (iOS remembers the earlier answer).
  if (wanted()) apply();
}
