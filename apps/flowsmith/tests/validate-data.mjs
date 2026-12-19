// Checks every FLOWSMITH data file against data/SCHEMA.md.
// Usage: node tests/validate-data.mjs            (all files)
//        node tests/validate-data.mjs chips-a.json (one file; cross-file links become warnings)
import { readFileSync, readdirSync, existsSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const DATA = join(here, "..", "data");
const only = process.argv[2] || null;

const CATS = {
  genre: "g-", era: "er-", mood: "mo-", energy: "en-", groove: "gr-", key: "ke-",
  drums: "dr-", bass: "ba-", synths: "sy-", keys: "kb-", guitars: "gt-",
  orchestral: "or-", world: "wo-", vocals: "vo-", structure: "st-",
  production: "pr-", tuning: "tu-", usecase: "us-",
};
const EDIT_MODES = ["new", "compose", "extend", "cover", "replace", "stems", "lyrics"];
const BLOCKS = ["p", "h", "list", "table", "tip", "prompt"];
const ID_RE = /^[a-z0-9]+(-[a-z0-9]+)*$/;
// Lyria has no negative prompts: fragments must say what to include.
const NEG_RE = /\b(no|not|without|avoid|don't|dont|never|exclude|minus)\b/i;
// A short guard list; the rule is "no artist names" (gear names are fine).
const ARTISTS = /\b(drake|beyonc|taylor swift|kanye|dilla|dr\.? dre|metro boomin|travis scott|billie eilish|weeknd|daft punk|skrillex|aphex|zimmer|beatles|michael jackson|prince\b|madonna|eminem|kendrick|rihanna|adele|ed sheeran|bad bunny|burna|wizkid|fela|bob marley|nirvana|radiohead|tame impala|frank ocean|sza|post malone|calvin harris|avicii|deadmau5|kraftwerk|vangelis|john williams|morricone|pink floyd|led zeppelin|queen\b|metallica|kenny g|miles davis|coltrane)\b/i;

let errors = 0, warnings = 0;
const err = (f, m) => { errors++; console.log(`  ERROR ${f}: ${m}`); };
const warn = (f, m) => { warnings++; console.log(`  warn  ${f}: ${m}`); };
const words = (s) => String(s).trim().split(/\s+/).filter(Boolean).length;
const isStr = (v) => typeof v === "string" && v.trim().length > 0;

function load(file) {
  try { return JSON.parse(readFileSync(join(DATA, file), "utf8")); }
  catch (e) { err(file, `not valid JSON: ${e.message}`); return null; }
}

function checkText(file, where, s, { min = 1, max = 400, prompt = false } = {}) {
  if (!isStr(s)) return err(file, `${where}: missing text`);
  if (/<[a-z/][^>]*>/i.test(s)) err(file, `${where}: contains HTML`);
  if (/[“”‘’]/.test(s)) warn(file, `${where}: curly quotes`);
  const n = words(s);
  if (n < min || n > max) err(file, `${where}: ${n} words (want ${min}-${max})`);
  if (prompt) {
    const m = s.match(NEG_RE);
    if (m) err(file, `${where}: negative wording "${m[0]}" (Lyria has no negative prompts)`);
  }
  const a = s.match(ARTISTS);
  if (a) err(file, `${where}: names an artist "${a[0]}"`);
}

const files = readdirSync(DATA).filter((f) => f.endsWith(".json")).sort();
const targets = only ? files.filter((f) => f === only) : files;
if (only && !targets.length) { console.log(`No data/${only}`); process.exit(1); }

// ---- chips (all files together, so cross-file "pairs" can be checked) ----
const allChipIds = new Set();
const chipFiles = files.filter((f) => /^chips-.*\.json$/.test(f));
const chipsByFile = {};
for (const f of chipFiles) {
  const j = load(f); if (!j) continue;
  chipsByFile[f] = j;
  for (const c of j.chips || []) if (c && c.id) allChipIds.add(c.id);
}
const seen = new Map();
for (const f of chipFiles) {
  if (!targets.includes(f)) continue;
  const j = chipsByFile[f]; if (!j) continue;
  console.log(`${f}: ${(j.chips || []).length} chips`);
  if (!Array.isArray(j.chips)) { err(f, "missing chips array"); continue; }
  for (const [i, c] of j.chips.entries()) {
    const at = `chips[${i}] ${c && c.id}`;
    if (!c || typeof c !== "object") { err(f, `${at}: not an object`); continue; }
    if (!ID_RE.test(c.id || "")) err(f, `${at}: bad id`);
    if (seen.has(c.id)) err(f, `${at}: duplicate id (also in ${seen.get(c.id)})`); else seen.set(c.id, f);
    if (!CATS[c.cat]) err(f, `${at}: unknown cat "${c.cat}"`);
    else if (!String(c.id).startsWith(CATS[c.cat])) err(f, `${at}: id should start with ${CATS[c.cat]}`);
    if (!isStr(c.group)) err(f, `${at}: missing group`);
    checkText(f, `${at}.label`, c.label, { min: 1, max: 5 });
    checkText(f, `${at}.prompt`, c.prompt, { min: 3, max: 25, prompt: true });
    checkText(f, `${at}.desc`, c.desc, { min: 5, max: 70 });
    if (c.bpm !== undefined) {
      const ok = Array.isArray(c.bpm) && c.bpm.length === 2 && c.bpm.every((n) => Number.isInteger(n) && n >= 40 && n <= 220) && c.bpm[0] <= c.bpm[1];
      if (!ok) err(f, `${at}: bad bpm ${JSON.stringify(c.bpm)}`);
    }
    if (c.pairs !== undefined) {
      if (!Array.isArray(c.pairs) || c.pairs.length > 6) err(f, `${at}: pairs must be an array of up to 6 ids`);
      else for (const p of c.pairs) if (!allChipIds.has(p)) (only ? warn : warn)(f, `${at}: pairs -> unknown id "${p}"`);
    }
    const extra = Object.keys(c).filter((k) => !["id", "cat", "group", "label", "prompt", "desc", "bpm", "pairs"].includes(k));
    if (extra.length) warn(f, `${at}: extra fields ${extra.join(",")}`);
  }
}

// ---- beats ----
if (targets.includes("beats.json")) {
  const j = load("beats.json");
  if (j) {
    console.log(`beats.json: ${(j.patterns || []).length} patterns`);
    const ids = new Set();
    for (const [i, p] of (j.patterns || []).entries()) {
      const at = `patterns[${i}] ${p.id}`;
      if (!ID_RE.test(p.id || "") || !p.id.startsWith("bt-")) err("beats.json", `${at}: id must be bt-...`);
      if (ids.has(p.id)) err("beats.json", `${at}: duplicate id`); ids.add(p.id);
      for (const k of ["name", "genre", "timeSig", "desc", "prompt"]) if (!isStr(p[k])) err("beats.json", `${at}: missing ${k}`);
      if (![12, 16, 32].includes(p.steps)) err("beats.json", `${at}: steps must be 12, 16 or 32`);
      if (!(Number.isInteger(p.swing) && p.swing >= 50 && p.swing <= 75)) err("beats.json", `${at}: swing 50-75`);
      if (!(Array.isArray(p.bpm) && p.bpm.length === 2 && p.bpm[0] <= p.bpm[1])) err("beats.json", `${at}: bad bpm`);
      if (!Array.isArray(p.lanes) || p.lanes.length < 2) err("beats.json", `${at}: need 2+ lanes`);
      for (const l of p.lanes || []) {
        if (!isStr(l.inst)) err("beats.json", `${at}: lane missing inst`);
        if (typeof l.hits !== "string" || l.hits.length !== p.steps || /[^xXo.]/.test(l.hits)) err("beats.json", `${at}: lane ${l.inst} hits must be ${p.steps} chars of x X o .`);
      }
      checkText("beats.json", `${at}.prompt`, p.prompt, { min: 6, max: 40, prompt: true });
      checkText("beats.json", `${at}.desc`, p.desc, { min: 6, max: 80 });
    }
  }
}

// ---- recipes ----
if (targets.includes("recipes.json")) {
  const j = load("recipes.json");
  if (j) {
    console.log(`recipes.json: ${(j.recipes || []).length} recipes, ${(j.tunings || []).length} tunings, ${(j.edits || []).length} edits`);
    const ids = new Set();
    const uniq = (id, at) => { if (ids.has(id)) err("recipes.json", `${at}: duplicate id`); ids.add(id); if (!ID_RE.test(id || "")) err("recipes.json", `${at}: bad id`); };
    for (const [i, r] of (j.recipes || []).entries()) {
      const at = `recipes[${i}] ${r.id}`; uniq(r.id, at);
      if (!String(r.id).startsWith("rc-")) err("recipes.json", `${at}: id must be rc-...`);
      for (const k of ["title", "genre", "key", "why"]) if (!isStr(r[k])) err("recipes.json", `${at}: missing ${k}`);
      if (!Number.isInteger(r.bpm) || r.bpm < 40 || r.bpm > 220) err("recipes.json", `${at}: bad bpm`);
      if (typeof r.vocals !== "boolean") err("recipes.json", `${at}: vocals must be true/false`);
      if (!Array.isArray(r.tags)) err("recipes.json", `${at}: tags must be an array`);
      checkText("recipes.json", `${at}.prompt`, r.prompt, { min: 35, max: 120, prompt: true });
      if (r.vocals === false && !/instrumental/i.test(r.prompt)) warn("recipes.json", `${at}: no-vocal recipe should say "instrumental"`);
    }
    for (const [i, t] of (j.tunings || []).entries()) {
      const at = `tunings[${i}] ${t.id}`; uniq(t.id, at);
      if (!String(t.id).startsWith("tn-")) err("recipes.json", `${at}: id must be tn-...`);
      for (const k of ["label", "instrument", "notes", "desc"]) if (!isStr(t[k])) err("recipes.json", `${at}: missing ${k}`);
      checkText("recipes.json", `${at}.prompt`, t.prompt, { min: 3, max: 30, prompt: true });
    }
    for (const [i, e] of (j.edits || []).entries()) {
      const at = `edits[${i}] ${e.id}`; uniq(e.id, at);
      if (!String(e.id).startsWith("ed-")) err("recipes.json", `${at}: id must be ed-...`);
      if (!EDIT_MODES.includes(e.mode)) err("recipes.json", `${at}: bad mode ${e.mode}`);
      for (const k of ["label", "template", "example", "when"]) if (!isStr(e[k])) err("recipes.json", `${at}: missing ${k}`);
      checkText("recipes.json", `${at}.example`, e.example, { min: 3, max: 90 });
    }
  }
}

// ---- transitions (genre blending) ----
if (targets.includes("transitions.json")) {
  const j = load("transitions.json");
  if (j) {
    console.log(`transitions.json: ${(j.transitions || []).length} transitions, ${(j.glue || []).length} glue, ${(j.roles || []).length} roles, ${(j.journeys || []).length} journeys`);
    const tids = new Set(), gids = new Set();
    for (const t of j.transitions || []) {
      if (!/^tr-[a-z0-9-]+$/.test(t.id || "") || tids.has(t.id)) err("transitions.json", `bad or duplicate transition id ${t.id}`); tids.add(t.id);
      if (!isStr(t.label) || !isStr(t.desc)) err("transitions.json", `${t.id}: missing label/desc`);
      if (!Number.isInteger(t.bars) || t.bars < 1 || t.bars > 16) err("transitions.json", `${t.id}: bars 1-16`);
      if (!["any", "same", "half", "double", "ramp", "reset"].includes(t.best)) err("transitions.json", `${t.id}: bad best`);
      if (!String(t.prompt).includes("{to}")) err("transitions.json", `${t.id}: prompt needs {to}`);
      checkText("transitions.json", `${t.id}.prompt`, t.prompt, { min: 6, max: 40, prompt: true });
    }
    for (const g of j.glue || []) {
      if (!/^gl-[a-z0-9-]+$/.test(g.id || "") || gids.has(g.id)) err("transitions.json", `bad or duplicate glue id ${g.id}`); gids.add(g.id);
      checkText("transitions.json", `${g.id}.prompt`, g.prompt, { min: 3, max: 25, prompt: true });
    }
    const roles = new Set((j.roles || []).map((r) => r.id));
    if (!roles.has("lead")) err("transitions.json", "roles need a lead");
    for (const r of j.roles || []) if (!String(r.phrase).includes("{genre}")) err("transitions.json", `role ${r.id}: phrase needs {genre}`);
    for (const jr of j.journeys || []) {
      if (!/^jr-[a-z0-9-]+$/.test(jr.id || "")) err("transitions.json", `bad journey id ${jr.id}`);
      if (!Array.isArray(jr.legs) || jr.legs.length < 2) err("transitions.json", `${jr.id}: needs 2+ legs`);
      for (const l of jr.legs || []) if (!allChipIds.has(l.genre)) err("transitions.json", `${jr.id}: unknown genre ${l.genre}`);
      if ((jr.transitions || []).length !== (jr.legs || []).length - 1) err("transitions.json", `${jr.id}: needs one transition per boundary`);
      for (const t of jr.transitions || []) if (!tids.has(t)) err("transitions.json", `${jr.id}: unknown transition ${t}`);
      for (const g of jr.glue || []) if (!gids.has(g)) err("transitions.json", `${jr.id}: unknown glue ${g}`);
      checkText("transitions.json", `${jr.id}.why`, jr.why, { min: 6, max: 60 });
    }
  }
}

// ---- learn (and flow-guide, same shape) ----
for (const lf of ["learn.json", "flow-guide.json"]) {
  if (!targets.includes(lf)) continue;
  const j = load(lf);
  if (!j) continue;
  let n = 0;
  const ids = new Set();
  for (const s of j.sections || []) {
    if (!isStr(s.id) || !isStr(s.title)) err(lf, `section missing id/title`);
    for (const a of s.articles || []) {
      n++;
      const at = `${s.id}/${a.id}`;
      if (!ID_RE.test(a.id || "")) err(lf, `${at}: bad id`);
      if (ids.has(a.id)) err(lf, `${at}: duplicate id`); ids.add(a.id);
      if (!isStr(a.title) || !isStr(a.summary)) err(lf, `${at}: missing title/summary`);
      if (!Array.isArray(a.body) || !a.body.length) err(lf, `${at}: empty body`);
      for (const [bi, b] of (a.body || []).entries()) {
        const bat = `${at}.body[${bi}]`;
        if (!BLOCKS.includes(b.type)) { err(lf, `${bat}: bad type ${b.type}`); continue; }
        if (b.type === "list") { if (!Array.isArray(b.items) || !b.items.every(isStr)) err(lf, `${bat}: list items`); b.items?.forEach((t, k) => checkText(lf, `${bat}.items[${k}]`, t, { max: 120 })); }
        else if (b.type === "table") {
          if (!Array.isArray(b.head) || !Array.isArray(b.rows)) { err(lf, `${bat}: table needs head and rows`); continue; }
          for (const r of b.rows) if (!Array.isArray(r) || r.length !== b.head.length) err(lf, `${bat}: row length ${r && r.length} != head ${b.head.length}`);
        } else checkText(lf, `${bat}`, b.text, { max: 220, prompt: b.type === "prompt" });
      }
    }
  }
  console.log(`${lf}: ${(j.sections || []).length} sections, ${n} articles`);
}

// ---- Prompter: five albums, sound-first instruments, lyric banks, refine moves, release terms ----
if (targets.includes("prompter.json")) {
  const f = "prompter.json";
  const j = load(f);
  if (j) {
    const P = (where, s, opt = {}) => checkText(f, where, s, { max: 60, prompt: true, ...opt });
    if (!Array.isArray(j.albums) || j.albums.length !== 5) err(f, "needs exactly 5 albums");
    const inst = new Map((j.instruments || []).map((i) => [i.id, i]));
    const fams = Object.keys(j.families || {});
    if (j.albums.filter((a) => !a.lyrical).length !== 1) err(f, "exactly one album is instrumental (the rest carry lyrics)");
    for (const a of j.albums || []) {
      const at = `album ${a.id}`;
      if (!ID_RE.test(a.id || "") || !isStr(a.title)) err(f, `${at}: id/title`);
      for (const k of ["style", "groove"]) if (!Array.isArray(a[k]) || a[k].length !== 5) err(f, `${at}: ${k} needs 5 energy levels`); else a[k].forEach((s, i) => P(`${at}.${k}[${i}]`, s));
      if (a.lyrical && (!Array.isArray(a.vocal) || a.vocal.length !== 5)) err(f, `${at}: vocal needs 5 energy levels`);
      (a.vocal || []).forEach((s, i) => P(`${at}.vocal[${i}]`, s));
      P(`${at}.scene`, a.scene);
      if (!Array.isArray(a.bpm) || a.bpm.length !== 2 || a.bpm[0] >= a.bpm[1]) err(f, `${at}: bpm range`);
      for (const id of a.palette || []) if (!inst.has(id)) err(f, `${at}: palette -> unknown instrument ${id}`);
      if (a.solo && (a.palette || []).some((id) => !inst.get(id)?.solo)) err(f, `${at}: solo album palette must be solo instruments`);
      for (const id of a.genreChips || []) if (!allChipIds.has(id)) err(f, `${at}: unknown genre pad ${id}`);
      for (const k of a.keys || []) if (!/^[A-G](#|b)? (major|minor)$/.test(k)) err(f, `${at}: bad key ${k}`);
      for (const id of a.images || []) if (!(j.images || []).some((im) => im.id === id)) err(f, `${at}: unknown image ${id}`);
    }
    for (const i of j.instruments || []) {
      const at = `instrument ${i.id}`;
      if (!ID_RE.test(i.id || "")) err(f, `${at}: bad id`);
      if (!fams.includes(i.family)) err(f, `${at}: unknown family ${i.family}`);
      if (i.chip && !allChipIds.has(i.chip)) err(f, `${at}: unknown pad ${i.chip}`);
      P(`${at}.name`, i.name); P(`${at}.sound`, i.sound, { max: 22 });
      if (!Array.isArray(i.words) || !i.words.length) err(f, `${at}: words`);
    }
    for (const [k, v] of Object.entries(j.families || {})) for (const t of ["pristine", "wild", "register"]) P(`family ${k}.${t}`, v[t]);
    for (const e of j.emotions || []) { if (!allChipIds.has(e.moodChip)) err(f, `emotion ${e.id}: unknown mood pad ${e.moodChip}`); P(`emotion ${e.id}.mood`, e.mood); }
    if ((j.energy || []).length !== 5) err(f, "energy needs 5 levels");
    for (const e of j.energy || []) P(`energy ${e.id}.mood`, e.mood);
    const lines4 = (h, at) => { if (!Array.isArray(h.lines) || h.lines.length !== 4) err(f, `${at}: a hook has 4 lines`); if (!isStr(h.title)) err(f, `${at}: hook title`); (h.lines || []).forEach((l, k) => checkText(f, `${at}[${k}]`, l, { max: 14 })); };
    const couplets = (xs, at, min) => { if (!Array.isArray(xs) || xs.length < min) err(f, `${at}: at least ${min} couplets`); (xs || []).forEach((c, k) => { if (!Array.isArray(c) || c.length !== 2) err(f, `${at}[${k}]: a couplet has 2 lines`); else c.forEach((l) => checkText(f, `${at}[${k}]`, l, { max: 14 })); }); };
    for (const im of j.images || []) {
      const at = `image ${im.id}`;
      couplets(im.verse, `${at}.verse`, 3); couplets(im.bridge, `${at}.bridge`, 2);
      if (!Array.isArray(im.hook) || im.hook.length < 2) err(f, `${at}: at least 2 hooks`);
      (im.hook || []).forEach((h, k) => lines4(h, `${at}.hook[${k}]`));
      if (!Array.isArray(im.titles) || im.titles.length < 4) err(f, `${at}: 4 instrumental titles`);
    }
    couplets(j.sacred?.verse, "sacred.verse", 8); couplets(j.sacred?.bridge, "sacred.bridge", 4);
    (j.sacred?.hook || []).forEach((h, k) => lines4(h, `sacred.hook[${k}]`));
    for (const t of Object.values(j.timelines || {}).flat()) P("timeline", t.replace(/\{\w+\}/g, "x"), { max: 20 });
    for (const t of Object.values(j.arcs || {}).flat()) P("arc", t);
    for (const r of j.refine || []) { if (r.arc) P(`refine ${r.id}.arc`, r.arc); if (r.vocal) P(`refine ${r.id}.vocal`, r.vocal); if (!isStr(r.skill) || !isStr(r.note)) err(f, `refine ${r.id}: note and skill`); }
    P("soundFirst.lead", j.soundFirst?.lead); P("soundFirst.tail", j.soundFirst?.tail);
    if ((j.project?.thread || []).some((id) => !(j.images || []).some((im) => im.id === id && im.thread))) err(f, "project.thread must name thread images");
    if ((j.statuses || []).map((s) => s.id).join() !== "seed,prompted,generated,listened,kept") err(f, "statuses must be seed, prompted, generated, listened, kept");
    if ((j.release?.terms || []).length < 8) err(f, "release needs the terms checklist");
    const nHooks = (j.images || []).reduce((s, im) => s + (im.hook || []).length, 0);
    console.log(`${f}: ${j.albums.length} albums, ${(j.instruments || []).length} instruments, ${(j.images || []).length} images (${nHooks} hooks), ${(j.sacred?.hook || []).length} scripture hooks, ${(j.refine || []).length} refine moves, ${(j.release?.terms || []).length} release terms`);
  }
}
if (targets.includes("prompter-seeds.json")) {
  const f = "prompter-seeds.json";
  const j = load(f), pj = load("prompter.json");
  if (j && pj) {
    const albums = new Set([...pj.albums.map((a) => a.id), "@bible"]);
    const slots = new Set();
    for (const t of j.tracks || []) {
      if (!ID_RE.test(t.id || "") || !isStr(t.intake)) err(f, `${t.id}: id and intake`);
      if (!albums.has(t.album)) err(f, `${t.id}: unknown album ${t.album}`);
      if (!["seed", "prompted", "generated", "listened", "kept"].includes(t.status)) err(f, `${t.id}: bad status`);
      if (slots.has(`${t.album}#${t.slot}`)) err(f, `${t.id}: slot taken`); slots.add(`${t.album}#${t.slot}`);
    }
    console.log(`${f}: ${(j.tracks || []).length} seeded tracks`);
  }
}
if (targets.includes("christmas-albums.json")) {
  const f = "christmas-albums.json";
  const j = load(f), pj = load("prompter.json"), sj = load("prompter-seeds.json");
  if (j && pj) {
    const lanes = new Set(pj.albums.map((a) => a.id));
    const seedIds = new Set((sj?.tracks || []).map((t) => t.id));
    if (!isStr(j.project?.id) || !isStr(j.project?.root)) err(f, "project id and root");
    if (!isStr(j.project?.order)) err(f, "project.order: say the run order");
    const nos = (j.albums || []).map((a) => a.no);
    if (nos.join() !== nos.map((_, i) => i + 1).join()) err(f, `albums must be numbered 1..N in order (got ${nos.join()})`);
    const usedLanes = new Set();
    let nSongs = 0;
    for (const a of j.albums || []) {
      const w = `album ${a.no}`;
      if (!lanes.has(a.lane)) err(f, `${w}: unknown lane ${a.lane}`);
      if (usedLanes.has(a.lane)) err(f, `${w}: lane ${a.lane} used twice`); usedLanes.add(a.lane);
      if (!isStr(a.title) || /[\\/]/.test(a.title)) err(f, `${w}: title (a slash would split the folder)`);
      if (!Number.isInteger(a.tracks) || a.tracks < 1 || a.tracks > 20) err(f, `${w}: tracks 1-20`);
      if (!["original", "here"].includes(a.pack)) err(f, `${w}: pack must be original or here`);
      for (const k of a.known || []) {
        if (!Number.isInteger(k.no) || k.no < 1 || k.no > a.tracks || !isStr(k.title)) err(f, `${w}: known track number and title`);
        if (!["generated", "listened", "kept"].includes(k.status)) err(f, `${w}: known track ${k.no} status`);
        const ks = (k.takes || []).map((t) => t.k);
        for (const t of k.takes || []) if (t.review && !["keep", "dispose", "pending"].includes(t.review)) err(f, `${w}: known track ${k.no} take ${t.k} review`);
        if (k.decided) {
          const d = k.decided, both = [...(d.keep || []), ...(d.dispose || [])];
          if (d.by !== "Ed" || !/^\d{4}-\d{2}-\d{2}$/.test(d.on || "")) err(f, `${w}: known track ${k.no}: a decision names Ed and its date`);
          if (!both.every((n) => ks.includes(n)) || new Set(both).size !== both.length) err(f, `${w}: known track ${k.no}: decided takes must be its takes, once each`);
          for (const t of k.takes || []) if ((d.keep || []).includes(t.k) !== (t.review === "keep")) err(f, `${w}: known track ${k.no} take ${t.k}: review and decision disagree`);
        }
        if (k.status === "kept" && !k.decided?.keep?.length) err(f, `${w}: known track ${k.no} is kept only by Ed's decision (decided.keep)`);
      }
      if (a.pack === "here") {
        const songs = a.songs || [];
        if (songs.length !== a.tracks) err(f, `${w}: ${songs.length} songs, want ${a.tracks}`);
        const titles = new Set();
        let lastBpm = Infinity;
        for (const [i, s] of songs.entries()) {
          const sw = `${w} #${s.no}`;
          if (s.no !== i + 1) err(f, `${sw}: songs must be numbered in order`);
          if (!isStr(s.title) || /[\\/:*?"<>|]/.test(s.title)) err(f, `${sw}: title must be a safe folder name`);
          if (titles.has(s.title)) err(f, `${sw}: title used twice`); titles.add(s.title);
          if (!(s.bpm <= lastBpm)) err(f, `${sw}: tempo must not rise as the creatures grow (${s.bpm} after ${lastBpm})`); lastBpm = s.bpm;
          if (s.seedId && !seedIds.has(s.seedId)) err(f, `${sw}: unknown seedId ${s.seedId}`);
          for (const k of ["creature", "instrument", "story", "key"]) if (!isStr(s[k])) err(f, `${sw}: missing ${k}`);
          const p = String(s.prompt || "");
          const n = words(p);
          if (n < 60 || n > 210) err(f, `${sw}: prompt ${n} words (want 60-210)`);
          if (!/Sound-first, hear the sounds themselves:/.test(p)) err(f, `${sw}: missing the sound-first sentence`);
          if (!/\bIt (continues|begins)\b/.test(p)) err(f, `${sw}: missing the thread sentence`);
          if (!/instrumental/i.test(p) || !/\[\d\d:\d\d\]/.test(p)) err(f, `${sw}: instrumental with a [mm:ss] timeline`);
          if (/lyrics:|\[verse/i.test(p)) err(f, `${sw}: instrumental prompt has lyrics`);
          const m = p.match(NEG_RE); if (m) err(f, `${sw}: negative wording "${m[0]}"`);
          const ar = p.match(ARTISTS); if (ar) err(f, `${sw}: names an artist "${ar[0]}"`);
          if (i > 0 && !p.includes(`“${songs[i - 1].title}”`)) err(f, `${sw}: should continue “${songs[i - 1].title}”`);
          nSongs++;
        }
      }
    }
    for (const r of j.reconcile || []) if (!ID_RE.test(r.id || "") || !isStr(r.decision)) err(f, `reconcile ${r.id}: id and decision`);
    for (const g of j.gates || []) if (!ID_RE.test(g.id || "") || g.who !== "Ed" || !isStr(g.what)) err(f, `gate ${g.id}: id, who "Ed", what`);
    console.log(`${f}: ${(j.albums || []).length} albums, ${nSongs} prompts here, ${(j.reconcile || []).length} reconcile notes, ${(j.gates || []).length} gates`);
  }
}

if (targets.includes("release-plan.json")) {
  const f = "release-plan.json";
  const j = load(f);
  if (j) {
    const URL_RE = /^https:\/\/[a-z0-9.-]+\.[a-z]{2,}(\/\S*)?$/i;
    const linkOk = (w, l) => { if (!l || !isStr(l.label) || !URL_RE.test(l.url || "")) err(f, `${w}: link needs a label and an https URL (${l?.url || "none"})`); };
    if (!/^\d{4}-\d{2}-\d{2}$/.test(j.checkedOn || "")) err(f, "checkedOn must be a date");
    if (!isStr(j.summary) || !/never/i.test(j.summary)) err(f, "summary must say what FLOWSMITH never does");
    if (!isStr(j.timing?.note) || !isStr(j.timing?.plan)) err(f, "timing note and plan");
    const pids = new Set();
    for (const p of j.platforms || []) {
      if (!ID_RE.test(p.id || "") || pids.has(p.id)) err(f, `platform ${p.id}: id`); pids.add(p.id);
      if (!["direct", "distributor", "closed"].includes(p.how)) err(f, `platform ${p.id}: how must be direct, distributor or closed`);
      if (!isStr(p.ai)) err(f, `platform ${p.id}: say its AI rule`);
      if (p.artists) linkOk(`platform ${p.id}`, p.artists);
      for (const l of p.links || []) linkOk(`platform ${p.id}`, l);
    }
    for (const must of ["spotify", "apple", "amazon", "youtube", "ytmusic", "soundcloud", "deezer", "tidal", "bandcamp"]) if (!pids.has(must)) err(f, `platforms: missing ${must}`);
    for (const d of j.distributors || []) { if (!ID_RE.test(d.id || "") || !isStr(d.fit) || !isStr(d.ai)) err(f, `distributor ${d.id}: id, fit, ai`); linkOk(`distributor ${d.id}`, { label: d.name, url: d.url }); for (const l of d.links || []) linkOk(`distributor ${d.id}`, l); }
    const phases = new Set((j.phases || []).map((p) => p.id));
    const sids = new Set();
    for (const s of j.steps || []) {
      const w = `step ${s.id}`;
      if (!ID_RE.test(s.id || "") || sids.has(s.id)) err(f, `${w}: id`); sids.add(s.id);
      if (!phases.has(s.phase)) err(f, `${w}: unknown phase ${s.phase}`);
      if (!["ed", "agent", "both"].includes(s.who)) err(f, `${w}: who must be ed, agent or both`);
      if (s.gate && s.who !== "ed") err(f, `${w}: a permission gate belongs to Ed alone`);
      if (s.route && (!Array.isArray(s.route) || s.route.some((r) => !["A", "B", "C"].includes(r)))) err(f, `${w}: route is a list of A, B, C`);
      if (s.offset !== undefined && !Number.isInteger(s.offset)) err(f, `${w}: offset is whole days from the release date`);
      checkText(f, `${w} title`, s.title, { max: 14 });
      checkText(f, `${w} simple`, s.simple, { min: 8, max: 90 });
      for (const x of s.how || []) checkText(f, `${w} how`, x, { max: 40 });
      for (const l of s.links || []) linkOk(w, l);
    }
    for (const p of phases) if (![...(j.steps || [])].some((s) => s.phase === p)) err(f, `phase ${p} has no steps`);
    console.log(`${f}: ${(j.platforms || []).length} platforms, ${(j.distributors || []).length} distributors, ${(j.steps || []).length} steps in ${phases.size} phases (checked ${j.checkedOn})`);
  }
}

// ---- Crew: roster, focus-group takes, hand-offs, the song checklist, topics, better ways, questions ----
if (targets.includes("crew.json")) {
  const f = "crew.json";
  const j = load(f);
  if (j) {
    const IDS = ["moderator", "intake", "packer", "critic", "refiner", "librarian", "release", "coach", "ed"];
    const TAKERS = IDS.filter((x) => !["moderator", "ed"].includes(x));
    const VARS = { take: ["feeling", "energy", "album", "thread", "lead", "words", "move", "after", "n", "need", "k", "standard", "worked", "tryNext", "question", "title"],
      handoff: ["title", "v", "k", "problems", "std"], question: ["title", "standard", "k", "avg", "task", "days"] };
    const AUTO = ["words", "feeling", "listener", "album", "after", "promise", "takes", "plan", "tasks", "question", "pack", "checks", "standards", "queued", "generated", "rated", "worked", "tryNext", "skill", "seed"];
    const WHEN_H = ["no-pack", "unchecked", "checks-fail", "has-pack", "checks-pass", "generated", "rated", "closed"];
    const RUNS = ["write", "check", "refine", "release", "made", "rate", "close", "seed"];
    const WHEN_Q = ["no-listener", "no-after", "low-rated", "high-rated", "candidate", "challenged", "stale-task", "bible-open", "slots-open", "no-cadence", "no-formula", "no-era", "closed-round", "always"];
    const EFFECTS = ["listener", "after", "refine", "worked", "standard", "retire", "task", "bible", "slots", "cadence", "formula", "era", "energy", "journal"];
    const vars = (where, s, allowed) => { for (const [, k] of String(s).matchAll(/\{(\w+)\}/g)) if (!allowed.includes(k)) err(f, `${where}: unknown placeholder {${k}}`); };
    const T = (where, s, max = 40) => checkText(f, where, s, { max });
    const ids = (j.agents || []).map((a) => a.id);
    if (ids.join() !== IDS.join()) err(f, `agents must be ${IDS.join(", ")} in that order`);
    for (const a of j.agents || []) { T(`agent ${a.id}.job`, a.job); T(`agent ${a.id}.name`, a.name, 4); }
    for (const t of j.takes || []) {
      if (!TAKERS.includes(t.agent)) err(f, `take: unknown agent ${t.agent}`);
      if (t.when && !["open", "standards", "worked"].includes(t.when)) err(f, `take ${t.agent}: bad when ${t.when}`);
      T(`take ${t.agent}`, t.text); vars(`take ${t.agent}`, t.text, VARS.take);
    }
    for (const a of TAKERS) if (!(j.takes || []).some((t) => t.agent === a && !t.when) && a !== "librarian") err(f, `${a} needs a take with no condition`);
    for (const k of ["low", "mid", "high"]) T(`moves.${k}`, j.moves?.[k], 20);
    const hids = new Set();
    for (const h of j.handoffs || []) {
      if (hids.has(h.id)) err(f, `handoff ${h.id}: duplicate`); hids.add(h.id);
      if (!IDS.includes(h.from) || !IDS.includes(h.to) || h.from === h.to) err(f, `handoff ${h.id}: from/to`);
      if (!WHEN_H.includes(h.when)) err(f, `handoff ${h.id}: bad when ${h.when}`);
      if (!RUNS.includes(h.run)) err(f, `handoff ${h.id}: bad run ${h.run}`);
      T(`handoff ${h.id}.task`, h.task, 30); T(`handoff ${h.id}.why`, h.why, 20); vars(`handoff ${h.id}`, h.task + h.why, VARS.handoff);
    }
    const iids = new Set();
    if ((j.stages || []).map((s) => s.id).join() !== "purpose,focus,make,listen,learn,release") err(f, "stages must be purpose, focus, make, listen, learn, release");
    for (const st of j.stages || []) {
      if (!IDS.includes(st.who)) err(f, `stage ${st.id}: unknown owner ${st.who}`);
      T(`stage ${st.id}.label`, st.label, 12);
      for (const i of st.items || []) {
        if (iids.has(i.id)) err(f, `item ${i.id}: duplicate`); iids.add(i.id);
        if (i.auto && !AUTO.includes(i.auto)) err(f, `item ${i.id}: unknown auto check ${i.auto}`);
        if (i.phase && i.phase !== "standards") err(f, `item ${i.id}: phase can only be standards`);
        T(`item ${i.id}`, i.label, 32);
      }
    }
    if ((j.stages || []).find((s) => s.id === "release")?.items.length !== 10) err(f, "the release stage has 10 steps");
    const tids = new Set((j.topics || []).map((t) => t.id));
    for (const t of j.topics || []) { if (!ID_RE.test(t.id) || !(t.words || []).length) err(f, `topic ${t.id}: id and words`); }
    for (const [k, xs] of Object.entries(j.better || {})) { if (!tids.has(k)) err(f, `better.${k}: not a topic`); if (!Array.isArray(xs) || xs.length < 2) err(f, `better.${k}: at least 2 ways`); (xs || []).forEach((x, n) => T(`better.${k}[${n}]`, x, 30)); }
    for (const t of tids) if (!(j.better || {})[t]) err(f, `topic ${t} has no better ways`);
    const qids = new Set();
    for (const q of j.questions || []) {
      if (qids.has(q.id) || !/^q-[a-z0-9-]+$/.test(q.id || "")) err(f, `question ${q.id}: id`); qids.add(q.id);
      if (!WHEN_Q.includes(q.when)) err(f, `question ${q.id}: bad when ${q.when}`);
      if (!EFFECTS.includes(q.effect)) err(f, `question ${q.id}: bad effect ${q.effect}`);
      T(`question ${q.id}.ask`, q.ask, 30); T(`question ${q.id}.sharper`, q.sharper, 40);
      vars(`question ${q.id}`, q.ask + q.sharper, VARS.question);
      if (!Array.isArray(q.suggestions) || q.suggestions.length < 2 || q.suggestions.length > 3) err(f, `question ${q.id}: 2-3 suggestions`);
      (q.suggestions || []).forEach((x, n) => T(`question ${q.id}.suggestions[${n}]`, x, 8));
    }
    const s = j.settings || {};
    if (!(s.standardAfter >= 2 && s.standardAfter <= 10 && s.questionsPerDay >= 1 && s.questionsPerDay <= 5 && s.maxTasks >= 4 && s.maxHops >= 1)) err(f, "settings out of range");
    console.log(`${f}: ${ids.length} crew, ${(j.takes || []).length} takes, ${(j.handoffs || []).length} hand-offs, ${iids.size} checklist items in ${(j.stages || []).length} stages, ${tids.size} topics, ${(j.questions || []).length} questions`);
  }
}

// ---- genres.json: the Genre Atlas (a folder per genre and subgenre) + the Lyria 4 remix moves ----
const ALBUM_IDS = ["folk", "jazz", "rock", "electronic", "pristine"];
const MOVE_IDS = ["genre-flip", "cover", "stem-swap", "reorchestrate", "section", "lyrics", "translate", "build", "extract"];
const MOVE_FIELDS = ["target", "from", "to", "ensemble", "start", "end", "section", "change", "theme", "language", "stem"];
let atlasSubs = new Set();
if (targets.includes("genres.json") || targets.includes("sparks.json")) {
  const f = "genres.json";
  const j = load(f);
  if (j) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(j.updated || "")) err(f, "updated must be YYYY-MM-DD");
    const gids = new Set(), subs = new Map();
    for (const g of j.genres || []) {
      if (!ID_RE.test(g.id || "") || gids.has(g.id)) err(f, `genre id ${g.id}: bad or repeated`); gids.add(g.id);
      checkText(f, `genre ${g.id}.label`, g.label, { max: 6 }); checkText(f, `genre ${g.id}.about`, g.about, { min: 6, max: 30 });
      for (const a of g.albums || []) if (!ALBUM_IDS.includes(a)) err(f, `genre ${g.id}: unknown album ${a}`);
      if (!Array.isArray(g.subs) || g.subs.length < 4) err(f, `genre ${g.id}: at least 4 subgenres`);
      for (const s of g.subs || []) {
        const w = `${g.id}/${s.id}`;
        if (!ID_RE.test(s.id || "") || subs.has(s.id)) err(f, `${w}: bad or repeated id`); subs.set(s.id, s);
        checkText(f, `${w}.label`, s.label, { max: 5 });
        if (!(Array.isArray(s.bpm) && s.bpm.length === 2 && s.bpm[0] >= 40 && s.bpm[1] <= 220 && s.bpm[0] < s.bpm[1])) err(f, `${w}: bpm [lo, hi] within 40-220`);
        checkText(f, `${w}.feel`, s.feel, { min: 2, max: 8, prompt: true });
        checkText(f, `${w}.sounds`, s.sounds, { min: 3, max: 30, prompt: true });
        checkText(f, `${w}.groove`, s.groove, { min: 2, max: 16, prompt: true });
        checkText(f, `${w}.vocals`, s.vocals, { min: 1, max: 16, prompt: true });
        checkText(f, `${w}.mix`, s.mix, { min: 2, max: 12, prompt: true });
        checkText(f, `${w}.flip.how`, s.flip?.how, { min: 4, max: 24, prompt: true });
        if (/\d{2,3}\s*bpm/i.test(`${s.feel} ${s.sounds} ${s.groove} ${s.vocals} ${s.mix}`)) err(f, `${w}: the tempo comes from bpm only (one BPM per prompt)`);
        if (s.pad && !only && !allChipIds.has(s.pad)) err(f, `${w}: unknown pad ${s.pad}`);
      }
    }
    for (const s of subs.values()) if (!subs.has(s.flip?.to) || s.flip.to === s.id) err(f, `${s.id}: flip.to must be another subgenre`);
    const pads = [...subs.values()].map((s) => s.pad).filter(Boolean);
    if (new Set(pads).size !== pads.length) err(f, "a pad is linked to two subgenres");
    if (!only) for (const id of allChipIds) if (id.startsWith("g-") && !pads.includes(id)) warn(f, `genre pad ${id} has no subgenre folder`);
    const mids = new Set();
    for (const m of j.moves || []) {
      if (!MOVE_IDS.includes(m.id) || mids.has(m.id)) err(f, `move ${m.id}: unknown or repeated`); mids.add(m.id);
      checkText(f, `move ${m.id}.label`, m.label, { max: 4 }); checkText(f, `move ${m.id}.what`, m.what, { max: 20 }); checkText(f, `move ${m.id}.tip`, m.tip, { max: 30 });
      checkText(f, `move ${m.id}.template`, m.template, { max: 40, prompt: true });
      const used = [...String(m.template).matchAll(/\{(\w+)\}/g)].map((x) => x[1]);
      for (const k of m.needs || []) if (!MOVE_FIELDS.includes(k) || !used.includes(k)) err(f, `move ${m.id}: need ${k} is not a field in its template`);
      for (const k of used) if (![...(m.needs || []), "sound", "bpm"].includes(k)) err(f, `move ${m.id}: {${k}} is never filled`);
    }
    if (mids.size !== MOVE_IDS.length) err(f, `moves: want all ${MOVE_IDS.length}`);
    atlasSubs = new Set(subs.keys());
    if (targets.includes(f)) console.log(`${f}: ${gids.size} genres, ${subs.size} subgenres, ${pads.length} linked pads, ${mids.size} remix moves`);
  }
}

// ---- sparks.json: three short ideas a day (add / remix / lyria4) ----
if (targets.includes("sparks.json")) {
  const f = "sparks.json";
  const j = load(f);
  if (j) {
    const lanes = (j.lanes || []).map((l) => l.id);
    if (lanes.join() !== "add,remix,lyria4") err(f, "lanes must be add, remix, lyria4");
    const ids = new Set(), per = {};
    for (const s of j.sparks || []) {
      if (!ID_RE.test(s.id || "") || ids.has(s.id)) err(f, `spark ${s.id}: bad or repeated id`); ids.add(s.id);
      if (!lanes.includes(s.lane)) err(f, `spark ${s.id}: unknown lane ${s.lane}`); per[s.lane] = (per[s.lane] || 0) + 1;
      checkText(f, `spark ${s.id}.title`, s.title, { max: 8 });
      checkText(f, `spark ${s.id}.text`, s.text, { min: 6, max: 30 });
      checkText(f, `spark ${s.id}.prompt`, s.prompt, { min: 4, max: 60, prompt: true });
      if (!Array.isArray(s.tags) || !s.tags.length) err(f, `spark ${s.id}: tags`);
      if (s.move && !MOVE_IDS.includes(s.move)) err(f, `spark ${s.id}: unknown move ${s.move}`);
      if (s.to && atlasSubs.size && !atlasSubs.has(s.to)) err(f, `spark ${s.id}: unknown subgenre ${s.to}`);
      if (s.lane === "remix" && !s.move) err(f, `spark ${s.id}: remix sparks name their move`);
    }
    for (const l of lanes) if ((per[l] || 0) < 8) err(f, `lane ${l}: at least 8 sparks (a week without repeats)`);
    console.log(`${f}: ${ids.size} sparks (${lanes.map((l) => `${per[l] || 0} ${l}`).join(", ")})`);
  }
}

console.log(`\n${errors} errors, ${warnings} warnings`);
process.exit(errors ? 1 : 0);
