#!/usr/bin/env node
// Web build smoke test, run by tools/build_web.sh after every web build.
// Serves the packaged build, opens it in a phone-sized touch browser, taps
// the eye button the way a finger does, and checks that the view from behind,
// the angled trail view and first person really show (the game reports its view, and the picture
// changes to a 3D scene), that the tap did not also hop the animal, and that
// the taps go round to bird's-eye and back behind the animal. Then the X key steps through the
// views, a tablet's finger taps do too, and so does a mouse click on a
// desktop-sized window.
// The phone and the desktop window open a level straight away (the page's
// "?level" here adds the game's --skip-tutorial --skip-intros --play=...
// launch switches), so all four views are there; a run starts in the view
// from behind (since 2026-12-30). The tablet opens the page as a first-time
// visitor does: Home, then a finger taps Play, the jungle's dive story is
// tapped through, and the level starts from behind. Last, a phone opens
// Home, taps the promo code bar, types "Travel" in the page's text box and
// checks every jungle opens.
//   node tools/web_artifact/smoke.js build/web_artifact canopy-crossing.html [shots-dir]
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const dir = path.resolve(process.argv[2] || 'build/web_artifact');
const page_name = process.argv[3] || 'canopy-crossing.html';
const shots = process.argv[4] || '';
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const LEVEL_ARGS = ['--', '--skip-tutorial', '--skip-intros', '--play=journey,amazon,1'];
const HOME_ARGS = ['--', '--skip-tutorial', '--skip-intros', '--no-nudges', '--screen=home'];
const ALL_VIEWS = ['bird', 'chase', 'angled', 'fpv'];

