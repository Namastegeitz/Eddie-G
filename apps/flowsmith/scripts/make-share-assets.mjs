// Makes the share assets: a QR code for the public link and a 1200x630 link-preview card
// (also used as the Claude artifact's thumbnail). Run: node scripts/make-share-assets.mjs
import { createRequire } from "node:module";
import { execSync } from "node:child_process";
import { writeFileSync } from "node:fs";
import QRCode from "qrcode";

export const PUBLIC_URL = "https://namastegeitz.github.io/Eddie-G/flowsmith/";
const dir = new URL("../assets/share/", import.meta.url);

const qr = await QRCode.toString(PUBLIC_URL, { type: "svg", margin: 1, errorCorrectionLevel: "M", color: { dark: "#1a1a1c", light: "#ffffff" } });
writeFileSync(new URL("qr.svg", dir), qr);

const pads = [["TR-808", "#d2382b", "#fff"], ["Boom bap", "#d2382b", "#fff"], ["Dreamy", "#e9782a", "#1a1a1c"], ["Nostalgic", "#e9782a", "#1a1a1c"],
  ["TR-505", "#efbf35", "#1a1a1c"], ["Rhodes", "#efbf35", "#1a1a1c"], ["Juno pad", "#efbf35", "#1a1a1c"], ["Log drum", "#efbf35", "#1a1a1c"],
  ["90 BPM", "#e6dcc6", "#1a1a1c"], ["F minor", "#e6dcc6", "#1a1a1c"], ["Breathy", "#e6dcc6", "#1a1a1c"], ["Vinyl", "#e6dcc6", "#1a1a1c"]];
const on = new Set([0, 1, 2, 3, 4, 5, 8, 9]);
const html = `<!DOCTYPE html><html><head><meta charset="utf-8">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Archivo:wdth,wght@100..125,600..900&family=Inter:wght@400;600;700&display=block">
<style>
*{box-sizing:border-box}body{margin:0;width:1200px;height:630px;background:#efe9de;font-family:Inter,system-ui,sans-serif;color:#1a1a1c;overflow:hidden}
.wrap{display:grid;grid-template-columns:560px 1fr;height:100%;}
.left{padding:64px 0 56px 72px;display:flex;flex-direction:column}
.logo{display:flex;gap:7px;margin-bottom:26px}.logo i{width:20px;height:44px;border-radius:6px;display:block}
h1{font:800 70px/0.95 Archivo,system-ui;font-stretch:100%;margin:0 0 22px;letter-spacing:.005em}
p{font-size:29px;line-height:1.3;margin:0;max-width:470px}
.foot{margin-top:auto;font-size:21px;color:#5f5a52}
.right{background:#1c1c20;padding:58px 56px;display:flex;flex-direction:column;gap:22px;border-radius:36px 0 0 36px}
.ask{background:#fffdf8;border-radius:16px;padding:20px 22px;font-size:25px;color:#1a1a1c}
.ask b{display:block;font:700 15px/1 Inter;color:#5f5a52;margin-bottom:8px}
.grid{display:grid;grid-template-columns:repeat(4,1fr);gap:12px}
.pad{position:relative;height:74px;border-radius:12px;display:grid;place-items:center;font:700 19px/1.1 Inter;padding-top:10px;opacity:.38}
.pad.on{opacity:1;box-shadow:0 0 0 3px #fff inset}
.pad::before{content:"";position:absolute;top:10px;left:50%;width:22px;height:5px;margin-left:-11px;border-radius:3px;background:#0003}
.pad.on::before{background:#ff3b2f;box-shadow:0 0 8px #ff3b2f}
.out{color:#efebe3;font-size:19px;line-height:1.45;border-top:1px solid #36363d;padding-top:16px}
</style></head><body><div class="wrap">
<div class="left"><div class="logo"><i style="background:#d2382b"></i><i style="background:#e9782a"></i><i style="background:#efbf35"></i><i style="background:#e6dcc6"></i></div>
<h1>FLOWSMITH</h1><p>Type a few words. Tap the pads. Claude writes your Google Flow Music prompt.</p>
<div class="foot">Free · works on phones and computers</div></div>
<div class="right"><div class="ask"><b>What should it sound like?</b>rainy night boom bap, 808s, dreamy keys</div>
<div class="grid">${pads.map(([l, bg, fg], i) => `<div class="pad${on.has(i) ? " on" : ""}" style="background:${bg};color:${fg}">${l}</div>`).join("")}</div>
<div class="out">1990s boom bap with a dreamy, nostalgic late-night mood. Featuring TR-808 drums, a TR-505 groove and warm Rhodes chords. 90 BPM, in F minor…</div></div>
</div></body></html>`;

const require = createRequire(execSync("npm root -g").toString().trim() + "/");
const { chromium } = require("playwright");
const browser = await chromium.launch();
const page = await browser.newPage({ viewport: { width: 1200, height: 630 }, deviceScaleFactor: 1 });
await page.setContent(html, { waitUntil: "networkidle" }).catch(() => page.setContent(html));
await page.evaluate(() => document.fonts.ready);
await page.screenshot({ path: new URL("card.png", dir).pathname, type: "png" });
await browser.close();
console.log("wrote assets/share/qr.svg and assets/share/card.png for", PUBLIC_URL);
