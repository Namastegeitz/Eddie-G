// Draws the app icon (a lit touch key under the blue "8.8.8." display) and
// renders every size the web app and the phone apps use.
//   node scripts/make_icons.mjs
// Writes assets/icons/*, and, once `npx cap add` has made them, the Android
// launcher icons + splash screens and the iOS app icon + splash.
import { createRequire } from 'node:module';
import { writeFileSync, readFileSync, existsSync, readdirSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { displaySVG } from '../js/segments.js';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const icons = join(root, 'assets/icons');
mkdirSync(icons, { recursive: true });
const BG = '#0f1013';

const defs = `<defs>
  <linearGradient id="bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#272b33"/><stop offset="1" stop-color="#0d0e11"/></linearGradient>
  <linearGradient id="cu" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#c46d31"/><stop offset="1" stop-color="#8b4219"/></linearGradient>
  <radialGradient id="hole" cx="50%" cy="40%" r="60%"><stop offset="0" stop-color="#050506"/><stop offset=".85" stop-color="#0b0c0f"/><stop offset="1" stop-color="#2a2d34"/></radialGradient>
  <radialGradient id="pad" cx="42%" cy="38%" r="70%"><stop offset="0" stop-color="#d98a4f"/><stop offset=".6" stop-color="#9c4a1c"/><stop offset="1" stop-color="#5e2a0d"/></radialGradient>
  <radialGradient id="glow" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#cdd7ff"/><stop offset=".45" stop-color="#5f7dff" stop-opacity=".85"/><stop offset="1" stop-color="#2c46ff" stop-opacity="0"/></radialGradient>
  <linearGradient id="steel" x1="0" x2="1"><stop offset="0" stop-color="#6d727c"/><stop offset=".35" stop-color="#f2f4f8"/><stop offset=".7" stop-color="#9aa0aa"/><stop offset="1" stop-color="#e4e7ec"/></linearGradient>
  <filter id="gl" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="2.5" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
</defs>`;

const led = displaySVG().replace(/ class="dg"/g, ' filter="url(#gl)"').replace(/ class="sg" data-id="\w+"/g, ' fill="#a9bbff"');
const spring = Array.from({ length: 6 }, (_, i) => `<ellipse cx="50" cy="${38 + i * 6.2}" rx="${25 - i * 0.4}" ry="8.5" fill="none" stroke="url(#steel)" stroke-width="2.6"/>`).join('');
const art = `
  <rect x="48" y="56" width="416" height="140" rx="20" fill="url(#cu)"/>
  <rect x="112" y="72" width="288" height="108" rx="12" fill="#05060a"/>
  <svg x="120" y="78" width="272" height="96" viewBox="0 0 236 104">${led}</svg>
  <g transform="translate(130.5 222.5) scale(2.51)">
    <circle cx="50" cy="50" r="47" fill="url(#hole)"/><circle cx="50" cy="56" r="33" fill="url(#pad)"/>
    <circle cx="50" cy="54" r="40" fill="url(#glow)"/>${spring}
  </g>`;

const svg = (rx, scale = 1, bg = true) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">${defs}
  ${bg ? `<rect width="512" height="512" rx="${rx}" fill="url(#bg)"/>` : ''}
  <g transform="translate(256 256) scale(${scale}) translate(-256 -256)">${art}</g></svg>`;

writeFileSync(join(icons, 'icon.svg'), svg(112));

const browser = await chromium.launch();
const page = await browser.newPage();
async function render(markup, w, h, file, bg = 'transparent') {
  await page.setViewportSize({ width: w, height: h });
  await page.setContent(`<html><body style="margin:0;background:${bg};width:${w}px;height:${h}px;display:grid;place-items:center;overflow:hidden">${markup}</body></html>`);
  await page.screenshot({ path: file, omitBackground: bg === 'transparent' });
}
const sized = (s, px) => s.replace('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">', `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="${px}" height="${px}">`);

await render(sized(svg(112), 192), 192, 192, join(icons, 'icon-192.png'));
await render(sized(svg(112), 512), 512, 512, join(icons, 'icon-512.png'));
await render(sized(svg(0, 0.78), 512), 512, 512, join(icons, 'maskable-512.png'), BG);
await render(sized(svg(0, 0.86), 180), 180, 180, join(icons, 'apple-touch-icon.png'), BG);
let made = 4;

// ---- Android (after `npx cap add android`)
const res = join(root, 'mobile/android/app/src/main/res');
if (existsSync(res)) {
  const dens = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 };
  for (const [d, k] of Object.entries(dens)) {
    const dir = join(res, 'mipmap-' + d);
    mkdirSync(dir, { recursive: true });
    await render(sized(svg(0, 0.86), 48 * k), 48 * k, 48 * k, join(dir, 'ic_launcher.png'), BG);
    await render(`<div style="width:${48 * k}px;height:${48 * k}px;border-radius:50%;overflow:hidden">${sized(svg(0, 0.8), 48 * k)}</div>`, 48 * k, 48 * k, join(dir, 'ic_launcher_round.png'));
    // adaptive icon: the art sits in the middle 66% of a 108dp square
    await render(sized(svg(0, 0.6, false), 108 * k), 108 * k, 108 * k, join(dir, 'ic_launcher_foreground.png'));
    made += 3;
  }
  const bgXml = join(res, 'values/ic_launcher_background.xml');
  if (existsSync(bgXml)) writeFileSync(bgXml, `<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">${BG}</color>\n</resources>\n`);
  // splash screens: keep each file's size, draw the icon in the middle
  for (const d of readdirSync(res).filter((n) => n.startsWith('drawable'))) {
    const f = join(res, d, 'splash.png');
    if (!existsSync(f)) continue;
    const b = readFileSync(f);
    const w = b.readUInt32BE(16), h = b.readUInt32BE(20);
    const px = Math.round(Math.min(w, h) * 0.42);
    await render(sized(svg(px > 200 ? 112 : 0), px), w, h, f, BG);
    made++;
  }
}

// ---- iOS (after `npx cap add ios`)
const xc = join(root, 'mobile/ios/App/App/Assets.xcassets');
if (existsSync(xc)) {
  await render(sized(svg(0, 0.86), 1024), 1024, 1024, join(xc, 'AppIcon.appiconset/AppIcon-512@2x.png'), BG);
  made++;
  for (const n of ['splash-2732x2732.png', 'splash-2732x2732-1.png', 'splash-2732x2732-2.png']) {
    const f = join(xc, 'Splash.imageset', n);
    if (!existsSync(f)) continue;
    await render(sized(svg(112), 900), 2732, 2732, f, BG);
    made++;
  }
}

await browser.close();
console.log(`icons: ${made} images written`);
