/* Deep Field: the living cosmos behind the UI.

   One full-screen canvas (pointer-events: none) under #app. WebGL2 when the device has it,
   a simpler Canvas2D picture when it does not, and a still frame when even the lowest tier
   runs over budget. The app tells it what to show with setCosmos(preset, scene options):

     full  home: the whole reference scene (sky, planets, ground, UFO, beam, characters)
     sky   menus, Daily, pickers, star chart: sky layers only, slightly dimmed
     calm  during play: 35% brightness, 4x slower, no shooting or close stars
     off   nothing (the app shows its old backdrops instead)

   Scene options: { seed: 'visit' | 'daily' | <string>, sector, tint, holiday }. 'visit' reshuffles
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

/** WebGL2 drawn by the CPU (SwiftShader, llvmpipe, "Basic Render Driver"): the shaders would
    crawl there, so such devices get the Canvas2D picture. */
export const SOFTWARE_GL = /swiftshader|llvmpipe|softpipe|software|basic render/i;
export function probeWebGL() {
  try {
    const c = document.createElement('canvas');
    const gl = c.getContext('webgl2');
    if (!gl) return { ok: false, software: false, renderer: '' };
    const ext = gl.getExtension('WEBGL_debug_renderer_info');
    const renderer = String((ext && gl.getParameter(ext.UNMASKED_RENDERER_WEBGL)) || gl.getParameter(gl.RENDERER) || '');
    gl.getExtension('WEBGL_lose_context')?.loseContext();
    return { ok: true, software: SOFTWARE_GL.test(renderer), renderer };
  } catch {
    return { ok: false, software: false, renderer: '' };
  }
}

