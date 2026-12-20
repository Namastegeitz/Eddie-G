// Browser smoke test: drives the real app in Chromium.
// Run A: standalone (IndexedDB, offline builder). Run B: inside a simulated Claude artifact
// (mock claude.use: sample, db, user), so the Claude + synced-folder paths are exercised.
// Usage: node tests/smoke.mjs   (writes screenshots to tests/out/)
import { createRequire } from "node:module";
import { execSync, spawn } from "node:child_process";
import { mkdirSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const require = createRequire(execSync("npm root -g").toString().trim() + "/");
const { chromium } = require("playwright");
const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const OUT = join(root, "tests", "out");
mkdirSync(OUT, { recursive: true });
const PORT = 8765;
const server = spawn("python3", ["-m", "http.server", String(PORT), "--bind", "127.0.0.1"], { cwd: root, stdio: "ignore" });
await new Promise((r) => setTimeout(r, 700));
const BASE = `http://127.0.0.1:${PORT}/index.html`;

let pass = 0, fail = 0;
const ok = (c, name) => { if (c) { pass++; } else { fail++; console.log("  FAIL", name); } };

const browser = await chromium.launch();
const errors = [];
function watch(page, tag) {
  page.on("pageerror", (e) => errors.push(`${tag} pageerror: ${e.message}`));
  page.on("console", (m) => { if (m.type() === "error" && !/fonts\.(googleapis|gstatic)|Failed to load resource/.test(m.text())) errors.push(`${tag} console: ${m.text()}`); });
}
async function noSideScroll(page, label) {
  const w = await page.evaluate(() => [document.documentElement.scrollWidth, window.innerWidth]);
  ok(w[0] <= w[1] + 1, `${label}: no sideways scroll (${w[0]} > ${w[1]})`);
}

// ---------------- Run A: standalone ----------------
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, permissions: ["clipboard-read", "clipboard-write"] });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await ctx.newPage(); watch(page, "A");
  await page.goto(BASE + "#studio");
  await page.waitForSelector(".pad", { timeout: 10000 });
  ok(await page.locator(".pad").count() > 10, "pads render");
  await page.fill("#ask", "dark boom bap 90 bpm in F minor with 808 drums, rainy night");
  await page.waitForTimeout(250);
  ok(/90 BPM/.test(await page.textContent("#found")), "live 'Will set' hint shows BPM");
  await page.press("#ask", "Enter");
  await page.waitForSelector("#readout textarea");
  const prompt = await page.inputValue("#readout textarea");
  ok(/90 BPM/.test(prompt) && /F minor/.test(prompt), "offline build includes BPM and key");
  // Copy prompt copies exactly what is in the prompt box, nothing more (also after editing it)
  const clip = () => page.evaluate(() => navigator.clipboard.readText());
  await page.click('button:has-text("Copy prompt")');
  ok((await clip()) === prompt.trim(), "Copy prompt copies exactly the prompt box");
  const edited = "Modern trap: booming 808 bass, rapid triplet hi-hat rolls. About 2 minutes long.";
  await page.fill("#readout textarea", edited + "  \n\n");
  await page.click('button:has-text("Copy prompt")');
  ok((await clip()) === edited, "after editing, Copy prompt copies the edited text only");
  await page.click('summary:has-text("Lyrics, layout and notes")');
  await page.click('.seg button:has-text("My lyrics")');
  await page.fill('textarea:near(:text("Your lyrics"))', "Verse 1:\nrain on the window\n\nChorus\nlast train home");
  await page.waitForTimeout(150);
  const shownPrompt = (await page.inputValue('textarea[aria-label="Flow Music prompt"]')).trim();
  await page.click('button:has-text("Copy prompt")');
  const copiedPrompt = await clip();
  ok(copiedPrompt === shownPrompt && !/lyrics:|\[verse/i.test(copiedPrompt), "with lyrics present, Copy prompt still copies only the prompt");
  await page.click('button:has-text("Copy lyrics")');
  const copiedLyrics = await clip();
  ok(/^Lyrics:\n\[Verse 1\]\nrain on the window/.test(copiedLyrics) && !copiedLyrics.includes(shownPrompt.slice(0, 20)), "Copy lyrics copies only the lyrics");
  await page.click('.seg button:has-text("Theme")');
  await page.click('summary:has-text("Lyrics, layout and notes")');
  ok(await page.locator(".tag").count() >= 1, "tray shows picked buttons");
  ok(await page.locator(".grade").count() === 1, "score card shows");
  // tap a mood pad and see the readout rebuild
  await page.click('.cat:has-text("Mood")');
  const firstMood = page.locator(".pad").first();
  const moodLabel = (await firstMood.textContent()).trim();
  await firstMood.click();
  ok((await page.locator(".tag").allTextContents()).some((t) => t.includes(moodLabel)), "pad adds to tray");
  await page.fill("#readout input.title", "Rain Train");
  await page.click('button:has-text("Save as new song")');
  await page.waitForTimeout(500);
  ok(await page.locator('button:has-text("Save as v2")').count() === 1, "after saving, Studio offers v2");
  await page.screenshot({ path: join(OUT, "a-studio.png") });
  // second version from the Studio
  await page.click('.cat:has-text("Keys & piano")');
  await page.locator(".pad").first().click();
  await page.click('button:has-text("Save as v2")');
  await page.waitForTimeout(400);
  // Songs
  await page.goto(BASE + "#songs");
  await page.waitForSelector(".folder");
  ok((await page.textContent(".folder")).includes("Rain Train"), "song folder listed");
  await page.click(".folder");
  await page.waitForSelector(".vbtn");
  ok(await page.locator(".vbtn").count() === 2, "two versions in the folder");
  await page.click('.detail button:has-text("Copy prompt")');
  ok((await page.evaluate(() => navigator.clipboard.readText())) === (await page.textContent(".detail .prompttext")).trim(), "song folder Copy prompt copies only that version's prompt");
  await page.selectOption('select[aria-label="Compare with"]', "1");
  await page.waitForTimeout(200);
  ok(await page.locator(".diff").count() === 1, "compare view shows a diff");
  await page.selectOption('select[aria-label="Compare with"]', "");
  // change it instantly
  await page.click('.chipbtn:has-text("BPM +5")');
  await page.click('button:has-text("instantly")');
  await page.waitForTimeout(500);
  ok(await page.locator(".vbtn").count() === 3, "quick tweak made v3");
  ok(/95 BPM/.test(await page.textContent(".prompttext")), "v3 has 95 BPM");
  // rate
  await page.locator('.stars button').nth(3).click();
  await page.fill('textarea[placeholder^="What did Flow"]', "Drums were great, intro too long");
  await page.click('button:has-text("Save rating")');
  await page.waitForTimeout(300);
  // history check
  await page.click('summary:has-text("Folder tools")');
  await page.click('button:has-text("Check history")');
  await page.waitForSelector(".dlgbox");
  ok((await page.textContent(".dlgbox")).includes("History intact"), "hash chain verifies");
  await page.keyboard.press("Escape");
  // next column templates
  await page.click('button:has-text("Use templates")');
  await page.waitForTimeout(400);
  ok(await page.locator(".nitem").count() >= 3, "template next steps added");
  await page.locator('.nitem button:has-text("Start this song")').first().click();
  await page.waitForTimeout(500);
  ok(await page.locator(".folder").count() === 2, "next song created a second folder");
  await page.screenshot({ path: join(OUT, "a-songs.png") });
  // library, learn, setup
  await page.goto(BASE + "#library");
  await page.waitForSelector(".lcard");
  ok(await page.locator(".lcard").count() > 10, "library snippets render");
  await page.click('.cat:has-text("Beats")');
  await page.waitForTimeout(150);
  ok(await page.locator(".steps").count() > 3 || (await page.textContent("#libbody")).includes("No beats"), "beat grids render");
  // beat grids play: every lane of every pattern makes sound (offline render), then live play/stop
  const audio = await page.evaluate(async () => {
    const m = await import("./assets/js/drums.js");
    const pats = window.__flowsmith.S.beats.patterns;
    const rms = (buf) => { const d = buf.getChannelData(0); let s = 0, peak = 0, bad = false; for (const x of d) { s += x * x; const a = Math.abs(x); if (a > peak) peak = a; if (!Number.isFinite(x)) bad = true; } return { rms: Math.sqrt(s / d.length), peak, bad }; };
    const out = { patterns: 0, lanes: 0, silent: [], loud: [], broken: [] };
    for (const p of pats) {
      out.patterns++;
      const mix = rms(await m.renderPattern(p, undefined, { sampleRate: 44100 }));
      if (mix.bad) out.broken.push(p.id);
      if (mix.peak > 1.0) out.loud.push(`${p.id} peak ${mix.peak.toFixed(2)}`);
      for (const l of p.lanes) { out.lanes++; const r = rms(await m.renderPattern(p, undefined, { only: l.inst, sampleRate: 44100 })); const top = Math.max(...[...l.hits].map(m.velocity)); if (r.rms < 0.003 * top || r.peak < 0.15 * top) out.silent.push(`${p.id}/${l.inst} rms ${r.rms.toFixed(4)} peak ${r.peak.toFixed(2)}`); }
    }
    return out;
  });
  ok(audio.patterns === 30 && audio.lanes > 90, `rendered ${audio.patterns} patterns, ${audio.lanes} lanes`);
  ok(!audio.silent.length, "every drum lane makes sound: " + audio.silent.join(", "));
  ok(!audio.loud.length && !audio.broken.length, "no clipping or broken samples: " + [...audio.loud, ...audio.broken].join(", "));
  const firstPlay = page.locator("[data-play]").first();
  await firstPlay.click();
  await page.waitForTimeout(700);
  ok((await firstPlay.getAttribute("aria-pressed")) === "true" && (await firstPlay.textContent()).includes("Stop"), "Play turns into Stop");
  ok(await page.evaluate(() => window.__flowsmith.player.ctx.state === "running"), "audio clock running");
  const s1 = await page.evaluate(() => document.querySelector(".steps i.now")?.dataset.s);
  await page.waitForTimeout(450);
  const s2 = await page.evaluate(() => document.querySelector(".steps i.now")?.dataset.s);
  ok(s1 !== undefined && s2 !== undefined && s1 !== s2, `playhead moves (${s1} -> ${s2})`);
  const firstLane = page.locator('[data-beat] .lanebtn').first();
  await firstLane.click();
  ok((await firstLane.getAttribute("aria-pressed")) === "true", "tapping a drum name mutes it");
  await firstLane.click();
  await page.locator("[data-play]").nth(1).click();
  await page.waitForTimeout(300);
  ok((await firstPlay.getAttribute("aria-pressed")) === "false" && (await page.locator('[data-play][aria-pressed="true"]').count()) === 1, "only one beat plays at a time");
  await page.screenshot({ path: join(OUT, "a-library-beats.png") });
  await page.locator('[data-play][aria-pressed="true"]').click();
  await page.waitForTimeout(150);
  ok(await page.locator(".steps i.now").count() === 0 && await page.evaluate(() => window.__flowsmith.player.playingId === null), "Stop stops and clears the playhead");
  await page.locator("[data-play]").first().click();
  await page.click('.cat:has-text("Recipes")');
  await page.waitForTimeout(150);
  ok(await page.evaluate(() => window.__flowsmith.player.playingId === null), "leaving the Beats tab stops the sound");
  await page.goto(BASE + "#learn");
  await page.waitForSelector(".article h2");
  ok((await page.textContent(".article h2")).length > 3, "learn article renders");
  await page.goto(BASE + "#setup");
  await page.waitForSelector('h2:has-text("Claude connection")');
  ok((await page.textContent("#aiBadge")).includes("copy & paste"), "standalone without key uses copy & paste");
  // sharing
  ok(await page.locator('meta[property="og:image"][content$="/flowsmith/assets/share/card.png"]').count() === 1, "link-preview image tag present");
  ok((await page.textContent(".setup")).includes("namastegeitz.github.io/Eddie-G/flowsmith"), "Setup shows the public link");
  await page.click("#shareBtn");
  await page.waitForSelector(".dlgbox .share");
  ok((await page.textContent(".dlgbox")).includes("https://namastegeitz.github.io/Eddie-G/flowsmith/"), "Share opens with the public link");
  ok(await page.evaluate(() => { const i = document.querySelector(".dlgbox img.qr"); return i && i.complete && i.naturalWidth > 0; }), "QR code loads");
  await page.click('.dlgbox button:has-text("Copy link")');
  await page.keyboard.press("Escape");
  // phone width
  await page.setViewportSize({ width: 360, height: 780 });
  for (const v of ["studio", "songs", "next", "library", "learn", "setup"]) { await page.goto(BASE + "#" + v); await page.waitForTimeout(350); await noSideScroll(page, `phone ${v}`); }
  await page.goto(BASE + "#studio"); await page.waitForTimeout(300);
  await page.screenshot({ path: join(OUT, "a-phone-studio.png"), fullPage: false });
  await ctx.close();
}

