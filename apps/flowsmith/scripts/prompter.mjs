// FLOWSMITH Prompter from the terminal: intake in, Flow-Music-ready pack out (the same engine as the app).
//   npm run prompter -- "bird, seeds, whispering trees"
//   npm run prompter -- "violin, wild, no words" --refine "more pristine, slower"
//   npm run prompter -- "uproaring cheerful, rising of Christ" --five
//   npm run prompter -- "bird, seeds, whispering trees" --batch 16 --album folk
// Options: --album <folk|jazz|rock|electronic|pristine>  --bible <album>  --seed <n>  --json
// Nothing is sent anywhere: this prints text to paste into Flow Music yourself.
import { readFileSync } from "node:fs";
import * as E from "../assets/js/engine.js";
import * as Pm from "../assets/js/prompter.js";

const args = process.argv.slice(2);
const opt = (name, fallback = null) => { const i = args.indexOf(`--${name}`); if (i < 0) return fallback; const v = args[i + 1]; args.splice(i, v && !v.startsWith("--") ? 2 : 1); return v && !v.startsWith("--") ? v : true; };
const five = opt("five"), json = opt("json"), batch = opt("batch"), refineText = opt("refine"), album = opt("album"), bible = opt("bible"), seed = +(opt("seed", 0)) || 0;
const intake = args.join(" ").trim();
if (!intake && !batch) { console.log(readFileSync(new URL(import.meta.url), "utf8").split("\n").slice(1, 7).map((l) => l.replace(/^\/\/ ?/, "")).join("\n")); process.exit(0); }

const data = (f) => JSON.parse(readFileSync(new URL(`../data/${f}`, import.meta.url)));
const cat = E.makeCatalog([data("chips-sound.json"), data("chips-instruments.json"), data("chips-voice-mix.json")]);
const P = Pm.loadPrompter(data("prompter.json"));
const settings = { ...Pm.DEFAULT_SETTINGS, ...(bible ? { bibleAlbum: bible } : {}) };
let it = Pm.comprehend(intake, P, { settings, album: album && album !== true ? album : null });

const line = "─".repeat(64);
const show = (pk, label = "") => {
  const ch = Pm.packChecks(pk, P, { catalog: cat, settings });
  if (json) return pk;
  console.log(`\n${line}\n${label}${pk.title}  ·  ${P.albumById.get(pk.album).title}  ·  ${pk.words} words  ·  score ${ch.score}  ·  ${ch.checks.map((c) => `${c.ok ? "✓" : "✗"} ${c.id}`).join("  ")}`);
  console.log(`${line}\nPROMPT (copy into Flow Music):\n\n${pk.prompt}`);
  if (pk.lyrics) console.log(`\nLYRICS (paste under the prompt):\n\n${pk.lyrics}`);
  return pk;
};

if (!json) {
  console.log(`\nHeard: ${Pm.intentLine(it, P)}  (confidence ${Math.round(it.confidence * 100)}%)`);
  if (it.question) console.log(`One question: ${it.question.text}  →  ${it.question.options.map((o) => o.label).join(" | ")}  (taking the first; pass --album to choose)`);
}
if (it.question && it.question.options[0]) it = Pm.correct(it, it.question.options[0].patch, P, settings);

const out = [];
if (five) for (const pk of Pm.fiveDecors(it, P, { catalog: cat, settings, seed })) out.push(show(pk, "Decor: "));
else if (batch) {
  const b = Pm.batchAlbum(it, P, { catalog: cat, settings, seed, count: batch === true ? settings.slots : +batch, album: album && album !== true ? album : it.album });
  for (const t of b.tracks) out.push(show(t.pack, `${String(t.n).padStart(2, "0")} ${t.roleLabel}: `));
} else {
  const pk = Pm.buildPack(it, P, { catalog: cat, settings, seed });
  out.push(show(pk, "v1 "));
  if (refineText && refineText !== true) {
    const r = Pm.refine(pk, refineText, P, { catalog: cat, settings });
    if (!json) console.log(`\nRefine “${refineText}”: ${r.changeNote}${r.skill ? `\nSkill gained: ${r.skill}` : ""}`);
    if (!r.needsClaude) out.push(show(r.pack, "v2 "));
  }
}
if (json) console.log(JSON.stringify(out.map((p) => ({ title: p.title, album: p.album, prompt: p.prompt, lyrics: p.lyrics, words: p.words })), null, 2));
