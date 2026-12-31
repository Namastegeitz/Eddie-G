// Build One's two speed-ups in a real browser: settings, effect, and that turning
// them off (or a failure) gives back exactly today's game. About a minute.
//   python3 -m http.server 8765 --bind 127.0.0.1 &     (or BASE=http://127.0.0.1:8766/ for the build)
//   node tests/build_one.js
const { chromium } = require('playwright');
const BASE = process.env.BASE || 'http://127.0.0.1:8765/';
let pass = 0, fail = 0;
const step = async (name, fn) => { try { await fn(); pass++; console.log(`✓ ${name}`); } catch (e) { fail++; console.log(`✗ ${name}: ${e.message}`); } };
const expect = (ok, msg) => { if (!ok) throw new Error(msg); };

(async () => {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const open = async (scale) => {
    const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: scale });
    await ctx.addInitScript(() => { window.MSMD_NO_SW = true; });
    const page = await ctx.newPage();
    page.errors = [];
    page.logged = [];
    page.on('pageerror', (e) => page.errors.push(e.message));
    page.on('console', (m) => { if (m.type() === 'error') page.logged.push(m.text()); });
    await page.goto(BASE);
    await page.waitForSelector('html[data-ready="1"]', { timeout: 60000 });
    await page.evaluate(() => {
      window.T = {
        tris: () => { let n = 0; MSMD.monkey.root.traverse((o) => { if (o.isMesh) n += (o.geometry.index ? o.geometry.index.count : o.geometry.attributes.position.count) / 3; }); return Math.round(n); },
        meshes: () => { let n = 0; MSMD.monkey.root.traverse((o) => { if (o.isMesh && o.visible) n++; }); return n; },
        // one frame of a fixed pose, as a fingerprint of its pixels
        shot: () => { const { stage: st } = MSMD, R = st.renderer; R.render(st.scene, st.camera); const c = document.createElement('canvas'); c.width = R.domElement.width; c.height = R.domElement.height; const x = c.getContext('2d'); x.drawImage(R.domElement, 0, 0); const d = x.getImageData(0, 0, c.width, c.height).data; let h = 5381; for (let i = 0; i < d.length; i++) h = ((h * 33) ^ d[i]) >>> 0; return `${c.width}x${c.height}:${h}`; },
        set: (k, v) => { MSMD.Save.setSetting(k, v); MSMD.app.applySettings(); },
        // make Auto believe the last 3 seconds ran at this many frames a second
        probe: (fps) => new Promise((done) => { const p = MSMD.app.gfxProbe; Object.assign(p, { done: false, skip: 0, t: 1000, n: Math.round(fps * 1000), wall: performance.now() }); const wait = () => (p.t < 999 ? done({ level: MSMD.app.autoLevel, scale: MSMD.app.autoScale, dpr: MSMD.stage.renderer.getPixelRatio(), done: p.done, capped: !!p.capped }) : requestAnimationFrame(wait)); requestAnimationFrame(wait); }),
      };
    });
    return page;
  };

  const lighter = async () => {
    const page = await open(1), ev = (f, a) => page.evaluate(f, a);
    await step('lighter monkey: off in a new game, and Low draws the full monkey', async () => {
      const r = await ev(() => { const full = T.tris(); T.set('quality', 'low'); return { full, low: T.tris(), light: MSMD.monkey.light, set: MSMD.Save.settings.lightMonkey }; });
      expect(r.set === false && !r.light && r.low === r.full, JSON.stringify(r));
    });
    await step('lighter monkey: fewer triangles on Low and Medium only', async () => {
      const r = await ev(() => { const o = { full: T.tris(), meshes: T.meshes() }; T.set('lightMonkey', true); o.low = T.tris(); o.lowMeshes = T.meshes(); for (const q of ['medium', 'high', 'ultra', 'low']) { T.set('quality', q); o[q] = T.tris(); } return o; });
      console.log(`    monkey triangles: full ${r.full}, lighter ${r.low}`);
      expect(r.low < r.full * 0.75 && r.medium === r.low && r.high === r.full && r.ultra === r.full && r.lowMeshes === r.meshes, JSON.stringify(r));
    });
    await step('lighter monkey: turning it off gives back the exact same picture', async () => {
      const r = await ev(() => { const raf = window.requestAnimationFrame; T.set('lightMonkey', false); const a = T.shot(); T.set('lightMonkey', true); const b = T.shot(); T.set('lightMonkey', false); const c = T.shot(); window.requestAnimationFrame = raf; return { a, b, c }; });
      expect(r.a === r.c && r.a !== r.b, JSON.stringify(r));
    });
    await step('lighter monkey: skins, gear and signature moves work with it on', async () => {
      const r = await ev(async () => {
        T.set('lightMonkey', true);
        const { monkey: m } = MSMD, bad = [], light = T.tris();
        for (const skin of ['robot', 'ghost', 'ninja', 'tiger', 'panda', 'galaxy', 'zebra', 'gold', 'watermelon', 'cocoa']) {
          m.setSkin(skin); m.setQuality('low', { outlines: false }); m.play('SIG', null, m.time);
          for (let i = 0; i < 20; i++) m.update(m.time + 0.05, 0.05, i / 5);
          m.root.traverse((o) => { if (o.isMesh && !(o.geometry && o.geometry.attributes.position && o.geometry.attributes.position.count)) bad.push(skin); });
        }
        m.setAccessory('hat', 'party'); m.setAccessory('hat', 'none');
        MSMD.stage.renderer.render(MSMD.stage.scene, MSMD.stage.camera);
        return { bad, light, still: m.light, gl: MSMD.stage.renderer.getContext().getError() };
      });
      expect(!r.bad.length && r.still && r.gl === 0, JSON.stringify(r));
    });
    await step('lighter monkey: if building it fails, the full monkey stays and the game goes on', async () => {
      const p2 = await open(1);
      const warned = p2.waitForEvent('console', { predicate: (m) => m.text().includes('Lighter monkey unavailable'), timeout: 10000 });
      const r = await p2.evaluate(() => { const m = MSMD.monkey, geo = m.geo; m.geo = function g(...a) { if (a[4]) throw new Error('test: no memory'); return geo.apply(this, a); }; const full = T.tris(); T.set('quality', 'low'); T.set('lightMonkey', true); return { full, now: T.tris(), light: m.light, failed: m.lightFailed }; });
      await warned;
      expect(r.now === r.full && !r.light && r.failed && !p2.errors.length, JSON.stringify(r) + p2.errors);
      await p2.context().close();
    });
    await step('lighter monkey: no errors', async () => expect(!page.errors.length && !page.logged.length, [...page.errors, ...page.logged].join()));
    await page.context().close();
  };

  const soften = async () => {
    const page = await open(2), ev = (f, a) => page.evaluate(f, a);
    await step('settings screen has both switches, off, and explains them', async () => {
      const r = await ev(() => { MSMD.ui.show('settings'); const q = (k) => document.querySelector(`#set-${k}`); const o = { a: q('autoSharpness') && q('autoSharpness').getAttribute('aria-checked'), b: q('lightMonkey') && q('lightMonkey').getAttribute('aria-checked') }; q('autoSharpness').click(); q('lightMonkey').click(); o.on = MSMD.Save.settings.autoSharpness && MSMD.Save.settings.lightMonkey; q('autoSharpness').click(); q('lightMonkey').click(); o.off = !MSMD.Save.settings.autoSharpness && !MSMD.Save.settings.lightMonkey; MSMD.ui.show('title'); return o; });
      expect(r.a === 'false' && r.b === 'false' && r.on && r.off, JSON.stringify(r));
    });
    await step('soften first off: slow frames go from High to Medium, as before', async () => {
      await ev(() => { MSMD.app.restartAuto(); MSMD.app.applySettings(); });
      const r = await ev(() => T.probe(31));
      expect(r.level === 'medium' && r.scale === 1 && r.dpr === 1.5, JSON.stringify(r));
    });
    await step('soften first on: 85%, then 70%, then it stays on High', async () => {
      await ev(() => T.set('autoSharpness', true));
      const top = await ev(() => ({ level: MSMD.app.autoLevel, dpr: MSMD.stage.renderer.getPixelRatio() }));
      expect(top.level === 'high' && top.dpr === 2, `starts again from High: ${JSON.stringify(top)}`);
      const a = await ev(() => T.probe(31)), b = await ev(() => T.probe(34)), c = await ev(() => T.probe(40));
      const shadows = await ev(() => MSMD.stage.renderer.shadowMap.enabled);
      expect(a.level === 'high' && Math.abs(a.dpr - 1.7) < 1e-6 && b.level === 'high' && Math.abs(b.dpr - 1.4) < 1e-6 && c.done && c.dpr === b.dpr && shadows, JSON.stringify({ a, b, c, shadows }));
    });
    await step('soften first on: changing Sharpness while Auto measures never breaks it', async () => {
      const r = await ev(async () => {
        const out = [];
        for (const [from, to] of [[1, 0.7], [1, 0.85], [0.7, 1]]) for (const windows of [1, 2, 3]) {
          T.set('renderScale', from); MSMD.app.restartAuto(); MSMD.app.applySettings();
          for (let k = 0; k < windows; k++) await T.probe(15 + k * 3);
          T.set('renderScale', to);
          let p; for (let k = 0; k < 7; k++) { p = await T.probe(24 + k * 3); if (p.done) break; }
          out.push(`${from}>${to} after ${windows}: ${p.level}@${p.scale} ${p.done ? 'settled' : 'STUCK'}`);
        }
        T.set('renderScale', 1); MSMD.app.restartAuto(); MSMD.app.applySettings();
        return out;
      });
      expect(!r.some((x) => x.includes('STUCK')) && !page.errors.length && !page.logged.length, r.join('; ') + page.errors + page.logged.slice(0, 2));
    });
    await step('soften first on: slow while playing softens, then drops to Medium if that didn\'t help', async () => {
      const r = await ev(async () => {
        await T.probe(60); MSMD.game.mode = 'free';
        const w = MSMD.app.gfxWatch;
        const window5 = (fps, slow) => new Promise((done) => { Object.assign(w, { cooldown: 0, t: 1000, n: Math.round(fps * 1000) }); if (slow != null) w.slowWindows = slow; const wait = () => (w.t > 999 ? requestAnimationFrame(wait) : done({ level: MSMD.app.autoLevel, dpr: MSMD.stage.renderer.getPixelRatio(), toast: document.body.innerText.includes('Graphics lowered to Medium') })); requestAnimationFrame(wait); });
        return [await window5(20, 1), await window5(20)];
      });
      expect(r[0].level === 'high' && Math.abs(r[0].dpr - 1.7) < 1e-6 && !r[0].toast && r[1].level === 'medium' && r[1].dpr === 1.5 && r[1].toast, JSON.stringify(r));
    });
    await step('soften first: turning it off goes back to High at 100%', async () => {
      const r = await ev(() => { MSMD.game.mode = 'menu'; T.set('autoSharpness', false); return { level: MSMD.app.autoLevel, dpr: MSMD.stage.renderer.getPixelRatio() }; });
      expect(r.level === 'high' && r.dpr === 2, JSON.stringify(r));
    });
    await step('soften first: only touches Auto', async () => {
      const r = await ev(() => { T.set('autoSharpness', true); MSMD.app.autoScale = 0.7; T.set('quality', 'high'); const a = MSMD.stage.renderer.getPixelRatio(); T.set('renderScale', 0.85); const b = MSMD.stage.renderer.getPixelRatio(); return { a, b }; });
      expect(r.a === 2 && Math.abs(r.b - 1.7) < 1e-6, JSON.stringify(r));
    });
    await step('soften first: no errors', async () => expect(!page.errors.length && !page.logged.length, [...page.errors, ...page.logged].join()));
    await page.context().close();
  };
  await Promise.all([lighter(), soften()]);
  await browser.close();
  console.log(`\nBuild One: ${pass} passed, ${fail} failed`);
  process.exit(fail ? 1 : 0);
})();