export function initDeepField(host, deps = {}) {
  const {
    tier: getTier = () => 'high',
    auto: isAuto = () => true,
    onSlow = () => {},
    reducedMotion = () => false,
    noWebGL = false,
    allowSoftwareGL = false, // tools and tests: use WebGL even on a CPU renderer
    debugFps = false,
    fpsCap = () => 60,      // the player's Frame rate setting
    scale = () => 1,        // the player's Resolution setting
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
  let glInfo = '';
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
  let anchor = null; // where the page wants the UFO (setAnchor)
  let builtWith = 'null'; // the anchor the current layout used
  let tiltWant = null; // tilt parallax target, -1..1 per axis (setTilt), null = off
  const tiltNow = { x: 0, y: 0 };
  const TILT_PX = 10;
  let shown = null; // brightness on screen, eased toward the preset's (no jumps between screens)
  let watch = createAvgWatch();
  let frames = 0;
  let errors = 0;
  const fps = { n: 0, t: 0, value: 0, ms: 0, el: null };

  function makeRenderer() {
    renderer?.dispose?.();
    renderer = null;
    const probe = noWebGL ? null : probeWebGL();
    glInfo = probe?.renderer || '';
    if (probe?.ok && (!probe.software || allowSoftwareGL)) {
      try { renderer = createGLRenderer(canvas); } catch (e) { renderer = null; reportError(e); }
    }
    if (!renderer) renderer = create2DRenderer(canvas);
    kind = renderer ? renderer.kind : 'none';
  }

  function reportError(e) {
    errors++;
    if (typeof console !== 'undefined' && deps.log !== false) console.warn('[deepfield]', e?.message || e);
  }

  // The notch / status bar height: --sat may be env(...), which only a laid-out box resolves.
  let probe = null;
  function safeTop() {
    if (!probe) {
      probe = document.createElement('div');
      probe.style.cssText = 'position:fixed;left:0;top:0;width:0;visibility:hidden;pointer-events:none;height:var(--sat, env(safe-area-inset-top, 0px))';
      document.body.appendChild(probe);
    }
    return probe.getBoundingClientRect().height || 0;
  }

  function rebuild() {
    if (!renderer || !recipe || preset === 'off') return;
    const W = Math.max(1, window.innerWidth), H = Math.max(1, window.innerHeight);
    const t = DF_TIERS[tierName] || DF_TIERS.high;
    L = layout(W, H, { safeTop: safeTop(), seed: recipe.crystals, poleX: recipe.poleX, anchor, cast: recipe.cast });
    builtWith = JSON.stringify(anchor);
    const prev = scene;
    scene = createScene(recipe, L, t);
    if (prev && prev.recipe === recipe) { scene.motion = prev.motion; scene.real = prev.real; }
    scene.atlas = atlas && atlasFor === recipe ? atlas : null;
    renderer.resize(W, H, Math.max(0.5, dprFor(tierName, window.devicePixelRatio || 1) * (scale() || 1)), t);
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
    const holiday = o.holiday ?? null; // an alien holiday's sky (data/holidays.js)
    const key = JSON.stringify([seed === 'visit' ? `visit:${o.visit ?? ''}` : seed, o.sector ?? null, o.tint ?? null, seed === 'daily' ? dateKey() : '', o.cast ?? null, o.mix ?? null, holiday]);
    if (key === recipeKey && recipe) return false;
    recipeKey = key;
    if (seed === 'visit') recipe = seq.next({ sector: o.sector ?? null, tint: o.tint ?? null, holiday });
    else if (seed === 'daily') recipe = makeRecipe(`daily:${dateKey()}`, { sector: o.sector ?? null, tint: o.tint ?? null, holiday });
    else recipe = makeRecipe(seed, { sector: o.sector ?? null, tint: o.tint ?? null, cast: o.cast ?? null, sectorMix: o.mix ?? undefined, holiday });
    return true;
  }

  function presetOpts() {
    const p = PRESETS[preset] || PRESETS.full;
    const rm = reducedMotion();
    return {
      p, rm,
      // Calm keeps the layer sizes of tilt (no jump) but holds still.
      draw: { tilt: tiltWant && !rm ? (preset === 'calm' ? { x: 0, y: 0 } : { x: tiltNow.x * TILT_PX, y: tiltNow.y * TILT_PX }) : null, fg: p.fg, bright: shown ?? p.bright, twAmp: rm ? 0.35 : 1, sparkle: preset === 'calm' ? 0.4 : 0.8, dim: fade },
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
    const cap = o.rm ? 20 : Math.min(o.p.fpsCap, (DF_TIERS[tierName] || DF_TIERS.high).fps, fpsCap() || 60);
    const minGap = 1000 / cap - 2;
    if (lastDraw && now - lastDraw < minGap) return;
    const dt = last ? (now - last) / 1000 : 0;
    const gap = lastDraw ? now - lastDraw : 0;
    last = now;
    lastDraw = now;
    if (fade > 0) fade = Math.max(0, fade - dt * 1.6);
    if (tiltWant) {
      const k = Math.min(1, dt * 6);
      tiltNow.x += (tiltWant.x - tiltNow.x) * k;
      tiltNow.y += (tiltWant.y - tiltNow.y) * k;
    }
    const target = (PRESETS[preset] || PRESETS.full).bright;
    shown = shown == null ? target : shown + (target - shown) * Math.min(1, dt * 3.5);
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
  const relayout = () => {
    clearTimeout(resizeTimer);
    resizeTimer = setTimeout(() => {
      rebuild();
      if (mode === 'static') drawOnce();
    }, 120);
  };
  window.addEventListener('resize', relayout);

  makeRenderer();

  function storeAnchor(a) {
    const next = a && a.h > 20 ? { x: Math.round(a.x), y: Math.round(a.y), w: Math.round(a.w), h: Math.round(a.h) } : null;
    if (JSON.stringify(next) === JSON.stringify(anchor)) return false;
    anchor = next;
    return true;
  }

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
      if (opts && 'anchor' in opts) storeAnchor(opts.anchor);
      if (changed || !scene || (preset === 'full' && builtWith !== JSON.stringify(anchor))) {
        if (scene && changed) fade = 1;
        atlas = changed ? null : atlas;
        rebuild();
      } else if (prevPreset !== preset && renderer) {
        // Same scene, other preset: the foreground may need its ground drawn. A short dip
        // hides the foreground coming or going.
        renderer.invalidateGround?.();
        if (!!PRESETS[prevPreset]?.fg !== !!PRESETS[preset].fg && !reducedMotion()) fade = Math.max(fade, 0.5);
      }
      if (mode === 'static' || reducedMotion()) shown = PRESETS[preset].bright;
      if (mode === 'static') drawOnce(); else start();
      return changed;
    },
    /** The page keeps a box free for the UFO ({x, y, w, h} in CSS px), or null for the
        default spot. Only the full scene draws the UFO. */
    setAnchor(a) {
      if (storeAnchor(a) && scene && preset === 'full') relayout();
    },
    /** Tilt parallax: x, y in -1..1 (device tilt, already smoothed and centered), or null
        to turn it off. Not in Calm, not under reduced motion. */
    setTilt(x, y) {
      if (x == null) { tiltWant = null; tiltNow.x = tiltNow.y = 0; return; }
      const c = (v) => Math.max(-1, Math.min(1, Number(v) || 0));
      tiltWant = { x: c(x), y: c(y) };
    },
    /** The graphics level changed (Settings, or Auto stepped down). */
    setTier(name, force = false) {
      const t = DF_TIERS[name] ? name : 'high';
      if (t === tierName && scene && !force) return;
      const changed = t !== tierName;
      tierName = t;
      watch = createAvgWatch();
      if (scene) rebuild();
      // A new level (the player picked one) brings a still picture back to life.
      if (changed && mode === 'static') { mode = 'live'; start(); } else if (mode === 'static') drawOnce();
    },
    pause() { paused = true; stop(); },
    resume() {
      if (!paused) return;
      paused = false;
      start();
    },
    /** Reduced motion changed: draw at once so a frozen sky shows its new state. */
    refresh() { if (mode === 'static' || !raf) drawOnce(); },
    state: () => ({ kind, preset, tier: tierName, mode, frames, errors, lost, paused, atlasReady: !!(scene && scene.atlas), seed: recipe?.seed, beamKey: recipe?.beamKey, sector: recipe?.sector, gl: glInfo, tilt: tiltWant, motion: scene ? +scene.motion.toFixed(3) : 0, anchor }),
    canvas,
    /** For tests and tools: advance the scene by `seconds` and draw (no animation loop). */
    step(seconds = 0) {
      if (!scene) return;
      shown = (PRESETS[preset] || PRESETS.full).bright;
      fade = 0;
      const o = presetOpts();
      let left = seconds;
      while (left > 0.1) { scene.update(0.1, o.update); left -= 0.1; }
      drawOnce(Math.max(0, left));
    },
    /** For tests: act as if the frame-time rule fired (one step down, or the still picture). */
    simulateSlow() { slowDown(); },
    /** For tests and tools: trigger 'peek' | 'ship' | 'constellation' | 'shoot' now. */
    force(what) { scene?.force(what); },
    events: () => scene?.events() || null,
    recipe: () => recipe,
  };
  tierName = DF_TIERS[getTier()] ? getTier() : 'high';
  return api;
}