// ---------------- Run B: inside a simulated Claude artifact ----------------
const MOCK = ({ canWrite = true } = {}) => {
  const data = new Map(); const subs = new Set();
  const calls = (window.__calls = []);
  const snapDoc = (path) => ({ id: path.split("/").pop(), exists: data.has(path), data: () => (data.has(path) ? JSON.parse(JSON.stringify(data.get(path))) : undefined), metadata: { fromCache: false, hasPendingWrites: false } });
  const kids = (col) => [...data.keys()].filter((k) => k.startsWith(col + "/") && k.slice(col.length + 1).split("/").length === 1);
  const notify = () => setTimeout(() => subs.forEach((s) => s()), 0);
  const query = (col, filters = []) => {
    const run = () => { const docs = kids(col).map(snapDoc).filter((d) => filters.every(([f, , v]) => d.data()[f] === v)); return { docs, size: docs.length, empty: !docs.length, metadata: { fromCache: false }, docChanges: () => [] }; };
    return { where: (f, op, v) => query(col, [...filters, [f, op, v]]), orderBy: () => query(col, filters), limit: () => query(col, filters), get: async () => run(), onSnapshot(next) { const s = () => next(run()); subs.add(s); setTimeout(s, 0); return () => subs.delete(s); } };
  };
  const docRef = (path) => ({ id: path.split("/").pop(), path, get: async () => snapDoc(path), set: async (o) => { data.set(path, JSON.parse(JSON.stringify(o))); notify(); }, update: async (o) => { data.set(path, { ...data.get(path), ...o }); notify(); }, delete: async () => { data.delete(path); notify(); }, onSnapshot(next) { const s = () => next(snapDoc(path)); subs.add(s); setTimeout(s, 0); return () => subs.delete(s); }, collection: (sub) => colRef(path + "/" + sub) });
  const colRef = (path) => ({ ...query(path), path, doc: (id) => docRef(path + "/" + (id || Math.random().toString(36).slice(2))) });
  const db = { doc: docRef, collection: colRef };
  const user = { id: async () => "viewer1", isOwner: async () => canWrite, canEdit: async () => canWrite, can: async () => canWrite };
  const answers = {
    Composer: { title: "Rain Train", prompt: "1990s East Coast boom bap hip-hop, smoky and nostalgic, rainy late-night mood. Featuring dusty SP-1200 drums with a cracking snare, warm Rhodes chords and a walking upright bass. 88 BPM with lazy swung hi-hats, in F minor. Laid-back male baritone rap with a conversational flow, sung in English, lyrics about riding the last train home. About 2 minutes long, with vinyl crackle and warm tape saturation.", lyrics: "", bpm: 88, key: "F minor", length: "2m", vocals: "vocals", chips: ["g-boom-bap", "not-a-real-chip"], why: "Google's order, named drum machine and keys, BPM and key stated.", variations: [{ label: "Darker", prompt: "Darker boom bap at 84 BPM in F minor with heavy SP-1200 drums and brooding Rhodes, instrumental." }] },
    Tweaker: { title: "Rain Train", prompt: "1990s boom bap at 92 BPM in F minor with harder SP-1200 drums, Rhodes chords and upright bass; laid-back baritone rap in English about the last train home. About 2 minutes.", lyrics: "", bpm: 92, key: "F minor", length: "2m", vocals: "vocals", chips: ["g-boom-bap"], why: "Harder drums as asked.", variations: [], changeNote: "Harder drums and 92 BPM." },
    Critic: { score: 88, issues: ["Name the hi-hat pattern"], improved: "Improved prompt text here with boom bap, Rhodes and drums at 88 BPM, instrumental." },
    Album: (input) => { const n = +((input.match(/Number of songs: (\d+)/) || [])[1] || 1); return { albumTitle: "Night Bus", concept: "A night ride across the city.", dna: "Lo-fi drums, Rhodes, tape warmth.", motif: "A rising three-note figure.", tracks: Array.from({ length: n }, (_, i) => ({ n: i + 1, title: `Stop ${i + 1}`, role: i === 0 ? "Opener" : "Deep cut", bpm: 80 + i, key: "F minor", prompt: `Lo-fi hip-hop with TR-808 drums and warm Rhodes, recurring motif returns, ${80 + i} BPM, in F minor, nostalgic mood, instrumental, track ${i + 1}.`, why: "Adds a new colour." })) }; },
    "Next-step": { items: [{ kind: "extend", label: "Add an outro", prompt: "Extend with a 16-bar instrumental outro.", why: "Clean ending." }, { kind: "next-song", label: "Track two, faster", prompt: "Companion boom bap at 96 BPM in Ab major, same SP-1200 drums and Rhodes, brighter.", why: "Same DNA." }] },
    Librarian: { lesson: "Keep intros under 8 bars for boom bap.", scope: "boom bap", evidence: "Said the intro was too long." },
    Pack: { title: "Morning Breaks Open", prompt: "Uproarious gospel-tinged indie rock anthem, joyful and triumphant, a joyful song of praise rooted in scripture. The mood is jubilant and bright. Featuring driving electric guitars, a pounding drum kit, warm bass and a gospel choir. 148 BPM in D major. Vocals: a soaring lead voice with gang vocals, sung in English, with original lyrics in verses, pre-choruses, choruses and a bridge.", lyrics: "Lyrics:\n[Verse 1]\nThe stone rolled back before the dawn\nThe night is over, the night is gone\n\n[Pre-Chorus]\nCan you feel it rise\n\n[Chorus]\nMorning breaks open, sing it loud\nHe is risen, shout it now\n\n[Bridge]\nOh grave, where is your sting\nLet the whole wide valley sing", why: "A bigger, more singable chorus." },
    Refiner: { title: "Morning Breaks Open", prompt: "Uproarious gospel-tinged indie rock anthem, joyful and triumphant. Featuring driving electric guitars, pounding drums and a gospel choir. 148 BPM in D major. Vocals: a soaring lead voice, sung in English.", lyrics: "Lyrics:\n[Verse 1]\nThe stone rolled back before the dawn\n\n[Chorus]\nMorning breaks open\n\n[Bridge]\nThe linen folded, the tomb is bare\nAnd morning singing everywhere", why: "", changeNote: "New bridge about the empty tomb.", skill: "Give the bridge one concrete image from the story." },
    Moderator: { takes: [{ agent: "intake", take: "I hear a dawn walk." }, { agent: "packer", take: "Open on the fiddle alone." }, { agent: "critic", take: "Watch the thread line." }, { agent: "refiner", take: "Lift the chorus." }, { agent: "librarian", take: "No standards yet." }, { agent: "release", take: "Cut the hook as a Short." }, { agent: "coach", take: "Ask who it's for." }],
      agree: ["Fiddle first, chorus says the feeling."], differ: ["Packer wants it plain, Refiner wants a lift."],
      tasks: [{ from: "release", to: "librarian", task: "Post the Short on YouTube tonight", why: "momentum" }, { from: "critic", to: "packer", task: "Name the room in the first sentence", why: "sound-first" }],
      question: { ask: "Morning or evening song?", suggestions: ["Morning", "Evening"] }, reprompt: "the first green leans toward the light, folk" },
    Coach: { worked: ["The fiddle intro"], stuck: [], tryNext: { agent: "packer", text: "Name the room before the instrument" }, questions: [{ ask: "Which song would you play a friend first?", why: "sets the release order", suggestions: ["The newest", "The Rising"] }, { ask: "Morning or night listening?", why: "sets the mood", suggestions: ["Morning", "Night"] }, { ask: "More fiddle or more voice?", why: "sets the mix", suggestions: ["Fiddle", "Voice"] }], journal: "Tasks move fast; questions wait longest." },
  };
  const sample = async () => ({ text: "x", truncated: false });
  window.__inputs = [];
  sample.json = async (input) => {
    const role = (input.match(/Role: ([A-Za-z-]+)/) || [])[1];
    calls.push(role); window.__inputs.push(input);
    await new Promise((r) => setTimeout(r, 120));
    const a = answers[role];
    return JSON.parse(JSON.stringify(typeof a === "function" ? a(input) : a || {}));
  };
  sample.limits = async () => ({ maxPromptBytes: 262144 });
  const caps = { sample, db, user, dictation: null, desktop: null };
  window.claude = { use: async (name) => caps[name] ?? null };
};
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  await ctx.addInitScript(MOCK);
  const page = await ctx.newPage(); watch(page, "B");
  await page.goto(BASE + "#studio");
  await page.waitForSelector(".pad");
  await page.waitForFunction(() => document.querySelector("#aiBadge")?.textContent.includes("your account"));
  ok(true, "artifact mode uses the Claude account");
  ok((await page.textContent("#storeBadge")).includes("Synced"), "artifact mode stores in Claude");
  await page.waitForFunction(() => document.querySelector("#sparkN")?.textContent === "3");
  await page.click("#sparkBtn"); await page.waitForSelector(".dlgbox .spark");
  await page.waitForFunction(async () => ((await window.__flowsmith.S.store.getDoc("sparks", null))?.seen || {})[Object.keys((await window.__flowsmith.S.store.getDoc("sparks", null))?.seen || {})[0]]?.length === 3);
  ok(true, "artifact mode: seen sparks are saved in Claude's storage");
  await page.keyboard.press("Escape");
  await page.fill("#ask", "rainy night boom bap with 808s");
  await page.click('button:has-text("Write it")');
  await page.waitForFunction(() => document.querySelector("#readout textarea")?.value.includes("SP-1200"));
  ok((await page.textContent("#readout")).includes("Written by Claude"), "Claude-written prompt shown");
  ok((await page.textContent("#readout")).includes("Why Claude wrote it"), "why shown");
  ok(await page.evaluate(() => !window.__flowsmith.S.st.chips.includes("not-a-real-chip")), "unknown chip ids from Claude are dropped");
  ok(await page.evaluate(() => window.__flowsmith.S.st.bpm === 88 && window.__flowsmith.S.st.key === "F minor"), "Claude's BPM/key applied");
  await page.click('button:has-text("Ask Claude to review")');
  await page.waitForSelector('h3:has-text("Claude\'s review")');
  ok(true, "critic review shows");
  await page.click('button:has-text("Save as new song")');
  await page.waitForTimeout(400);
  await page.goto(BASE + "#songs");
  await page.waitForSelector(".folder");
  await page.click(".folder");
  await page.waitForSelector(".vbtn");
  await page.fill('textarea[placeholder^="What should change"]', "harder drums");
  await page.click('button:has-text("with Claude")');
  await page.waitForFunction(() => document.querySelectorAll(".vbtn").length === 2);
  ok((await page.textContent(".prompttext")).includes("92 BPM"), "Claude tweak saved as v2");
  await page.click('button:has-text("Ask Claude for next steps")');
  await page.waitForSelector(".nitem");
  ok(await page.locator(".nitem").count() === 2, "Claude next steps listed");
  await page.locator(".stars button").nth(2).click();
  await page.fill('textarea[placeholder^="What did Flow"]', "The intro was way too long, drums were good");
  await page.click('button:has-text("Save rating")');
  await page.waitForFunction(() => window.__calls.includes("Librarian"));
  await page.waitForTimeout(300);
  await page.goto(BASE + "#setup");
  await page.waitForSelector('h3:has-text("Waiting for you")');
  await page.click('button:has-text("Approve")');
  await page.waitForTimeout(300);
  ok((await page.textContent(".setup")).includes("Keep intros under 8 bars"), "lesson approved and in use");
  const calls = await page.evaluate(() => window.__calls);
  ok(["Composer", "Critic", "Tweaker", "Next-step", "Librarian"].every((r) => calls.includes(r)), "all five agents ran: " + calls.join(","));
  ok((await page.textContent(".setup")).includes("Worked / failed"), "usage table shows");
  ok(await page.evaluate(() => window.__flowsmith.S.traces.recent.length >= 5), "traces recorded");
  // approved lesson reaches the next Composer request
  const req = await page.evaluate(() => window.__flowsmith.buildRequest("composer", { state: window.__flowsmith.S.st, draft: "", catalog: window.__flowsmith.S.cat, lessons: window.__flowsmith.S.lessons.items }).full);
  ok(req.includes("Keep intros under 8 bars"), "approved lesson included in Claude's instructions");
  await page.screenshot({ path: join(OUT, "b-setup.png"), fullPage: true });
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto(BASE + "#songs"); await page.waitForTimeout(300);
  if (await page.locator(".folder").first().isVisible()) { await page.click(".folder"); await page.waitForTimeout(300); }
  ok(await page.locator(".detail .vbtn").count() >= 1, "phone opens straight into the song folder");
  await noSideScroll(page, "artifact phone songs");
  await page.screenshot({ path: join(OUT, "b-phone-song.png") });
  await ctx.close();
}

// ---------- Run C: someone opens the shared Claude version view-only ----------
{
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 } });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  await ctx.addInitScript(MOCK, { canWrite: false });
  const page = await ctx.newPage(); watch(page, "C");
  await page.goto(BASE + "#studio");
  await page.waitForFunction(() => document.querySelector("#storeBadge")?.textContent === "This device", null, { timeout: 15000 });
  ok(await page.evaluate(() => window.__flowsmith.S.store.label.includes("Saved in this browser")), "view-only viewer saves in their browser");
  await page.fill("#ask", "dreamy synthwave 100 bpm");
  await page.press("#ask", "Enter");
  await page.waitForSelector("#readout textarea");
  await page.click('button:has-text("Save as new song")');
  await page.waitForTimeout(400);
  await page.goto(BASE + "#songs");
  await page.waitForSelector(".folder", { state: "attached" });
  ok(await page.locator(".folder").count() === 1 && await page.locator(".detail .vbtn").count() === 1, "view-only viewer's song saved without errors");
  await noSideScroll(page, "shared view on a phone");
  await ctx.close();
}

