/* Compile every Deep Field shader in headless Chromium and print all errors. */
import { chromium } from 'playwright';
const browser = await chromium.launch({ executablePath: process.env.PW_CHROMIUM, args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const page = await browser.newPage();
page.on('pageerror', (e) => console.log(`pageerror: ${e.message}`));
await page.goto('http://127.0.0.1:5179/tools/preview/deepfield.html?preset=off');
const out = await page.evaluate(async () => {
  const S = await import('/src/scene/deepfield/shaders.js');
  const gl = document.createElement('canvas').getContext('webgl2');
  const res = [];
  for (const [k, src] of Object.entries(S)) {
    if (typeof src !== 'string') continue;
    const sh = gl.createShader(k.startsWith('VS') ? gl.VERTEX_SHADER : gl.FRAGMENT_SHADER);
    gl.shaderSource(sh, src); gl.compileShader(sh);
    if (!gl.getShaderParameter(sh, gl.COMPILE_STATUS)) res.push(`${k}: ${gl.getShaderInfoLog(sh)}`);
  }
  return res.length ? res.join('\n') : 'all shaders compile';
});
console.log(out);
await browser.close();
