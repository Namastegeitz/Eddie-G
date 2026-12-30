// Store screenshots from the built app (apps/web/dist served locally), at the sizes each store asks for.
//   (cd apps/web/dist && python3 -m http.server 8766) & node store-launch/make_store_assets.cjs
const { chromium } = require("playwright");
const path = require("path");
const fs = require("fs");
const BASE = process.env.BASE || "http://127.0.0.1:8766/";
const OUT = path.join(__dirname, "screenshots");
const SETS = [
  { dir: "apple-iphone-6.9in", w: 430, h: 932, scale: 3, mobile: true },   // 1290 x 2796
  { dir: "apple-ipad-13in", w: 1032, h: 1376, scale: 2, mobile: true },    // 2064 x 2752
  { dir: "google-phone", w: 360, h: 640, scale: 3, mobile: true },         // 1080 x 1920
];
const SHOTS = [
  ["01-home", ""],
  ["02-studio", "studio"],
  ["03-simulator", "learn/simulator"],
  ["04-style-detail", "styles/S03"],
  ["05-console", "play?style=S05"],
  ["06-show", "shows/genesis"],
  ["07-chamber", "chamber"],
];
(async () => {
  const b = await chromium.launch();
  for (const s of SETS) {
    fs.mkdirSync(path.join(OUT, s.dir), { recursive: true });
    // reduced motion holds the simulator still at a wave crest, so the screenshot shows the pattern fully formed
    const ctx = await b.newContext({ viewport: { width: s.w, height: s.h }, deviceScaleFactor: s.scale, isMobile: s.mobile, hasTouch: true, reducedMotion: "reduce" });
    const p = await ctx.newPage();
    await p.goto(BASE);
    await p.evaluate(() => localStorage.setItem("clc-safety-notice-v1", "yes"));
    for (const [name, route] of SHOTS) {
      await p.goto(BASE + "#/" + route);
      await p.reload();
      await p.waitForTimeout(route.startsWith("play") ? 3500 : route.includes("simulator") ? 3000 : 1200);
      if (route === "chamber") {
        // the simulated chamber with the LED ring in Pattern-sync (no hardware needed)
        await p.click("button:has-text(\"Simulated chamber\")");
        await p.waitForSelector("text=Its own limits");
        await p.click(".chips >> text=Pattern-sync");
        await p.click("text=Show on the ring");
        await p.waitForTimeout(2500);
        await p.evaluate(() => { document.querySelector("section[aria-label=Lights]")?.scrollIntoView({ block: "start" }); scrollBy(0, -72); });
        await p.waitForTimeout(300);
      }
      const file = path.join(OUT, s.dir, `${name}.jpg`);
      await p.screenshot({ path: file, type: "jpeg", quality: 86 });
      console.log(file);
    }
    await ctx.close();
  }
  await b.close();
})();
