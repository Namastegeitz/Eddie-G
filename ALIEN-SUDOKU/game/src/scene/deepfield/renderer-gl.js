/* The WebGL2 renderer: offscreen nebula (low res, mipmapped for bloom), planets (refreshed
   every few frames), the static ground, then the per-frame passes back to front. */

import * as S from './shaders.js';
import { program, target, textureFrom, quadBuffer } from './gl.js';
import { GIANT } from './palettes.js';
import { BEAM_GOLD, KEY_LIGHT, VIOLET } from './scene.js';
import { createRng } from '../../engine/rng.js';
import { FEATURE_KINDS, FS_FEATURE, featureParams } from './features.js';

const AIRGLOW = [0.1, 0.32, 0.2];
const HAZE = [0.16, 0.08, 0.17];
const EXTRA_TYPE = { ice: 2, rocky: 3, banded: 4, ocean: 5 };

export function createGLRenderer(canvas) {
  const gl = canvas.getContext('webgl2', { alpha: false, antialias: false, depth: false, stencil: false, premultipliedAlpha: true, preserveDrawingBuffer: false, powerPreference: 'default' });
  if (!gl) return null;

  const P = {
    neb: program(gl, S.VS_FULL, S.FS_NEBULA),
    sky: program(gl, S.VS_FULL, S.FS_SKY),
    stars: program(gl, S.VS_STARS, S.FS_STARS),
    planet: program(gl, S.VS_RECT, S.FS_PLANET),
    ground: program(gl, S.VS_FULL, S.FS_GROUND),
    beam: program(gl, S.VS_RECT, S.FS_BEAM),
    ufo: program(gl, S.VS_RECT, S.FS_UFO),
    sprite: program(gl, S.VS_SPRITE, S.FS_SPRITE),
    blit: program(gl, S.VS_FULL, S.FS_BLIT),
    fill: program(gl, S.VS_FULL, S.FS_FILL),
  };
  const quad = quadBuffer(gl);

  // VAO for full-screen and rect passes: just the quad.
  const vaoQuad = gl.createVertexArray();
  gl.bindVertexArray(vaoQuad);
  gl.bindBuffer(gl.ARRAY_BUFFER, quad);
  gl.enableVertexAttribArray(0);
  gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);

  // Stars.
  const starBuf = gl.createBuffer();
  const vaoStars = gl.createVertexArray();
  gl.bindVertexArray(vaoStars);
  gl.bindBuffer(gl.ARRAY_BUFFER, starBuf);
  const sa = P.stars.attrib('aStar'), sc = P.stars.attrib('aCol'), st = P.stars.attrib('aTw');
  gl.enableVertexAttribArray(sa); gl.vertexAttribPointer(sa, 4, gl.FLOAT, false, 36, 0);
  gl.enableVertexAttribArray(sc); gl.vertexAttribPointer(sc, 3, gl.FLOAT, false, 36, 16);
  gl.enableVertexAttribArray(st); gl.vertexAttribPointer(st, 2, gl.FLOAT, false, 36, 28);

  // Sprites: the quad plus three per-instance vec4s.
  const instBuf = gl.createBuffer();
  const vaoSprite = gl.createVertexArray();
  gl.bindVertexArray(vaoSprite);
  gl.bindBuffer(gl.ARRAY_BUFFER, quad);
  const ap = P.sprite.attrib('aPos');
  gl.enableVertexAttribArray(ap); gl.vertexAttribPointer(ap, 2, gl.FLOAT, false, 0, 0);
  const iA = P.sprite.attrib('iA'), iB = P.sprite.attrib('iB'), iC = P.sprite.attrib('iC');
  gl.bindBuffer(gl.ARRAY_BUFFER, instBuf);
  for (const a of [iA, iB, iC]) { gl.enableVertexAttribArray(a); gl.vertexAttribDivisor(a, 1); }
  const pointInstances = (firstSprite) => {
    const o = firstSprite * 48;
    gl.bindBuffer(gl.ARRAY_BUFFER, instBuf);
    gl.vertexAttribPointer(iA, 4, gl.FLOAT, false, 48, o);
    gl.vertexAttribPointer(iB, 4, gl.FLOAT, false, 48, o + 16);
    gl.vertexAttribPointer(iC, 4, gl.FLOAT, false, 48, o + 32);
  };
  gl.bindVertexArray(null);

  // A 1x1 transparent atlas until the real one is ready.
  let atlasTex = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, atlasTex);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array(4));

  let neb = null, planets = null, ground = null;
  let size = { W: 1, H: 1, dpr: 1, w: 1, h: 1 };
  let frame = 0;
  let scene = null;
  let groundDirty = true, planetsDirty = true, nebDirty = true;
  let craters = new Float32Array(64);
  let instData = new Float32Array(0);

  function resize(W, H, dpr, tier) {
    const w = Math.max(1, Math.round(W * dpr)), h = Math.max(1, Math.round(H * dpr));
    canvas.width = w; canvas.height = h;
    size = { W, H, dpr, w, h, tier };
    neb?.dispose(); planets?.dispose(); ground?.dispose();
    const ns = tier.nebulaScale;
    neb = target(gl, Math.max(8, Math.round(w * ns)), Math.max(8, Math.round(h * ns)), { mip: true });
    planets = target(gl, Math.max(8, Math.round(w * tier.planetScale)), Math.max(8, Math.round(h * tier.planetScale)));
    ground = target(gl, w, h);
    groundDirty = planetsDirty = nebDirty = true;
  }

  function setScene(s) {
    scene = s;
    gl.bindBuffer(gl.ARRAY_BUFFER, starBuf);
    gl.bufferData(gl.ARRAY_BUFFER, s.stars, gl.STATIC_DRAW);
    const rng = createRng(`moon:${s.recipe.moon.craters}`);
    craters = new Float32Array(64);
    for (let i = 0; i < 16; i++) {
      const z = rng.next() * 2 - 1, a = rng.next() * 6.2832, r = Math.sqrt(1 - z * z);
      craters.set([r * Math.cos(a), r * Math.sin(a), z, 0.1 + Math.pow(rng.next(), 2) * 0.36], i * 4);
    }
    groundDirty = planetsDirty = nebDirty = true;
  }

  function setAtlas(canvasOrNull) {
    if (!canvasOrNull) return;
    const t = textureFrom(gl, canvasOrNull);
    gl.deleteTexture(atlasTex);
    atlasTex = t;
  }

  function full(prog) { gl.bindVertexArray(vaoQuad); prog.use(); gl.drawArrays(gl.TRIANGLES, 0, 6); }
  function rect(prog, x, y, hw, hh) { prog.use().f('uRect', x, y, hw, hh).f('uView', size.W, size.H); gl.bindVertexArray(vaoQuad); gl.drawArrays(gl.TRIANGLES, 0, 6); }

  function drawNebula(o) {
    const r = scene.recipe, L = scene.L, n = r.nebula, m = Math.min(L.W, L.H);
    neb.bind();
    const glows = new Float32Array(24);
    n.glows.forEach((g, i) => glows.set([g.x * L.W, g.y * L.H, g.r * m, g.k * (g.warm ? -1 : 1)], i * 4));
    P.neb.use()
      .f('uView', L.W, L.H).f('uPole', L.pole.x, L.pole.y).f('uOff', n.offset[0], n.offset[1])
      .f('uTime', scene.motion).f('uRot', scene.rot).f('uScale', n.scale).f('uWarp', n.warp).f('uLanes', n.lanes).f('uDust', n.dust)
      .i('uOct', size.tier.octaves).f('uHa', ...n.ha).f('uO3', ...n.o3).f('uBody', ...n.body).fv('uGlow', glows, 4)
      .f('uSwirl', r.swirl.x * L.W, r.swirl.y * L.H, r.swirl.size * m, r.swirl.tilt).f('uSwirl2', r.swirl.angle, r.swirl.dir, scene.motion)
      .f('uHor', o.fg ? L.hor : L.H * 1.15);
    gl.disable(gl.BLEND);
    full(P.neb);
    gl.bindTexture(gl.TEXTURE_2D, neb.tex);
    gl.generateMipmap(gl.TEXTURE_2D);
  }

  function drawPlanets() {
    const r = scene.recipe, L = scene.L, t = scene.motion;
    planets.bind();
    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT);
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    const pr = P.planet;
    // A backdrop's set piece (features.js), under the planets. Compiled only when asked for.
    const f = r.feature;
    if (f && FEATURE_KINDS[f.kind]) {
      if (!P.feature) P.feature = program(gl, S.VS_FULL, FS_FEATURE);
      const fp = featureParams(f, L.W, L.H);
      P.feature.use().f('uView', L.W, L.H).i('uKind', fp.kind).f('uSeed', (r.crystals % 997) / 37).f('uKey', ...KEY_LIGHT)
        .fv('uP', fp.P, 4).fv('uR', fp.R, 4).i('uRN', fp.rn);
      full(P.feature);
    }
    const common = () => pr.use().f('uL', ...lightYUp()).f('uAmb', ...VIOLET).f('uTime', t).f('uDpr', size.dpr * size.tier.planetScale).f('uView', L.W, L.H);
    // Ringed giant.
    const G = L.giant, g = r.giant;
    if (G.r > 0) common().i('uType', 0).f('uC', G.x, G.y, G.r).f('uSpin', g.phase * 6.2832 + t * 6.2832 / 90).f('uTilt', g.tilt).f('uOpen', g.open)
      .f('uB0', ...GIANT.bands[0]).f('uB1', ...GIANT.bands[1]).f('uB2', ...GIANT.bands[2]).f('uAtmo', 1, 0.8, 0.55).f('uRingC', ...GIANT.ring)
      .f('uStorm', ...g.storms).f('uSeed', 3.7);
    const a = 2.4 * G.r, b = a * Math.sin(g.open);
    const hw = Math.hypot(a * Math.cos(g.tilt), b * Math.sin(g.tilt)), hh = Math.max(G.r * 1.12, Math.hypot(a * Math.sin(g.tilt), b * Math.cos(g.tilt)));
    if (G.r > 0) rect(pr, G.x, G.y, hw, hh);
    // Moon with planetshine from the giant.
    const M = L.moon;
    const sx = G.r > 0 ? G.x - M.x : -0.6, sy = G.r > 0 ? -(G.y - M.y) : 0.8, sl = Math.hypot(sx, sy) || 1;
    if (M.r > 0) common().i('uType', 1).f('uC', M.x, M.y, M.r).f('uSpin', r.moon.phase * 6.2832 + t * 6.2832 / 300).f('uShine', sx / sl, sy / sl)
      .fv('uCr', craters, 4).f('uSeed', 9.1);
    if (M.r > 0) rect(pr, M.x, M.y, M.r * 1.1, M.r * 1.1);
    // The session's extra planet.
    const X = L.extra(r.extra.side, r.extra.size), e = r.extra;
    if (X.r > 0) common().i('uType', EXTRA_TYPE[e.type] || 4).f('uC', X.x, X.y, X.r).f('uSpin', e.phase * 6.2832 + t * 6.2832 / 150)
      .f('uB0', ...e.palette[0]).f('uB1', ...e.palette[1]).f('uB2', ...e.palette[2]).f('uAtmo', ...e.atmo).fv('uCr', craters, 4).f('uShine', 0, 1).f('uSeed', 5.3);
    if (X.r > 0) rect(pr, X.x, X.y, X.r * 1.35, X.r * 1.35);
  }

  function drawGround() {
    const L = scene.L, r = scene.recipe;
    ground.bind();
    gl.disable(gl.BLEND);
    const cr = new Float32Array(96);
    const shards = L.shards.slice(0, 24);
    shards.forEach((s, i) => cr.set([s.x, s.y, s.a, s.len], i * 4));
    P.ground.use()
      .f('uView', L.W, L.H).f('uFoot', L.beam.botX, L.beam.botY).f('uHor', L.hor).f('uSeed', (r.crystals % 997) / 37).f('uDpr', size.dpr)
      .f('uBeamC', ...BEAM_GOLD).f('uAmb', ...VIOLET).f('uHaze', ...HAZE).f('uAir', ...AIRGLOW)
      .f('uRock', L.rock.x, L.rock.y, L.rock.w, L.rock.h).f('uCrater', L.crater.x, L.crater.y, L.crater.rx, L.crater.ry)
      .fv('uCr', cr, 4).i('uCrN', shards.length);
    full(P.ground);
  }

  function lightYUp() { return KEY_LIGHT; }

  function uploadSprites() {
    const B = scene.batches;
    const order = ['sky', 'mid', 'fg', 'back', 'front'];
    let total = 0;
    for (const k of order) total += B[k].n;
    if (instData.length < total * 12) instData = new Float32Array(Math.max(total * 12, instData.length * 2, 256 * 12));
    const ranges = {};
    let at = 0;
    for (const k of order) {
      instData.set(B[k].f.subarray(0, B[k].n * 12), at * 12);
      ranges[k] = [at, B[k].n];
      at += B[k].n;
    }
    gl.bindBuffer(gl.ARRAY_BUFFER, instBuf);
    gl.bufferData(gl.ARRAY_BUFFER, instData.subarray(0, Math.max(at, 1) * 12), gl.DYNAMIC_DRAW);
    return ranges;
  }

  function sprites(range) {
    if (!range || !range[1]) return;
    gl.bindVertexArray(vaoSprite);
    pointInstances(range[0]);
    gl.drawArraysInstanced(gl.TRIANGLES, 0, 6, range[1]);
  }

  /**
   * Draw a frame. o: { fg, bright, twAmp, sparkle, dim (0..1 extra darkening),
   *   tilt: null | { x, y } CSS px (tilt parallax: the planets move by it, the far sky by half,
   *   the ground, beam and UFO stay; the far sky is drawn a little larger so no edge shows) }
   */
  const TILT_OVERSCAN = 6;
  function layerViewport(o, k, overscan = false) {
    const t = o.tilt;
    if (!t) { gl.viewport(0, 0, size.w, size.h); return; }
    const d = size.dpr, m = overscan ? TILT_OVERSCAN * d : 0;
    gl.viewport(Math.round(-m + t.x * k * d), Math.round(-m - t.y * k * d), size.w + 2 * m, size.h + 2 * m);
  }

  function render(o) {
    if (!scene || gl.isContextLost()) return;
    const L = scene.L, tier = size.tier;
    frame++;
    if (nebDirty || frame % tier.nebulaEvery === 0) { drawNebula(o); nebDirty = false; }
    if (planetsDirty || frame % tier.planetEvery === 0) { drawPlanets(); planetsDirty = false; }
    if (o.fg && groundDirty) { drawGround(); groundDirty = false; }

    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    layerViewport(o, 0.5, true);
    gl.disable(gl.BLEND);
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, neb.tex);
    P.sky.use().i('uNeb', 0).f('uView', L.W, L.H).f('uTw', scene.real).f('uHor', L.hor).f('uFg', o.fg ? 1 : 0)
      .f('uSeed', (scene.recipe.starSeed % 1000) / 7).f('uSparkle', o.sparkle ?? 0.8).f('uAir', ...AIRGLOW);
    full(P.sky);
    layerViewport(o, 0.5);

    gl.enable(gl.BLEND);
    gl.blendFunc(gl.ONE, gl.ONE);
    P.stars.use().f('uView', L.W, L.H).f('uPole', L.pole.x, L.pole.y).f('uWedge', scene.wedge.start, scene.wedge.width)
      .f('uRot', scene.rot).f('uTw', scene.real).f('uDpr', size.dpr).f('uHor', L.hor).f('uFg', o.fg ? 1 : 0).f('uTwAmp', o.twAmp ?? 1).f('uBright', 1);
    gl.bindVertexArray(vaoStars);
    gl.drawArrays(gl.POINTS, 0, scene.starCount);

    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    const ranges = uploadSprites();
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, atlasTex);
    const u = scene.ufo;
    P.sprite.use().i('uAtlas', 0).f('uView', L.W, L.H).f('uBeamL', u.x, u.y + L.ufo.r * L.ufo.beamDy).f('uKey', ...KEY_LIGHT)
      .f('uBeamC', ...BEAM_GOLD).f('uAmb', ...VIOLET).f('uClip', L.crater.x, L.crater.y, L.crater.rx, L.crater.ry).f('uTime', scene.real);
    sprites(ranges.sky);

    layerViewport(o, 1);
    gl.bindTexture(gl.TEXTURE_2D, planets.tex);
    P.blit.use().i('uTex', 0).f('uA', 1);
    full(P.blit);

    gl.bindTexture(gl.TEXTURE_2D, atlasTex);
    P.sprite.use();
    sprites(ranges.mid);
    gl.viewport(0, 0, size.w, size.h);

    if (o.fg) {
      gl.bindTexture(gl.TEXTURE_2D, ground.tex);
      P.blit.use().i('uTex', 0).f('uA', 1);
      full(P.blit);
      gl.bindTexture(gl.TEXTURE_2D, atlasTex);
      P.sprite.use();
      sprites(ranges.fg);

      const bm = L.beam;
      const topY = u.y + L.ufo.r * L.ufo.beamDy;
      gl.blendFunc(gl.ONE, gl.ONE);
      P.beam.use().f('uBeam', u.x, topY, bm.botX, bm.botY).f('uBeamW', bm.topW, bm.botW).f('uBeamC', ...BEAM_GOLD).f('uTime', scene.motion).f('uK', 1);
      rect(P.beam, (u.x + bm.botX) / 2, (topY + bm.botY) / 2, Math.max(bm.topW, bm.botW) * 1.25 + Math.abs(u.x - bm.botX), (bm.botY - topY) / 2);
      gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);

      gl.bindTexture(gl.TEXTURE_2D, atlasTex);
      P.sprite.use();
      sprites(ranges.back);
      sprites(ranges.front);

      gl.bindTexture(gl.TEXTURE_2D, neb.tex);
      P.ufo.use().i('uNeb', 0).f('uU', u.x, u.y, L.ufo.r).f('uRoll', u.roll).f('uPitch', L.ufo.pitch).f('uTime', scene.motion)
        .f('uDpr', size.dpr).f('uKey', ...KEY_LIGHT).f('uBeamC', ...BEAM_GOLD).f('uAmb', ...VIOLET);
      rect(P.ufo, u.x, u.y, L.ufo.r * 1.25, L.ufo.r * 0.75);
    }

    const dark = 1 - (o.bright ?? 1) * (1 - (o.dim ?? 0));
    if (dark > 0.001) {
      P.fill.use().f('uColor', 0, 0, 0, Math.min(1, dark));
      full(P.fill);
    }
    gl.bindVertexArray(null);
  }

  return {
    kind: 'webgl2',
    gl,
    resize,
    setScene,
    setAtlas,
    render,
    invalidateGround() { groundDirty = true; },
    dispose() {
      if (gl.isContextLost()) return;
      neb?.dispose(); planets?.dispose(); ground?.dispose();
      for (const p of Object.values(P)) gl.deleteProgram(p.p);
      gl.deleteBuffer(quad); gl.deleteBuffer(starBuf); gl.deleteBuffer(instBuf); gl.deleteTexture(atlasTex);
    },
  };
}