// ---------- Run D: blending genres (inside the mocked Claude artifact) ----------
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  await ctx.addInitScript(MOCK);
  const page = await ctx.newPage(); watch(page, "D");
  await page.goto(BASE + "#studio");
  await page.waitForSelector(".pad");
  const ro = () => page.inputValue('textarea[aria-label="Flow Music prompt"]');
  await page.fill("#ask", "lo-fi into trap, rainy night");
  await page.press("#ask", "Enter");
  await page.waitForSelector(".blend .legs");
  ok((await page.getAttribute('.blend .seg button:has-text("Take turns")', "aria-pressed")) === "true", "typing 'lo-fi into trap' picks Take turns");
  ok(await page.locator(".blend .leg").count() === 2, "two sections listed");
  let pr = await ro();
  ok(/^A genre-shifting track that journeys from lo-fi hip-hop into trap/.test(pr) && /\[00:00 - \d\d:\d\d\] Lo-fi hip-hop at 80 BPM/.test(pr) && /Trap at 160 BPM \(double-time\)/.test(pr), "journey prompt: route, timeline, double-time trap");
  await page.selectOption('select[aria-label="Transition after Lo-fi hip-hop"]', "tr-tape-stop");
  await page.waitForTimeout(150);
  ok(/Transition: the lo-fi hip-hop section winds down in a tape-stop/.test(await ro()), "chosen transition goes into the prompt");
  await page.click('.blend .chipbtn:has-text("Recurring hook")');
  await page.waitForTimeout(100);
  ok(/Holding it together: one catchy hook returns/.test(await ro()), "glue goes into the prompt");
  await page.click('button[aria-label="Move Lo-fi hip-hop later"]');
  await page.waitForTimeout(150);
  ok(/journeys from trap into lo-fi hip-hop/.test(await ro()), "reordering sections changes the route");
  await page.fill('input[aria-label="Trap note"]', "dark choir");
  await page.waitForTimeout(150);
  ok((await ro()).includes("dark choir") && (await page.evaluate(() => document.activeElement?.getAttribute("aria-label"))) === "Trap note", "typing a section note keeps focus and updates the prompt");
  await page.click('.blend .seg button:has-text("Blend them")');
  await page.waitForTimeout(150);
  ok(/^A trap and lo-fi hip-hop fusion, led by trap/.test(await ro()), "Blend them makes a fusion led by the first genre");
  ok(E_ok(await page.evaluate(() => window.__flowsmith.E.critique(window.__flowsmith.S.out.prompt, "", window.__flowsmith.S.st, window.__flowsmith.S.cat).score)), "fusion prompt scores well");
  // Claude gets the blending playbook and the plan
  await page.waitForFunction(() => document.querySelector("#aiBadge")?.textContent.includes("your account"));
  await page.click('button:has-text("Write it")');
  await page.waitForFunction(() => window.__inputs.length > 0);
  const sent = await page.evaluate(() => window.__inputs[window.__inputs.length - 1]);
  ok(sent.includes("Producer playbook") && sent.includes("Blending playbook") && sent.includes("Genre plan: blend them (fusion)"), "Claude's request carries the producer + blending playbooks and the genre plan: " + (sent.includes("Producer playbook") ? "" : sent.slice(0, 200)) + " | role=" + (sent.match(/Role: \w+/) || [""])[0] + " | plan=" + (sent.match(/Genre plan[^\n]*/) || ["none"])[0]);
  await page.waitForFunction(() => !document.querySelector("[data-busy]:not([hidden])"));
  // Library journeys
  await page.goto(BASE + "#library");
  await page.click('.cat:has-text("Genre journeys")');
  await page.waitForSelector(".lcard");
  ok(await page.locator(".lcard").count() === 12, "12 genre journeys in the Library");
  await page.locator('.lcard:has-text("Boom bap into drum & bass") button:has-text("Load in Studio")').click();
  await page.waitForSelector(".blend .legs");
  pr = await ro();
  ok(/journeys from boom bap into drum & bass/.test(pr) && /87 BPM/.test(pr) && /174 BPM \(double-time\)/.test(pr), "loaded journey keeps its tempos (87 -> 174)");
  await page.click('.cat:has-text("Transitions")').catch(() => {});
  await page.goto(BASE + "#library"); await page.click('.cat:has-text("Transitions")');
  await page.waitForSelector(".lcard");
  ok(await page.locator(".lcard").count() === 24, "16 transitions + 8 glue cards");
  await page.setViewportSize({ width: 360, height: 780 });
  await page.goto(BASE + "#studio"); await page.waitForTimeout(300);
  await noSideScroll(page, "phone genres panel");
  await page.locator(".blend").scrollIntoViewIfNeeded();
  await page.screenshot({ path: join(OUT, "d-phone-genres.png") });
  await page.setViewportSize({ width: 1280, height: 900 }); await page.waitForTimeout(200);
  await page.locator(".blend").scrollIntoViewIfNeeded();
  await page.screenshot({ path: join(OUT, "d-genres.png") });
  await ctx.close();
}
function E_ok(score) { return score >= 90; }

// ---------- Run F: albums (1 to 20 songs) ----------
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, permissions: ["clipboard-read", "clipboard-write"] });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await ctx.newPage(); watch(page, "F");
  const clip = () => page.evaluate(() => navigator.clipboard.readText());
  await page.goto(BASE + "#studio");
  await page.waitForSelector(".pad");
  await page.click('.seg button:has-text("Album (1–20 songs)")');
  await page.waitForSelector('input[aria-label="How many songs"]');
  ok((await page.textContent("h1")).includes("album"), "Album mode switches the Studio");
  await page.fill("#ask", "lo-fi and trap, rainy night city, 808, rhodes, F minor");
  await page.fill('input[aria-label="How many songs"]', "6"); await page.press('input[aria-label="How many songs"]', "Tab");
  await page.click('button:has-text("Plan it")');
  await page.waitForSelector(".track");
  ok(await page.locator(".track").count() === 6, "6 songs planned");
  ok(/Album check: (\d+)\/\1\b/.test(await page.textContent(".readout")), "album check passes");
  await page.click('button:has-text("Copy all 6 prompts")');
  const all = await clip();
  ok(/^01\. Opener/m.test(all) && /^06\. Closer/m.test(all) && (all.match(/^\d\d\. /gm) || []).length === 6, "Copy all copies 6 numbered prompts");
  const t3 = page.locator(".track").nth(2);
  await t3.locator('button:has-text("Copy")').first().click();
  ok((await clip()) === (await t3.locator("textarea").inputValue()).trim(), "a song's Copy copies just that prompt");
  await page.locator(".track").nth(1).locator("textarea").fill("My own lead single prompt, 90 BPM, boom bap drums, Rhodes, female vocal, motif hook.");
  await page.click('button:has-text("Copy all 6 prompts")');
  ok((await clip()).includes("My own lead single prompt"), "edits to a song go into Copy all");
  await page.locator('input[aria-label="How many songs (slider)"]').fill("12");
  await page.waitForTimeout(200);
  ok(await page.locator(".track").count() === 12 && (await page.textContent(".readout")).includes("Copy all 12 prompts"), "the bar changes the album to 12 songs");
  await page.locator('input[aria-label="Album title"]').fill("Night Bus");
  await page.click('button:has-text("Save album (12 folders)")');
  await page.waitForSelector(".folder");
  await page.waitForFunction(() => document.querySelectorAll(".folder").length === 12);
  ok((await page.textContent(".folder")).includes("Album: Night Bus · 1/12") && (await page.locator(".folder b").first().textContent()).startsWith("01 · "), "Save album makes 12 folders in track order");
  await page.setViewportSize({ width: 360, height: 780 });
  await page.goto(BASE + "#studio"); await page.waitForTimeout(300);
  await noSideScroll(page, "phone album");
  await page.screenshot({ path: join(OUT, "f-phone-album.png") });
  await ctx.close();
}
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  await ctx.addInitScript(MOCK);
  const page = await ctx.newPage(); watch(page, "F2");
  await page.goto(BASE + "#studio"); await page.waitForSelector(".pad");
  await page.waitForFunction(() => document.querySelector("#aiBadge")?.textContent.includes("your account"));
  await page.click('.seg button:has-text("Album (1–20 songs)")');
  await page.fill("#ask", "lo-fi rainy night, rhodes");
  await page.fill('input[aria-label="How many songs"]', "5"); await page.press('input[aria-label="How many songs"]', "Tab");
  await page.click('button:has-text("Write the album")');
  await page.waitForFunction(() => document.querySelectorAll(".track").length === 5 && /written by Claude/.test(document.querySelector(".readout")?.textContent || ""));
  const sent = await page.evaluate(() => window.__inputs[window.__inputs.length - 1]);
  ok(sent.includes("Role: Album producer") && sent.includes("Number of songs: 5") && sent.includes("Album playbook"), "Claude gets the album request with the count and playbook");
  ok((await page.inputValue('input[aria-label="Album title"]')) === "Night Bus" && (await page.locator(".ttitle").first().inputValue()) === "Stop 1", "Claude's album title and song titles shown");
  await page.screenshot({ path: join(OUT, "f-album.png") });
  await ctx.close();
}

// ---------- Run H: Agent orchestration (no Conductor installed; then inside Claude) ----------
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, permissions: ["clipboard-read", "clipboard-write"] });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await ctx.newPage(); watch(page, "H");
  await page.goto(BASE + "#studio"); await page.waitForSelector(".pad");
  await page.click('.seg.modes button:has-text("Agent orchestration")');
  ok((await page.textContent("h1")).includes("agents"), "Agent orchestration tab sits next to Album");
  // Studio() fills the readout on the next tick (setTimeout 0), so wait for it before counting.
  await page.waitForSelector(".crew .agent:nth-child(5)", { timeout: 5000 }).catch(() => {});
  ok(await page.locator(".crew .agent").count() === 5, "five agents shown");
  ok(/isn't in this browser yet/.test(await page.textContent("#condcard")), "says the Conductor isn't installed");
  await page.fill("#ask", "4 songs, dreamy synthwave into house, night drive, juno");
  await page.waitForTimeout(250);
  ok(/4 songs/.test(await page.textContent("#found")), "the bar reads the song count");
  await page.press("#ask", "Enter");
  await page.waitForSelector(".gate");
  ok(await page.locator(".tracks .track").count() === 4, "Enter runs the agents: 4 songs planned");
  ok((await page.locator(".crew .agent.done").count()) + (await page.locator(".crew .agent.warn").count()) === 3, "Producer, Songwriter and Critic finished");
  ok(/Downloads › Flow Music Albums › .+ › 01 - /.test(await page.textContent(".gate")), "the gate shows where the MP3s will go");
  await page.click('.gate button:has-text("Copy job")');
  const job = JSON.parse(await page.evaluate(() => navigator.clipboard.readText()));
  ok(job.kind === "resonara.conductor.job" && job.songs.length === 4 && job.songs.every((s) => s.prompt && s.files["brief.json"]), "Copy job gives the Conductor a valid 4-song job");
  await page.setViewportSize({ width: 360, height: 780 }); await page.waitForTimeout(200);
  await noSideScroll(page, "phone agents");
  await page.screenshot({ path: join(OUT, "h-phone-agents.png") });
  await page.setViewportSize({ width: 1280, height: 900 });
  await page.click('.gate button:has-text("Set up the Conductor")');
  await page.waitForSelector("#conductor-setup");
  ok(/conductor\.zip$/.test(await page.getAttribute(`#conductor-setup a:has-text("Download the Conductor")`, "href")), "Setup links the Conductor download");
  ok(/edge:\/\/extensions/.test(await page.textContent("#conductor-setup")), "Setup explains the Edge install");
  await ctx.close();
}
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  await ctx.addInitScript(MOCK);
  const page = await ctx.newPage(); watch(page, "H2");
  await page.goto(BASE + "#studio"); await page.waitForSelector(".pad");
  await page.waitForFunction(() => document.querySelector("#aiBadge")?.textContent.includes("your account"));
  await page.click('.seg.modes button:has-text("Agent orchestration")');
  ok(/Inside Claude/.test(await page.textContent("#condcard")), "inside Claude it explains Copy job / public link");
  await page.fill("#ask", "3 songs, lo-fi rainy night, rhodes");
  await page.click('button:has-text("Run the agents")');
  await page.waitForFunction(() => document.querySelectorAll(".tracks .track").length === 3 && /written by Claude/.test(document.querySelector(".crew")?.textContent || ""));
  await page.waitForSelector(".crew .agent:nth-child(3):is(.done,.warn)");
  ok(await page.locator(".gate").count() === 1, "the approval gate waits for a click after the Critic");
  const sent = await page.evaluate(() => window.__inputs[window.__inputs.length - 1]);
  ok(sent.includes("Role: Album producer") && sent.includes("Number of songs: 3"), "the Songwriter asks Claude for 3 songs");
  ok(!/3 songs/.test(sent.split("Number of songs")[0].slice(-400)), "the count isn't repeated inside the brief");
  await page.screenshot({ path: join(OUT, "h-agents-claude.png") });
  await ctx.close();
}

