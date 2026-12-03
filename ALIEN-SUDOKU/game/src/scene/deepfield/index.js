/* Deep Field: the living cosmos behind the UI.

   One full-screen canvas (pointer-events: none) under #app. WebGL2 when the device has it,
   a simpler Canvas2D picture when it does not, and a still frame when even the lowest tier
   runs over budget. The app tells it what to show with setCosmos(preset, scene options):

     full  home: the whole reference scene (sky, planets, ground, UFO, beam, characters)
     sky   menus, Daily, pickers, star chart: sky layers only, slightly dimmed
     calm  during play: 35% brightness, 4x slower, no shooting or close stars
     off   nothing (the app shows its old backdrops instead)

   Scene options: { seed: 'visit' | 'daily' | <string>, sector, tint }. 'visit' reshuffles
   (never the same beam set twice in a row); 'daily' uses today's date so every player shares
   the sky. */

import { DF_TIERS, PRESETS, createAvgWatch, stepDown, dprFor } from './tiers.js';
import { makeRecipe, createSequencer, dateKey } from './seed.js';
import { layout } from './layout.js';
import { createScene } from './scene.js';
import { buildAtlas } from './atlas.js';
import { createGLRenderer } from './renderer-gl.js';
import { create2DRenderer } from './renderer-2d.js';

const LAST_KEY = 'alien-sudoku:df-last-beam';

