// Build One, adaptive quality + upscaling cost: for each map, the time to draw a frame
// and how close it looks to High at 100%, for every way of making it cheaper. Then the
// time the upscaling passes themselves take on the same machine.
// Software renderer: compare rows with each other, not with a phone.
//   (cd dist/www && python3 -m http.server 8766 --bind 127.0.0.1) &
//   node build-one/lanes/adaptive.js [out.json]
const { chromium } = require('playwright');
const fs = require('fs');
const BASE = process.env.BASE || 'http://127.0.0.1:8766/';
(async () => {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const ctx = await browser.newContext({ viewport: { width: 390, height: 840 }, deviceScaleFactor: 2 });
  await ctx.addInitScript(() => { window.MSMD_NO_SW = true; });
  const page = await ctx.newPage();
  await page.goto(BASE);
  await page.waitForSelector('html[data-ready="1"]', { timeout: 60000 });
  const out = await page.evaluate(() => {
    window.requestAnimationFrame = () => 0;
    const { stage: st, monkey: m, app } = MSMD, R = st.renderer, gl = R.getContext(), px = new Uint8Array(4);
    const sync = (g) => g.readPixels(0, 0, 1, 1, g.RGBA, g.UNSIGNED_BYTE, px);
    const W = 780, H = 1680, cv = document.createElement('canvas');
    cv.width = W; cv.height = H;
    const c2 = cv.getContext('2d', { willReadFrequently: true });
    const best = (n, f, g) => { let b = Infinity; for (let i = 0; i < n; i++) { const t = performance.now(); f(); sync(g); b = Math.min(b, performance.now() - t); } return Math.round(b); };
    const rows = {};
    for (const map of ['jungle', 'beach', 'disco', 'moon']) {
      app.setLevel('high'); st.setEnvironment(map);
      const draw = R.render; R.render = () => {};
      m.stop(); for (let i = 0; i < 40; i++) { m.update(1000 + i * 0.05, 0.05, 0); st.update(1000 + i * 0.05, 0.05, 0, m); }
      R.render = draw;
      let ref = null;
      for (const [name, level, dpr] of [['High 100%', 'high', 2], ['High 85%', 'high', 1.7], ['High 70%', 'high', 1.4], ['Medium 100%', 'medium', 1.5], ['Medium 70%', 'medium', 1.05], ['Low 100%', 'low', 1]]) {
        app.setLevel(level); R.setPixelRatio(dpr); st.resize();
        R.render(st.scene, st.camera); sync(gl);
        const ms = best(3, () => R.render(st.scene, st.camera), gl);
        R.render(st.scene, st.camera);
        c2.imageSmoothingEnabled = true; c2.imageSmoothingQuality = 'low'; // bilinear, like the page
        c2.drawImage(R.domElement, 0, 0, W, H);
        const d = c2.getImageData(0, 0, W, H).data;
        let db = null;
        if (!ref) ref = d; else { let e = 0; for (let i = 0; i < d.length; i++) if (i % 4 !== 3) { const v = d[i] - ref[i]; e += v * v; } db = +(10 * Math.log10(65025 / (e / (W * H * 3)))).toFixed(2); }
        (rows[name] = rows[name] || {})[map] = { ms, psnr: db };
      }
    }
    for (const r of Object.values(rows)) r.average = { ms: Math.round(Object.values(r).reduce((a, v) => a + v.ms, 0) / 4), psnr: r.jungle.psnr == null ? null : +(['jungle', 'beach', 'disco', 'moon'].reduce((a, k) => a + r[k].psnr, 0) / 4).toFixed(2) };

    // ---- the upscaling passes alone, 546x1176 -> 780x1680 (weights don't change the time)
    const c = document.createElement('canvas'); c.width = W; c.height = H;
    const g = c.getContext('webgl2', { antialias: false });
    g.getExtension('EXT_color_buffer_float');
    const VS = '#version 300 es\nvoid main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(p*2.-1.,0,1);}';
    const prog = (fs) => { const p = g.createProgram(); for (const [t, s] of [[g.VERTEX_SHADER, VS], [g.FRAGMENT_SHADER, fs]]) { const o = g.createShader(t); g.shaderSource(o, s); g.compileShader(o); if (!g.getShaderParameter(o, g.COMPILE_STATUS)) throw new Error(g.getShaderInfoLog(o)); g.attachShader(p, o); } g.linkProgram(p); return p; };
    const tex = (w, h, f = g.RGBA16F, ty = g.HALF_FLOAT) => { const t = g.createTexture(); g.bindTexture(g.TEXTURE_2D, t); g.texImage2D(g.TEXTURE_2D, 0, f, w, h, 0, g.RGBA, ty, null); for (const k of [g.TEXTURE_MIN_FILTER, g.TEXTURE_MAG_FILTER]) g.texParameteri(g.TEXTURE_2D, k, g.LINEAR); for (const k of [g.TEXTURE_WRAP_S, g.TEXTURE_WRAP_T]) g.texParameteri(g.TEXTURE_2D, k, g.CLAMP_TO_EDGE); return t; };
    const fbo = (ts) => { const f = g.createFramebuffer(); g.bindFramebuffer(g.FRAMEBUFFER, f); ts.forEach((t, i) => g.framebufferTexture2D(g.FRAMEBUFFER, g.COLOR_ATTACHMENT0 + i, g.TEXTURE_2D, t, 0)); g.drawBuffers(ts.map((_, i) => g.COLOR_ATTACHMENT0 + i)); return f; };
    const conv = (I, O, last) => { // 3x3 convolution, I and O in groups of 4 channels
      let s = '#version 300 es\nprecision highp float;\n';
      for (let i = 0; i < I; i++) s += `uniform sampler2D t${i};`;
      for (let o = 0; o < O; o++) s += `layout(location=${o}) out vec4 o${o};`;
      s += `\nvoid main(){vec2 p=gl_FragCoord.xy/vec2(${W}.,${H}.);`;
      for (let o = 0; o < O; o++) s += `vec4 a${o}=vec4(.01);`;
      for (let i = 0; i < I; i++) for (let k = 0; k < 9; k++) { s += `{vec4 v=texture(t${i},p+vec2(${(k % 3) - 1}.,${Math.floor(k / 3) - 1}.)/vec2(${W}.,${H}.));`; for (let o = 0; o < O; o++) { const w = (j) => (Math.sin(j * 7.1 + i + k * 3 + o * 5) * 0.1).toFixed(4); s += `a${o}+=mat4(${[...Array(16).keys()].map(w).join(',')})*v;`; } s += '}'; }
      for (let o = 0; o < O; o++) s += last ? `o${o}=vec4(a${o}.rgb,1.);` : `o${o}=max(a${o},0.);`;
      return prog(s + '}');
    };
    const src = tex(546, 1176, g.RGBA8, g.UNSIGNED_BYTE);
    const net = (C, L) => { const n = C / 4, ps = []; let inp = [src]; for (let l = 0; l < L; l++) { const last = l === L - 1, outs = last ? [] : Array.from({ length: n }, () => tex(W, H)); ps.push({ p: conv(inp.length, last ? 1 : n, last), inp, f: last ? null : fbo(outs) }); inp = outs; } return ps; };
    const cubic = prog(`#version 300 es\nprecision highp float;uniform sampler2D t0;out vec4 o;vec4 w(float t){float a=-.75;return vec4(((a*(t+1.)-5.*a)*(t+1.)+8.*a)*(t+1.)-4.*a,((a+2.)*t-(a+3.))*t*t+1.,((a+2.)*(1.-t)-(a+3.))*(1.-t)*(1.-t)+1.,((a*(2.-t)-5.*a)*(2.-t)+8.*a)*(2.-t)-4.*a);}void main(){vec2 s=vec2(546.,1176.),p=gl_FragCoord.xy/vec2(${W}.,${H}.)*s-.5,f=fract(p);ivec2 b=ivec2(floor(p));vec4 x=w(f.x),y=w(f.y),c=vec4(0);for(int j=0;j<4;j++)for(int i=0;i<4;i++)c+=x[i]*y[j]*texelFetch(t0,clamp(b+ivec2(i-1,j-1),ivec2(0),ivec2(545,1175)),0);o=c;}`);
    const run = (ps) => { for (const { p, inp, f } of ps) { g.bindFramebuffer(g.FRAMEBUFFER, f); g.viewport(0, 0, W, H); g.useProgram(p); inp.forEach((t, i) => { g.activeTexture(g.TEXTURE0 + i); g.bindTexture(g.TEXTURE_2D, t); g.uniform1i(g.getUniformLocation(p, 't' + i), i); }); g.drawArrays(g.TRIANGLES, 0, 3); } g.bindFramebuffer(g.FRAMEBUFFER, null); };
    const passes = {};
    for (const [k, ps] of [['bicubic (conventional)', [{ p: cubic, inp: [src], f: null }]], ['neural 8ch x 3 layers', net(8, 3)], ['neural 16ch x 4 layers', net(16, 4)]]) { run(ps); sync(g); passes[k] = best(4, () => run(ps), g); }
    return { rows, passesMs: passes, glError: g.getError() };
  });
  await browser.close();
  const file = process.argv[2] || 'build-one/results/lane-adaptive.json';
  fs.writeFileSync(file, JSON.stringify({ when: new Date().toISOString(), renderer: 'SwiftShader (software)', size: '780x1680', ...out }, null, 1) + '\n');
  for (const [k, r] of Object.entries(out.rows)) console.log(k.padEnd(12), Object.entries(r).map(([m, v]) => `${m} ${v.ms} ms${v.psnr == null ? '' : ` ${v.psnr} dB`}`).join(' | '));
  console.log('upscaling passes alone (ms):', JSON.stringify(out.passesMs), 'gl error', out.glError);
})();