// ---------- Run G: Resonara Studio bridge (FLOW MUSIC prompts import/export, Song Briefs) ----------
{
  const { flowPromptsZip } = await import("../assets/js/resonara.js");
  const { unzip } = await import("../assets/js/stems.js");
  const { writeFileSync } = await import("node:fs");
  const fixture = join(OUT, "flow-prompts-fixture.zip");
  writeFileSync(fixture, Buffer.from(await flowPromptsZip([{ group: "Boom bap", title: "Last Train", text: "boom bap prompt one" }, { group: "Boom bap", title: "Rain", text: "boom bap prompt two" }, { group: "Afrobeats", title: "Lagos", text: "afrobeats prompt" }]).arrayBuffer()));
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, acceptDownloads: true });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await ctx.newPage(); watch(page, "G");
  const grab = async (selector) => { const [dl] = await Promise.all([page.waitForEvent("download"), page.click(selector)]); return { name: dl.suggestedFilename(), buf: readFileSync(await dl.path()) }; };
  await page.goto(BASE + "#library");
  await page.click('.cat:has-text("My snippets")');
  await page.setInputFiles("#promptFiles", fixture);
  await page.waitForSelector('h2:has-text("02 Boom bap (2)")');
  ok((await page.textContent("#libbody")).includes("01 Afrobeats (1)") && (await page.textContent("#libbody")).includes("boom bap prompt two"), "FLOW MUSIC prompts zip imports as grouped presets");
  await page.setInputFiles("#promptFiles", fixture);
  await page.waitForTimeout(300);
  ok(await page.locator('#libbody h2:has-text("02 Boom bap (2)")').count() === 1, "importing the same folder twice doesn't duplicate");
  // a saved song exports a Song Brief
  await page.goto(BASE + "#studio"); await page.waitForSelector(".pad");
  await page.fill("#ask", "boom bap 88 bpm in F minor, rhodes, nostalgic"); await page.press("#ask", "Enter");
  await page.waitForSelector("#readout textarea");
  await page.fill('input[aria-label="Song title"]', "Last Train");
  await page.click('button:has-text("Save as new song")'); await page.waitForTimeout(400);
  await page.goto(BASE + "#songs"); await page.waitForSelector(".folder"); await page.click(".folder"); await page.waitForSelector(".vbtn");
  await page.click('summary:has-text("Folder tools")');
  const brief = await grab('button:has-text("for Resonara (brief.json)")');
  const bj = JSON.parse(brief.buf.toString("utf8"));
  ok(brief.name === "Last Train.brief.json" && bj.title === "Last Train" && bj.genre === "Boom bap" && bj.bpm === 88 && bj.key === "F minor" && Array.isArray(bj.structure) && bj.structure.length > 3, "song exports a Resonara Song Brief");
  // whole library as a FLOW MUSIC prompts folder
  await page.goto(BASE + "#setup"); await page.waitForSelector('h2:has-text("Your songs and backup")');
  const fp = await grab('button:has-text("Export as a FLOW MUSIC prompts folder")');
  const fpe = await unzip(new Uint8Array(fp.buf));
  ok(fp.name === "FLOW MUSIC prompts.zip" && fpe.some((e) => /^FLOW MUSIC prompts\/01 [^/]+\/Last Train\.txt$/.test(e.name)), "library exports as a numbered FLOW MUSIC prompts folder: " + fpe.map((e) => e.name).join(", "));
  // an album exports in Resonara's library layout
  await page.goto(BASE + "#studio"); await page.waitForSelector(".pad");
  await page.click('.seg button:has-text("Album (1–20 songs)")');
  await page.fill('input[aria-label="How many songs"]', "3"); await page.press('input[aria-label="How many songs"]', "Tab");
  await page.click('button:has-text("Plan it")'); await page.waitForSelector(".track");
  await page.locator('input[aria-label="Album title"]').fill("Night Bus");
  const az = await grab('button:has-text("Export for Resonara (.zip)")');
  const aze = await unzip(new Uint8Array(az.buf));
  ok(az.name === "Night Bus (Resonara).zip" && ["01", "02", "03"].every((n) => aze.some((e) => e.name.startsWith(`Night Bus/${n} `) && e.name.endsWith("/brief.json"))) && aze.filter((e) => e.name.endsWith("prompt.txt")).length === 3, "album exports one Resonara folder per song");
  await ctx.close();
}

// ---------- Run E: stem player with real AAC stems zipped like Flow's download ----------
{
  const FX = join(root, "tests", "fixtures");
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, acceptDownloads: true });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await ctx.newPage(); watch(page, "E");
  await page.goto(BASE + "#library");
  await page.click('.cat:has-text("Stem player")');
  await page.waitForSelector("#stemFiles", { state: "attached" });
  ok(page.url().endsWith("#stems"), "Library's Stem player pill opens the stem player");
  ok((await page.textContent(".stems details")).includes("Extract All"), "help explains the inside-the-zip problem");
  await page.setInputFiles("#stemFiles", join(FX, "test-song_stems.zip"));
  await page.waitForFunction(() => /4 stems ready/.test(document.querySelector("#stemStatus")?.textContent || ""), null, { timeout: 20000 });
  ok((await page.locator(".stem .stemhead b").allTextContents()).join() === "Vocals,Drums,Bass,Other", "zip opened: vocals, drums, bass, other");
  ok((await page.textContent(".stems")).includes("Skipped (not audio): readme.txt"), "non-audio file in the zip is skipped and named");
  const dur = await page.evaluate(() => window.__flowsmith.stems.player.duration);
  ok(dur > 5.9 && dur < 6.2, `decoded length about 6 s (${dur.toFixed(3)})`);
  // sync: every stem's click at 1.000 s must land on the same sample
  const hits = await page.evaluate(async () => {
    const P = window.__flowsmith.stems.player; const out = [];
    for (const t of P.tracks) {
      for (const x of P.tracks) x.solo = x === t;
      const { wav } = await P.mixdown();
      const dv = new DataView(wav); const sr = dv.getUint32(24, true); let at = -1;
      for (let i = Math.floor(0.9 * sr); i < Math.floor(1.2 * sr); i++) { if (Math.abs(dv.getInt16(44 + i * 4, true)) > 12000) { at = i / sr; break; } }
      out.push(at);
    }
    for (const x of P.tracks) x.solo = false;
    return out;
  });
  const spread = Math.max(...hits) - Math.min(...hits);
  ok(hits.every((t) => t > 0.98 && t < 1.08) && spread < 0.001, `all four stems line up to the sample (clicks at ${hits.map((t) => t.toFixed(4)).join(", ")}; spread ${(spread * 1000).toFixed(2)} ms)`);
  await page.click("#stemPlay");
  await page.waitForTimeout(800);
  const pos1 = await page.evaluate(() => window.__flowsmith.stems.player.position());
  ok(pos1 > 0.4 && (await page.textContent("#stemPlay")).includes("Pause"), `plays (at ${pos1.toFixed(2)} s)`);
  await page.click("#stemPlay");
  const p2 = await page.evaluate(() => window.__flowsmith.stems.player.position());
  await page.waitForTimeout(300);
  ok(Math.abs((await page.evaluate(() => window.__flowsmith.stems.player.position())) - p2) < 0.01, "pause holds the position");
  await page.keyboard.press("Space"); await page.waitForTimeout(300);
  ok(await page.evaluate(() => window.__flowsmith.stems.player.playing), "space bar plays");
  await page.keyboard.press("Space");
  const box = await page.locator(".wave").first().boundingBox();
  await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2);
  ok(Math.abs((await page.evaluate(() => window.__flowsmith.stems.player.position())) - dur / 2) < 0.15, "clicking the waveform jumps there");
  await page.click('.transport .chipbtn:has-text("Instrumental")');
  ok(await page.locator(".stem.silent").count() === 1 && (await page.locator(".stem.silent .stemhead b").textContent()) === "Vocals", "Instrumental mutes only the vocals");
  await page.click('.transport .chipbtn:has-text("Full mix")');
  await page.locator('.stem:has-text("Drums") button:has-text("Solo")').click();
  ok(await page.locator(".stem.silent").count() === 3, "Solo drums silences the rest");
  await page.locator('.stem:has-text("Drums") button:has-text("Solo")').click();
  const [dl] = await Promise.all([page.waitForEvent("download"), page.click('button:has-text("Download this mix (WAV)")')]);
  const wavBuf = readFileSync(await dl.path());
  const wdv = new DataView(wavBuf.buffer, wavBuf.byteOffset, wavBuf.byteLength);
  const secs = wdv.getUint32(40, true) / (wdv.getUint32(24, true) * 4);
  ok(dl.suggestedFilename().endsWith(" - mix.wav") && wavBuf.toString("ascii", 0, 4) === "RIFF" && Math.abs(secs - dur) < 0.05, `exported a ${secs.toFixed(2)} s stereo WAV (${dl.suggestedFilename()})`);
  // loose files, one of them broken
  const mem = (f) => ({ name: f, mimeType: "audio/mp4", buffer: readFileSync(join(FX, f)) });
  await page.setInputFiles("#stemFiles", [mem("vocals.m4a"), mem("drums.m4a"), mem("bass.m4a"), mem("other.m4a"), { name: "broken.m4a", mimeType: "audio/mp4", buffer: Buffer.from("this is not audio at all, just text pretending") }]);
  await page.waitForFunction(() => /4 stems ready/.test(document.querySelector("#stemStatus")?.textContent || ""), null, { timeout: 20000 });
  ok((await page.textContent(".notice.red")).includes("broken.m4a: the file is damaged"), "a broken file is named as damaged (not blamed on the browser) and the other four still play");
  await page.click("#stemPlay"); await page.waitForTimeout(200);
  await page.goto(BASE + "#studio"); await page.waitForTimeout(200);
  ok(await page.evaluate(() => !window.__flowsmith.stems.player.playing), "leaving the stem player pauses it");
  await page.goto(BASE + "#stems"); await page.waitForSelector(".stem");
  ok(await page.locator(".stem").count() === 4, "stems stay loaded when you come back");
  await page.screenshot({ path: join(OUT, "e-stems.png") });
  await page.setViewportSize({ width: 360, height: 780 }); await page.waitForTimeout(300);
  await noSideScroll(page, "phone stem player");
  await page.screenshot({ path: join(OUT, "e-phone-stems.png"), fullPage: true });
  await ctx.close();
}

// ---------- Run I: 1.8 Maestro, Deep dive, Start new, solfeggio, new pads, lessons and the Tuner ----------
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, acceptDownloads: true });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await ctx.newPage(); watch(page, "I");
  await page.goto(BASE + "#studio"); await page.waitForSelector(".pad");
  await page.fill("#ask", "sound bath with singing bowls and a tanpura at 528 Hz");
  await page.waitForTimeout(250);
  const found = await page.textContent("#found");
  ok(/528 Hz solfeggio/.test(found) && /Singing bowls/.test(found) && /Tanpura/.test(found) && !/vocals/.test(found), `typed words set 528 Hz, bowls and tanpura, no vocals (${found})`);
  await page.press("#ask", "Enter");
  await page.waitForSelector("#readout textarea");
  const bath = await page.inputValue("#readout textarea");
  ok(/528 Hz/.test(bath) && /singing bowls/.test(bath) && /tanpura/.test(bath) && !/\bBPM\b/.test(bath), "sound bath prompt: bowls, tanpura, 528 Hz and no BPM");
  ok((await page.inputValue('label:has-text("Solfeggio") select')) === "528", "the Solfeggio menu follows the typed 528 Hz");
  ok(/528 Hz/.test(await page.textContent("#solnote")), "the solfeggio note names the frequency");
  // Start new keeps preferences and can be undone
  await page.click("#startNew");
  await page.waitForTimeout(150);
  ok((await page.inputValue("#ask")) === "" && await page.locator("#readout textarea").count() === 0 && await page.locator(".tag").count() === 0, "Start new clears the search, the pads and the prompt");
  ok(await page.evaluate(() => document.activeElement?.id) === "ask", "Start new puts the cursor in the search bar");
  ok((await page.inputValue('label:has-text("Solfeggio") select')) === "528", "Start new keeps the solfeggio choice");
  await page.click('.toastbtn:has-text("Undo")');
  await page.waitForTimeout(150);
  ok(/sound bath/.test(await page.inputValue("#ask")) && (await page.inputValue("#readout textarea")) === bath, "Undo brings the search, pads and prompt back");
  await page.click("#startNew");
  await page.waitForTimeout(150);
  // Deep dive under a fresh prompt
  await page.fill("#ask", "lo-fi hip hop with rhodes and upright bass, rainy night");
  await page.press("#ask", "Enter");
  await page.waitForFunction(() => /Rhodes/i.test(document.querySelector("#readout textarea")?.value || ""));
  ok(await page.locator(".deep .ctile").count() >= 3, "Deep dive shows the chord tiles");
  ok(await page.locator(".mus .pill.ok").count() === 5, `musicianship: all five boxes ticked (${(await page.locator(".mus .pill").allTextContents()).join(" | ")})`);
  await page.click('[data-harm="studio"][data-kind="chords"]');
  await page.waitForTimeout(1200);
  ok((await page.getAttribute('[data-harm="studio"][data-kind="chords"]', "aria-pressed")) === "true" && await page.locator(".deep .ctile.on").count() === 1, "Hear it plays the chords and lights the current one");
  await page.click('[data-harm="studio"][data-kind="chords"]');
  await page.waitForTimeout(200);
  ok((await page.getAttribute('[data-harm="studio"][data-kind="chords"]', "aria-pressed")) !== "true", "pressing again stops it");
  const before = (await page.locator(".deep .ctile b").allTextContents()).join(" ");
  await page.click('button:has-text("Another progression")');
  const after = (await page.locator(".deep .ctile b").allTextContents()).join(" ");
  ok(before !== after && /The chords/.test(await page.inputValue("#readout textarea")), `Another progression swaps the chords (${before} → ${after})`);
  await page.screenshot({ path: join(OUT, "i-deep-dive.png"), fullPage: true });
  // album ladder: one frequency per track
  await page.click('.seg.modes button:has-text("Album")');
  await page.selectOption('label:has-text("Solfeggio") select', "ladder");
  await page.click('button:has-text("Plan it")');
  await page.waitForSelector(".track");
  const hzs = new Set((await page.locator(".track p.small.muted").allTextContents()).map((t) => (t.match(/(\d{3}) Hz/) || [])[1]).filter(Boolean));
  ok(hzs.size >= 3, `Rising journey gives the tracks different frequencies (${[...hzs].join(", ")})`);
  await page.click('.seg.modes button:has-text("One song")');
  // new pads and their group
  await page.click('.cat:has-text("World instruments")');
  ok((await page.locator(".grp").allTextContents()).includes("Drones, bowls & bells") && await page.locator('.pad:has-text("Tanpura")').count() === 1, "new World group: drones, bowls and bells");
  // the new lessons
  await page.goto(BASE + "#learn"); await page.waitForSelector(".article h2");
  await page.click('.toc button:has-text("Solfeggio frequencies, honestly"), button:has-text("Solfeggio frequencies, honestly")');
  await page.waitForTimeout(150);
  const art = await page.textContent(".article");
  ok(/no good scientific evidence/.test(art) && /444/.test(art) && /Tuner/.test(art), "Learn: the honest solfeggio lesson with the tuning table");
  ok((await page.textContent(".learn")).includes("The producer's ear"), "Learn: The producer's ear section is listed");
  // the Tuner: analyse a Flow-style album zip and retune it to 528 Hz
  await page.goto(BASE + "#tuner");
  await page.waitForSelector("#tuneFiles", { state: "attached" });
  await page.setInputFiles("#tuneFiles", join(root, "tests", "fixtures", "01 - Night Bus.zip"));
  await page.waitForSelector(".tuneitem .tgrid", { timeout: 30000 });
  const card = (await page.textContent(".tuneitem")).replace(/\s+/g, " ");
  ok(/435\.\d|436\.\d/.test(card) && /C major/.test(card) && /96/.test(card), "Tuner measures A4 ≈ 436 Hz, C major, 96 BPM");
  ok(/528 Hz/.test(card) && /home note/.test(card), "Tuner reads the song's brief: 528 Hz on the home note");
  const [dl] = await Promise.all([page.waitForEvent("download", { timeout: 60000 }), page.click('.tuneitem button:has-text("Retune to 528 Hz")')]);
  await page.waitForSelector(".tuneitem p:has-text('Checked')", { timeout: 30000 });
  ok(/444/.test(await page.textContent(".tuneitem p:has-text('Checked')")), "after the retune it re-measures A4 = 444 Hz");
  const buf = readFileSync(await dl.path());
  const U = await import(join(root, "assets", "js", "tuner.js"));
  const dv = new DataView(buf.buffer, buf.byteOffset, buf.byteLength);
  const nch = dv.getUint16(22, true), sr = dv.getUint32(24, true), n = (buf.length - 44) / 2 / nch;
  const chans = Array.from({ length: nch }, () => new Float32Array(n));
  for (let i = 0; i < n; i++) for (let c = 0; c < nch; c++) chans[c][i] = dv.getInt16(44 + (i * nch + c) * 2, true) / 32768;
  const A = U.analyse(chans, sr, { bpmHint: 96 });
  ok(dl.suggestedFilename() === "take 1 - Night Bus (528 Hz).wav" && Math.abs(A.tuning.aRef - 444) < 0.5 && A.key.key === "C major", `the saved WAV measures A4 = ${A.tuning.aRef.toFixed(2)} Hz in ${A.key.key} (${dl.suggestedFilename()})`);
  await page.click('.tuneitem button:has-text("▶ After")');
  await page.waitForTimeout(400);
  ok(await page.locator('.tuneitem [data-prev][aria-pressed="true"]').count() === 1, "preview plays the retuned song");
  await page.goto(BASE + "#studio"); await page.waitForTimeout(200);
  ok(await page.evaluate(() => !document.querySelector('[data-prev][aria-pressed="true"]')), "leaving the Tuner stops the preview");
  await page.goto(BASE + "#tuner"); await page.waitForSelector(".tuneitem");
  await page.screenshot({ path: join(OUT, "i-tuner.png"), fullPage: true });
  await page.setViewportSize({ width: 360, height: 780 }); await page.waitForTimeout(300);
  await noSideScroll(page, "phone tuner");
  await page.screenshot({ path: join(OUT, "i-phone-tuner.png"), fullPage: true });
  await ctx.close();
}

