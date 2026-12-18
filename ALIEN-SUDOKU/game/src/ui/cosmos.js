/* The app side of the Deep Field (scene/deepfield): which preset each screen shows, and
   the switches that turn it off.

   Settings > Graphics > Living cosmos ('full' default):
     full  home: the whole scene; menus, Daily, pickers, star chart: sky only, dimmed;
           play: Calm behind the board
     calm  Calm everywhere
     off   the old photo backdrops and star field
   Remote Config `deepfield_enabled` (default true) and a device without WebGL2 or Canvas2D
   also fall back to the old backdrops. Reduced motion (OS or in-game) freezes the sky. */

import { initDeepField } from '../scene/deepfield/index.js';
import { settings } from '../core/profile.js';
import { on, emit } from '../core/events.js';
import { gfx, stepDownAuto } from './graphics.js';
import { remote } from '../platform/remote.js';
import { THEMES } from '../data/themes.js';
import { setStarfieldPaused } from './starfield.js';
import { initTilt } from './tilt.js';

let df = null;
let want = { preset: 'full', opts: { seed: 'visit' } };
let overlay = 0;
let visit = 0;
let anchorSel = null; // the element the full scene centers its UFO on (home: the hero spot)

const osReduced = () => window.matchMedia?.('(prefers-reduced-motion: reduce)').matches ?? false;
// "Background motion" off freezes the sky as well.
const reduced = () => !!settings().reduceMotion || settings().bgMotion === false || osReduced();
const enabled = () => settings().cosmos !== 'off' && remote('deepfield_enabled') !== false;

export function initCosmos(host) {
  if (!host) return;
  const q = new URLSearchParams(location.search);
  try {
    df = initDeepField(host, {
      tier: () => gfx().tier,
      auto: () => (settings().graphics || 'auto') === 'auto',
      onSlow: (next) => stepDownAuto(next),
      reducedMotion: reduced,
      noWebGL: q.get('webgl') === '0' || window.__ALIEN_NO_WEBGL__ === true,
      allowSoftwareGL: q.get('webgl') === 'force',
      debugFps: q.get('fps') === '1',
      fpsCap: () => gfx().fps,
      scale: () => gfx().scale,
    });
  } catch (e) {
    console.warn('[cosmos]', e);
    df = null;
    return;
  }
  initTilt(df);
  on('graphics', (g) => df?.setTier(g.tier));
  on('settings', ({ key }) => {
    if (key === 'cosmos') apply();
    if (key === 'reduceMotion' || key === 'bgMotion') df?.refresh();
    if (key === 'renderScale' || key === 'frameCap') df?.setTier(gfx().tier, true);
  });
  on('profile-reset', apply);
  on('remote', apply);
  on('app-pause', () => df?.pause());
  on('app-resume', () => { if (!document.hidden) df?.resume(); });
  document.addEventListener('visibilitychange', () => (document.hidden ? df?.pause() : df?.resume()));
  window.matchMedia?.('(prefers-reduced-motion: reduce)').addEventListener?.('change', () => df?.refresh());
  let t = 0;
  window.addEventListener('resize', () => { clearTimeout(t); t = setTimeout(remeasure, 60); });
  on('settings', ({ key }) => { if (key === 'textSize') requestAnimationFrame(remeasure); });
  document.fonts?.ready?.then(remeasure);
  if (location.hash.includes('e2e') || q.get('fps') === '1') window.__alienCosmos = df;
}

function apply() {
  if (!df) return;
  const on = enabled();
  let preset = on ? want.preset : 'off';
  if (on && settings().cosmos === 'calm') preset = 'calm';
  if (on && overlay > 0 && preset === 'full') preset = 'sky';
  df.setCosmos(preset, want.opts);
  const active = preset !== 'off' && df.state().kind !== 'none';
  setStarfieldPaused(active);
  // The home screen's hero spot belongs to the scene's UFO, also while a picker is open.
  document.documentElement.classList.toggle('deepfield-hero', active && want.preset === 'full' && settings().cosmos !== 'calm');
  emit('cosmos', { preset, active });
}

/**
 * Called by the router for each screen. def.cosmos: a preset name, or
 * (params, inst) => { preset, seed?, sector?, tint?, holiday? }. Screens without one show the sky
 * of the scene already on screen.
 */
export function setCosmosFor(def, params, inst) {
  const c = typeof def.cosmos === 'function' ? def.cosmos(params || {}, inst) : def.cosmos;
  const spec = typeof c === 'string' ? { preset: c } : c || { preset: 'sky' };
  const opts = { seed: spec.seed || 'keep', sector: spec.sector, tint: spec.tint, holiday: spec.holiday || null };
  anchorSel = spec.anchor || null;
  if (opts.seed === 'visit') opts.visit = ++visit;
  if (opts.seed === 'keep') {
    // Keep whatever scene is showing (no reshuffle between menus).
    opts.seed = want.opts.seed;
    opts.visit = want.opts.visit;
    opts.sector = want.opts.sector;
    opts.tint = want.opts.tint;
    opts.holiday = want.opts.holiday;
  }
  opts.anchor = boxOf(anchorSel);
  want = { preset: spec.preset, opts };
  apply();
}

/** An element's box in CSS px, ignoring transforms (screens slide in). */
function boxOf(sel) {
  const el = sel && document.querySelector(sel);
  if (!el || !el.offsetHeight) return null;
  let x = 0, y = 0;
  for (let n = el; n; n = n.offsetParent) { x += n.offsetLeft; y += n.offsetTop; }
  for (let p = el.parentElement; p; p = p.parentElement) { x -= p.scrollLeft || 0; y -= p.scrollTop || 0; }
  return { x, y, w: el.offsetWidth, h: el.offsetHeight };
}

function remeasure() {
  if (anchorSel) df?.setAnchor(boxOf(anchorSel));
}

/** A picker or sheet over the home scene: show the sky only while it is open. */
export function cosmosOverlay(open) {
  overlay = Math.max(0, overlay + (open ? 1 : -1));
  apply();
}

/** The rival's colors, for the Alien Duel tint. */
export function rivalTint(rival) {
  const t = THEMES[rival?.look?.set];
  return t ? [t.rgb.c1, t.rgb.c2] : null;
}

export const cosmosState = () => df?.state() || null;
