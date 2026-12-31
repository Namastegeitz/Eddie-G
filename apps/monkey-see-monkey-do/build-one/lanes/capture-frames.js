// Build One, neural rendering lane (offline experiment): save the same game frames
// drawn at 100%, 85% and 70% sharpness, to compare ways of scaling them back up.
// 840 high, not 844: 85% and 70% must be whole pixels, or the frames sit up to a
// pixel apart and a network looks better just for undoing the offset.
// Poses, skins and times are fixed, so every run draws the same frames.
//   (cd dist/www && python3 -m http.server 8766 --bind 127.0.0.1) &
//   node build-one/lanes/capture-frames.js <map> <out folder>
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const BASE = process.env.BASE || 'http://127.0.0.1:8766/';
const [, , map = 'jungle', out = 'frames'] = process.argv;
// first 10 are for training, last 4 for testing (skins and moves training never sees)
const SHOTS = [
  ['cocoa', 'LA', 0.3], ['robot', 'RL', 0.5], ['ninja', 'SIG', 0.4], ['banana', 'HOP', 0.5], ['ghost', 'LL', 0.6],
  ['cocoa', 'FL', 0.5], ['zebra', 'RA', 0.4], ['gold', 'JUMP', 0.5], ['galaxy', 'HD', 0.4], ['lava', 'RA', 0.7],
  ['tiger', 'SIG', 0.55], ['panda', 'SIG', 0.35], ['robot', 'SIG', 0.6], ['watermelon', 'FL', 0.7],
];
(async () => {
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const ctx = await browser.newContext({ viewport: { width: 390, height: 840 }, deviceScaleFactor: 2 });
  await ctx.addInitScript(() => { window.MSMD_NO_SW = true; Math.random = (() => { let s = 7; return () => (s = (s * 16807) % 2147483647) / 2147483647; })(); });
  const page = await ctx.newPage();
  await page.goto(BASE);
  await page.waitForSelector('html[data-ready="1"]', { timeout: 60000 });
  const info = await page.evaluate((map) => { window.requestAnimationFrame = () => 0; /* pause the game's own loop: faster, and exactly repeatable */ MSMD.app.setLevel('high'); MSMD.stage.setEnvironment(map); return { dpr: MSMD.stage.renderer.getPixelRatio() }; }, map);
  const meta = [];
  for (let i = 0; i < SHOTS.length; i++) {
    const [skin, move, at] = SHOTS[i];
    const r = await page.evaluate(({ skin, move, at }) => {
      const { stage: st, monkey: m } = MSMD, R = st.renderer;
      m.setSkin(skin); m.stop();
      const draw = R.render; R.render = () => {}; // stage.update() also draws: skip that while stepping to the pose
      let t = 1000;
      const step = (dt) => { t += dt; m.update(t, dt, t * 2); st.update(t, dt, t * 2, m); };
      for (let k = 0; k < 40; k++) step(0.05);
      const a = m.play(move, null, t);
      const n = Math.max(1, Math.round(((a ? a.dur : 1) * at) / 0.033));
      for (let k = 0; k < n; k++) step(0.033);
      R.render = draw;
      const res = { skin: m.skin && m.skin.id, played: !!a };
      const cv = document.createElement('canvas');
      for (const s of [1, 0.85, 0.7]) {
        R.setPixelRatio(2 * s); st.resize();
        R.render(st.scene, st.camera);
        cv.width = R.domElement.width; cv.height = R.domElement.height;
        cv.getContext('2d').drawImage(R.domElement, 0, 0);
        res[s] = cv.toDataURL('image/png');
      }
      R.setPixelRatio(2); st.resize();
      return res;
    }, { skin, move, at });
    for (const s of ['1', '0.85', '0.7']) fs.writeFileSync(path.join(out, `${map}-${String(i).padStart(2, '0')}-${s}.png`), Buffer.from(r[s].split(',')[1], 'base64'));
    meta.push({ i, map, asked: skin, skin: r.skin, move, played: r.played, set: i < 10 ? 'train' : 'test' });
  }
  fs.writeFileSync(path.join(out, `${map}.json`), JSON.stringify({ info, meta }, null, 1));
  console.log(map, JSON.stringify(info), meta.filter((x) => x.asked !== x.skin || !x.played).map((x) => `${x.asked}/${x.move}->${x.skin}/${x.played}`).join(' ') || 'all shots as asked');
  await browser.close();
})();