// ---------- Run P: the Prompter (standalone): intake → intent → pack → album → refine → queue → release → skills ----------
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, permissions: ["clipboard-read", "clipboard-write"] });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await ctx.newPage(); watch(page, "P");
  const clip = () => page.evaluate(() => navigator.clipboard.readText());
  const tab = (name) => page.click(`.ptabs button:has-text("${name}")`);
  await page.goto(BASE + "#prompter");
  await page.waitForSelector("#intake", { timeout: 15000 });
  ok(await page.locator('.tabs a[href="#prompter"]').count() === 1 && await page.locator('.botnav a[href="#prompter"]').count() === 1, "Prompter is in both navs");
  const tr0 = await page.evaluate(() => window.__flowsmith.prompter.tracker);
  ok(tr0.tracks.length === 6 && tr0.tracks.some((t) => t.title === "The Rising" && t.album === "rock") && tr0.tracks.some((t) => t.title === "Seed of Potentiality"), "tracker seeded with Ed's existing packs");
  ok((await page.textContent(".prompter")).includes("Your tracker is seeded"), "first run says the tracker is seeded");
  // 1. intake → one-line intent → one question
  await page.fill("#intake", "bird, seeds, whispering trees");
  await page.waitForTimeout(350);
  const line = (await page.textContent(".intentline")).replace(/\s+/g, " ");
  ok(/Folk & Americana/.test(line) && /bird \+ seed \+ tree/.test(line) && /Gentle 2\/5/.test(line) && /secular/.test(line), "intent read in one line: " + line);
  ok(await page.locator(".notice.question").count() === 1 && /Which album/.test(await page.textContent(".notice.question")), "exactly one question");
  await page.click('.notice.question button:has-text("Folk & Americana")');
  ok(await page.locator(".notice.question").count() === 0, "one tap answers it");
  // 2. the pack
  await page.click('button:has-text("Make the pack")');
  await page.waitForSelector(".pack");
  const promptText = (await page.locator(".pack .pblock").nth(0).locator(".prompttext").textContent()).trim();
  const lyricsText = (await page.locator(".pack .pblock").nth(1).locator(".prompttext").textContent()).trim();
  ok(promptText.includes("Sound-first, hear the sounds themselves") && /It continues “Seed of Potentiality”/.test(promptText), "pack: sound-first and continues the seeded song");
  ok(["[Verse 1]", "[Pre-Chorus]", "[Chorus]", "[Bridge]"].every((t) => lyricsText.includes(t)) && !promptText.includes("Lyrics:"), "lyrics with structure, separate from the prompt");
  await page.click('.pack button:has-text("Copy prompt")');
  ok((await clip()) === promptText, "Copy prompt copies exactly the prompt");
  await page.click('.pack button:has-text("Copy lyrics")');
  ok((await clip()) === lyricsText, "Copy lyrics copies exactly the lyrics");
  // one-tap correction: words ↔ instrumental
  await page.click(".ipart.k-words");
  await page.waitForTimeout(200);
  ok(/Instrumental/.test(await page.textContent(".intentline")) && await page.locator(".pack .pblock").count() === 1 && /\[00:00\]/.test(await page.textContent(".pack")), "tap: instrumental pack, no lyrics, a timeline");
  await page.click(".ipart.k-words");
  await page.waitForTimeout(200);
  ok(await page.locator(".pack .pblock").count() === 2, "tap again: lyrics back");
  // 3. into the album
  await page.click('.pack button:has-text("Add to Folk")');
  await page.waitForTimeout(400);
  let tr = await page.evaluate(() => window.__flowsmith.prompter.tracker);
  const added = tr.tracks.find((t) => t.album === "folk" && t.slot === 2);
  ok(added && added.status === "prompted" && added.versions.length === 1 && tr.queue.includes(added.id), "added to Folk #2, prompted, queued");
  ok(/In Folk #2/.test(await page.textContent(".pack")), "pack shows where it went");
  // 4. album tracker, status, refine → v2, compare, skill
  await tab("Albums");
  await page.waitForSelector(".slots");
  ok(await page.locator(".slots .slot").count() === 15, "15 slots by default");
  await page.click(".slot:not(.empty-slot) >> nth=1");
  await page.waitForSelector("#trackpanel");
  await page.click('.stepper button:has-text("Generated")');
  await page.waitForTimeout(200);
  ok((await page.evaluate(() => window.__flowsmith.prompter.tracker.tracks.find((t) => t.slot === 2 && t.album === "folk").status)) === "generated", "status stepper sets Generated");
  await page.click('.moves button:has-text("More wild")');
  ok((await page.inputValue("#refine")) === "more wild", "quick note fills the refine box");
  await page.click('#trackpanel button:has-text("Make v2")');
  await page.waitForSelector('.vseg button:has-text("v2")');
  tr = await page.evaluate(() => window.__flowsmith.prompter.tracker);
  const t2 = tr.tracks.find((t) => t.album === "folk" && t.slot === 2);
  ok(t2.versions.length === 2 && t2.versions[1].feedback === "more wild" && t2.versions[1].learned && t2.versions[1].prevHash === t2.versions[0].hash, "v2 sealed with what you heard and what was learned");
  ok(t2.status === "prompted" && tr.queue.includes(t2.id), "a refined song goes back to Prompted and the queue");
  ok(/Skill gained/.test(await page.textContent("#trackpanel")), "the skill is named on the version");
  await page.click('#trackpanel button:has-text("Compare with v1")');
  ok(await page.locator("#trackpanel ins.add").count() > 0, "compare shows what changed");
  await page.click('#trackpanel button:has-text("Check history")');
  await page.waitForSelector('.toast:has-text("History intact")');
  ok(true, "history verifies");
  await page.screenshot({ path: join(OUT, "p-albums.png"), fullPage: true });
  // 5. queue
  await tab("Queue");
  await page.waitForSelector(".queue");
  const qn = await page.locator(".queue .qitem").count();
  ok(qn === tr.queue.length && qn >= 5, `queue lists ${qn} songs in order`);
  await page.click('button:has-text("Copy everything")');
  const all = await clip();
  ok(/^01\. /.test(all) && all.includes("Lyrics:\n[Verse 1]") && all.includes("Timeline:"), "Copy everything: numbered prompts with lyrics, instrumentals with timelines");
  ok(await page.locator('button:has-text("Send to the Conductor")').count() === 0 && await page.locator('button:has-text("Copy Conductor job")').count() === 1, "no Conductor: copy the job instead");
  await page.click('button:has-text("Copy Conductor job")');
  const job = JSON.parse(await clip());
  ok(job.kind === "resonara.conductor.job" && job.songs.length === qn && job.songs.some((s) => /\nLyrics:\n\[Verse 1\]/.test(s.prompt)), "Conductor job: one song per queued pack, lyrics in the same box");
  const firstTitle = (await page.locator(".qitem b").first().textContent());
  await page.click('.qitem >> nth=0 >> button[aria-label^="Move"][aria-label$="down"]');
  ok((await page.locator(".qitem b").nth(1).textContent()).endsWith(firstTitle.slice(4)), "reorder the queue");
  await page.locator(".qitem").first().locator('button:has-text("Made in Flow")').click();
  ok(await page.locator(".queue .qitem").count() === qn - 1, "Made in Flow takes it off the queue");
  ok(await page.locator(".ticks input").count() === 8, "Conductor checklist");
  // 6. release gate (FLOWSMITH never publishes)
  await tab("Release");
  ok((await page.textContent(".prompter")).includes("never publishes"), "release says FLOWSMITH never publishes");
  ok(/Not ready yet/.test(await page.textContent(".gatecard")) && /terms items to verify/.test(await page.textContent(".gatecard")), "release gate locked until Kept and terms ticked");
  ok(await page.locator('option[value="published"][disabled]').count() === 9, "Published can't be picked on any of the 9 channels while the gate is shut");
  ok(await page.locator(".itinerary .itin .step").count() >= 20 && /Check you may put Flow Music songs on the stores/.test(await page.textContent(".itinerary")), "the release itinerary starts with checking Flow's terms");
  ok(await page.locator(".platforms .plat").count() === 16, "where the music can go: 11 platforms and 5 distributors");
  // 7. skills: quarantine → approved → lessons
  await tab("Skills");
  ok(await page.locator(".skills .lesson").count() === 1, "one skill waiting");
  await page.fill(".skills .lesson input", "Wild lives in the bow, not the volume");
  await page.click('.skills button:has-text("Approve")');
  await page.waitForTimeout(300);
  ok(await page.evaluate(() => window.__flowsmith.S.lessons.items.some((l) => l.status === "approved" && l.text === "Wild lives in the bow, not the volume")), "approved skill becomes a lesson Claude follows");
  // 8. five decors, batch album, Open in Studio
  await tab("Intake");
  await page.click('.modes button:has-text("Five decors")');
  await page.waitForSelector(".pack >> nth=4");
  const titles = await page.locator(".pack h2").allTextContents();
  ok(titles.length === 5 && new Set(titles).size === 5, "five decors, five titles");
  ok((await page.locator(".pack").allTextContents()).filter((x) => /instrumental · /.test(x)).length === 1, "only one decor is instrumental");
  await page.click('.modes button:has-text("Album batch")');
  await page.selectOption('label:has-text("Album") select', "pristine");
  await page.waitForSelector("details.packrow");
  const nb = await page.locator("details.packrow").count();
  ok(nb === 12, `batch fills the 12 free Instrumental slots (${nb})`);
  await page.click('button:has-text("Add all")');
  await page.waitForTimeout(800);
  tr = await page.evaluate(() => window.__flowsmith.prompter.tracker);
  ok(tr.tracks.filter((t) => t.album === "pristine").length === 15, "batch added: Instrumental album full (15/15)");
  await page.click('.modes button:has-text("One song")');
  await page.waitForSelector(".pack");
  await page.click('.pack button:has-text("Open in Studio")');
  await page.waitForSelector("#readout textarea");
  ok((await page.inputValue("#readout textarea")).includes("Sound-first") && (await page.textContent("#readout")).includes("From the Prompter"), "Open in Studio carries the pack");
  // 9. it survives a reload; phone layout
  await page.goto(BASE + "#prompter"); await page.reload();
  await page.waitForSelector("#intake");
  ok((await page.evaluate(() => window.__flowsmith.prompter.tracker.tracks.length)) === tr.tracks.length, "tracker saved on this device");
  await page.setViewportSize({ width: 360, height: 780 });
  for (const name of ["Intake", "Christmas", "Albums", "Queue", "Review", "Crew", "Release", "Skills"]) {
    await tab(name); await page.waitForTimeout(150);
    await noSideScroll(page, `phone Prompter ${name}`);
    await page.screenshot({ path: join(OUT, `p-phone-${name.toLowerCase()}.png`), fullPage: true });
  }
  await ctx.close();
}

