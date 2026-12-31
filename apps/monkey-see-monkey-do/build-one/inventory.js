// Build One, step 2: what the game is made of, as numbers. Counts and sizes only
// (no timings), so results are the same on any machine. Timings: tests/benchmark.js.
//   (cd dist/www && python3 -m http.server 8766 --bind 127.0.0.1) &
//   node build-one/inventory.js [out.json]        default build-one/results/inventory.json
// GPU sizes are worked out from each texture's and buffer's dimensions, not read
// from the driver: RGBA8 = 4 bytes a pixel, plus one third for mipmaps.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const BASE = process.env.BASE || 'http://127.0.0.1:8766/';
const ROOT = path.join(__dirname, '..');
const OUT = process.argv[2] || path.join(__dirname, 'results', 'inventory.json');
const walk = (d) => fs.readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(path.join(d, e.name)) : [path.join(d, e.name)]));

function filesByClass(dir) {
  const cls = (f) => (/\.js$/.test(f) ? 'code' : /\.css$/.test(f) ? 'css' : /\.html$/.test(f) ? 'html' : /\.(woff2?|ttf)$/.test(f) ? 'fonts' : /\.(png|svg|ico|webp|jpe?g)$/.test(f) ? 'images (icons)' : /\.(mp3|ogg|wav|m4a)$/.test(f) ? 'audio files' : /\.(glb|gltf|obj|bin)$/.test(f) ? 'model files' : /\.(ktx2?|basis|dds)$/.test(f) ? 'texture files' : 'other');
  const out = { 'code': 0, 'audio files': 0, 'model files': 0, 'texture files': 0 };
  let total = 0, gz = 0;
  for (const f of walk(dir)) {
    const b = fs.readFileSync(f);
    out[cls(f)] = (out[cls(f)] || 0) + b.length;
    total += b.length;
    gz += zlib.gzipSync(b, { level: 9 }).length;
  }
  return { bytes: out, totalBytes: total, totalGzipBytes: gz };
}

(async () => {
  const res = { when: new Date().toISOString(), web: filesByClass(path.join(ROOT, 'dist', 'www')) };
  const appJs = fs.readFileSync(path.join(ROOT, 'dist/www/app.js'));
  res.web.appJs = { bytes: appJs.length, gzip: zlib.gzipSync(appJs, { level: 9 }).length, threeVendorBytes: fs.statSync(path.join(ROOT, 'js/vendor/three.module.min.js')).size };
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--enable-precise-memory-info'] });
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1 });
  await ctx.addInitScript(() => { window.MSMD_NO_SW = true; try { localStorage.clear(); } catch (e) { /* fresh */ } });
  const page = await ctx.newPage();
  const requests = [];
  page.on('request', (r) => { if (!/^(data|blob):/.test(r.url())) requests.push(r.url()); });
  await page.goto(BASE);
  await page.waitForSelector('html[data-ready="1"]', { timeout: 120000 });
  res.scenes = await page.evaluate(() => {
    const st = MSMD.stage;
    const { THREE } = MSMD.app;
    const measure = () => {
      const texs = new Map(), geos = new Map();
      let instanceBytes = 0;
      st.scene.traverse((o) => {
        if (o.geometry) geos.set(o.geometry.uuid, o.geometry);
        if (o.isInstancedMesh) instanceBytes += o.instanceMatrix.array.byteLength + (o.instanceColor ? o.instanceColor.array.byteLength : 0);
        for (const m of o.material ? (Array.isArray(o.material) ? o.material : [o.material]) : []) for (const k of Object.keys(m)) if (m[k] && m[k].isTexture) texs.set(m[k].uuid, m[k]);
      });
      if (st.scene.background && st.scene.background.isTexture) texs.set(st.scene.background.uuid, st.scene.background);
      let texBytes = 0;
      const sizes = {};
      for (const t of texs.values()) {
        const i = t.image || {};
        const w = i.width || 0, h = i.height || 0;
        const mip = t.generateMipmaps && t.minFilter !== THREE.LinearFilter && t.minFilter !== THREE.NearestFilter;
        texBytes += w * h * 4 * (mip ? 4 / 3 : 1);
        sizes[`${w}x${h}`] = (sizes[`${w}x${h}`] || 0) + 1;
      }
      const attr = {};
      let geoBytes = 0;
      for (const g of geos.values()) {
        for (const [k, a] of Object.entries(g.attributes)) { attr[k] = (attr[k] || 0) + a.array.byteLength; geoBytes += a.array.byteLength; }
        if (g.index) { attr.index = (attr.index || 0) + g.index.array.byteLength; geoBytes += g.index.array.byteLength; }
      }
      return { textures: texs.size, textureBytes: Math.round(texBytes), textureSizes: sizes, geometries: geos.size, geometryBytes: geoBytes, geometryByAttribute: attr, instanceBytes };
    };
    const out = {};
    MSMD.app.setLevel('high');
    for (const id of ['jungle', 'beach', 'disco', 'moon']) {
      st.setEnvironment(id);
      st.renderer.render(st.scene, st.camera);
      out[id] = measure(); // the scene holds every map built so far
      out[id].rendererTextures = st.renderer.info.memory.textures;
      out[id].rendererGeometries = st.renderer.info.memory.geometries;
    }
    return out;
  });
  res.audio = { files: 0, note: 'every sound and song is synthesised with Web Audio (js/audio.js); no samples to compress' };
  res.jsHeapMBAllMaps = await page.evaluate(() => +(performance.memory.usedJSHeapSize / 1048576).toFixed(1));
  res.networkRequestsOutsideTheGame = requests.filter((u) => !u.startsWith(BASE));
  await browser.close();
  fs.mkdirSync(path.dirname(OUT), { recursive: true });
  fs.writeFileSync(OUT, JSON.stringify(res, null, 2) + '\n');
  const mb = (b) => (b / 1048576).toFixed(2) + ' MB';
  console.log('web build', mb(res.web.totalBytes), 'gzip', mb(res.web.totalGzipBytes), JSON.stringify(res.web.bytes));
  for (const [k, v] of Object.entries(res.scenes)) console.log(k.padEnd(7), 'textures', v.textures, mb(v.textureBytes), JSON.stringify(v.textureSizes), '· geometry', v.geometries, mb(v.geometryBytes), '· instances', mb(v.instanceBytes));
  console.log('JS heap, all maps built:', res.jsHeapMBAllMaps, 'MB · outside requests:', res.networkRequestsOutsideTheGame.length);
})();
