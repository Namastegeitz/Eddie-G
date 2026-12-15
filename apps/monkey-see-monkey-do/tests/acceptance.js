// Monkey See, Monkey Do: end-to-end acceptance test (Playwright + Chromium).
// Plays the real game in a phone-sized browser: tutorial, a full level by
// tapping the pad, mistakes and retries, a timeout, combos, Endless, Free
// Dance (pad, keyboard, swipe, tapping the monkey), the wardrobe, settings,
// How it works, saving across reloads, and playing offline.
//
// Run (from the app folder):
//   python3 -m http.server 8765 --bind 127.0.0.1 &
//   node tests/acceptance.js          (screenshots go to tests/output/)
const { chromium } = require('playwright');
const path = require('path');
const fs = require('fs');

const OUT = process.env.OUT || path.join(__dirname, 'output');
fs.mkdirSync(OUT, { recursive: true });
const BASE = process.env.BASE || 'http://127.0.0.1:8765/';
let failures = 0;
let passes = 0;

(async () => {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1, serviceWorkers: 'allow' });
  // a pretend game controller the 1.1.0 steps can press (idle until then)
  await ctx.addInitScript(() => {
    window.__pad = { id: 'Xbox Wireless Controller (STANDARD GAMEPAD)', index: 0, connected: true, mapping: 'standard', axes: [0, 0, 0, 0], buttons: Array.from({ length: 17 }, () => ({ pressed: false, value: 0 })) };
    navigator.getGamepads = () => [window.__pad];
  });
  const page = await ctx.newPage();
  const errors = [];
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push('PAGEERROR ' + e.message));
  const step = async (name, fn) => {
    try {
      await fn();
      passes++;
      console.log('✓', name);
    } catch (e) {
      failures++;
      console.log('✗', name, '-', e.message.split('\n')[0]);
      await page.screenshot({ path: path.join(OUT, 'FAIL-' + name.replace(/\W+/g, '_') + '.png') }).catch(() => {});
    }
  };
  const shot = (name) => page.screenshot({ path: path.join(OUT, name + '.png') });
  const ev = (fn, arg) => page.evaluate(fn, arg);
  const waitPhase = (phase, timeout = 15000) => page.waitForFunction((p) => MSMD.game.phase === p, phase, { timeout });
  const expect = (cond, msg) => { if (!cond) throw new Error(msg); };
  const keyFor = { LA: 'q', HD: 'w', RA: 'e', LL: 'a', FL: 's', RL: 'd' };

  // Copy the current routine. via: 'pad' (tap buttons), 'keys'
  async function playRoutine(via = 'pad') {
    await waitPhase('respond');
    const expected = await ev(() => MSMD.game.run.expected);
    for (const st of expected) {
      if (st.length > 1) {
        // a combo: both keys down together
        await page.keyboard.down(keyFor[st[0]]);
        await page.keyboard.down(keyFor[st[1]]);
        await page.keyboard.up(keyFor[st[0]]);
        await page.keyboard.up(keyFor[st[1]]);
      } else if (via === 'pad') {
        // a real click, without waiting for the button to sit still for two
        // frames: on the slow software renderer that wait alone can use up the timer
        await page.click(`#pad [data-move="${st[0]}"]`, { force: true });
      } else {
        await page.keyboard.press(keyFor[st[0]]);
      }
      await page.waitForTimeout(60);
    }
    return expected;
  }

  await page.goto(BASE);
  await step('game boots and shows the title', async () => {
    await page.waitForSelector('html[data-ready="1"]', { timeout: 20000 });
    await page.waitForSelector('#scr-title.show');
    await page.waitForTimeout(800);
    await shot('01-title');
  });

  await step('first Play shows the 3-card how-to, then Level 1 card', async () => {
    // Auto graphics settles on the title first (a few seconds on a phone; much
    // longer in this software renderer), as it does for a real player
    await page.waitForFunction(() => MSMD.app.gfxProbe && MSMD.app.gfxProbe.done, null, { timeout: 90000 }).catch(() => {});
    await page.click('#btn-play');
    await page.waitForSelector('#ov-howto.show');
    await shot('02-howto');
    await page.click('#howto-next');
    await page.click('#howto-next');
    expect(await page.textContent('#howto-next') === 'Start Level 1', 'last card button');
    await page.click('#howto-next');
    await page.waitForSelector('#ov-intro.show');
    const txt = await page.textContent('#intro-card');
    expect(txt.includes('First Steps') && txt.includes('80 BPM') && txt.includes('NEW'), 'intro card facts: ' + txt.slice(0, 120));
    await page.waitForTimeout(1200);
    await shot('03-intro');
  });

  await step('Level 1: watch phase lights up the moves', async () => {
    await page.click('#intro-go');
    await page.waitForFunction(() => MSMD.game.phase === 'watch');
    await page.waitForTimeout(250);
    const cls = await page.getAttribute('#phase', 'class');
    expect(cls.includes('watch'), 'phase badge is WATCH');
    await shot('04-watch');
  });

  await step('Level 1: guided first round glows the right button', async () => {
    await waitPhase('respond');
    const expected = await ev(() => MSMD.game.run.expected);
    const hinted = await page.$$eval('#pad .pad-btn.hint', (b) => b.map((x) => x.dataset.move));
    expect(hinted.length === 1 && hinted[0] === expected[0][0], `hint ${hinted} vs ${expected[0]}`);
    await shot('05-your-turn');
  });

  await step('Level 1: tapping the pad clears all 3 rounds', async () => {
    const before = await ev(() => MSMD.Save.data.bananas);
    for (let r = 0; r < 3; r++) await playRoutine('pad');
    await page.waitForSelector('#ov-result.show', { timeout: 15000 });
    const after = await ev(() => MSMD.Save.data.bananas);
    const info = await ev(() => MSMD.Save.levelInfo(1));
    expect(info.clears === 1 && info.stars >= 2, 'level 1 recorded ' + JSON.stringify(info));
    expect(after > before, `bananas ${before} -> ${after}`);
    const card = await page.textContent('#result-card');
    expect(card.includes('cleared') && card.includes('Bananas earned'), 'result card');
    await page.waitForTimeout(1500);
    await shot('06-level-clear');
  });

  await step('result total matches the banana ledger', async () => {
    const total = Number((await page.textContent('#result-card tr.total td:last-child')).replace(/\D/g, ''));
    const ledger = await ev(() => MSMD.Save.data.ledger.filter((e) => e.reason.startsWith('Level 1') && e.cur !== 'golden').reduce((s, e) => s + e.amount, 0));
    expect(total === ledger, `card says ${total}, ledger ${ledger}`);
    expect(await ev(() => MSMD.Save.data.tutorialDone), 'tutorial marked done');
  });

  await step('first 3 stars on a level pays golden bananas, shown on the results', async () => {
    const st = await ev(() => MSMD.Save.levelInfo(1).stars);
    const g = await ev(() => MSMD.Save.data.golden);
    const card = await page.textContent('#result-card');
    if (st === 3) expect(g === 2 && card.includes('Golden bananas earned'), `3 stars: golden ${g}`);
    else expect(g === 0 && !card.includes('Golden bananas earned'), `${st} stars: golden ${g}`);
  });

  await step('Level 2: a wrong move costs a life and replays the SAME routine', async () => {
    await page.click('#res-next');
    await page.waitForSelector('#ov-intro.show');
    await page.click('#intro-go');
    await waitPhase('respond');
    const first = await ev(() => JSON.stringify(MSMD.game.run.steps));
    const right = await ev(() => MSMD.game.run.expected[0][0]);
    const wrong = ['LA', 'RA', 'LL', 'RL'].find((m) => m !== right);
    await page.click(`#pad [data-move="${wrong}"]`);
    await page.waitForSelector('#mistake:not([hidden])');
    const lives = await ev(() => MSMD.game.run.lives);
    expect(lives === 2, 'lives now ' + lives);
    const m = await page.textContent('#mistake');
    expect(m.includes('Oops') && m.includes('You tapped'), 'mistake card text');
    await shot('07-mistake');
    // the card continues by itself after a few seconds; on a slow machine the
    // screenshot can outlast it, so only click if it is still there
    if (await page.isVisible('#mistake-go')) await page.click('#mistake-go', { timeout: 2000 }).catch(() => {});
    await waitPhase('respond', 25000);
    const again = await ev(() => JSON.stringify(MSMD.game.run.steps));
    expect(first === again, 'same routine after a mistake');
    const mix = await ev(() => MSMD.Save.data.stats.mixups);
    expect(Object.keys(mix).length >= 1, 'mix-up recorded');
  });

  await step('running out of time counts as a mistake', async () => {
    // Record each mistake as it happens, so a slow test machine can't miss one
    await ev(() => {
      const g = MSMD.game;
      window.__mistakes = [];
      if (!g.__wrapped) {
        const orig = g.mistake.bind(g);
        g.mistake = (k, t) => { const before = g.run.lives; orig(k, t); window.__mistakes.push({ k, before, after: g.run.lives }); };
        g.__wrapped = true;
      }
    });
    const lim = await ev(() => MSMD.game.run.limit);
    await page.waitForFunction(() => window.__mistakes.length > 0, null, { timeout: (lim + 8) * 1000 });
    const m = await ev(() => window.__mistakes[0]);
    expect(m.k === 'timeout', 'kind ' + m.k);
    expect(m.before === 2 && m.after === 1, `lives ${m.before} -> ${m.after}`);
    if (await page.isVisible('#mistake')) expect((await page.textContent('#mistake')).includes("Time's up"), 'timeout card');
  });

  await step('losing the last life shows Out of lives with an honest continue', async () => {
    if (await page.isVisible('#mistake-go')) await page.click('#mistake-go').catch(() => {});
    await waitPhase('respond', 25000);
    const right = await ev(() => MSMD.game.run.expected[0][0]);
    await page.keyboard.press(keyFor[['LA', 'RA', 'LL', 'RL'].find((m) => m !== right)]);
    await page.waitForSelector('#ov-result.show', { timeout: 8000 });
    const txt = await page.textContent('#result-card');
    expect(txt.includes('Out of lives') && txt.includes('Continue'), 'fail card');
    await page.waitForTimeout(600);
    await shot('08-out-of-lives');
  });

  await step('continue spends 15 bananas and gives 1 life', async () => {
    const before = await ev(() => MSMD.Save.data.bananas);
    if (before < 15) await ev(() => MSMD.Save.addBananas(20, 'test top-up'));
    const b2 = await ev(() => MSMD.Save.data.bananas);
    await ev(() => MSMD.ui.showFail({ level: MSMD.game.run.level, round: 1, rounds: 3, score: 0, canContinue: true, cost: 15, bananas: MSMD.Save.data.bananas }));
    await page.click('#fail-cont');
    await waitPhase('respond');
    expect(await ev(() => MSMD.game.run.lives) === 1, 'one life');
    expect(await ev(() => MSMD.Save.data.bananas) === b2 - 15, 'spent 15');
  });

  await step('Level 2 is all about copying the monkey: no "your move", round codes explained', async () => {
    let sawAdd = false;
    for (let k = 0; k < 20; k++) {
      await page.waitForFunction(() => MSMD.game.phase === 'respond' || MSMD.game.phase === 'add' || !!document.querySelector('#ov-result.show'), null, { timeout: 25000 });
      if (await page.isVisible('#ov-result.show')) break;
      if (await ev(() => MSMD.game.phase === 'add')) { sawAdd = true; break; }
      const label = await page.textContent('#phase');
      expect(!label.includes('YOUR MOVE'), 'no YOUR MOVE label');
      await playRoutine('keys');
    }
    expect(!sawAdd, 'level 2 never asks you to add a move');
    await page.waitForSelector('#ov-result.show', { timeout: 15000 });
    expect((await ev(() => MSMD.Save.levelInfo(2))).clears === 1, 'level 2 cleared');
    const card = await page.textContent('#result-card');
    expect(card.includes('Routine codes') && !card.includes('take-turns'), 'plain routine codes on the results');
  });

  await step('combos: Level 4 needs both arms together', async () => {
    await ev(() => { for (let i = 1; i <= 3; i++) MSMD.Save.data.levels[i] = { stars: 3, best: 1000, clears: 1 }; MSMD.Save.persist(); });
    await ev(() => { MSMD.ui.closeOverlay('ov-result'); MSMD.game.openLevel(4); });
    await page.click('#intro-go');
    let sawCombo = false;
    for (let r = 0; r < 3; r++) {
      const exp = await playRoutine('keys');
      if (exp.some((s) => s.length > 1)) sawCombo = true;
    }
    await page.waitForSelector('#ov-result.show', { timeout: 15000 });
    expect(sawCombo, 'level 4 introduces the Hooray! combo in round 1');
    expect((await ev(() => MSMD.Save.levelInfo(4))).clears === 1, 'level 4 cleared');
  });

  await step('a combo with only one half is a mistake', async () => {
    await ev(() => { MSMD.ui.closeOverlay('ov-result'); MSMD.game.openLevel(4); });
    await page.click('#intro-go');
    await waitPhase('respond');
    // Force a combo first so the test is deterministic
    await ev(() => { const r = MSMD.game.run; r.expected = [['LA', 'RA'], ['LL']]; MSMD.ui.setSteps(2); });
    await page.keyboard.press('q');
    await page.waitForFunction(() => MSMD.game.phase === 'oops', null, { timeout: 3000 });
    expect((await page.textContent('#mistake')).includes('Both at once'), 'combo card');
    await ev(() => MSMD.game.quit());
    await ev(() => MSMD.ui.show('title'));
  });

  await step('Endless: rounds grow by one move, one mistake ends it, best is saved', async () => {
    await page.click('#btn-endless');
    const a = await playRoutine('keys');
    const b = await playRoutine('keys');
    expect(a.length === 2 && b.length === 3, `lengths ${a.length}, ${b.length}`);
    expect(JSON.stringify(b.slice(0, 2)) === JSON.stringify(a), 'round 2 repeats round 1 and adds one');
    await waitPhase('respond');
    const right = await ev(() => MSMD.game.run.expected[0][0]);
    await page.keyboard.press(keyFor[Object.keys(keyFor).find((m) => m !== right)]);
    await page.waitForSelector('#ov-result.show', { timeout: 8000 });
    expect(await ev(() => MSMD.Save.data.endless.bestRounds) === 2, 'best rounds 2');
    await shot('09-endless-over');
    await page.click('#end-menu');
  });

  await step('Free Dance: pad, keyboard, swipe and tapping the monkey all dance', async () => {
    await page.click('#btn-free');
    await page.waitForSelector('#hud.show');
    await page.click('#pad [data-move="FL"]');
    await page.keyboard.press('w');
    // swipe up-left on the stage = Left Arm. A swipe must finish within 0.7 s;
    // the software renderer can be slower than that, so swipe in one quick
    // move and try once more if it was too slow to count
    const swipe = async () => {
      await page.mouse.move(200, 400);
      await page.mouse.down();
      await page.mouse.move(150, 340, { steps: 1 });
      await page.mouse.up();
      await page.waitForTimeout(100);
    };
    await swipe();
    if ((await ev(() => MSMD.game.run.moves)) < 3) await swipe();
    // tap the monkey's right foot
    const foot = await ev(() => {
      const { monkey, stage, app } = MSMD;
      const v = monkey.anchorWorld('RL', new app.THREE.Vector3()).project(stage.camera);
      return { x: (v.x * 0.5 + 0.5) * stage.width, y: (-v.y * 0.5 + 0.5) * stage.height };
    });
    await page.mouse.click(foot.x, foot.y);
    await page.waitForTimeout(200);
    const n = await ev(() => MSMD.game.run.moves);
    expect(n === 4, 'moves counted ' + n);
    await page.waitForTimeout(150);
    await shot('10-free-dance');
    await page.click('#btn-pause');
    await page.click('#p-quit');
  });

  await step('Wardrobe: try on, buy and wear a hat; bananas go down by the price', async () => {
    await ev(() => MSMD.Save.addBananas(300, 'test top-up'));
    await page.click('#scr-title .mini[data-go="shop"]');
    await page.click('#shop-tabs [data-cat="hat"]');
    await page.click('#shop-grid [data-id="party"]');
    const before = await ev(() => MSMD.Save.data.bananas);
    await page.click('#shop-buy');
    expect(await ev(() => MSMD.Save.owns('hat', 'party')), 'owned');
    expect(await ev(() => MSMD.Save.data.equipped.hat) === 'party', 'equipped');
    expect(await ev(() => MSMD.Save.data.bananas) === before - 40, 'price 40');
    await page.click('#shop-tabs [data-cat="eyes"]');
    await page.click('#shop-grid [data-id="shades"]');
    await page.click('#shop-buy');
    await page.click('#shop-tabs [data-cat="skin"]');
    await page.click('#shop-grid [data-skin="golden"]');
    await page.click('#skin-buy');
    expect(await ev(() => MSMD.Save.data.equipped.skin) === 'golden', 'wearing Honey skin');
    await page.waitForTimeout(900);
    await shot('11-wardrobe');
  });

  await step('Skins: 100 skins in sets, 50 premium, filters work', async () => {
    const n = await page.$$eval('#shop-grid .skin-card', (b) => b.length);
    expect(n === 100, 'cards ' + n);
    await page.click('.filter[data-filter="premium"]');
    expect(await page.$$eval('#shop-grid .skin-card', (b) => b.length) === 50, 'premium 50');
    await page.click('.filter[data-filter="owned"]');
    const owned = await page.$$eval('#shop-grid .skin-card', (b) => b.map((x) => x.dataset.skin));
    expect(owned.includes('cocoa') && owned.includes('golden'), 'owned filter ' + owned);
    await page.click('.filter[data-filter="all"]');
  });

  await step('Skins: a premium skin shows its goal and can be unlocked early with golden bananas', async () => {
    await ev(() => MSMD.Save.addBananas(3000, 'test top-up'));
    await page.click('#shop-grid [data-skin="dragon"]');
    const bar = await page.textContent('#shop-action');
    expect(bar.includes('100-move streak') && bar.includes('wings'), 'goal + perks text: ' + bar.slice(0, 160));
    expect(await page.isDisabled('#skin-buy'), 'locked without golden bananas');
    const g0 = await ev(() => MSMD.Save.data.golden);
    const b0 = await ev(() => MSMD.Save.data.bananas);
    await page.click('#btn-exchange');
    await page.click('[data-swap="10"]');
    await page.click('[data-swap="10"]');
    await page.click('[data-swap="10"]');
    await page.click('#exchange-close');
    expect(await ev(() => MSMD.Save.data.golden) === g0 + 30, 'swapped for 30 golden');
    expect(await ev(() => MSMD.Save.data.bananas) === b0 - 3000, '3000 bananas spent');
    await page.click('#shop-grid [data-skin="pixel"]');
    await page.click('#skin-buy');
    expect(await ev(() => MSMD.Save.owns('skin', 'pixel')), 'pixel unlocked');
    expect(await ev(() => MSMD.Save.data.golden) === g0, 'pixel cost 30 golden');
    expect(await ev(() => MSMD.monkey.skin.id) === 'pixel', 'monkey wears it');
    const led = await ev(() => MSMD.Save.data.ledger.filter((e) => e.cur === 'golden').length);
    expect(led >= 2, 'golden ledger entries');
    await page.waitForTimeout(600);
    await shot('11b-premium-skin');
  });

  await step('Skins: reaching a play goal unlocks a premium skin for free', async () => {
    await ev(() => { MSMD.Save.data.stats.combos = 60; MSMD.Save.persist(); });
    await page.click('#scr-shop .back');
    await page.waitForSelector('#ov-unlock.show', { timeout: 5000 });
    expect((await page.textContent('#unlock-card')).includes('Little Imp'), 'imp unlocked');
    expect(await ev(() => MSMD.Save.owns('skin', 'imp') && MSMD.Save.data.skinEarned.imp > 0), 'owned via goal');
    await page.waitForTimeout(500);
    await shot('11c-unlocked');
    await page.click('#unlock-wear');
    expect(await ev(() => MSMD.Save.data.equipped.skin) === 'imp', 'wearing imp');
  });

  await step('Wardrobe: leaving undoes a try-on you did not buy', async () => {
    await page.click('#scr-title .mini[data-go="shop"]');
    await page.click('#shop-tabs [data-cat="neck"]');
    await page.click('#shop-grid [data-id="chain"]');
    await page.click('#scr-shop .back');
    expect(await ev(() => MSMD.Save.data.equipped.neck) === 'none', 'not equipped');
    expect(await ev(() => MSMD.monkey.accessories.neck === null), 'chain removed from monkey');
  });

  await step('Settings: naming by the monkey\'s own sides relabels the pad', async () => {
    await page.click('#scr-title .mini[data-go="settings"]');
    await page.click('.seg button[data-key="naming"][data-val="monkey"]');
    const label = await page.textContent('#pad [data-move="LA"] .pad-label');
    expect(label === 'Right Arm', 'label ' + label);
    await page.click('.seg button[data-key="naming"][data-val="screen"]');
    await shot('12-settings');
    await page.click('#scr-settings .back');
  });

  await step('How it works lists every level and the real numbers', async () => {
    await page.click('#scr-title .mini[data-go="help"]');
    const rows = await page.$$eval('#help-body table', (t) => t.map((x) => x.querySelectorAll('tbody tr').length));
    expect(rows.includes(40), 'level table rows ' + rows);
    const text = await page.textContent('#help-body');
    expect(text.includes('90 ms') && text.includes('You never need to pay') && text.includes('grown-up check') && text.includes('Ultra: up to 3x'), 'rules text');
    await shot('13-how-it-works');
    await page.click('#scr-help .back');
  });

  await step('Stats show accuracy, mix-ups and banana history', async () => {
    await page.click('#scr-title .mini[data-go="stats"]');
    const t = await page.textContent('#stats-body');
    expect(t.includes('Banana history') && t.includes('Expected'), 'stats text');
    await shot('14-stats');
    await page.click('#scr-stats .back');
  });

  await step('Gear: back, hands, feet, face and aura items buy and show on the monkey', async () => {
    await ev(() => { MSMD.Save.addBananas(1000, 'test top-up'); MSMD.Save.addGolden(40, 'test top-up'); });
    await page.click('#scr-title .mini[data-go="shop"]');
    for (const [cat, id] of [['back', 'cape'], ['hands', 'mic'], ['feet', 'sneakers'], ['face', 'mustache'], ['aura', 'sparkle']]) {
      await page.click(`#shop-tabs [data-cat="${cat}"]`);
      await page.click(`#shop-grid [data-id="${id}"]`);
      await page.click('#shop-buy');
      expect(await ev(([c, i]) => MSMD.Save.data.equipped[c] === i, [cat, id]), `${cat} equipped`);
    }
    expect(await ev(() => !!MSMD.monkey.accessories.back && !!MSMD.monkey.accessories.hands && MSMD.monkey.accessories.feet.length === 2), 'gear on the monkey');
    expect(await ev(() => MSMD.monkey.aura && MSMD.monkey.aura.type === 'sparkle'), 'aura on');
    expect(await ev(() => MSMD.Save.data.ledger.some((e) => e.cur === 'golden' && e.reason === 'Bought Sparkles')), 'aura paid in golden bananas');
    const thumbs = await page.$$eval('#shop-grid canvas[data-gear]', (c) => c.length);
    await page.click('#shop-tabs [data-cat="hat"]');
    await page.waitForTimeout(600);
    const drawn = await ev(() => { const c = document.querySelector('#shop-grid canvas[data-gear]'); const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; let n = 0; for (let i = 3; i < d.length; i += 4) if (d[i] > 0) n++; return n; });
    expect(drawn > 200, 'hat thumbnail painted ' + drawn);
    void thumbs;
    await shot('14b-gear');
  });

  await step('Outfits: save the look, change it, put the outfit back on', async () => {
    await page.click('#shop-tabs [data-cat="outfits"]');
    await page.click('[data-save="0"]');
    const saved = await ev(() => JSON.stringify(MSMD.Save.data.equipped));
    await ev(() => { MSMD.Save.equip('hat', 'none'); MSMD.Save.equip('back', 'none'); MSMD.app.applyLook(MSMD.Save.data.equipped); MSMD.ui.renderShop(); });
    await page.click('[data-wear="0"]');
    expect(await ev(() => JSON.stringify(MSMD.Save.data.equipped)) === saved, 'outfit restored');
    await page.click('#scr-shop .back');
  });

  await step('Shop on the web: shows everything, says purchases are in the apps', async () => {
    await page.click('#scr-title .mini[data-go="store"]');
    const t = await page.textContent('#store-body');
    expect(t.includes('iPhone and Android apps') && t.includes('Banana Truck') && t.includes('Mythic set'), 'web shop text');
    expect(await page.$$eval('[data-buy]', (b) => b.length) === 0, 'no buy buttons on the web');
    await page.click('#scr-store .back');
  });

  await step('Shop test mode: grown-up check, a pack, a bundle, then the monthly limit', async () => {
    await page.goto(BASE + '?billing=test');
    await page.waitForSelector('html[data-ready="1"]');
    await page.click('#scr-title .mini[data-go="store"]');
    expect((await page.textContent('#store-body')).includes('TEST MODE'), 'test banner');
    const b0 = await ev(() => MSMD.Save.data.bananas);
    await page.click('[data-buy="bananas_1200"]');
    expect(await page.isDisabled('#buy-go'), 'buy waits for the grown-up check');
    const wrong = await ev(() => [...document.querySelectorAll('[data-gate]')].map((x) => x.dataset.gate).find((v) => v !== document.getElementById('buy-card').dataset.right));
    await page.click(`[data-gate="${wrong}"]`);
    expect(await page.isDisabled('#buy-go'), 'wrong answer keeps it locked');
    const right = await ev(() => document.getElementById('buy-card').dataset.right);
    await page.click(`[data-gate="${right}"]`);
    await page.click('#buy-go');
    await page.waitForSelector('#buy-done', { timeout: 5000 });
    expect(await ev(() => MSMD.Save.data.bananas) === b0 + 1200, 'got 1,200 bananas');
    await page.click('#buy-done');
    await page.click('[data-buy="bundle_rock"]');
    const r2 = await ev(() => document.getElementById('buy-card').dataset.right);
    await page.click(`[data-gate="${r2}"]`);
    await page.click('#buy-go');
    await page.waitForSelector('#buy-done', { timeout: 5000 });
    expect(await ev(() => MSMD.Save.owns('skin', 'rockstar') && MSMD.Save.owns('back', 'guitar') && MSMD.Save.data.ownedProducts.includes('bundle_rock')), 'bundle delivered');
    await page.click('#buy-done');
    expect(await page.$eval('#store-body', (b) => b.textContent.includes('Owned')), 'bundle shows Owned');
    expect(await ev(() => MSMD.Save.data.purchases.length) === 2, 'two purchases logged');
    await ev(() => MSMD.Save.setSetting('spendLimit', 5));
    await page.click('[data-buy="golden_190"]');
    expect((await page.textContent('#buy-card')).includes('monthly limit') && await page.isDisabled('#buy-go'), 'limit blocks a $9.99 pack');
    await shot('14c-shop-limit');
    await page.click('#buy-cancel');
    await ev(() => MSMD.Save.setSetting('spendLimit', 0));
    await page.click('#scr-store .back');
  });

  await step('level map shows stars, the next level and locked worlds', async () => {
    await page.click('#btn-play');
    await page.waitForSelector('#scr-map.show');
    const next = await page.$eval('#level-grid .level.next', (b) => b.dataset.level);
    expect(next === '5', 'next level ' + next);
    const locked = await page.$$eval('#world-tabs .tab[aria-disabled="true"]', (b) => b.length);
    expect(locked === 3, 'locked worlds ' + locked);
    expect((await page.$$eval('#world-tabs .tab', (b) => b.length)) === 4, 'four worlds');
    await shot('15-map');
  });

  await step('progress survives a reload', async () => {
    const before = await ev(() => ({ b: MSMD.Save.data.bananas, hat: MSMD.Save.data.equipped.hat }));
    await page.reload();
    await page.waitForSelector('html[data-ready="1"]');
    const after = await ev(() => ({ b: MSMD.Save.data.bananas, hat: MSMD.Save.data.equipped.hat, l1: MSMD.Save.levelInfo(1).clears }));
    expect(after.b === before.b && after.hat === 'party' && after.l1 >= 1, JSON.stringify(after));
    expect(await ev(() => MSMD.Save.data.equipped.skin === 'imp' && MSMD.monkey.skin.id === 'imp'), 'skin kept after reload');
  });

  await step('works offline after the first visit', async () => {
    await page.waitForFunction(() => navigator.serviceWorker && navigator.serviceWorker.controller, null, { timeout: 15000 }).catch(() => {});
    await page.reload();
    await page.waitForSelector('html[data-ready="1"]');
    await page.waitForFunction(() => navigator.serviceWorker.controller !== null, null, { timeout: 10000 });
    await ctx.setOffline(true);
    await page.reload();
    await page.waitForSelector('html[data-ready="1"]', { timeout: 20000 });
    await ctx.setOffline(false);
  });

  await step('landscape / desktop layout', async () => {
    await page.setViewportSize({ width: 1280, height: 720 });
    await page.waitForTimeout(600);
    await shot('16-desktop-title');
    await ev(() => MSMD.game.openLevel(5));
    await page.waitForTimeout(500);
    await page.click('#intro-go');
    await page.waitForFunction(() => MSMD.game.phase === 'watch');
    await page.waitForTimeout(300);
    await shot('17-desktop-watch');
  });

  await step('Graphics: Low drops outlines and shadows, High and Ultra add them; sparkles fire', async () => {
    const r = await ev(() => {
      const s = MSMD.stage, out = {};
      for (const q of ['low', 'high', 'ultra']) {
        MSMD.Save.setSetting('quality', q);
        MSMD.app.applySettings();
        out[q] = { level: s.level, shadows: s.renderer.shadowMap.enabled, dpr: s.maxDpr, outlines: MSMD.monkey.outlinesOn };
      }
      MSMD.Save.setSetting('quality', 'auto');
      MSMD.app.applySettings();
      s.sparks(new MSMD.app.THREE.Vector3(0, 2, 0), '#ff8a1f', 1);
      out.sparks = s.sparkData.filter((d) => d.life > 0).length;
      out.hands = Object.keys(MSMD.monkey.hands.L.poses).join(',');
      return out;
    });
    expect(!r.low.shadows && !r.low.outlines && r.low.dpr === 1, 'low ' + JSON.stringify(r.low));
    expect(r.high.shadows && r.high.outlines && r.high.dpr === 2, 'high ' + JSON.stringify(r.high));
    expect(r.ultra.shadows && r.ultra.dpr === 3, 'ultra ' + JSON.stringify(r.ultra));
    expect(r.sparks >= 20, 'sparks ' + r.sparks);
    expect(r.hands === 'relax,open,fist,point', 'hand poses ' + r.hands);
  });

  await step('PC edition (desktop stores): no Shop, no purchase settings, help says so', async () => {
    const pc = await browser.newPage({ viewport: { width: 1280, height: 800 } });
    await pc.goto(BASE + '?edition=pc');
    await pc.waitForSelector('html[data-ready="1"]', { timeout: 90000 });
    const r = await pc.evaluate(() => {
      document.querySelectorAll('.overlay.open,.overlay.show').forEach((o) => o.classList.remove('open', 'show'));
      const shop = getComputedStyle(document.querySelector('#scr-title .mini[data-go="store"]')).display;
      MSMD.ui.show('settings');
      const settings = document.getElementById('settings-body') ? document.getElementById('settings-body').textContent : document.body.textContent;
      MSMD.ui.show('help');
      const help = document.getElementById('help-body').textContent;
      return { edition: MSMD.app.edition, shop, purchases: settings.includes('Monthly limit'), help: help.includes('This edition has no purchases'), billing: MSMD.app.billing.mode };
    });
    await pc.close();
    expect(r.edition === 'pc' && r.shop === 'none' && !r.purchases && r.help && r.billing === 'none', JSON.stringify(r));
  });

  // ---------------------------------------------------------------- Your Move! mini game
  await step('Your Move! mini game: copy, add your own move, the monkey copies you; one slip ends it', async () => {
    await ev(() => { document.querySelectorAll('.overlay.show').forEach((o) => o.classList.remove('show')); if (MSMD.game.mode !== 'menu') MSMD.game.quit(); MSMD.ui.show('title'); });
    await ev(() => { MSMD.Save.data.yourMove = { best: 0, bestScore: 0, plays: 0 }; });
    const bananas0 = await ev(() => MSMD.Save.data.bananas);
    await page.click('#btn-yourmove');
    let copied = 0;
    for (let turn = 0; turn < 2; turn++) {
      await waitPhase('respond', 40000);
      const exp = await ev(() => MSMD.game.run.expected.length);
      expect(exp === 1 + turn * 2, `dance grows by two each turn: ${exp}`);
      await playRoutine('keys');
      await waitPhase('add', 20000);
      expect((await page.textContent('#phase')).includes('YOUR MOVE'), 'YOUR MOVE! label in the mini game');
      copied = exp;
      await page.keyboard.press('a'); // add Left Leg
    }
    await waitPhase('respond', 40000);
    const chain = await ev(() => ({ steps: MSMD.game.run.steps.map((s) => s[0]), owners: MSMD.game.run.trade.owners }));
    expect(chain.steps.length === 5 && chain.owners.join() === 'monkey,you,monkey,you,monkey' && chain.steps[1] === 'LL' && chain.steps[3] === 'LL', JSON.stringify(chain));
    await shot('09-your-move');
    const right = await ev(() => MSMD.game.run.expected[0][0]);
    await page.keyboard.press(keyFor[['LA', 'RA', 'LL', 'RL'].find((m) => m !== right)]);
    await page.waitForSelector('#mistake:not([hidden])', { timeout: 15000 });
    // the card moves on by itself after 2.2 s; on the slow test renderer (with High graphics left
    // on by the step before) that can happen before the click lands, which is fine
    try { await page.click('#mistake-go', { timeout: 4000 }); } catch (e) { if (await page.isVisible('#mistake-go')) throw e; }
    await page.waitForSelector('#ov-result.show', { timeout: 15000 });
    const card = await page.textContent('#result-card');
    const y = await ev(() => MSMD.Save.data.yourMove);
    const got = (await ev(() => MSMD.Save.data.bananas)) - bananas0;
    expect(card.includes('Your Move!') && card.includes('Longest dance copied') && y.best === copied && y.plays === 1, `card/best: ${y.best} vs ${copied}`);
    expect(got === copied + (copied >= 5 ? 5 : 0) + 10, `bananas ${got} for ${copied} moves + new best`);
    await page.click('#ym-menu');
  });

  // ---------------------------------------------------------------- 1.1.0 upgrade
  const toTitle = () => ev(() => { document.querySelectorAll('.overlay.show').forEach((o) => o.classList.remove('show')); if (MSMD.game.mode !== 'menu') MSMD.game.quit(); MSMD.game.paused = false; MSMD.ui.show('title'); });
  // hold a controller button long enough for the slow test renderer to see it
  const padPress = async (i, check) => {
    await ev((i) => { window.__pad.buttons[i] = { pressed: true, value: 1 }; }, i);
    if (check) await page.waitForFunction(check, null, { timeout: 20000 });
    else await page.waitForTimeout(1200);
    await ev((i) => { window.__pad.buttons[i] = { pressed: false, value: 0 }; }, i);
    await page.waitForTimeout(900);
  };

  await step('1.1.0 Settings: Medium, sharpness, frame rate, maps ahead, controller, keys, report', async () => {
    await toTitle();
    await ev(() => MSMD.ui.show('settings'));
    const r = await ev(() => ({
      quality: [...document.querySelectorAll('.seg button[data-key="quality"]')].map((b) => b.dataset.val).join(','),
      scale: document.querySelectorAll('.seg button[data-key="renderScale"]').length,
      fps: document.querySelectorAll('.seg button[data-key="fpsCap"]').length,
      rows: ['#set-prepareMaps', '#set-gamepad', '#act-keys', '#act-report'].every((q) => document.querySelector(q)),
      crash: !!document.querySelector('#set-crashReports'),
    }));
    expect(r.quality === 'auto,low,medium,high,ultra' && r.scale === 3 && r.fps === 3 && r.rows, JSON.stringify(r));
    expect(!r.crash, 'crash-report switch hidden while no crash service is set up');
  });

  await step('1.1.0 Sharpness changes the drawing resolution', async () => {
    const before = await ev(() => MSMD.stage.renderer.getPixelRatio());
    await page.click('.seg button[data-key="renderScale"][data-val="0.7"]');
    const after = await ev(() => MSMD.stage.renderer.getPixelRatio());
    await page.click('.seg button[data-key="renderScale"][data-val="1"]');
    const back = await ev(() => MSMD.stage.renderer.getPixelRatio());
    expect(Math.abs(after - before * 0.7) < 0.01 && back === before, `${before} -> ${after} -> ${back}`);
  });

  await step('1.1.0 Report a problem lists recent errors', async () => {
    await ev(() => setTimeout(() => { throw new Error('acceptance test error'); }, 0));
    await page.waitForTimeout(300);
    await page.click('#act-report');
    await page.waitForSelector('#ov-report.show');
    const text = await page.textContent('#report-text');
    expect(text.includes('acceptance test error') && text.includes('Monkey See, Monkey Do 1.1'), text.slice(0, 200));
    await shot('31-report-a-problem');
    await page.click('#report-clear');
    expect((await page.textContent('#report-text')).includes('Recent errors: none'), 'cleared');
    await page.click('#report-close');
  });

  await step('1.1.0 Keyboard keys: pick your own, it plays, reset brings Q W E back', async () => {
    await page.click('#act-keys');
    await page.click('[data-keyfor="LA"]');
    await page.keyboard.press('j');
    expect(await ev(() => MSMD.Save.settings.keys && MSMD.Save.settings.keys.LA === 'j'), 'LA = J saved');
    await page.click('[data-keyfor="RA"]');
    await page.keyboard.press('j');
    expect((await page.textContent('#keys-card')).includes('already plays'), 'duplicate refused');
    await page.keyboard.press('Escape');
    await page.click('#keys-done');
    await toTitle();
    await page.click('#btn-free');
    await page.waitForFunction(() => MSMD.game.mode === 'free', null, { timeout: 30000 });
    const kbd = await page.textContent('#pad [data-move="LA"] kbd');
    const m0 = await ev(() => MSMD.game.run.moves);
    await page.keyboard.press('j');
    await page.waitForFunction((m0) => MSMD.game.run.moves > m0, m0, { timeout: 10000 });
    expect(kbd === 'J', 'pad shows J: ' + kbd);
    await ev(() => { MSMD.Save.setSetting('keys', null); MSMD.ui.relabelPad(); });
    expect((await page.textContent('#pad [data-move="LA"] kbd')) === 'Q', 'reset to Q');
  });

  await step('1.1.0 Game controller plays moves, shows its buttons, Start pauses, A resumes', async () => {
    const m0 = await ev(() => MSMD.game.run.moves);
    await padPress(4, `MSMD.game.run.moves > ${m0}`); // LB = Left Arm
    await padPress(7, `MSMD.game.run.moves > ${m0 + 1}`); // RT = Right Leg
    const glyphs = await ev(() => [...document.querySelectorAll('#pad kbd')].map((k) => k.textContent).join(' '));
    expect(glyphs === 'LB Y RB LT A RT', 'pad shows controller buttons: ' + glyphs);
    await shot('32-controller-glyphs');
    await padPress(9, 'MSMD.game.paused === true'); // Start
    await padPress(13, 'document.activeElement && document.activeElement.closest(".overlay.show")'); // D-pad focuses the pause card
    await padPress(0, 'MSMD.game.paused === false'); // A presses the focused button (Resume)
    await page.mouse.click(5, 5); // touch again: letters come back
    await page.waitForTimeout(300);
    expect((await page.textContent('#pad [data-move="LA"] kbd')) === 'Q', 'letters back after a tap');
    await toTitle();
  });

  await step('1.1.0 GPU reset: pauses with a calm card, then carries on', async () => {
    await page.click('#btn-free');
    await page.waitForFunction(() => MSMD.game.mode === 'free', null, { timeout: 30000 });
    await ev(() => { window.__lc = MSMD.stage.renderer.getContext().getExtension('WEBGL_lose_context'); window.__lc.loseContext(); });
    await page.waitForSelector('#ov-gpu.show', { timeout: 10000 });
    expect(await ev(() => MSMD.game.paused), 'paused');
    await shot('33-gpu-reset');
    await ev(() => window.__lc.restoreContext());
    await page.waitForSelector('#ov-gpu.show', { state: 'detached', timeout: 15000 }).catch(() => {});
    await page.waitForFunction(() => !document.getElementById('ov-gpu').classList.contains('show'), null, { timeout: 15000 });
    await page.waitForTimeout(1500);
    const calls = await ev(() => MSMD.stage.renderer.info.render.calls);
    expect(calls > 20, 'drawing again: ' + calls);
    await toTitle();
  });

  await step('1.1.0 The next map gets ready ahead (built and warmed before it is shown)', async () => {
    const r = await ev(async () => {
      const st = MSMD.stage;
      const target = ['beach', 'disco', 'moon'].find((id) => !st.prepared || !st.prepared[id]) || 'moon';
      const t0 = performance.now();
      await st.prepare(target);
      return { target, built: !!st.envs[target], hidden: st.envs[target].visible === false || st.envId === target, ms: Math.round(performance.now() - t0) };
    });
    expect(r.built && r.hidden, JSON.stringify(r));
  });

  await step('no errors in the console', async () => {
    const real = errors.filter((e) => !/favicon|net::ERR_INTERNET_DISCONNECTED|acceptance test error|WebGL context lost/.test(e));
    expect(real.length === 0, real.join(' | '));
  });

  console.log(`\n${passes} passed, ${failures} failed`);
  await browser.close();
  process.exit(failures ? 1 : 0);
})();
