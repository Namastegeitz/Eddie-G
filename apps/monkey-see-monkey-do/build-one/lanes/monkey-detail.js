// Build One, geometry lane (experiment, changes no game file): how much time a lighter
// monkey mesh would save, and how much the picture changes. The lighter mesh is patched
// into js/monkey.js on its way to the browser. Also: where start-up time goes.
//   python3 -m http.server 8765 --bind 127.0.0.1 &     (from the game's folder)
//   node build-one/lanes/monkey-detail.js [out.json]
const { chromium } = require('playwright');
const fs = require('fs');
const BASE = process.env.BASE || 'http://127.0.0.1:8765/';
const SEG = "const [w, h] = r >= 0.4 ? [48, 32] : r >= 0.2 ? [32, 22] : r >= 0.1 ? [24, 16] : [16, 10];";
const SETS = { 'today': SEG, 'today again (control)': SEG, 'lighter (2/3)': SEG.replace('[48, 32]', '[32, 22]').replace(': r >= 0.2 ? [32, 22]', ': r >= 0.2 ? [22, 14]').replace('[24, 16]', '[16, 10]').replace('[16, 10];', '[12, 7];'), 'lightest (1/2)': SEG.replace('[48, 32]', '[24, 16]').replace(': r >= 0.2 ? [32, 22]', ': r >= 0.2 ? [16, 11]').replace(': r >= 0.1 ? [24, 16]', ': r >= 0.1 ? [12, 8]').replace('[16, 10];', '[8, 5];') };
(async () => {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const res = { when: new Date().toISOString(), renderer: 'SwiftShader (software)', detail: {} };
  const refs = {};
  for (const [name, seg] of Object.entries(SETS)) {
    const ctx = await browser.newContext({ viewport: { width: 390, height: 840 }, deviceScaleFactor: 2 });
    await ctx.addInitScript(() => { window.MSMD_NO_SW = true; window.requestAnimationFrame = () => 0; /* same pose every run */ let s = 7; Math.random = () => (s = (s * 16807) % 2147483647) / 2147483647; });
    const page = await ctx.newPage();
    await page.route('**/js/monkey.js*', async (r) => { const b = await (await r.fetch()).text(); if (!b.includes(SEG)) throw new Error('monkey.js changed: update SEG'); await r.fulfill({ body: b.replace(SEG, seg), contentType: 'text/javascript' }); });
    await page.goto(BASE);
    await page.waitForSelector('html[data-ready="1"]', { timeout: 60000 });
    const r = await page.evaluate(() => {
      window.requestAnimationFrame = () => 0;
      const { stage: st, monkey: m, app } = MSMD, R = st.renderer, gl = R.getContext(), px = new Uint8Array(4), sync = () => gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px);
      const out = {};
      for (const [lvl, dpr] of [['low', 1], ['medium', 1.5], ['high', 2]]) {
        app.setLevel(lvl); st.setEnvironment('beach'); R.setPixelRatio(dpr); st.resize();
        const draw = R.render; R.render = () => {}; Math.random = () => 0.5; m.stop();
        for (let i = 0; i < 40; i++) { m.update(1000 + i * 0.05, 0.05, 0); st.update(1000 + i * 0.05, 0.05, 0, m); }
        R.render = draw; R.render(st.scene, st.camera); sync();
        let b = Infinity; for (let i = 0; i < 9; i++) { const t = performance.now(); R.render(st.scene, st.camera); sync(); b = Math.min(b, performance.now() - t); }
        R.render(st.scene, st.camera);
        const c = document.createElement('canvas'); c.width = R.domElement.width; c.height = R.domElement.height; c.getContext('2d').drawImage(R.domElement, 0, 0);
        out[lvl] = { ms: +b.toFixed(1), triangles: R.info.render.triangles, img: c.toDataURL() };
      }
      return out;
    });
    res.detail[name] = {};
    for (const [lvl, v] of Object.entries(r)) {
      if (process.env.SHOTS) fs.writeFileSync(`${process.env.SHOTS}/monkey-${name.replace(/[^a-z]+/g, '-')}-${lvl}.png`, Buffer.from(v.img.split(',')[1], 'base64'));
      let db = null;
      if (refs[lvl]) db = await page.evaluate(async ([a, b]) => { const d = await Promise.all([a, b].map(async (u) => { const i = new Image(); i.src = u; await i.decode(); const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const x = c.getContext('2d'); x.drawImage(i, 0, 0); return x.getImageData(0, 0, i.width, i.height).data; })); let e = 0; for (let i = 0; i < d[0].length; i++) if (i % 4 !== 3) e += (d[0][i] - d[1][i]) ** 2; return +(10 * Math.log10(65025 / (Math.max(e, 1e-9) / (d[0].length * 0.75)))).toFixed(1); }, [refs[lvl], v.img]);
      else refs[lvl] = v.img;
      res.detail[name][lvl] = { ms: v.ms, triangles: v.triangles, psnrVsToday: db };
    }
    await ctx.close();
  }
  // ---- start-up: where the time goes (built game if WEB is set)
  const ctx = await browser.newContext({ viewport: { width: 390, height: 840 }, deviceScaleFactor: 2 });
  await ctx.addInitScript(() => { window.MSMD_NO_SW = true; });
  const page = await ctx.newPage(), cdp = await ctx.newCDPSession(page);
  await cdp.send('Profiler.enable'); await cdp.send('Profiler.start');
  const t0 = Date.now();
  await page.goto(process.env.WEB || BASE); await page.waitForSelector('html[data-ready="1"]', { timeout: 60000 });
  res.startMs = Date.now() - t0;
  const { profile } = await cdp.send('Profiler.stop');
  const self = {}, byId = new Map(profile.nodes.map((n) => [n.id, n]));
  profile.samples.forEach((id, i) => { const n = byId.get(id).callFrame, k = `${n.functionName || '(anonymous)'} ${n.url.split('/').pop()}`; self[k] = (self[k] || 0) + profile.timeDeltas[i] / 1000; });
  res.startTop = Object.entries(self).sort((a, b) => b[1] - a[1]).slice(0, 10).map(([k, v]) => `${k}: ${Math.round(v)} ms`);
  await browser.close();
  fs.writeFileSync(process.argv[2] || 'build-one/results/lane-geometry.json', JSON.stringify(res, null, 1) + '\n');
  console.log(JSON.stringify(res, null, 1));
})();
