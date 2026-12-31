// Build One: fail (exit 1) if the game is over any budget in budgets.json.
//   node build-one/check-budgets.js [inventory.json] [bench.json,bench.json,...] [installer.exe]
// Defaults: the newest inventory and benchmark on this machine. Times only mean
// something on the kind of machine the baseline was measured on (software renderer).
// Give three benchmark runs: the fastest of each time counts, because one busy moment
// on the machine moves a single run by up to 8% (the unchanged 1.1.0 did that too).
const fs = require('fs');
const path = require('path');
const here = (...p) => path.join(__dirname, ...p);
const [inv = here('results', 'inventory.json'), bench = here('..', 'tests', 'output', 'benchmark.json'), exe] = process.argv.slice(2);
const B = JSON.parse(fs.readFileSync(here('budgets.json')));
const i = JSON.parse(fs.readFileSync(inv)), runs = bench.split(',').map((f) => JSON.parse(fs.readFileSync(f)));
const fastest = (f) => Math.min(...runs.map(f));
const max = (f) => Math.max(...Object.values(i.scenes).map(f));
const models = (d) => fs.readdirSync(d, { withFileTypes: true }).reduce((n, e) => n + (e.isDirectory() ? models(path.join(d, e.name)) : /\.(onnx|tflite|safetensors|ckpt|weights|model)$/.test(e.name) ? fs.statSync(path.join(d, e.name)).size : 0), 0);
const actual = {
  webBuildBytes: i.web.totalBytes,
  installerBytes: exe ? fs.statSync(exe).size : null,
  textureBytesAllMaps: max((s) => s.textureBytes),
  geometryBytesAllMaps: max((s) => s.geometryBytes),
  jsHeapMBAllMaps: i.jsHeapMBAllMaps,
  coldStartMs: fastest((b) => b.coldStartMs),
  totalFrameDrawMs: fastest((b) => Object.values(b.stages).reduce((a, v) => a + v.drawMs, 0)),
  firstUsePreparedWorstMs: fastest((b) => b.firstUsePreparedWorstMs),
  neuralModelBytes: models(here('..', 'dist', 'www')),
  requestsOutsideTheGame: i.networkRequestsOutsideTheGame.length,
};
let over = 0;
for (const [k, v] of Object.entries(actual)) {
  const bad = v != null && v > B[k];
  if (bad) over++;
  console.log(`${v == null ? '-' : bad ? 'OVER' : 'ok'}`.padEnd(5), k.padEnd(26), String(v ?? 'not checked').padStart(12), 'of', B[k]);
}
console.log(over ? `\n${over} over budget: goes back to Ed.` : '\nWithin budget.');
process.exit(over ? 1 : 0);
