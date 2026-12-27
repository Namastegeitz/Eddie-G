// Real-browser check of the front screen's text bar on a phone (portrait): tap the text bar, type HI on the game's keyboard, RISE.
// Serve a web export, then: node tools/web_words_test.js http://localhost:8811/index.html <out_prefix>
// and look at <out_prefix>_1_question.png to _4_words.png.
const { chromium } = require('playwright');
(async () => {
  const [url, out] = process.argv.slice(2);
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const W = 360, H = 780;
  const c = await b.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 1, hasTouch: true, isMobile: true,
    userAgent: 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0 Mobile Safari/537.36' });
  const p = await c.newPage();
  const errs = [];
  p.on('console', m => { if (/ERROR|SCRIPT/.test(m.text())) errs.push(m.text()); });
  p.on('pageerror', e => errs.push(String(e)));
  await p.goto(url);
  const shot = n => p.screenshot({ path: `${out}_${n}.png` });
  const k = W / 720;                       // canvas px -> page px
  const tap = (x, up) => p.touchscreen.tap(x * k, H - up * k);
  const wait = ms => p.waitForTimeout(ms);
  await wait(+process.env.LOAD || 25000); await shot('1_question');
  await tap(255, 483); await wait(2500); await shot('2_keys');
  await tap(392, 178); await wait(900); await tap(520, 243); await wait(900); await shot('3_typed');
  await tap(585, 48); await wait(9000); await shot('4_words');
  console.log('errors', errs.length, errs.slice(0, 5));
  await b.close();
})();
