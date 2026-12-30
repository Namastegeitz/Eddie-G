#!/usr/bin/env node
// Neural-rendering pilot, gate 1 (read-only measurement): how long the web
// build takes to load in a phone-sized touch browser, and how many bytes it
// fetches. Serves the packaged build the way tools/web_artifact/smoke.js does
// (plus cache headers, so a second visit can use the browser cache), opens
// the page as a first-time visitor (no launch arguments), and records, from
// the moment the page was opened (performance.now()):
//   download_done_ms  the page's loader has every byte of the engine and game data
//   done_ms           Godot's startGame() resolved (window.__canopy.done)
//   home_ms           Home first reported itself (window.__canopy.home set)
//   home_play_ms      ... with the Play card laid out (play[0] > 0)
// and the bytes the server sent and the browser received over the wire.
// Runs: cold (empty browser profile), warm (same profile again), and, with
// --gpu-home, a warm run with --assume-gpu so Home builds the live 3D jungle
// as it does on a phone with a graphics chip.
// This is Chromium on SwiftShader (software WebGL): times are relative,
// not a phone's.
//   node tools/neural/load_time.js build/web_artifact OUT.json PROFILE_DIR [--gpu-home]
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const dir = path.resolve(process.argv[2] || 'build/web_artifact');
const out = process.argv[3];
const profile = process.argv[4];
const gpuHome = process.argv.includes('--gpu-home');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
let served = { bytes: 0, requests: 0, files: {} };

function serve() {
  return new Promise(resolve => {
    const srv = http.createServer((req, res) => {
      const [where, query] = req.url.split('?');
      const f = path.join(dir, decodeURIComponent(where));
      if (!f.startsWith(dir) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { res.writeHead(404); return res.end(); }
      const ext = path.extname(f);
      const headers = { 'Content-Type': TYPES[ext] || 'application/octet-stream' };
      // fingerprinted parts (?v=...) and scripts may be cached; the page is revalidated
      headers['Cache-Control'] = ext === '.html' ? 'no-cache' : 'public, max-age=86400';
      let body = fs.readFileSync(f);
      if (ext === '.html' && query === 'gpu') {
        body = Buffer.from(body.toString('utf8').replace('"args":[]', '"args":' + JSON.stringify(['--', '--assume-gpu'])));
      }
      headers['Content-Length'] = body.length;
      res.writeHead(200, headers);
      res.end(body);
      served.bytes += body.length;
      served.requests += 1;
      served.files[path.basename(f)] = (served.files[path.basename(f)] || 0) + body.length;
    });
    srv.listen(0, '127.0.0.1', () => resolve(srv));
  });
}

// Records when the page's loader object changes, without touching the page:
// window.__canopy is wrapped as the page creates it.
const MARKS = () => {
  window.__marks = {};
  let c;
  const mark = (k, v) => { if (window.__marks[k] === undefined) { window.__marks[k] = performance.now(); if (v !== undefined) window.__marks[k + '_value'] = v; } };
  Object.defineProperty(window, '__canopy', {
    configurable: true,
    get() { return c; },
    set(v) {
      mark('loader');
      const store = {};
      for (const k of ['done', 'home', 'game', 'lastProgress']) {
        store[k] = v[k];
        Object.defineProperty(v, k, {
          configurable: true, enumerable: true,
          get() { return store[k]; },
          set(x) {
            store[k] = x;
            if (k === 'lastProgress' && v.got && v.got() >= v.total) mark('download_done');
            if (k === 'done' && x) mark('done');
            if (k === 'home' && x) {
              mark('home', x);
              try { if (JSON.parse(x).play[0] > 0) mark('home_play', x); } catch (e) {}
            }
            if (k === 'game' && x) mark('game');
          },
        });
      }
      c = v;
    },
  });
};

async function run(name, query) {
  served = { bytes: 0, requests: 0, files: {} };
  const ctx = await chromium.launchPersistentContext(profile, {
    args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
    viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, deviceScaleFactor: 3,
  });
  const page = ctx.pages()[0] || await ctx.newPage();
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  await page.addInitScript(MARKS);
  const cdp = await ctx.newCDPSession(page);
  await cdp.send('Network.enable');
  await cdp.send('Performance.enable');
  const net = { wire: 0, from_cache: 0, requests: 0 };
  cdp.on('Network.responseReceived', e => { net.requests++; if (e.response.fromDiskCache || e.response.fromMemoryCache) net.from_cache++; });
  cdp.on('Network.loadingFinished', e => { net.wire += e.encodedDataLength; });
  const t0 = Date.now();
  await page.goto(`${url}/canopy-crossing.html${query}`);
  let ok = true;
  try {
    await page.waitForFunction(() => window.__marks && window.__marks.home_play !== undefined, null, { timeout: 420000, polling: 250 });
  } catch (e) { ok = false; }
  const marks = await page.evaluate(() => window.__marks);
  const canvas = await page.evaluate(() => { const c = document.getElementById('canvas'); return c ? [c.width, c.height] : null; });
  const metrics = (await cdp.send('Performance.getMetrics')).metrics.filter(m => /JSHeap|Nodes|Documents/.test(m.name));
  const r = {
    run: name, ok, wall_ms: Date.now() - t0, marks, canvas, served_bytes: served.bytes, served_requests: served.requests,
    served_files: served.files, wire_bytes: net.wire, responses: net.requests, from_browser_cache: net.from_cache, metrics, errors,
  };
  const f = k => (marks[k] === undefined ? 'n/a' : (marks[k] / 1000).toFixed(1) + ' s');
  console.log(`${name}: download ${f('download_done')}, engine started ${f('done')}, Home ${f('home')}, Play card ${f('home_play')}; ` +
    `server sent ${(served.bytes / 1e6).toFixed(2)} MB in ${served.requests} requests, wire ${(net.wire / 1e6).toFixed(2)} MB, ` +
    `${net.from_cache} of ${net.requests} responses from the browser cache` + (ok ? '' : ' (TIMED OUT)'));
  if (marks.home_value) console.log(`  Home: ${marks.home_value}`);
  await ctx.close();
  return r;
}

let url;
(async () => {
  const srv = await serve();
  url = `http://127.0.0.1:${srv.address().port}`;
  fs.rmSync(profile, { recursive: true, force: true });
  const results = { renderer: 'Chromium (Playwright) + SwiftShader software WebGL; relative times only', runs: [] };
  // what the test browser's WebGL offers (compressed texture formats decide what Basis turns into)
  {
    const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
    const p = await b.newPage();
    results.webgl = await p.evaluate(() => {
      const gl = document.createElement('canvas').getContext('webgl2');
      if (!gl) return null;
      const dbg = gl.getExtension('WEBGL_debug_renderer_info');
      return {
        renderer: dbg ? gl.getParameter(dbg.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
        compressed: gl.getSupportedExtensions().filter(e => /compressed|compression/i.test(e)),
        max_texture: gl.getParameter(gl.MAX_TEXTURE_SIZE),
      };
    });
    await b.close();
    console.log('WebGL2:', JSON.stringify(results.webgl));
  }
  results.runs.push(await run('cold', ''));
  results.runs.push(await run('warm', ''));
  if (gpuHome) results.runs.push(await run('warm, --assume-gpu (live 3D jungle Home)', '?gpu'));
  srv.close();
  if (out) fs.writeFileSync(out, JSON.stringify(results, null, 2));
})();
