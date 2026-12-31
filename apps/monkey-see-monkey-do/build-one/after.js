// Build One, after: the finished "Lighter monkey" setting, off against on, on every map.
// Off and on are drawn in turn in the same page, so both see the same conditions.
//   (cd dist/www && python3 -m http.server 8766 --bind 127.0.0.1) &
//   node build-one/after.js [out.json]
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const ctx = await browser.newContext({ viewport: { width: 390, height: 840 }, deviceScaleFactor: 2 });
  await ctx.addInitScript(() => { window.MSMD_NO_SW = true; });
  const page = await ctx.newPage();
  await page.goto(process.env.BASE || 'http://127.0.0.1:8766/');
  await page.waitForSelector('html[data-ready="1"]', { timeout: 60000 });
  const rows = await page.evaluate(() => {
    window.requestAnimationFrame = () => 0;
    const { stage: st, monkey: m, Save, app } = MSMD, R = st.renderer, gl = R.getContext(), px = new Uint8Array(4), out = {};
    const sync = () => gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px);
    const pixels = () => { R.render(st.scene, st.camera); const c = document.createElement('canvas'); c.width = R.domElement.width; c.height = R.domElement.height; const x = c.getContext('2d'); x.drawImage(R.domElement, 0, 0); return x.getImageData(0, 0, c.width, c.height).data; };
    const set = (on) => { Save.settings.lightMonkey = on; app.applySettings(); };
    for (const level of ['low', 'medium']) for (const map of ['jungle', 'beach', 'disco', 'moon']) {
      Save.settings.quality = level; app.applySettings(); st.setEnvironment(map);
      const draw = R.render; R.render = () => {}; m.stop(); for (let i = 0; i < 40; i++) { m.update(1000 + i * 0.05, 0.05, 0); st.update(1000 + i * 0.05, 0.05, 0, m); } R.render = draw;
      const best = { off: Infinity, on: Infinity }, tris = {};
      for (let k = 0; k < 6; k++) for (const s of ['off', 'on']) { set(s === 'on'); R.render(st.scene, st.camera); sync(); for (let i = 0; i < 2; i++) { const t = performance.now(); R.render(st.scene, st.camera); sync(); best[s] = Math.min(best[s], performance.now() - t); } tris[s] = R.info.render.triangles; }
      set(false); const a = pixels(); set(true); const b = pixels(); set(false); const c = pixels();
      let e = 0, back = 0; for (let i = 0; i < a.length; i++) { if (i % 4 !== 3) e += (a[i] - b[i]) ** 2; if (a[i] !== c[i]) back++; }
      out[`${map}/${level}`] = { offMs: +best.off.toFixed(1), onMs: +best.on.toFixed(1), savedPct: +((1 - best.on / best.off) * 100).toFixed(1), trianglesOff: tris.off, trianglesOn: tris.on, psnr: +(10 * Math.log10(65025 / (e / (a.length * 0.75)))).toFixed(1), pixelsDifferentAfterOff: back };
    }
    return out;
  });
  await browser.close();
  fs.writeFileSync(process.argv[2] || 'build-one/results/after-lighter-monkey.json', JSON.stringify({ when: new Date().toISOString(), renderer: 'SwiftShader (software)', rows }, null, 1) + '\n');
  for (const [k, v] of Object.entries(rows)) console.log(k.padEnd(14), `${v.offMs} -> ${v.onMs} ms (${v.savedPct}% less)`, `${v.trianglesOff} -> ${v.trianglesOn} triangles`, `${v.psnr} dB`, `after off: ${v.pixelsDifferentAfterOff} pixels differ`);
  const v = Object.values(rows); console.log('average saved', (v.reduce((a, r) => a + r.savedPct, 0) / v.length).toFixed(1) + '%');
})();