// ---------- Run Q: the Prompter inside Claude: Polish with Claude (Pack writer) and Refine with Claude (Refiner) ----------
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  await ctx.addInitScript(MOCK);
  const page = await ctx.newPage(); watch(page, "Q");
  await page.goto(BASE + "#prompter");
  await page.waitForSelector("#intake", { timeout: 15000 });
  await page.waitForFunction(() => document.querySelector("#aiBadge")?.textContent.includes("your account"));
  await page.fill("#intake", "uproaring cheerful, rising of Christ");
  await page.press("#intake", "Enter");
  await page.waitForSelector(".pack");
  ok(await page.locator(".notice.question").count() === 0 && /Bible-rooted/.test(await page.textContent(".intentline")) && /Uproaring 5\/5/.test(await page.textContent(".intentline")), "the Rising: Bible-rooted, uproaring, no question");
  await page.click('.pack button:has-text("Polish with Claude")');
  await page.waitForSelector('.pack h2:has-text("Morning Breaks Open")');
  const pt = await page.locator(".pack .pblock").nth(0).locator(".prompttext").textContent();
  ok(/Sound-first/.test(pt) && /\bIt (continues|begins)\b/.test(pt), "Claude's pack keeps the sound-first and thread sentences (put back)");
  ok(/polished by Claude/.test(await page.textContent(".pack")), "marked as polished by Claude");
  const inputs = await page.evaluate(() => window.__inputs);
  ok(inputs.some((x) => x.includes("Role: Pack writer") && x.includes("Prompter playbook") && x.includes("hear just the sounds being played")), "Pack writer got Ed's directive");
  await page.click('.pack button:has-text("Add to Rock")');
  await page.waitForTimeout(400);
  await page.click('.pack button:has-text("Open")');
  await page.waitForSelector("#trackpanel");
  await page.fill("#refine", "rewrite the bridge about the empty tomb");
  await page.click('#trackpanel button:has-text("Refine with Claude")');
  await page.waitForSelector('.vseg button:has-text("v2")');
  const tp = await page.textContent("#trackpanel");
  ok(tp.includes("New bridge about the empty tomb") && tp.includes("The linen folded"), "Refiner's version saved as v2 with its change note");
  ok(await page.evaluate(() => window.__flowsmith.prompter.tracker.skills.some((s) => s.status === "pending" && /concrete image/.test(s.name))), "Refiner's skill waits for approval");
  ok((await page.evaluate(() => window.__calls)).filter((c) => c === "Pack" || c === "Refiner").length === 2, "Pack writer and Refiner each ran once");
  ok((await page.textContent("#storeBadge")).includes("Synced"), "Prompter data synced to Claude");
  await page.screenshot({ path: join(OUT, "q-prompter-claude.png"), fullPage: true });
  await ctx.close();
}

// ---------- Run R: the Crew (standalone): a song round from purpose to the next song's seed, then the daily practice ----------
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, permissions: ["clipboard-read", "clipboard-write"] });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await ctx.newPage(); watch(page, "R");
  await page.goto(BASE + "#prompter");
  await page.waitForSelector(".prompter .ptabs");
  await page.click('.ptabs button:has-text("Crew")');
  await page.waitForSelector(".crewtab");
  ok((await page.textContent(".crewtab")).includes("Open rounds"), "Crew starts in open rounds (no rules yet)");
  ok(await page.locator(".crewq").count() === 3, "three questions for you today");
  ok(await page.locator(".crewq").first().locator("button.btn.soft").count() >= 2, "each question comes with suggested answers");
  await page.fill("#crew-new", "gentle folk about a bird carrying a seed at dawn, with fiddle");
  await page.click('button:has-text("Open a round for this song")');
  await page.waitForSelector(".takes li");
  ok(await page.locator(".takes li").count() === 7, "every crew member gives a take");
  ok(/Moderator → Pack writer: Write v1/.test(await page.textContent(".board")), "the Moderator hands the first task to the Pack writer");
  await page.click('.board .task.open button:has-text("Do it")');
  await page.waitForFunction(() => /Pack writer → Critic: Check v1/.test(document.querySelector(".board")?.textContent || ""));
  ok(true, "the Pack writer hands its pack to the Critic");
  const r0 = await page.evaluate(() => window.__flowsmith.prompter.crew.rounds[0]);
  ok(r0.trackId && (await page.evaluate((id) => window.__flowsmith.prompter.tracker.tracks.some((t) => t.id === id && t.versions.length === 1), r0.trackId)), "v1 is a real song in the albums, queued");
  await page.locator('.board .task.open', { hasText: "Check v1" }).locator('button:has-text("Do it")').click();
  await page.waitForFunction(() => /Critic → You: Make/.test(document.querySelector(".board")?.textContent || "") || /Critic → Refiner: Fix/.test(document.querySelector(".board")?.textContent || ""));
  ok(/Critic → You: Make/.test(await page.textContent(".board")), "checks green: the Critic hands making it in Flow to you");
  ok(/Moderator → Release clerk: Plan the release/.test(await page.textContent(".board")), "the Release clerk gets the release plan");
  await page.locator('.board .task.open', { hasText: "Make" }).locator('button:has-text("Do it")').click();
  await page.waitForFunction(() => /Moderator → You: Rate/.test(document.querySelector(".board")?.textContent || ""));
  ok(true, "made in Flow: the Moderator asks you to rate it");
  await page.locator("#crew-learn .stars button").nth(3).click();
  await page.fill('#crew-learn input[aria-label="What worked"]', "The fiddle intro alone for two bars, close-miked");
  await page.fill('#crew-learn input[aria-label="Better way next time"]', "A slower chorus");
  await page.click('#crew-learn button:has-text("Close the round")');
  await page.waitForSelector('#crew-learn h3:has-text("Closed at 4/5")');
  const seed = await page.inputValue('#crew-learn textarea');
  ok(seed.startsWith("next in the thread:") && seed.includes("keep the fiddle intro") && seed.includes("try a slower chorus"), "the next song's seed keeps what worked and tries the better way");
  const cl = await page.textContent(".crewtab");
  ok(/Purpose: why this song exists/.test(cl) && /Release with intent/.test(cl) && /Task board: who tasks whom/.test(cl), "purpose card, task board and checklist are shown");
  await page.click('summary:has-text("Hand-off log")');
  await page.click('button:has-text("Check the log")');
  await page.waitForFunction(() => /The chain checks out/.test(document.querySelector(".crewtab")?.textContent || ""));
  ok(true, "the hand-off log verifies");
  // answer a question with a suggestion: it changes something and is logged
  const before = await page.evaluate(() => window.__flowsmith.prompter.crew.crew.questions.log.filter((l) => l.answer).length);
  await page.locator(".crewq:not(.done)").first().locator("button.btn.soft").first().click();
  await page.waitForFunction((n) => window.__flowsmith.prompter.crew.crew.questions.log.filter((l) => l.answer).length > n, before);
  ok(true, "answering a question is logged for the question research");
  await page.click('#crew-learn button:has-text("Start the next song with this")');
  await page.waitForFunction(() => document.querySelector("#intake")?.value.startsWith("next in the thread:"));
  ok(true, "the seed lands in the Intake for the next song");
  await page.reload();
  await page.waitForSelector(".prompter .ptabs");
  ok((await page.evaluate(async () => { await window.__flowsmith.prompter.crew.ensure(); return window.__flowsmith.prompter.crew.rounds.length; })) === 1, "the crew round is saved on this device");
  await ctx.close();
  // phone: no sideways scroll
  const ctx2 = await browser.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true });
  await ctx2.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const ph = await ctx2.newPage(); watch(ph, "R-phone");
  await ph.goto(BASE + "#prompter");
  await ph.waitForSelector(".prompter .ptabs");
  await ph.click('.ptabs button:has-text("Crew")');
  await ph.waitForSelector(".crewtab");
  await ph.fill("#crew-new", "uproaring rock, the shell breaks open");
  await ph.click('button:has-text("Open a round for this song")');
  await ph.waitForSelector(".board .task");
  await noSideScroll(ph, "phone Crew");
  await ph.screenshot({ path: join(OUT, "r-phone-crew.png"), fullPage: true });
  await ctx2.close();
}

// ---------- Run S: the Crew inside Claude: the Moderator runs the round, the Coach sharpens the questions ----------
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  await ctx.addInitScript(MOCK);
  const page = await ctx.newPage(); watch(page, "S");
  await page.goto(BASE + "#prompter");
  await page.waitForSelector(".prompter .ptabs", { timeout: 15000 });
  await page.waitForFunction(() => document.querySelector("#aiBadge")?.textContent.includes("your account"));
  await page.click('.ptabs button:has-text("Crew")');
  await page.waitForSelector(".crewtab");
  await page.fill("#crew-new", "gentle folk at dawn with fiddle");
  await page.click('button:has-text("Open a round for this song")');
  await page.waitForSelector(".takes li");
  await page.click('button:has-text("Run the round with Claude")');
  await page.waitForFunction(() => /\(Claude\)/.test(document.querySelector(".board")?.textContent || ""));
  const board = await page.textContent(".board");
  ok(/Release clerk → You: Your call: Post the Short/.test(board), "Claude's posting task was sent to you, not an agent");
  ok(/Critic → Pack writer: Name the room/.test(board), "Claude's agent-to-agent task is on the board");
  ok((await page.textContent(".takes")).includes("Open on the fiddle alone."), "Claude's takes replace the engine's");
  const mod = (await page.evaluate(() => window.__inputs)).find((x) => x.includes("Role: Moderator"));
  ok(mod && mod.includes("Only Ed spends Flow Music credits") && /<<<\ngentle folk at dawn/.test(mod), "the Moderator got the gate and Ed's words fenced");
  await page.click('button:has-text("Sharpen with Claude")');
  await page.waitForFunction(() => /Which song would you play a friend first/.test(document.querySelector(".crewpractice")?.textContent || ""));
  ok(true, "the Coach's sharper questions are shown");
  await page.locator(".crewq:not(.done)", { hasText: "Which song would you play a friend first" }).locator('button:has-text("The newest")').click();
  await page.waitForSelector('.crewq.done button:has-text("Good question")');
  await page.locator(".crewq.done", { hasText: "Which song would you play" }).locator('button:has-text("Good question")').click();
  await page.waitForFunction(() => (window.__flowsmith.prompter.crew.crew.questions.custom || []).length === 1);
  ok(true, "a thumbs-up keeps Claude's question in the bank");
  ok((await page.evaluate(() => window.__calls)).filter((c) => c === "Moderator" || c === "Coach").length === 2, "the Moderator and the Coach each ran once, on a click");
  await page.screenshot({ path: join(OUT, "s-crew-claude.png"), fullPage: true });
  await ctx.close();
}