function serve() {
  return new Promise(resolve => {
    const srv = http.createServer((req, res) => {
      const [where, query] = req.url.split('?');
      const f = path.join(dir, decodeURIComponent(where));
      if (!f.startsWith(dir) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { res.writeHead(404); return res.end(); }
      res.writeHead(200, { 'Content-Type': TYPES[path.extname(f)] || 'application/octet-stream' });
      if ((query === 'level' || query === 'home') && path.extname(f) === '.html') {
        const html = fs.readFileSync(f, 'utf8');
        if (!html.includes('"args":[]')) fail('the page has no empty launch arguments to fill in');
        return res.end(html.replace('"args":[]', '"args":' + JSON.stringify(query === 'home' ? HOME_ARGS : LEVEL_ARGS)));
      }
      fs.createReadStream(f).pipe(res);
    });
    srv.listen(0, '127.0.0.1', () => resolve(srv));
  });
}

function fail(msg) { console.error('WEB SMOKE FAILED: ' + msg); process.exitCode = 1; }

// Does `act` (a tap, click or key press), then waits for the game to report
// a different view and lets it settle; returns the game's state.
async function switched(page, act) {
  const g = await page.evaluate(() => window.__canopy.game);
  await act();
  const t0 = Date.now();
  let now = g;
  while (Date.now() - t0 < 6000) {
    now = await page.evaluate(() => window.__canopy.game);
    if (now.view !== g.view) break;
    await page.waitForTimeout(40);
  }
  await page.waitForTimeout(600);
  return await page.evaluate(() => window.__canopy.game);
}

(async () => {
  const srv = await serve();
  const url = `http://127.0.0.1:${srv.address().port}/${page_name}`;
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, deviceScaleFactor: 3 });
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', m => { if (m.type() === 'error' || /SCRIPT ERROR|USER ERROR/.test(m.text())) errors.push(m.text()); });
  try {
    await page.goto(url + '?level');
    await page.waitForFunction(() => window.__canopy && window.__canopy.done, null, { timeout: 180000 });
    await page.waitForFunction(() => window.__canopy.game && window.__canopy.game.eye[0] > 0, null, { timeout: 30000 });
    // the game builds and warms up first person just after a level starts;
    // a real phone GPU does that in well under a second, software GL is slower
    await page.waitForFunction(() => window.__canopy.game && window.__canopy.game.warm, null, { timeout: 60000 });
    // the page's first user gesture unlocks audio, which takes a moment in
    // some browsers; get that out of the way with a key the game ignores
    await page.keyboard.press('F2');
    await page.waitForTimeout(1500);
    const box = await page.locator('#canvas').boundingBox();
    // the page must lay out at the phone's width (viewport meta), or a phone
    // renders the game at desktop width and several times the pixels
    const lay = await page.evaluate(() => { const c = document.getElementById('canvas'); return { w: window.innerWidth, cw: c.width }; });
    console.log(`layout ${lay.w} px wide, canvas ${lay.cw} px`);
    if (lay.w > 500) fail(`the page lays out ${lay.w} px wide on a 390 px phone (missing viewport meta?)`);
    if (lay.cw > lay.w * 2 + 2) fail(`the canvas is ${lay.cw} px for a ${lay.w} px wide page (more than 2x)`);
    const g0 = await page.evaluate(() => window.__canopy.game);
    const shot0 = await page.screenshot();
    if (shots) fs.writeFileSync(path.join(shots, 'smoke_chase.png'), shot0);
    // tap like a finger, then time how long until the game reports the new
    // view: a slow first switch makes players tap again and flip it back
    const tap = async () => {
      const g = await page.evaluate(() => window.__canopy.game);
      // tap() returns once the page has taken the touch; time from there
      await page.touchscreen.tap(box.x + g.eye[0] * box.width, box.y + g.eye[1] * box.height);
      const t0 = Date.now();
      let now = g;
      while (Date.now() - t0 < 6000) {
        now = await page.evaluate(() => window.__canopy.game);
        if (now.view !== g.view) break;
        await page.waitForTimeout(40);
      }
      now.ms = Date.now() - t0;
      await page.waitForTimeout(800);
      const settled = await page.evaluate(() => window.__canopy.game);
      settled.ms = now.ms;
      console.log(`tap eye: ${g.view} -> ${settled.view}, ${now.ms} ms after the touch was delivered (this test browser renders in software at a few fps)`);
      return settled;
    };
    if (g0.view !== 'chase' || !g0.fpv3d) fail('expected a run to start in the view from behind, got ' + JSON.stringify(g0));
    if (JSON.stringify(g0.views) !== JSON.stringify(ALL_VIEWS)) fail('a level should offer bird\'s-eye, from behind, angled and first person, got ' + JSON.stringify(g0.views));
    // the eye steps through four views: angled, first person, bird's-eye, from behind
    const ga = await tap();
    const shotA = await page.screenshot();
    if (shots) fs.writeFileSync(path.join(shots, 'smoke_angled.png'), shotA);
    if (ga.view !== 'angled' || !ga.fpv3d) fail('a finger tap on the eye button did not switch to the angled trail view: ' + JSON.stringify(ga));
    if (ga.row !== g0.row) fail(`the tap also hopped the animal (row ${g0.row} -> ${ga.row})`);
    const g1 = await tap();
    const shot1 = await page.screenshot();
    if (shots) fs.writeFileSync(path.join(shots, 'smoke_fpv.png'), shot1);
    if (g1.view !== 'fpv' || !g1.fpv3d) fail('a finger tap on the eye button did not switch to first person: ' + JSON.stringify(g1));
    if (g1.row !== g0.row) fail(`the tap also hopped the animal (row ${g0.row} -> ${g1.row})`);
    const g2 = await tap();
    const shot2 = await page.screenshot();
    if (shots) fs.writeFileSync(path.join(shots, 'smoke_bird.png'), shot2);
    if (g2.view !== 'bird') fail('a second tap did not fly up to bird\'s-eye: ' + JSON.stringify(g2));
    // each 3D picture must really differ from bird's-eye and show a scene
    const compare = (a, b) => page.evaluate(async ([a, b]) => {
      const load = src => new Promise(r => { const i = new Image(); i.onload = () => r(i); i.src = 'data:image/png;base64,' + src; });
      const [ia, ib] = await Promise.all([load(a), load(b)]);
      const c = document.createElement('canvas'); c.width = 96; c.height = 208;
      const x = c.getContext('2d');
      const px = img => { x.drawImage(img, 0, 0, 96, 208); return x.getImageData(0, 0, 96, 208).data; };
      const pa = px(ia), pb = px(ib);
      let d = 0, sum = 0, sq = 0, n = 0;
      for (let i = 0; i < pa.length; i += 4) {
        d += Math.abs(pa[i] - pb[i]) + Math.abs(pa[i + 1] - pb[i + 1]) + Math.abs(pa[i + 2] - pb[i + 2]);
        const l = (0.2126 * pb[i] + 0.7152 * pb[i + 1] + 0.0722 * pb[i + 2]) / 255;
        sum += l; sq += l * l; n++;
      }
      const mean = sum / n;
      return { change: d / (n * 3 * 255), mean, contrast: Math.sqrt(Math.max(0, sq / n - mean * mean)) };
    }, [a.toString('base64'), b.toString('base64')]);
    const diff = await compare(shot2, shot0);
    console.log('view from behind picture: change %s, mean %s, contrast %s', diff.change.toFixed(3), diff.mean.toFixed(2), diff.contrast.toFixed(3));
    if (diff.change < 0.05) fail('the view from behind barely differs from bird\'s-eye');
    if (diff.mean < 0.03 || diff.mean > 0.97 || diff.contrast < 0.03) fail('the picture from behind is blank or flat');
    const diff2 = await compare(shot2, shot1);
    console.log('first person picture: change %s, mean %s, contrast %s', diff2.change.toFixed(3), diff2.mean.toFixed(2), diff2.contrast.toFixed(3));
    if (diff2.change < 0.05) fail('first person barely differs from bird\'s-eye');
    if (diff2.mean < 0.03 || diff2.mean > 0.97 || diff2.contrast < 0.03) fail('the first-person picture is blank or flat');
    const diff3 = await compare(shot2, shotA);
    console.log('angled trail picture: change %s, mean %s, contrast %s', diff3.change.toFixed(3), diff3.mean.toFixed(2), diff3.contrast.toFixed(3));
    if (diff3.change < 0.05) fail('the angled trail view barely differs from bird\'s-eye');
    if (diff3.mean < 0.03 || diff3.mean > 0.97 || diff3.contrast < 0.03) fail('the angled trail picture is blank or flat');
    const g3 = await tap();
    if (g3.view !== 'chase' || !g3.fpv3d) fail('a fourth tap did not come back down behind the animal: ' + JSON.stringify(g3));
    // free look: a finger held still, then dragged up, tilts the camera up
    // without hopping; letting go eases it back behind the animal
    {
      const cdp = await ctx.newCDPSession(page);
      const cx = box.x + box.width * 0.5, cy = box.y + box.height * 0.55;
      const touch = (type, y) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: type === 'touchEnd' ? [] : [{ x: cx, y, id: 1 }] });
      const before = await page.evaluate(() => window.__canopy.game);
      await touch('touchStart', cy);
      await page.waitForTimeout(1200);   // longer than the hold, at this browser's few frames a second
      for (let i = 1; i <= 10; i++) { await touch('touchMove', cy - i * 30); await page.waitForTimeout(60); }
      let held = before;
      const t0 = Date.now();
      while (Date.now() - t0 < 6000) {
        held = await page.evaluate(() => window.__canopy.game);
        if (held.looking && held.pitch > before.pitch + 30) break;
        await page.waitForTimeout(100);
      }
      console.log(`free look: hold and drag up 300 px: pitch ${before.pitch} -> ${held.pitch}, looking ${held.looking}`);
      if (!held.looking || held.pitch < before.pitch + 30) fail('a held finger dragged up did not tilt the camera up: ' + JSON.stringify(held));
      if (held.row !== before.row) fail(`free look also hopped the animal (row ${before.row} -> ${held.row})`);
      await touch('touchEnd', cy - 300);
      let back = held;
      const t1 = Date.now();
      while (Date.now() - t1 < 8000) {
        back = await page.evaluate(() => window.__canopy.game);
        if (!back.looking) break;
        await page.waitForTimeout(100);
      }
      await page.waitForTimeout(500);
      back = await page.evaluate(() => window.__canopy.game);
      console.log(`free look: let go: pitch ${back.pitch}, looking ${back.looking}, row ${back.row}`);
      if (back.looking || Math.abs(back.pitch - before.pitch) > 3) fail('letting go did not ease back behind the animal: ' + JSON.stringify(back));
      if (back.row !== before.row) fail(`letting go after a look hopped the animal (row ${before.row} -> ${back.row})`);
      await cdp.detach();
    }
    // the X key steps through them too
    for (const want of ['angled', 'fpv', 'bird', 'chase']) {
      const g = await switched(page, () => page.keyboard.press('x'));
      console.log(`key X: -> ${g.view}`);
      if (g.view !== want) fail(`pressing X did not switch to ${want}: ` + JSON.stringify(g));
      if (g.row !== g0.row) fail(`pressing X also hopped the animal (row ${g0.row} -> ${g.row})`);
    }
    // a tablet (finger) and a desktop window (mouse click)
    for (const dev of [
      { name: 'tablet tap (first visit)', opts: { viewport: { width: 820, height: 1180 }, isMobile: true, hasTouch: true, deviceScaleFactor: 2 }, how: 'tap', query: '', views: ALL_VIEWS, first: true },
      { name: 'desktop click', opts: { viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 }, how: 'click', query: '?level', views: ALL_VIEWS },
    ]) {
      const c2 = await browser.newContext(dev.opts);
      const p2 = await c2.newPage();
      p2.on('pageerror', e => errors.push(e.message));
      await p2.goto(url + dev.query);
      await p2.waitForFunction(() => window.__canopy && window.__canopy.done, null, { timeout: 180000 });
      if (dev.first) {
        // a new player opens on Home (no training run) and taps Play
        await p2.waitForFunction(() => window.__canopy.home && JSON.parse(window.__canopy.home).play[0] > 0, null, { timeout: 60000 });
        await p2.waitForTimeout(1500);
        const h = JSON.parse(await p2.evaluate(() => window.__canopy.home));
        console.log(`${dev.name}: opened on Home (${h.layout}${h.live ? ', the live jungle' : ', the planet'})`);
        if (await p2.evaluate(() => !!window.__canopy.game)) fail(`${dev.name}: a new player went into a run before Home`);
        if (h.layout !== 'live') fail(`${dev.name}: expected the live jungle Home, got ${h.layout}`);
        const bh = await p2.locator('#canvas').boundingBox();
        await p2.touchscreen.tap(bh.x + h.play[0] * bh.width, bh.y + h.play[1] * bh.height);
        // the jungle's dive story the first time: a tap skips it
        for (let k = 0; k < 12 && !(await p2.evaluate(() => !!window.__canopy.game)); k++) {
          await p2.waitForTimeout(2500);
          await p2.touchscreen.tap(bh.x + bh.width * 0.5, bh.y + bh.height * 0.4);
        }
      }
      await p2.waitForFunction(() => window.__canopy.game && window.__canopy.game.eye[0] > 0 && window.__canopy.game.warm, null, { timeout: 90000 });
      await p2.keyboard.press('F2');
      await p2.waitForTimeout(1500);
      const b2 = await p2.locator('#canvas').boundingBox();
      const start = await p2.evaluate(() => window.__canopy.game);
      if (JSON.stringify(start.views) !== JSON.stringify(dev.views)) fail(`${dev.name}: expected the views ${JSON.stringify(dev.views)}, got ${JSON.stringify(start.views)}`);
      if (start.view !== 'chase') fail(`${dev.name}: the run should start from behind, got ${start.view}`);
      const order = dev.views;
      const at = Math.max(0, order.indexOf(start.view));
      for (const want of order.map((_, k) => order[(at + k + 1) % order.length])) {
        const g = await switched(p2, async () => {
          const e = (await p2.evaluate(() => window.__canopy.game)).eye;
          const x = b2.x + e[0] * b2.width, y = b2.y + e[1] * b2.height;
          if (dev.how === 'tap') await p2.touchscreen.tap(x, y); else await p2.mouse.click(x, y);
        });
        console.log(`${dev.name}: -> ${g.view}`);
        if (g.view !== want) fail(`${dev.name} on the eye button did not switch to ${want}: ` + JSON.stringify(g));
        if (g.row !== start.row) fail(`${dev.name} also hopped the animal`);
        await p2.waitForTimeout(400);
      }
      await c2.close();
    }
    // the promo code bar on Home: a finger taps the field, the page's own
    // text box comes up (a phone shows its keyboard only for one of those),
    // "Travel" typed and Redeem tapped opens every jungle
    {
      const c3 = await browser.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, deviceScaleFactor: 3 });
      const p3 = await c3.newPage();
      p3.on('pageerror', e => errors.push(e.message));
      await p3.goto(url + '?home');
      await p3.waitForFunction(() => window.__canopy && window.__canopy.done && window.__canopy.promo, null, { timeout: 180000 });
      await p3.waitForTimeout(1500);
      const promo = async () => JSON.parse(await p3.evaluate(() => window.__canopy.promo));
      const s0 = await promo();
      const b3 = await p3.locator('#canvas').boundingBox();
      await p3.touchscreen.tap(b3.x + s0.field[0] * b3.width, b3.y + s0.field[1] * b3.height);
      const input = p3.locator('#canopy-text-prompt-input');
      await input.waitFor({ state: 'visible', timeout: 20000 });
      await input.tap();
      await p3.keyboard.type('Travel');
      if (shots) await p3.screenshot({ path: path.join(shots, 'smoke_promo.png') });
      await p3.locator('#canopy-text-prompt-ok').tap();
      await p3.waitForFunction(() => { const s = JSON.parse(window.__canopy.promo || '{}'); return s.maps === s.playable && !s.open; }, null, { timeout: 30000 });
      await p3.waitForTimeout(800);
      const s1 = await promo();
      if (shots) await p3.screenshot({ path: path.join(shots, 'smoke_promo_done.png') });
      console.log(`promo code by touch: ${s0.maps} -> ${s1.maps} of ${s1.playable} jungles (${s1.result})`);
      if (s0.maps >= s0.playable) fail('a new player already owned every jungle before the code');
      if (s1.result !== 'granted' || s1.maps !== s1.playable) fail('typing Travel in the promo box did not open every jungle: ' + JSON.stringify(s1));
      if (await p3.locator('#canopy-text-prompt').count()) fail('the promo text box stayed on the page after Redeem');
      await c3.close();
    }
    const fatal = errors.filter(e => /abort|RuntimeError|out of memory|unreachable|SCRIPT ERROR/i.test(e));
    if (fatal.length) fail('errors in the page: ' + fatal.slice(0, 5).join(' | '));
  } catch (e) {
    fail(String(e && e.message || e));
  } finally {
    await browser.close();
    srv.close();
  }
  if (!process.exitCode) console.log('web smoke: runs start from behind; hold and drag looks up without hopping; the four views switch by touch on a phone, by mouse click and with the X key; a first visit opens Home and Play starts the level from behind on a tablet; a promo code typed on a phone opens every jungle');
})();