export function initDeepField(host, deps = {}) {
  const {
    tier: getTier = () => 'high',
    auto: isAuto = () => true,
    onSlow = () => {},
    reducedMotion = () => false,
    noWebGL = false,
    debugFps = false,
  } = deps;

  const canvas = document.createElement('canvas');
  canvas.className = 'deepfield-canvas';
  canvas.setAttribute('aria-hidden', 'true');
  host.prepend(canvas);

  const seq = createSequencer({
    recall: () => { try { return localStorage.getItem(LAST_KEY); } catch { return null; } },
    remember: (k) => { try { localStorage.setItem(LAST_KEY, k); } catch { /* private mode */ } },
  });

  let renderer = null;
  let kind = 'none';
  let lost = false;
  let preset = 'off';
  let recipe = null;
  let recipeKey = '';
  let scene = null;
  let atlas = null;
  let atlasFor = null;
  let L = null;
  let tierName = 'high';
  let mode = 'live'; // 'live' | 'static'
  let raf = 0;
  let paused = false;
  let last = 0, lastDraw = 0;
  let fade = 0; // dip to dark on a scene change, 0..1
  let watch = createAvgWatch();
  let frames = 0;
  let errors = 0;
  const fps = { n: 0, t: 0, value: 0, ms: 0, el: null };

  function makeRenderer() {
    renderer?.dispose?.();
    renderer = null;
    if (!noWebGL) {
      try { renderer = createGLRenderer(canvas); } catch (e) { renderer = null; reportError(e); }
    }
    if (!renderer) renderer = create2DRenderer(canvas);
    kind = renderer ? renderer.kind : 'none';
  }

  function reportError(e) {
    errors++;
    if (typeof console !== 'undefined' && deps.log !== false) console.warn('[deepfield]', e?.message || e);
  }

  function safeTop() {
    const v = getComputedStyle(document.documentElement).getPropertyValue('--sat');
    return parseFloat(v) || 0;
  }

  function rebuild() {
    if (!renderer || !recipe || preset === 'off') return;
    const W = Math.max(1, window.innerWidth), H = Math.max(1, window.innerHeight);
    const t = DF_TIERS[tierName] || DF_TIERS.high;
    L = layout(W, H, { safeTop: safeTop(), seed: recipe.crystals, poleX: recipe.poleX });
    const prev = scene;
    scene = createScene(recipe, L, t);
    if (prev && prev.recipe === recipe) { scene.motion = prev.motion; scene.real = prev.real; }
    scene.atlas = atlas && atlasFor === recipe ? atlas : null;
    renderer.resize(W, H, dprFor(tierName, window.devicePixelRatio || 1), t);
    renderer.setScene(scene);
    if (scene.atlas) renderer.setAtlas(atlas.canvas);
    if (!scene.atlas) loadAtlas(recipe);
  }

  function loadAtlas(r) {
    const s = scene;
    buildAtlas(s.sprites(), s.bigSprites()).then((a) => {
      if (recipe !== r || lost) return;
      atlas = a;
      atlasFor = r;
      if (scene) scene.atlas = a;
      try { renderer?.setAtlas(a.canvas); } catch (e) { reportError(e); }
      if (mode === 'static') drawOnce();
    }).catch(reportError);
  }

  function resolveRecipe(opts) {
    const o = opts || {};
    const seed = o.seed || 'visit';
    const key = JSON.stringify([seed === 'visit' ? `visit:${o.visit ?? ''}` : seed, o.sector ?? null, o.tint ?? null, seed === 'daily' ? dateKey() : '']);
    if (key === recipeKey && recipe) return false;
    recipeKey = key;
    if (seed === 'visit') recipe = seq.next({ sector: o.sector ?? null, tint: o.tint ?? null });
    else if (seed === 'daily') recipe = makeRecipe(`daily:${dateKey()}`, { sector: o.sector ?? null, tint: o.tint ?? null });
    else recipe = makeRecipe(seed, { sector: o.sector ?? null, tint: o.tint ?? null });
    return true;
  }

  function presetOpts() {
    const p = PRESETS[preset] || PRESETS.full;
    const rm = reducedMotion();
    return {
      p, rm,
      draw: { fg: p.fg, bright: p.bright, twAmp: rm ? 0.35 : 1, sparkle: preset === 'calm' ? 0.4 : 0.8, dim: fade },
      update: { speed: rm ? 0 : p.speed, shooters: p.shooters && !rm, near: p.near, traffic: p.traffic && !rm, fg: p.fg, events: !rm },
      build: { fg: p.fg, near: p.near, twAmp: rm ? 0.35 : 1 },
    };
  }

  function drawOnce(dt = 0) {
    if (!renderer || !scene || lost) return;
    const o = presetOpts();
    try {
      scene.update(dt, o.update);
      scene.build(o.build);
      renderer.render(o.draw);
      frames++;
    } catch (e) {
      reportError(e);
      stop();
    }
  }

  function loop(now) {
    raf = 0;
    if (paused || lost || preset === 'off' || mode !== 'live') return;
    raf = requestAnimationFrame(loop);
    const o = presetOpts();
    const cap = o.rm ? 20 : Math.min(o.p.fpsCap, (DF_TIERS[tierName] || DF_TIERS.high).fps);
    const minGap = 1000 / cap - 2;
    if (lastDraw && now - lastDraw < minGap) return;
    const dt = last ? (now - last) / 1000 : 0;
    const gap = lastDraw ? now - lastDraw : 0;
    last = now;
    lastDraw = now;
    if (fade > 0) fade = Math.max(0, fade - dt * 1.6);
    const t0 = performance.now();
    drawOnce(dt);
    const work = performance.now() - t0;
    tick(now, gap, work);
    // The frame-time rule: the 120-frame average of the time between drawn frames, measured
    // against the 60 fps budget (20 ms). Capped presets (30 fps) are judged by the work done.
    const measured = cap >= 55 ? gap : work * 1.5;
    if (watch(measured)) slowDown();
  }

  function slowDown() {
    const next = stepDown(tierName, isAuto());
    if (!next) return;
    watch = createAvgWatch();
    if (next === 'static') {
      mode = 'static';
      stop();
      drawOnce();
      return;
    }
    onSlow(next);
  }

  function tick(now, gap, work) {
    if (!debugFps) return;
    fps.n++;
    fps.ms = fps.ms * 0.9 + work * 0.1;
    if (now - fps.t > 500) {
      fps.value = Math.round((fps.n * 1000) / (now - fps.t || 1));
      fps.t = now;
      fps.n = 0;
      if (!fps.el) {
        fps.el = document.createElement('div');
        fps.el.className = 'deepfield-fps';
        document.body.appendChild(fps.el);
      }
      fps.el.textContent = `${fps.value} fps · ${fps.ms.toFixed(1)} ms · ${tierName}${mode === 'static' ? ' (still)' : ''} · ${kind} · ${preset}`;
    }
  }

  function start() {
    if (raf || paused || lost || preset === 'off') return;
    if (mode === 'static') { drawOnce(); return; }
    last = 0;
    lastDraw = 0;
    raf = requestAnimationFrame(loop);
  }
  function stop() { if (raf) cancelAnimationFrame(raf); raf = 0; }

  canvas.addEventListener('webglcontextlost', (e) => {
    e.preventDefault();
    lost = true;
    stop();
  });
  canvas.addEventListener('webglcontextrestored', () => {
    lost = false;
    makeRenderer();
    atlas = null;
    atlasFor = null;
    rebuild();
    start();
  });

  let resizeTimer = 0;
  window.addEventListener('resize', () => {
    clearTimeout(resizeTimer);
    resizeTimer = setTimeout(() => {
      rebuild();
      if (mode === 'static') drawOnce();
    }, 120);
  });

  makeRenderer();

  const api = {
    /** Show a preset. opts: scene options (see top). Returns true if the scene changed. */
    setCosmos(next, opts) {
      const prevPreset = preset;
      preset = PRESETS[next] ? next : 'off';
      document.documentElement.classList.toggle('deepfield-on', preset !== 'off' && !!renderer);
      document.documentElement.classList.toggle('deepfield-full', preset === 'full' && !!renderer);
      document.documentElement.dataset.cosmos = preset;
      if (preset === 'off') { stop(); canvas.style.visibility = 'hidden'; return false; }
      canvas.style.visibility = '';
      const changed = resolveRecipe(opts);
      if (changed || !scene) {
        if (scene && changed) fade = 1;
        atlas = changed ? null : atlas;
        rebuild();
      } else if (prevPreset !== preset && renderer) {
        // Same scene, other preset: the foreground may need its ground drawn.
        renderer.invalidateGround?.();
      }
      if (mode === 'static') drawOnce(); else start();
      return changed;
    },
    /** The graphics level changed (Settings, or Auto stepped down). */
    setTier(name) {
      const t = DF_TIERS[name] ? name : 'high';
      if (t === tierName && scene) return;
      tierName = t;
      watch = createAvgWatch();
      if (scene) rebuild();
    },
    pause() { paused = true; stop(); },
    resume() {
      if (!paused) return;
      paused = false;
      start();
    },
    /** Reduced motion changed: draw at once so a frozen sky shows its new state. */
    refresh() { if (mode === 'static' || !raf) drawOnce(); },
    state: () => ({ kind, preset, tier: tierName, mode, frames, errors, lost, paused, atlasReady: !!(scene && scene.atlas), seed: recipe?.seed, beamKey: recipe?.beamKey, sector: recipe?.sector }),
    canvas,
    /** For tests and tools: advance the scene by `seconds` and draw (no animation loop). */
    step(seconds = 0) {
      if (!scene) return;
      const o = presetOpts();
      let left = seconds;
      while (left > 0.1) { scene.update(0.1, o.update); left -= 0.1; }
      drawOnce(Math.max(0, left));
    },
    /** For tests and tools: trigger 'peek' | 'ship' | 'constellation' | 'shoot' now. */
    force(what) { scene?.force(what); },
    events: () => scene?.events() || null,
    recipe: () => recipe,
  };
  tierName = DF_TIERS[getTier()] ? getTier() : 'high';
  return api;
}