// ---------- Run V: Genres, Lyria 4 remix and Sparks (v1.11) ----------
{
  const { unzip } = await import("../assets/js/stems.js");
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, acceptDownloads: true, permissions: ["clipboard-read", "clipboard-write"] });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await ctx.newPage(); watch(page, "V");
  const clip = () => page.evaluate(() => navigator.clipboard.readText());
  await page.goto(BASE + "#studio"); await page.waitForSelector(".pad");
  // Sparks: the first open of the day says so; the ⚡ count clears once they're seen
  await page.waitForSelector('.toast:has-text("3 new sparks today")', { timeout: 8000 });
  ok((await page.textContent("#sparkN")) === "3", "⚡ shows 3 new sparks");
  await page.click('.toastbtn:has-text("Open")');
  await page.waitForSelector(".dlgbox .spark");
  ok(await page.locator(".dlgbox .spark").count() === 3, "the panel shows today's three sparks");
  ok((await page.locator(".dlgbox .spark .lane").allTextContents()).join("|") === "Add this|Remix it|Lyria 4 move", "one per lane");
  await page.waitForFunction(() => document.querySelector("#sparkN").hidden);
  ok(true, "the count clears once they're seen");
  const first = page.locator(".dlgbox .spark").first();
  const firstId = await first.getAttribute("data-spark");
  await first.locator('button:has-text("Copy")').first().click();
  ok((await clip()) === (await first.locator(".snip").textContent()), "Copy copies the paste-ready line");
  await first.locator('button:has-text("Not for me")').click();
  await page.waitForFunction((id) => document.querySelector(".dlgbox .spark")?.dataset.spark !== id, firstId);
  ok(true, "Not for me swaps in another spark");
  await page.click('.toastbtn:has-text("Undo")');
  await page.waitForFunction((id) => document.querySelector(".dlgbox .spark")?.dataset.spark === id, firstId);
  ok(true, "Undo brings it back");
  await page.locator(".dlgbox .spark").nth(2).locator('button:has-text("Save")').click();
  await page.waitForSelector('.dlgbox .spark button:has-text("Saved ✓")');
  ok(await page.evaluate(() => window.__flowsmith.S.snippets.items.some((x) => x.group === "Sparks")), "Save files it under My snippets → Sparks");
  await page.keyboard.press("Escape");
  await page.waitForTimeout(400);
  await page.reload(); await page.waitForSelector(".pad"); await page.waitForTimeout(1800);
  ok(await page.locator('.toast:has-text("new sparks")').count() === 0 && await page.evaluate(() => document.querySelector("#sparkN").hidden), "after a reload: no second alert today, nothing new");
  // Genres: folders for every genre and subgenre
  await page.goto(BASE + "#library");
  await page.click('.cat:has-text("Genres")');
  await page.waitForSelector(".gfolder");
  ok(await page.locator(".gfolder").count() === 33 && (await page.textContent(".atlastop")).includes("288 subgenres"), "33 genre folders, 288 subgenres");
  await page.click('.gfolder[data-genre="hip-hop"]');
  await page.waitForSelector(".subcard");
  ok(await page.locator(".subcard").count() === 14, "Hip-hop opens to its 14 subgenres");
  const boom = page.locator('.subcard[data-sub="boom-bap"]');
  await boom.locator('button:has-text("Copy prompt")').click();
  const boomPrompt = await clip();
  ok(boomPrompt.startsWith("Boom bap, ") && boomPrompt === (await boom.locator(".snip").first().textContent()), "Copy prompt copies the folder's prompt");
  await boom.locator('button:has-text("Open in Studio")').click();
  await page.waitForSelector("#readout textarea");
  ok((await page.inputValue("#readout textarea")) === boomPrompt && await page.evaluate(() => window.__flowsmith.S.st.chips.includes("g-boom-bap") && window.__flowsmith.S.st.bpm === 90), "Open in Studio loads the prompt, the Boom bap pad and 90 BPM");
  await page.fill("#readout input.title", "Corner Store");
  await page.click('button:has-text("Save as new song")'); await page.waitForTimeout(500);
  // the remix builder on a saved song
  await page.goto(BASE + "#songs"); await page.waitForSelector(".folder"); await page.click(".folder"); await page.waitForSelector(".vbtn");
  await page.click('.detail button:has-text("Remix with Lyria 4")');
  await page.waitForSelector(".remix .remixout");
  ok((await page.textContent(".remixout")).startsWith("Turn the whole song into jazz rap: keep the melody"), "the builder starts on the flip of this song's folder (boom bap → jazz rap)");
  await page.selectOption('select[aria-label="Remix move"]', "section");
  await page.fill('input[aria-label="To (m:ss)"]', "1:20");
  ok((await page.textContent(".remix .problems")).includes("5 seconds"), "a 5-second window is flagged");
  await page.fill('input[aria-label="To (m:ss)"]', "1:45");
  ok(await page.locator(".remix .problems").count() === 0 && (await page.textContent(".remixout")).startsWith("From 1:15 to 1:45 (the bridge), "), "a 30-second section edit reads like Google's example");
  await page.click('.remix button:has-text("Copy")');
  ok((await clip()) === (await page.textContent(".remixout")), "Copy copies the remix text");
  await page.click('.remix button:has-text("Add to this song")');
  await page.waitForSelector('.nitem .k-remix');
  ok((await page.textContent(".nextcol")).includes("Remix (Lyria 4)") && (await page.textContent(".nextcol")).includes("From 1:15 to 1:45"), "the remix lands in the song's Next column");
  await page.keyboard.press("Escape");
  // search across every subgenre, then open its folder
  await page.goto(BASE + "#library");
  await page.fill('input[aria-label="Search the library"]', "cello");
  await page.waitForTimeout(200);
  const hits = await page.locator(".subcard").count();
  ok(hits >= 3, `search finds subgenres with cello (${hits})`);
  await page.locator('.subcard button:has-text("Open its folder")').first().click();
  await page.waitForSelector(".subcard.focus");
  ok((await page.inputValue('input[aria-label="Search the library"]')) === "" && await page.locator(".subcard.focus").count() === 1, "Open its folder clears the search and marks the folder");
  // everything as folders, with your song filed in its subgenre
  await page.click('button:has-text("← All genres")');
  const [dl] = await Promise.all([page.waitForEvent("download"), page.click('button:has-text("Download all as folders")')]);
  const entries = await unzip(new Uint8Array(readFileSync(await dl.path())));
  ok(dl.suggestedFilename() === "FLOWSMITH Genres.zip" && entries.filter((e) => e.name.endsWith("/prompt.txt")).length === 288, `the zip holds 288 subgenre folders (${entries.length} files)`);
  const mine = entries.find((e) => /\/\d\d - Boom bap\/My songs\/Corner Store\.txt$/.test(e.name));
  ok(mine && new TextDecoder().decode(mine.data).startsWith("Boom bap, "), "your saved song sits in Boom bap/My songs");
  // a whole album into one subgenre
  await page.goto(BASE + "#studio"); await page.waitForSelector(".pad");
  await page.click('.seg button:has-text("Album (1–20 songs)")');
  await page.fill('input[aria-label="How many songs"]', "3"); await page.press('input[aria-label="How many songs"]', "Tab");
  await page.click('button:has-text("Plan it")'); await page.waitForSelector(".track");
  await page.locator('input[aria-label="Album title"]').fill("Night Bus");
  await page.click('button:has-text("Save album (3 folders)")'); await page.waitForTimeout(800);
  await page.goto(BASE + "#library"); await page.fill('input[aria-label="Search the library"]', ""); await page.waitForSelector(".atlastop");
  await page.click('button:has-text("Remix a whole album")');
  await page.waitForSelector(".remix .remixout");
  const albumText = await page.textContent(".remixout");
  ok(albumText.startsWith("Remix “Night Bus” into ") && /\n01 [^\n]+\nTurn the whole song into/.test(albumText) && /\n03 /.test(albumText), "album remix: one line per song, in order");
  await page.click('.remix button:has-text("Add to every song")');
  await page.waitForSelector('.toast:has-text("Next column of 3 songs")');
  ok(true, "the album remix lands in all 3 songs' Next columns");
  await page.keyboard.press("Escape");
  await page.screenshot({ path: join(OUT, "v-genres.png") });
  // phone: the ⚡ button fits the header, the folders fit the screen
  await page.setViewportSize({ width: 360, height: 780 });
  await page.goto(BASE + "#library"); await page.waitForSelector(".gfolder"); await page.waitForTimeout(200);
  await noSideScroll(page, "phone genres");
  await page.click('.gfolder[data-genre="folk"]'); await page.waitForSelector(".subcard");
  await noSideScroll(page, "phone genre folder");
  await page.click("#sparkBtn"); await page.waitForSelector(".dlgbox .spark");
  await noSideScroll(page, "phone sparks");
  await page.screenshot({ path: join(OUT, "v-phone-sparks.png") });
  await ctx.close();
}

// ---------- Run X: the Christmas albums, one song at a time → Review & file (OPFS stand-in folders) → release production ----------
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, permissions: ["clipboard-read", "clipboard-write"] });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await ctx.newPage(); watch(page, "X");
  const clip = () => page.evaluate(() => navigator.clipboard.readText());
  const tab = (name) => page.click(`.ptabs button:has-text("${name}")`);
  const trk = () => page.evaluate(() => window.__flowsmith.prompter.tracker);
  await page.goto(BASE + "#prompter");
  await page.waitForSelector("#intake", { timeout: 15000 });
  await tab("Christmas");
  await page.click('button:has-text("Use the Christmas albums")');
  await page.waitForSelector(".lanes");
  let tr = await trk();
  ok(await page.locator(".lanes .lane").count() === 5, "five albums, in order");
  ok(tr.albumNames.folk === "Seed of Potentiality: A Christmas Eve Journey" && tr.albumNames.pristine === "Wild Songs, No Words", "the lanes carry the album titles");
  const lan = tr.tracks.find((t) => t.xmas?.album === 1 && t.xmas?.no === 2);
  ok(lan && lan.title === "Lanterns on the Treeline" && lan.status === "kept" && lan.doNotRegenerate && lan.decided?.keep.join() === "1,2", "Lanterns on the Treeline is kept (both takes, Ed's decision), never sent again unasked");
  ok(tr.tracks.filter((t) => t.xmas?.album === 5 && t.versions.length).length === 15, "Album 5's 15 prompts are in place");
  ok(/Album 5: Wild Songs, No Words/.test(await page.textContent(".xalbum h2")) && /Next: 01 - Springtails on the Snow/.test(await page.textContent("#nextsong")) && await page.locator('.lane:has-text("Wild Songs, No Words") .pill:text-is("now")').count() === 1, "Album 5 opens first, at Springtails on the Snow, while Album 1 waits for its pack (Ed: start Album 5 now)");
  await page.click('.lane button:has-text("Seed of Potentiality")');
  await page.waitForSelector('.xalbum h2:has-text("Album 1:")');
  ok(/Track 1 has no prompt in FLOWSMITH yet/.test(await page.textContent(".xalbum")), "Album 1 waits for its pack (songs are made in order)");
  ok(await page.locator('.xalbum button:has-text("File the kept takes")').count() === 1 && await page.locator('.xalbum button:has-text("Review the takes")').count() === 0, "the kept song offers File the kept takes");
  // Ed kept both takes of Lanterns in chat: picking its two files carries that decision onto them
  {
    const mp3buf = readFileSync(join(root, "tests", "fixtures", "tuner-436.mp3"));
    const [fc] = await Promise.all([page.waitForEvent("filechooser"), page.click('.xalbum button:has-text("File the kept takes")')]);
    await fc.setFiles([{ name: "Lanterns on the Treeline.mp3", mimeType: "audio/mpeg", buffer: mp3buf }, { name: "Lanterns on the Treeline (2).mp3", mimeType: "audio/mpeg", buffer: mp3buf }]);
    await page.waitForSelector("#rv-2 .rvcarried");
    ok(/You decided in chat on 2026-12-19: take 1 kept, take 2 kept/.test(await page.textContent("#rv-2")) && await page.locator('#rv-2 button:has-text("Kept ✓")').count() === 2, "your chat decision arrives: both takes of Lanterns kept, still changeable");
    ok(/1 song ready: 02 - Lanterns on the Treeline/.test(await page.textContent("#rvfile")), "Lanterns is ready to file on the Desktop");
    await page.waitForFunction(() => { const t = window.__flowsmith.prompter.tracker.tracks.find((x) => x.xmas?.album === 1 && x.xmas?.no === 2); return t?.keptTakes?.length === 2 && t.keptTakes.every((k) => k.plays); }, null, { timeout: 15000 }).catch(() => {});
    const lk = (await trk()).tracks.find((t) => t.xmas?.album === 1 && t.xmas?.no === 2);
    ok(lk.status === "kept" && lk.keptTakes?.length === 2 && lk.keptTakes.every((k) => k.plays), `both kept takes are measured and recorded on the song (${JSON.stringify(lk.keptTakes)})`);
    await tab("Christmas");
  }
  // paste Album 1's pack (a two-song excerpt)
  await page.click('summary:has-text("Paste Album 1")');
  await page.fill("#packpaste", "1. Seed of Potentiality\nWarm acoustic folk, fingerpicked guitar and soft harmonium on Christmas Eve. It begins the Seed of Potentiality thread. Sound-first, hear the sounds themselves: strings and breath. 84 BPM in D major.\nLyrics:\n[Verse 1]\nA seed beneath the snow\n[Chorus]\nGrow, grow\n\n3. Snow on the Porch Light\nGentle folk waltz with mandolin. It continues “Lanterns on the Treeline”: now the porch. Sound-first, hear the sounds themselves: mandolin tremolo. 90 BPM in G major.\nLyrics:\n[Verse 1]\nThe porch light hums\n");
  await page.click('button:has-text("Read it")');
  await page.waitForSelector(".parsed li");
  ok(await page.locator(".parsed li").count() === 2 && /Track 2 is missing/.test(await page.textContent(".xalbum")), "the paste is read into numbered songs; the gap is named (track 2 is already made)");
  await page.click('button:has-text("Put 2 songs in Album 1")');
  await page.waitForSelector("#nextsong");
  ok(/Next: 01 - Seed of Potentiality/.test(await page.textContent("#nextsong")), "Album 1's next song is track 1");
  ok(await page.locator('.lane:has-text("Seed of Potentiality") .pill:text-is("now")').count() === 1, "once its pack is in, Album 1 is next again");
  await page.click('#nextsong button:has-text("Copy Conductor job")');
  let job = JSON.parse(await clip());
  ok(job.confirmEach === true && job.songs.length === 1 && job.songs[0].no === 1 && job.album.no === 1 && job.album.folder === "Seed of Potentiality A Christmas Eve Journey", "one song at a time: the job holds track 1 only, asks before sending, files into the album's own folder");
  ok(/\nLyrics:\n\[Verse 1\]/.test(job.songs[0].prompt), "the lyrics ride in the same box");
  // Album 5: its first creature
  await page.click('.lane button:has-text("Wild Songs, No Words")');
  await page.waitForSelector('#nextsong:has-text("Springtails on the Snow")');
  await page.click('#nextsong button:has-text("Copy Conductor job")');
  job = JSON.parse(await clip());
  ok(job.songs[0].no === 1 && job.songs[0].title === "Springtails on the Snow" && job.album.folder === "Wild Songs, No Words" && job.album.no === 5, "Album 5 starts at track 1, Springtails on the Snow");
  // the Conductor files song 1 → it becomes made
  await page.evaluate(() => window.__flowsmith.prompter.onConductor({ album: { path: "Flow Music Albums/Wild Songs, No Words" }, songs: [{ no: 1, status: "filed", takes: [{ k: 1, title: "Springtails", url: "https://www.flowmusic.app/song/a", file: "take 1 - Springtails.mp3" }] }] }));
  await page.waitForSelector('#nextsong:has-text("The Winter Moth")');
  ok((await trk()).tracks.find((t) => t.xmas?.album === 5 && t.xmas?.no === 1).status === "generated", "a song the Conductor filed is marked made; the next in order is The Winter Moth");
  await page.screenshot({ path: join(OUT, "x-christmas.png"), fullPage: true });
  // stand-in folders (OPFS): Downloads/Flow Music Albums/<album>/01 - …/ and a Desktop
  await page.evaluate(async () => {
    const root = await navigator.storage.getDirectory();
    const mp3 = new Uint8Array(await (await fetch("/tests/fixtures/tuner-436.mp3")).arrayBuffer());
    const put = async (dir, name, data) => { const w = await (await dir.getFileHandle(name, { create: true })).createWritable(); await w.write(data); await w.close(); };
    const album = await (await root.getDirectoryHandle("dl", { create: true })).getDirectoryHandle("Wild Songs, No Words", { create: true });
    const song = await album.getDirectoryHandle("01 - Springtails on the Snow", { create: true });
    await put(song, "take 1 - Springtails.mp3", mp3);
    await put(song, "take 2 - Springtails II.mp3", new TextEncoder().encode("not really audio"));
    await put(song, "prompt.txt", "Bright kalimba solo…");
    await put(song, "links.txt", "https://www.flowmusic.app/song/a\n");
    const desktop = await root.getDirectoryHandle("Desktop", { create: true });
    window.showDirectoryPicker = async (o) => (o?.mode === "readwrite" ? desktop : album);
  });
  await tab("Review");
  await page.click('button:has-text("Open an album folder")');
  await page.waitForSelector("#rv-1");
  await page.waitForFunction(() => /plays/.test(document.querySelector("#rvm-1-1")?.textContent || "") && /✗/.test(document.querySelector("#rvm-1-2")?.textContent || ""), null, { timeout: 15000 });
  ok(/✓ plays · 0:12/.test(await page.textContent("#rvm-1-1")), "take 1 is decoded on the device: it plays, 0:12");
  ok(/✗/.test(await page.textContent("#rvm-1-2")), "a take that won't decode is flagged");
  ok(await page.locator("#rv-1 audio").count() === 2, "a player for every take (press play)");
  ok(/Wild Songs, No Words/.test(await page.textContent(".review h2")), "the folder is matched to Album 5");
  await page.click('button[aria-label="Keep take 1 of Springtails on the Snow"]');
  await page.click('button[aria-label="Dispose take 2 of Springtails on the Snow"]');
  await page.waitForSelector('#rvo-1:has-text("kept")');
  tr = await trk();
  ok(tr.tracks.find((t) => t.xmas?.album === 5 && t.xmas?.no === 1).status === "kept", "keeping a take keeps the song");
  ok(/1 song ready: 01 - Springtails on the Snow/.test(await page.textContent("#rvfile")), "one song ready to file");
  await page.click('button:has-text("File them on my Desktop")');
  await page.waitForSelector('#rvfile:has-text("re-checked on disk")', { timeout: 15000 });
  const disk = await page.evaluate(async () => {
    const root = await navigator.storage.getDirectory();
    const al = await (await (await root.getDirectoryHandle("Desktop")).getDirectoryHandle("Flow Music Albums")).getDirectoryHandle("Wild Songs, No Words");
    const so = await al.getDirectoryHandle("01 - Springtails on the Snow");
    const names = []; for await (const [n] of so.entries()) names.push(n);
    const m = JSON.parse(await (await (await al.getFileHandle("manifest.json")).getFile()).text());
    const txt = await (await (await al.getFileHandle("manifest.txt")).getFile()).text();
    const dl = await (await (await root.getDirectoryHandle("dl")).getDirectoryHandle("Wild Songs, No Words")).getDirectoryHandle("01 - Springtails on the Snow");
    const left = []; for await (const [n] of dl.entries()) left.push(n);
    return { names: names.sort(), m, txt, left: left.sort(), size: (await (await so.getFileHandle("take 1 - Springtails.mp3")).getFile()).size };
  });
  ok(disk.names.join() === "links.txt,prompt.txt,take 1 - Springtails.mp3" && disk.size === 193141, `Desktop › Flow Music Albums › Wild Songs, No Words › 01 - Springtails on the Snow holds the kept take, prompt and links (${disk.names})`);
  ok(disk.m.stage === "filed" && disk.m.verified && disk.m.album.no === 5 && disk.m.tracks[0].takes[0].verified && disk.m.tracks[0].takes[0].duration === "0:12" && disk.m.tracks[0].takes[1].review === "dispose" && !disk.m.tracks[0].takes[1].saved, "the album manifest: kept take saved, re-decoded from disk and verified; the disposed take not filed");
  ok(/Stage: filed/.test(disk.txt), "manifest.txt written beside it");
  ok(disk.left.length === 4, "nothing deleted: the disposed take is still in Downloads");
  ok((await trk()).tracks.find((t) => t.xmas?.album === 5 && t.xmas?.no === 1).filed?.verified, "the song is marked filed and verified");
  await page.screenshot({ path: join(OUT, "x-review.png"), fullPage: true });
  // filing again changes nothing on disk ("already there")
  await page.click('button:has-text("File them on my Desktop")');
  await page.waitForSelector('#rvfile:has-text("already there")', { timeout: 15000 });
  ok(true, "filing twice finds the files already there (no duplicates)");
  // the Dashboard: Review & file wrote a "kept" event with the checked Desktop path (the operations log)
  await page.goto(BASE + "#dashboard");
  await page.waitForSelector(".dash .big");
  ok(/40 of 75 songs made/.test(await page.textContent(".dash .big")), `the Dashboard counts the filed song (${await page.textContent(".dash .big")})`);
  await page.click('.dash button.tile:has-text("Albums")'); await page.click('.dash .row:has-text("Wild Songs, No Words")');
  const row1 = await page.locator('.dash .row:has-text("Springtails on the Snow")').textContent();
  ok(/Kept/.test(row1) && /0:12/.test(row1), `Album 5's playlist shows Springtails kept, 0:12 (${row1})`);
  await page.click('.dash .row:has-text("Springtails on the Snow")');
  ok(/✓ On your Desktop: Flow Music Albums\/Wild Songs, No Words\/01 - Springtails on the Snow\/take 1 - Springtails.mp3/.test(await page.textContent(".dash")), "the song page shows the checked Desktop path");
  ok(/Review & file/.test(await page.textContent(".dash")) || /you kept/.test(await page.textContent(".dash")), "its history says it was kept");
  await page.goto(BASE + "#prompter"); await page.waitForSelector(".ptabs");
  // album complete → FLOWSMITH asks to start release production
  await page.evaluate(() => { const T = window.__flowsmith.prompter.tracker; for (const t of T.tracks) if (t.xmas?.album === 5) { t.status = "kept"; t.filed = { verified: true }; } });
  await tab("Christmas");
  await page.waitForSelector(".notice.complete");
  ok(/Album 5, Wild Songs, No Words, is complete/.test(await page.textContent(".notice.complete")), "a complete album asks: start its release production now?");
  await page.click('.notice.complete button:has-text("Start release production")');
  await page.waitForSelector(".itinerary");
  tr = await trk();
  ok(tr.release.pristine.production.startedAt && tr.release.pristine.steps.start.ok, "pressing Start records it and opens the itinerary");
  ok(/Started/.test(await page.textContent(".itinerary")), "the itinerary says production started");
  await page.click('.itinerary button:has-text("Copy release kit")');
  const kit = await clip();
  ok(kit.includes("Album 5: Wild Songs, No Words") && kit.includes("Primary genre: Holiday") && kit.includes("Untick TIDAL") && kit.includes("[ED: artist name]"), "the release kit is ready to copy, unknowns marked for Ed");
  await page.selectOption('.itinerary label:has-text("Route") select', "A");
  await page.waitForTimeout(200);
  ok(!/Upload to the distributor/.test(await page.textContent(".itinerary")), "route A (free channels only) hides the store steps");
  await page.fill('.itinerary input[type="date"]', "2027-11-05");
  await page.locator('.itinerary input[type="date"]').dispatchEvent("change");
  await page.waitForSelector('.itinerary:has-text("Upload by 2027-10-15")');
  ok(true, "a release date gives the upload and pitch deadlines");
  await page.locator(".itinerary .step").first().locator('input[type="checkbox"]').check();
  await page.waitForTimeout(250);
  ok((await trk()).releaseOnce.steps["flow-rights"].ok, "ticking a once-only step saves it for all five albums");
  ok(await page.locator('.itinerary a[href^="https://"]').count() >= 10, "every step links what's needed");
  await page.screenshot({ path: join(OUT, "x-release.png"), fullPage: true });
  await page.setViewportSize({ width: 360, height: 780 });
  for (const name of ["Christmas", "Review", "Release"]) {
    await tab(name); await page.waitForTimeout(200);
    ok(await page.evaluate(() => { const bar = document.querySelector(".prompter .ptabs"), b = bar.querySelector('[aria-selected="true"]'); const r = b.getBoundingClientRect(), q = bar.getBoundingClientRect(); return r.left >= q.left - 1 && r.right <= q.right + 1; }), `phone: the open tab (${name}) is in view in the tab bar`);
    await noSideScroll(page, `phone ${name}`);
    await page.screenshot({ path: join(OUT, `x-phone-${name.toLowerCase()}.png`), fullPage: true });
  }
  await ctx.close();
}

// ---------- Run Y: the Dashboard (albums, songs, activity, credits, how it works), the phone link, notes for the filer ----------
{
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, acceptDownloads: true });
  await ctx.route(/fonts\.(googleapis|gstatic)\.com/, (r) => r.abort());
  const page = await ctx.newPage(); watch(page, "Y");
  await page.goto(BASE + "#dashboard");
  await page.waitForSelector(".dash .big", { timeout: 15000 });
  ok((await page.textContent(".dash .big")) === "39 of 75 songs made", "Dashboard home: 39 of 75 (Ed's count on 2026-12-20)");
  ok(/Album 3, track 9: download failed/.test(await page.textContent(".dash .next")), "Next: Album 3 track 9's failed download");
  ok(await page.locator(".dash button.tile").count() === 5 && /Albums.*Songs.*Activity.*Credits & Release.*How it works/s.test(await page.textContent(".dash .tiles")), "five sections to tap into");
  ok(await page.locator('.tabs a[href="#dashboard"][aria-current="page"]').count() === 1, "the Dashboard tab is lit");
  await page.click('.dash button.tile:has-text("Albums")');
  ok(await page.locator(".dash .row").count() === 5, "Albums: five albums");
  await page.click('.dash .row:has-text("Electric Reindeer Heart")');
  ok(await page.locator(".dash .row").count() === 15 && /Problem/.test(await page.locator(".dash .row").nth(8).textContent()), "Album 3's playlist: 15 tracks, track 9 shows its problem");
  ok(/Total \(0 of 15 lengths known\)/.test(await page.textContent(".dash .total")), "the total says how many lengths are known");
  await page.click(".dash .back"); await page.click(".dash .back");
  await page.click('.dash button.tile:has-text("Songs")');
  ok(/Needs you \(1\)/.test(await page.textContent(".dash .seg")), "Songs: 1 needs you");
  await page.click('.dash .seg button:has-text("All")');
  await page.fill('.dash input[type="search"]', "mouse");
  await page.waitForTimeout(150);
  ok(await page.locator(".dash .row").count() === 1, "search finds a song");
  await page.click('.dash .row:has-text("Mouse Beneath the Snow")');
  const [dl1] = await Promise.all([page.waitForEvent("download"), page.click('.dash button:has-text("I\'m making this one now")')]);
  const nm = JSON.parse(readFileSync(await dl1.path(), "utf8"));
  ok(/^flowsmith-filer-now-making-.*\.json$/.test(dl1.suggestedFilename()) && nm.format === "flowsmith.filer-message/1" && nm.kind === "now-making" && nm.nowMaking.albumNo === 5 && nm.nowMaking.no === 5, "I'm making this one now → a note the filer reads from Downloads");
  await page.click(".dash .back"); await page.click(".dash .back");
  await page.click('.dash button.tile:has-text("How it works")');
  const [dl2] = await Promise.all([page.waitForEvent("download"), page.click('.dash button:has-text("Send the song list to the filer")')]);
  const rt = JSON.parse(readFileSync(await dl2.path(), "utf8"));
  ok(rt.kind === "routes" && rt.routes.albums.length === 5 && rt.routes.albums[4].songs.length === 15 && rt.routes.albums[0].songs.some((x) => x.title === "Lanterns on the Treeline"), "Send the song list → every title FLOWSMITH knows");
  await page.click(".dash .back");
  for (const t of ["Activity", "Credits & Release"]) { await page.click(`.dash button.tile:has-text("${t}")`); await page.waitForSelector(`.dash h2:has-text("${t}")`); await page.click(".dash .back"); }
  ok(true, "Activity and Credits & Release open");
  // the phone link: the filer's status and events from the relay (mocked here), read-only, key out of the address bar
  const RELAY = "https://abcdefghijklmnop.supabase.co/functions/v1/flowsmith-relay";
  const now = new Date().toISOString();
  await ctx.route(RELAY + "/**", (r) => {
    const auth = r.request().headers().authorization;
    if (auth !== "Bearer viewer-token-0123456789abcdef") return r.fulfill({ status: 401, body: "{}" });
    if (r.request().url().endsWith("/v1/view/status")) return r.fulfill({ contentType: "application/json", body: JSON.stringify({ devices: [{ state: "connected", lastSync: now, summary: { on: true, heartbeatAt: now, lastFiled: { title: "Aurora Rise", at: now }, unsorted: 2, maybe: 0, counts: { filed: 3 } } }] }) });
    return r.fulfill({ contentType: "application/json", body: JSON.stringify({ events: [{ format: "flowsmith.ops-event/1", id: "relay-ev-1", at: now, type: "filed", source: "filer", album: { no: 4, title: "Aurora Over the Pines" }, track: { no: 2, title: "Aurora Rise" }, take: { k: 1, seconds: 200 }, path: "Flow Music Albums/Aurora Over the Pines/02 - Aurora Rise/Review/take 1 - Aurora Rise.mp3", verified: true }] }) });
  });
  await page.goto(BASE + `#dashboard&relay=${encodeURIComponent(RELAY)}&view=viewer-token-0123456789abcdef`);
  await page.waitForFunction(() => /40 of 75/.test(document.querySelector(".dash .big")?.textContent || ""), null, { timeout: 8000 });
  ok(true, "the phone link adds the computer's filings (40 of 75)");
  ok(await page.evaluate(() => location.hash) === "#dashboard", "the key doesn't stay in the address bar");
  ok(/Filer: on/.test(await page.textContent(".dash .pills")) && /Remote link: connected/.test(await page.textContent(".dash .pills")), "filer on, remote link connected");
  ok(/2 downloads need you/.test(await page.textContent(".dash")), "Unsorted downloads are counted on the phone");
  await page.setViewportSize({ width: 360, height: 780 });
  await page.waitForTimeout(250);
  await noSideScroll(page, "phone dashboard");
  ok(await page.locator('.botnav a[href="#dashboard"]').isVisible(), "the bottom bar has Albums (the Dashboard)");
  await page.screenshot({ path: join(OUT, "y-phone-dashboard.png"), fullPage: true });
  await ctx.close();
}

await browser.close();
server.kill();
for (const e of errors) console.log("  ERROR", e);
console.log(`smoke: ${pass} passed, ${fail} failed, ${errors.length} page errors`);
process.exit(fail || errors.length ? 1 : 0);
