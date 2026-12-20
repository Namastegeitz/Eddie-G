// FLOWSMITH Prompter: raw intake in, comprehended creation out.
// Ed speaks or types a feeling, an image or a fragment; the Prompter reads it into a structured intent
// (theme, images, emotion, energy, album, words or instrumental, sacred or secular), asks at most one
// question, and writes a complete Flow-Music-ready pack: prompt, lyrics with structure (or an instrumental
// directive), decor, instrumentation, vocal direction, tempo and mood, album placement, and the thread it
// continues. Pure logic, no DOM. Content: data/prompter.json. Keys, chords and the solfeggio sentence
// come from the theory engine when the pad catalog is passed in.
import * as E from "./engine.js";
import { harmonySentence } from "./theory.js";

export const PROMPT_BUDGET = 210; // the rubric allows 25-220 words
export const SLOT_RANGE = [15, 20];
export const STATUS_IDS = ["seed", "prompted", "generated", "listened", "kept"];
export const DEFAULT_SETTINGS = { slots: 15, bibleAlbum: "rock", solfeggio: "auto", harmony: true };
const NEG_RE = /\b(no|not|without|avoid|don't|dont|never|exclude|minus|less of)\b/i;

// ---------- small helpers ----------
const cap = (s) => (s ? s.charAt(0).toUpperCase() + s.slice(1) : s);
const end = (s) => (/[.!?]$/.test(s) ? s : s + ".");
const joinList = (xs) => (xs.length <= 1 ? xs.join("") : xs.slice(0, -1).join(", ") + " and " + xs[xs.length - 1]);
const words = (s) => String(s || "").trim().split(/\s+/).filter(Boolean).length;
const clamp = (n, lo, hi) => Math.max(lo, Math.min(hi, n));
const clone = (o) => JSON.parse(JSON.stringify(o));
/** Lower case, accents off, punctuation to spaces (keeps # ' and -). */
export const fold = (s) => String(s || "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase()
  .replace(/[“”"«»]/g, " ").replace(/[’]/g, "'").replace(/[^a-z0-9#'\- ]+/g, " ").replace(/\s+/g, " ").trim();
function hashStr(s) { let h = 2166136261; for (const ch of String(s)) { h ^= ch.codePointAt(0); h = Math.imul(h, 16777619); } return h >>> 0; }
/** Seeded random numbers (mulberry32): the same intake gives the same pack; "Another take" moves the seed. */
export function rng(seed) {
  let a = hashStr(seed) || 1;
  return () => { a |= 0; a = (a + 0x6d2b79f5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}
const pick = (xs, r) => xs[Math.floor(r() * xs.length) % xs.length];
function shuffled(xs, r) { const a = [...xs]; for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(r() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; }

// ---------- data ----------
const CONTROL = {
  instrumental: ["no words", "no lyrics", "no vocals", "no singing", "no voice", "without words", "without vocals", "without lyrics", "wordless", "instrumental", "instrumentals", "no vocal"],
  lyrical: ["with words", "with lyrics", "lyrics", "lyric", "words", "sing", "sung", "singing", "vocal", "vocals", "voice", "singer", "song about", "chorus", "verse", "verses"],
};
const STOP = new Set("a an the of in on at to for and or with by from into over under my our your his her its their is are be me i we you it this that some like as so very just more most really little big".split(" "));

/** Index data/prompter.json for fast matching. */
export function loadPrompter(json) {
  const P = { ...json };
  P.albumById = new Map(json.albums.map((a) => [a.id, a]));
  P.instById = new Map(json.instruments.map((i) => [i.id, i]));
  P.imageById = new Map(json.images.map((i) => [i.id, i]));
  P.emotionById = new Map(json.emotions.map((e) => [e.id, e]));
  P.refineById = new Map(json.refine.map((r) => [r.id, r]));
  P.statusById = new Map(json.statuses.map((s) => [s.id, s]));
  const lex = (entries) => entries.flatMap(([id, ws, extra]) => ws.map((w) => ({ id, phrase: fold(w), ...(extra || {}) }))).sort((a, b) => b.phrase.length - a.phrase.length);
  P.lex = {
    album: lex(json.albums.map((a) => [a.id, a.words])),
    inst: lex(json.instruments.map((i) => [i.id, i.words])),
    image: lex(json.images.map((i) => [i.id, i.words])),
    energy: lex(json.energy.map((e) => [e.level, e.words])),
    emotion: lex(json.emotions.map((e) => [e.id, e.words])),
    sacred: lex([["sacred", json.sacred.words]]),
    control: lex(Object.entries(CONTROL).map(([k, ws]) => [k, ws])),
    refine: lex(json.refine.map((r) => [r.id, r.words])),
  };
  P.controlWords = new Set(Object.values(P.lex).flat().map((e) => e.phrase).flatMap((p) => p.split(" ")));
  return P;
}

/** Longest-first whole-phrase matching; a matched span is used once per lexicon. */
function matchLex(text, lex) {
  let t = ` ${text} `;
  const hits = [];
  for (const e of lex) {
    const needle = ` ${e.phrase} `;
    let i = t.indexOf(needle);
    while (i >= 0) {
      hits.push({ ...e, at: i });
      t = t.slice(0, i + 1) + "\u0001".repeat(e.phrase.length) + t.slice(i + 1 + e.phrase.length);
      i = t.indexOf(needle);
    }
  }
  return hits.sort((a, b) => a.at - b.at);
}
const uniq = (xs) => [...new Set(xs)];
function blank(text, hits) { let t = ` ${text} `; for (const h of hits) t = t.slice(0, h.at + 1) + " ".repeat(h.phrase.length) + t.slice(h.at + 1 + h.phrase.length); return t.replace(/\s+/g, " ").trim(); }

// ---------- 1. comprehension ----------
/**
 * Read a raw intake into a structured intent. ctx: {settings, album (force), title}.
 * Never throws; an empty intake gives a low-confidence intent built on the thread images.
 */
export function comprehend(text, P, ctx = {}) {
  const settings = { ...DEFAULT_SETTINGS, ...(ctx.settings || {}) };
  const raw = String(text || "").trim();
  const norm = fold(raw);
  const albumHits = matchLex(norm, P.lex.album);
  const rest = blank(norm, albumHits); // "rock" the genre isn't a stone
  const ctrl = matchLex(norm, P.lex.control);
  const instHits = matchLex(rest, P.lex.inst);
  const imageHits = matchLex(blank(rest, instHits), P.lex.image);
  const sacredHits = matchLex(norm, P.lex.sacred);
  const energyHits = matchLex(norm, P.lex.energy);
  const emotionHits = matchLex(norm, P.lex.emotion);

  const bpmM = raw.match(/\b(\d{2,3})\s*bpm\b/i);
  const bpm = bpmM ? clamp(+bpmM[1], 40, 220) : null;
  const keyM = raw.match(/\b([A-G])(#|b|♯|♭)?\s+(major|minor)\b/);
  const key = keyM ? E.ALL_KEYS.find((k) => k.toLowerCase() === `${keyM[1]}${(keyM[2] || "").replace("♯", "#").replace("♭", "b")} ${keyM[3]}`.toLowerCase()) || null : null;
  const titleM = raw.match(/[“"]([^”"]{2,60})[”"]/) || raw.match(/\b(?:called|titled|named)\s+([^,.;\n]{2,60})/i);
  const title = ctx.title || (titleM ? titleM[1].trim() : null);

  const instrumentalCue = ctrl.some((c) => c.id === "instrumental");
  const lyricalCue = ctrl.some((c) => c.id === "lyrical");
  const sacred = sacredHits.length > 0;
  const instruments = uniq(instHits.map((h) => h.id));
  const images = uniq(imageHits.map((h) => h.id));
  const named = uniq(albumHits.map((h) => h.id));
  const namedLyrical = named.filter((id) => P.albumById.get(id).lyrical);

  // album: forced, else routing rules, else scores
  const scores = Object.fromEntries(P.albums.map((a) => [a.id, 0]));
  for (const h of albumHits) scores[h.id] += 3;
  for (const id of instruments) for (const a of P.albums) {
    if (a.solo) { if (P.instById.get(id).solo) scores[a.id] += 0.75; } else if (a.palette.includes(id)) scores[a.id] += 1.5;
  }
  for (const id of images) for (const a of P.albums) if (!a.solo && a.images.includes(id)) scores[a.id] += 0.5;
  const ranked = P.albums.map((a) => a.id).sort((x, y) => scores[y] - scores[x] || ORDER.indexOf(x) - ORDER.indexOf(y));
  let album, route, conflict = null;
  if (ctx.album && P.albumById.has(ctx.album)) { album = ctx.album; route = "chosen"; }
  else if (instrumentalCue && !lyricalCue) {
    album = "pristine"; route = "no words";
    if (namedLyrical.length) conflict = { kind: "words", album: namedLyrical[0] };
  } else if (sacred && !namedLyrical.length) { album = settings.bibleAlbum; route = "sacred"; }
  else if (named.length) { album = ranked.find((id) => named.includes(id)); route = "named"; }
  else { album = ranked.find((id) => !P.albumById.get(id).solo) || "folk"; route = scores[album] > 0 ? "guessed" : "default"; }
  const A = P.albumById.get(album);
  const bible = album === settings.bibleAlbum;

  // energy and emotion
  const levels = energyHits.map((h) => h.id);
  const emotionIds = uniq(emotionHits.map((h) => h.id));
  let emotion = emotionIds[0] || null;
  if (!emotion && sacred) emotion = "praise";
  let energy = levels.includes(5) ? 5 : levels.length ? Math.round(levels.reduce((s, l) => s + l, 0) / levels.length) : (P.emotionById.get(emotion)?.energy ?? 3);
  if (!emotion) emotion = ({ 1: "peace", 2: "tender", 3: "hope", 4: "joy", 5: "joy" })[energy];
  if (bible) energy = Math.max(energy, 4);

  // imagery: the intake's own fragments that carry pictures (controls, genres and negatives dropped)
  const fragments = [];
  for (const part of raw.split(/[,;\n]|\s[-–—]\s|\band\b/i)) {
    const f = part.trim().replace(/^[“"']+|[”"'.!?]+$/g, "");
    const fw = fold(f).split(" ").filter(Boolean);
    if (!fw.length || NEG_RE.test(f) || fw.length > 5) continue;
    if (title && fold(f) === fold(title)) continue;
    const meaningful = fw.some((w) => !STOP.has(w) && !P.controlWords.has(w));
    const pictured = matchLex(fold(f), P.lex.image).length || matchLex(fold(f), P.lex.sacred).some((h) => !["praise", "worship"].includes(h.phrase));
    if (meaningful || pictured) fragments.push(f);
    if (fragments.length >= 5) break;
  }

  const explicit = route === "named" || route === "no words" || route === "sacred" || route === "chosen";
  const confidence = Math.round(100 * Math.min(1, 0.35 + (explicit ? 0.3 : 0) + (images.length ? 0.15 : 0) + (levels.length ? 0.1 : 0) + (instruments.length || emotionIds.length ? 0.1 : 0))) / 100;
  const intent = {
    text: raw, album, route, ranked, scores, conflict, named,
    instrumental: !A.lyrical, wordsAsked: instrumentalCue ? "none" : lyricalCue ? "words" : null,
    sacred: sacred || bible, sacredFromAlbum: bible && !sacred,
    energy, energySet: levels.length > 0, emotion, emotions: emotionIds,
    images, thread: images.filter((id) => P.project.thread.includes(id)), fragments,
    instruments, bpm, key, title, confidence, answered: false,
  };
  intent.question = clarify(intent, P, settings);
  return intent;
}
const ORDER = ["folk", "electronic", "rock", "jazz", "pristine"];

/** At most one question, only when the answer changes the pack. */
export function clarify(intent, P, settings = DEFAULT_SETTINGS) {
  if (intent.answered) return null;
  const S = { ...DEFAULT_SETTINGS, ...settings };
  if (intent.conflict?.kind === "words") {
    const L = P.albumById.get(intent.conflict.album);
    return { id: "words", text: `Words or no words? You said no words, and ${L.short} songs carry lyrics.`, options: [
      { label: "No words: Instrumental album", patch: { album: "pristine" } },
      { label: `Words: ${L.short} album`, patch: { album: L.id } }] };
  }
  if (intent.route === "guessed" || intent.route === "default") {
    const opts = intent.ranked.filter((id) => !P.albumById.get(id).solo).slice(0, 3);
    if (!opts.includes(intent.album)) opts[2] = intent.album;
    return { id: "album", text: "Which album is this for?", options: opts.map((id) => ({ label: P.albumById.get(id).title, patch: { album: id } })) };
  }
  if (intent.sacredFromAlbum) {
    const other = intent.ranked.find((id) => id !== S.bibleAlbum && P.albumById.get(id).lyrical) || "folk";
    return { id: "sacred", text: `${P.albumById.get(S.bibleAlbum).short} is the Bible-rooted album. Keep it there?`, options: [
      { label: "Yes, Bible-rooted", patch: {} },
      { label: `Secular: ${P.albumById.get(other).short} album`, patch: { album: other } }] };
  }
  return null;
}

/** One-tap corrections: {album, energy, instrumental, sacred, emotion}. Marks the question answered. */
export function correct(intent, patch, P, settings = DEFAULT_SETTINGS) {
  const S = { ...DEFAULT_SETTINGS, ...settings };
  const it = { ...intent, ...patch, answered: true, question: null };
  if (patch.instrumental === true && P.albumById.get(it.album).lyrical) it.album = "pristine";
  if (patch.instrumental === false && !P.albumById.get(it.album).lyrical) it.album = intent.ranked?.find((id) => P.albumById.get(id).lyrical) || "folk";
  const A = P.albumById.get(it.album);
  it.instrumental = !A.lyrical;
  const bible = it.album === S.bibleAlbum;
  if (patch.album !== undefined || patch.instrumental !== undefined) {
    it.sacredFromAlbum = bible && !intent.sacred;
    it.sacred = bible || (intent.sacred && !intent.sacredFromAlbum);
  }
  if (patch.sacred === false && bible) it.sacred = true; // the Bible-rooted album stays Bible-rooted
  if (bible) it.energy = Math.max(it.energy, 4);
  it.energy = clamp(Math.round(it.energy), 1, 5);
  it.route = "chosen";
  return it;
}

/** The comprehended intent as one line of tappable parts. */
export function intentParts(intent, P, extra = {}) {
  const A = P.albumById.get(intent.album);
  const lvl = P.energy[intent.energy - 1];
  const imgs = intent.images.length ? intent.images : [];
  const parts = [
    { key: "album", text: `${A.title}` },
    { key: "words", text: intent.instrumental ? "instrumental directive" : "lyrics: verse, pre-chorus, chorus, bridge" },
    { key: "images", text: imgs.length ? imgs.join(" + ") : "thread images (bird + seed + light)" },
    { key: "emotion", text: P.emotionById.get(intent.emotion)?.label || intent.emotion },
    { key: "energy", text: `${lvl.label} ${intent.energy}/5` },
    { key: "sacred", text: intent.sacred ? "Bible-rooted" : "secular" },
  ];
  if (intent.bpm) parts.push({ key: "bpm", text: `${intent.bpm} BPM` });
  if (intent.key) parts.push({ key: "key", text: intent.key });
  if (intent.instruments.length) parts.push({ key: "instruments", text: intent.instruments.map((id) => P.instById.get(id).short).join(", ") });
  if (extra.continues) parts.push({ key: "continues", text: `continues “${extra.continues.title}”` });
  return parts;
}
export const intentLine = (intent, P, extra) => intentParts(intent, P, extra).map((p) => p.text).join(" · ");

// ---------- 2. the pack ----------
/** Turn an intent into a spec: every choice the prompt and lyrics are rendered from. */
export function makeSpec(intent, P, opts = {}) {
  const S = { ...DEFAULT_SETTINGS, ...(opts.settings || {}) };
  const A = P.albumById.get(opts.album || intent.album);
  const seed = `${intent.text}|${A.id}|${opts.seed ?? 0}|${opts.n ?? ""}`;
  const r = rng(seed);
  const bible = A.id === S.bibleAlbum;
  const energy = clamp(Math.round(opts.energy ?? intent.energy), bible ? 4 : 1, 5);
  const emo = P.emotionById.get(intent.emotion) || P.emotionById.get("hope");
  const texture = (intent.emotion === "wild" || intent.emotions?.includes("wild")) && energy >= 4 ? "wild" : energy <= 2 || A.solo ? "pristine" : "";
  let insts;
  if (A.solo) {
    const own = intent.instruments.filter((id) => P.instById.get(id).solo);
    insts = [opts.solo || own[0] || pick(A.palette, r)];
  } else {
    // the album's anchor (palette[0]) always plays; then the user's own, then a shuffle of the palette
    const own = intent.instruments.filter((id) => !["birdsong"].includes(id));
    const fam = (id) => P.instById.get(id).family;
    const anchor = A.palette[0];
    let pool = shuffled(A.palette.slice(1).filter((id) => !own.includes(id) && id !== "birdsong"), r);
    if (energy <= 2) pool = pool.filter((id) => fam(id) !== "percussion");
    const want = energy <= 2 ? 3 : 4;
    insts = uniq([...own, anchor, ...pool]).slice(0, Math.max(want, own.length + 1));
    if (energy >= 4 && !insts.some((id) => fam(id) === "percussion")) { const p = pool.find((id) => fam(id) === "percussion"); if (p) insts[insts.length - 1] = p; }
    const tex = intent.images.map((id) => P.imageById.get(id).texture).find(Boolean);
    if ((tex && ["folk", "electronic"].includes(A.id)) || intent.instruments.includes("birdsong")) insts.push("birdsong");
    if (bible && energy >= 5 && !insts.some((id) => /choir/.test(id))) insts.splice(Math.min(3, insts.length), 0, "gospel-choir");
  }
  const lead = insts.find((id) => !["percussion", "texture", "electronic"].includes(P.instById.get(id).family) && !/bass|choir/.test(id)) || insts[0];
  const lvl = P.energy[energy - 1];
  const [lo, hi] = A.bpm;
  const bpm = intent.bpm || clamp(Math.round((lo + (hi - lo) * lvl.bpmAt) / 2) * 2 + (opts.bpmShift || 0), 40, 220);
  let key = opts.key || intent.key;
  if (!key) {
    const wantMinor = emo.minor === true ? true : emo.minor === false ? false : null;
    const pool = wantMinor === null ? A.keys : A.keys.map((k) => (E.parseKey(k).minor === wantMinor ? k : E.relativeKey(k)));
    key = pick(pool, r);
  }
  const images = intent.images.length ? intent.images : [...P.project.thread];
  return {
    album: A.id, energy, emotion: emo.id, sacred: bible || !!intent.sacred, instrumental: !A.lyrical, solo: !!A.solo,
    insts, lead, texture, bpm, key, images, fragments: intent.fragments || [], title: opts.title || intent.title || null,
    continues: opts.continues || null, role: opts.role || null, roleLabel: opts.roleLabel || "", short: !!opts.short,
    notes: [], vocalExtra: "", trim: false, sparse: false, seed, intake: intent.text,
  };
}

/** Choose the hook (lyrical) or title (instrumental) once, so refines keep the same song. */
function chooseHook(spec, P, used) {
  const r = rng(spec.seed + "|hook");
  const have = (t) => used && used.has(fold(t));
  const imgBanks = uniq([...spec.images, ...P.project.thread]).map((id) => P.imageById.get(id)).filter(Boolean);
  if (spec.instrumental) {
    const inst = P.instById.get(spec.insts[0]);
    const s = cap(inst.short);
    const own = spec.images.length && spec.images.join() !== P.project.thread.join() ? imgBanks.flatMap((b) => b.titles) : [];
    const cands = uniq([...(spec.title ? [spec.title] : []), ...own, spec.texture === "wild" ? `Wild ${s}` : `${s} Song`, ...imgBanks.flatMap((b) => b.titles), ...P.images.flatMap((b) => b.titles)]);
    const t = cands.find((c) => !have(c)) || `${s} Study ${Math.floor(r() * 90) + 10}`;
    return { title: t, lines: [] };
  }
  const sacredHooks = spec.sacred ? P.sacred.hook : [];
  const pools = [...sacredHooks, ...imgBanks.flatMap((b) => b.hook), ...P.images.flatMap((b) => b.hook)];
  if (spec.title) {
    const exact = pools.find((hk) => fold(hk.title) === fold(spec.title));
    if (exact) return exact;
  }
  const firstPool = spec.sacred ? sacredHooks : imgBanks[0]?.hook || [];
  const ordered = uniq([...shuffled(firstPool, r), ...pools]);
  const hk = ordered.find((h) => !have(h.title)) || ordered[0];
  return spec.title ? { ...hk, title: spec.title } : hk;
}

/** Original lyrics with verse, pre-chorus, chorus, bridge and outro, from the image and scripture banks. */
export function writeLyrics(spec, P) {
  if (spec.instrumental) return "";
  const r = rng(spec.seed + "|lyrics");
  const banks = uniq([...spec.images, ...P.project.thread]).map((id) => P.imageById.get(id)).filter(Boolean);
  const verses = spec.sacred ? [...shuffled(P.sacred.verse, r).slice(0, 3), ...banks.flatMap((b) => b.verse.slice(0, 1))] : banks.flatMap((b) => shuffled(b.verse, r));
  const used = new Set();
  const take = () => { const c = verses.find((v) => !used.has(v[0])) || verses[0]; used.add(c[0]); return c; };
  const v1 = [take(), take()], v2 = [take(), take()];
  const pre = pick(P.pre[spec.energy >= 3 ? "rising" : "gentle"], r);
  const step = spec.continues?.stepIndex ?? 0;
  const threadImg = ["bird", "seed", "seed", "seed", "light", "light", "bird", "bird"][step % 8];
  const bridgeBank = spec.sacred ? P.sacred.bridge : (P.imageById.get(threadImg) || banks[0]).bridge;
  const bridge = pick(bridgeBank, r);
  const hook = spec.hook?.lines?.length ? spec.hook.lines : banks[0].hook[0].lines;
  const outro = [hook[0], pick(P.outro[spec.sacred ? "sacred" : spec.energy >= 4 ? "bright" : "gentle"], r)];
  const L = (xs) => xs.flat().map(cap).join("\n");
  const sec = [];
  sec.push(["Verse 1", L(v1)], ["Pre-Chorus", L(pre)], ["Chorus", L(hook)]);
  if (spec.short) sec.push(["Outro", L(outro)]);
  else {
    if (!spec.trim) sec.push(["Verse 2", L(v2)], ["Pre-Chorus", L(pre)]);
    sec.push(["Chorus", L(hook)], ["Bridge", L(bridge)], ["Final Chorus", L(hook)], ["Outro", L(outro)]);
  }
  return "Lyrics:\n" + sec.map(([t, body]) => `[${t}]\n${body}`).join("\n\n");
}

/** Render a spec into a Flow Music pack. opts: {catalog, settings, used (titles in use)}. */
export function renderPack(spec, P, opts = {}) {
  const S = { ...DEFAULT_SETTINGS, ...(opts.settings || {}) };
  const A = P.albumById.get(spec.album);
  const lvl = P.energy[spec.energy - 1];
  const emo = P.emotionById.get(spec.emotion);
  const inst = (id) => P.instById.get(id);
  if (!spec.hook) spec.hook = chooseHook(spec, P, opts.used);
  const title = spec.title || spec.hook.title;
  const famOf = (id) => P.families[inst(id).family] || P.families.texture;
  const tex = spec.texture === "wild" ? "wild" : "pristine";

  // theory engine: chords and the solfeggio sentence for this key
  let harmony = "", tuning = "";
  if (opts.catalog) {
    const chips = uniq([A.genreChips[0], emo?.moodChip, ...spec.insts.map((id) => inst(id).chip)].filter((id) => id && opts.catalog.byId.has(id)));
    const state = { ...E.blankState(), chips, bpm: spec.bpm, key: spec.key, vocals: spec.instrumental ? "instrumental" : "vocals", solfeggio: S.solfeggio, query: spec.intake || "" };
    try {
      const bp = E.songBlueprint(state, opts.catalog);
      const chordal = !spec.solo || ["hammer", "pluck"].includes(inst(spec.insts[0]).family);
      if (S.harmony !== false && chordal) harmony = harmonySentence(bp, { color: false, swing: false });
      tuning = E.tuningFor(state, opts.catalog, spec.key);
    } catch { /* theory is optional */ }
  }

  const moodItems = (s) => String(s || "").split(/,\s*|\s+and\s+/).map((x) => x.trim()).filter(Boolean);
  const moodText = joinList(uniq([...moodItems(emo?.mood), ...moodItems(lvl.mood)]).slice(0, 4));
  const step = P.project.steps[(spec.continues?.stepIndex ?? 0) % P.project.steps.length];
  const thread = spec.continues?.title ? `It continues “${spec.continues.title}”: now ${step}` : `It begins the ${P.project.title} thread: ${step}`;
  const style = spec.texture === "wild" && A.solo ? A.style[4] : A.style[spec.energy - 1];
  const sacredTag = spec.sacred && A.lyrical ? ", a joyful song of praise rooted in scripture" : "";
  let list = spec.sparse ? spec.insts.filter((id) => !["percussion"].includes(inst(id).family)).slice(0, 2) : [...spec.insts];
  if (!list.length) list = spec.insts.slice(0, 1);
  // say it like a producer: melody instruments first, then bass, voices, drums, texture
  const rank = (id) => { const f = inst(id).family; return /bass/.test(id) ? 2 : f === "voice" ? 3 : f === "percussion" ? 4 : f === "texture" ? 5 : f === "electronic" ? 1 : 0; };
  list = list.map((id, i) => [id, i]).sort((a, b) => rank(a[0]) - rank(b[0]) || a[1] - b[1]).map(([id]) => id);
  const named = list.filter((id) => id !== "birdsong").map((id) => inst(id).name);
  const withBird = list.includes("birdsong");
  const details = uniq(list.filter((id) => id !== "birdsong").map((id) => inst(id).sound));

  const E_ = {}; // sentences by name; trimmed in a fixed order to stay inside the budget
  E_.genre = end(`${cap(style)}, ${A.scene}${sacredTag}`);
  E_.mood = end(`The mood is ${moodText}`);
  E_.imagery = spec.fragments.length ? end(`Imagery: ${spec.fragments.join(", ")}`) : "";
  E_.thread = end(thread);
  if (A.solo) E_.instruments = end(`Featuring the ${named[0].replace(/^solo /, "")} alone, ${famOf(list[0])[tex]}`);
  else E_.instruments = end(`Featuring ${joinList(named.slice(0, spec.trimInsts ? 3 : 6))}${withBird ? ", with field-recorded birdsong drifting in" : ""}`);
  E_.lead = !A.solo && spec.lead && !spec.sparse ? end(`The ${inst(spec.lead).short} plays the answering melody between the vocal lines`) : "";
  const sf = (n) => end(`${P.soundFirst.lead}: ${details.slice(0, n).join("; ")}, ${P.soundFirst.tail}`);
  E_.sound = sf(A.solo ? 1 : 2);
  E_.tempo = end(`${spec.bpm} BPM in ${spec.key}, ${spec.texture === "wild" && A.solo ? A.groove[4] : A.groove[spec.energy - 1]}`);
  E_.harmony = harmony ? end(harmony) : "";
  E_.tuning = tuning ? end(tuning) : "";
  if (A.solo) E_.vocals = end(`Instrumental: the ${inst(list[0]).short} carries every melody, solo and exposed${spec.texture === "wild" ? `, with ${famOf(list[0]).wild}` : ""}`);
  else {
    const choir = spec.sacred && spec.energy >= 4 && !/choir/.test(A.vocal[spec.energy - 1]) ? ", with a gospel choir answering the chorus" : "";
    E_.vocals = end(`Vocals: ${A.vocal[spec.energy - 1]}${choir}${spec.vocalExtra ? `, ${spec.vocalExtra}` : ""}, sung in English, with original lyrics in verses, pre-choruses, choruses and a bridge`);
  }
  E_.notes = spec.notes.length ? spec.notes.map(end).join(" ") : "";
  E_.arc = A.solo ? end(spec.short ? "About 1 minute 30 seconds long" : "About 2 minutes 45 seconds long") : end(`${(spec.arcShort ? P.arcs.short : P.arcs.song)[spec.energy - 1]}; about ${spec.short ? "1 minute 30 seconds" : "3 minutes"} long`);
  let timeline = "";
  if (A.solo) {
    const T = P.timelines[spec.texture === "wild" ? "wild" : spec.energy >= 3 ? "flowing" : "calm"];
    const f = famOf(list[0]);
    timeline = "Timeline:\n" + T.map((l) => l.replace("{inst}", inst(list[0]).short).replace("{register}", f.register).replace("{technique}", f[tex])).join("\n");
  }

  const order = ["genre", "mood", "imagery", "thread", "instruments", "lead", "sound", "tempo", "harmony", "tuning", "vocals", "notes", "arc"];
  const text = () => order.map((k) => E_[k]).filter(Boolean).join(" ").replace(/\s+\./g, ".").trim();
  const total = () => words(text()) + words(timeline);
  const dropped = [];
  const steps = [
    () => { if (E_.lead) { E_.lead = ""; dropped.push("lead"); } },
    () => { if (E_.harmony) { E_.harmony = ""; dropped.push("harmony"); } },
    () => { if (!A.solo && !spec.arcShort) { E_.arc = end(`${P.arcs.short[spec.energy - 1]}; about ${spec.short ? "1 minute 30 seconds" : "3 minutes"} long`); dropped.push("long arc"); } },
    () => { if (E_.imagery) { E_.imagery = ""; dropped.push("imagery"); } },
    () => { if (!A.solo && details.length > 1) { E_.sound = sf(1); dropped.push("second sound detail"); } },
    () => { if (!A.solo) { E_.instruments = end(`Featuring ${joinList(named.slice(0, 3))}${withBird ? ", with birdsong" : ""}`); dropped.push("instrument list"); } },
    () => { if (A.solo && E_.arc) { E_.arc = ""; dropped.push("length"); } },
  ];
  for (const s of steps) { if (total() <= PROMPT_BUDGET) break; s(); }
  const prompt = timeline ? `${text()}\n${timeline}` : text();
  const lyrics = writeLyrics(spec, P);
  const parts = {
    decor: `${cap(style)}, ${A.scene}${sacredTag}`,
    instrumentation: named.join("; ") + (withBird ? "; field-recorded birdsong" : ""),
    soundFirst: details.join("; "),
    vocal: A.solo ? `Instrumental: ${inst(list[0]).name.replace(/^solo /, "")}, solo` : `${A.vocal[spec.energy - 1]}${spec.vocalExtra ? `, ${spec.vocalExtra}` : ""}`,
    tempo: `${spec.bpm} BPM, ${spec.key}`, mood: moodText, thread, harmony, tuning,
  };
  return { title, prompt, lyrics, spec, parts, dropped, album: A.id, instrumental: !!spec.instrumental, words: words(prompt) };
}

/** Intake intent → complete pack. opts: {catalog, settings, continues, seed, used, title, slot}. */
export function buildPack(intent, P, opts = {}) {
  const spec = makeSpec(intent, P, opts);
  return renderPack(spec, P, opts);
}

/** Variation mode: one seed, five genre decors (one pack per album). */
export function fiveDecors(intent, P, opts = {}) {
  const S = { ...DEFAULT_SETTINGS, ...(opts.settings || {}) };
  const used = new Set(opts.used || []);
  return P.albums.map((A) => {
    const it = correct(intent, { album: A.id }, P, S);
    if (A.id !== S.bibleAlbum && !intent.sacred) it.sacred = false;
    const pk = buildPack(it, P, { ...opts, used });
    used.add(fold(pk.title));
    return pk;
  });
}

/** Batch mode: one intake → a whole album's packs (roles, energies, keys and the thread walk across it). */
export function batchAlbum(intent, P, opts = {}) {
  const S = { ...DEFAULT_SETTINGS, ...(opts.settings || {}) };
  const albumId = opts.album || intent.album;
  const A = P.albumById.get(albumId);
  const count = clamp(Math.round(opts.count || S.slots || 15), 1, E.MAX_ALBUM);
  const it = albumId === intent.album ? intent : correct(intent, { album: albumId }, P, S);
  const roles = E.albumRoles(count);
  const r = rng(`${intent.text}|batch|${albumId}|${opts.seed ?? 0}`);
  const home = makeSpec(it, P, { ...opts, album: albumId }).key;
  const used = new Set(opts.used || []);
  const imgCycle = uniq([...it.images, ...A.images, ...P.project.thread, ...P.images.map((i) => i.id)]);
  const solos = A.solo ? uniq([...it.instruments.filter((id) => P.instById.get(id).solo), ...shuffled(A.palette, r)]) : [];
  let deepN = 0;
  let prev = opts.continues || null;
  const tracks = roles.map((role, i) => {
    const R = E.ALBUM_ROLES[role];
    const lyrInterlude = role === "interlude" && A.lyrical;
    const e = clamp(Math.round(it.energy + (R.energy - 0.65) * 4), A.id === S.bibleAlbum ? 4 : 1, 5);
    const keyBy = { single: home, opener: home, lead: E.relativeKey(home), title: home, slow: E.relativeKey(home), peak: E.transposeKey(home, 2), closer: home, second: E.transposeKey(home, 7), interlude: home };
    const key = role === "deep" ? E.transposeKey(home, deepN++ % 2 ? 5 : 7) : keyBy[role];
    const images = i === 0 && it.images.length ? it.images : [imgCycle[i % imgCycle.length], ...it.images.slice(0, 1)];
    const ti = { ...it, images: uniq(images), title: i === 0 ? it.title : null, bpm: it.bpm ? clamp(it.bpm + Math.round((R.energy - 0.65) * 20), 40, 220) : null };
    const stepIndex = prev ? (prev.stepIndex ?? 0) + 1 : 0;
    const spec = makeSpec(ti, P, { ...opts, album: albumId, energy: e, key, n: i + 1, solo: A.solo ? solos[i % solos.length] : null, role, roleLabel: lyrInterlude ? "Reprise" : R.label, short: role === "interlude", continues: prev ? { ...prev, stepIndex } : { title: null, stepIndex: 0 }, bpmShift: Math.round((r() - 0.5) * 6) * 2 });
    const pk = renderPack(spec, P, { ...opts, used });
    used.add(fold(pk.title));
    prev = { title: pk.title, stepIndex, trackId: null };
    return { n: i + 1, role, roleLabel: spec.roleLabel, pack: pk };
  });
  return { album: albumId, count, tracks };
}

// ---------- 3. refine (listen feedback → next version) ----------
const LYRIC_ASK = /\b(verse|chorus|bridge|lyric|lyrics|line|lines|rhyme|rhymes|words? about|sing about|story)\b/i;
/** Read listen feedback ("more wild, lift the chorus") into moves and instruments to add. */
export function readFeedback(text, P) {
  const norm = fold(text);
  const hits = matchLex(norm, P.lex.refine);
  let moves = uniq(hits.map((h) => h.id));
  if (moves.includes("no-words")) moves = moves.filter((m) => m !== "add-words");
  const rest = blank(norm, hits);
  const add = uniq(matchLex(rest, P.lex.inst).map((h) => h.id));
  return { moves, add, rest: rest.replace(/\s+/g, " ").trim() };
}

/** Apply feedback to a pack's spec and render the next version. Returns {pack, changeNote, skill, moves}. */
export function refine(pack, feedback, P, opts = {}) {
  const S = { ...DEFAULT_SETTINGS, ...(opts.settings || {}) };
  const spec = clone(pack.spec);
  const { moves, add } = readFeedback(feedback, P);
  const notes = [], skills = [];
  const A0 = P.albumById.get(spec.album);
  const fam = (id) => P.families[P.instById.get(id)?.family] || P.families.texture;
  const fill = (s) => s.replace("{wild}", fam(spec.lead || spec.insts[0]).wild).replace("{pristine}", fam(spec.lead || spec.insts[0]).pristine);
  for (const id of moves) {
    const m = P.refineById.get(id);
    if (m.energy) spec.energy = clamp(spec.energy + m.energy, spec.album === S.bibleAlbum ? 4 : 1, 5);
    if (m.texture) spec.texture = m.texture;
    if (m.texture === "wild" && !A0.solo) { const ld = P.instById.get(spec.lead || spec.insts[0]); const s = `The ${ld.short} plays wild: ${fam(ld.id).wild}`; if (!spec.notes.includes(s)) spec.notes.push(s); }
    if (m.sparse) spec.sparse = true;
    if (m.bpm) spec.bpm = clamp(Math.round(spec.bpm * (1 + m.bpm) / 2) * 2, 40, 220);
    if (m.mode) { const minor = E.parseKey(spec.key)?.minor; if ((m.mode === "minor") !== !!minor) spec.key = E.relativeKey(spec.key); }
    if (m.arc && !spec.notes.includes(m.arc)) spec.notes.push(m.arc);
    if (m.vocal && !A0.solo) spec.vocalExtra = m.vocal;
    if (m.lyrics === "trim") spec.trim = true;
    if (m.instrumental === true && !spec.instrumental) {
      spec.album = "pristine"; spec.instrumental = true; spec.solo = true;
      spec.insts = [spec.insts.find((i) => P.instById.get(i).solo) || "violin"]; spec.hook = null; spec.title = pack.title;
    }
    if (m.instrumental === false && spec.instrumental) {
      const home = opts.lyricalAlbum || "folk";
      spec.album = home; spec.instrumental = false; spec.solo = false; spec.hook = null; spec.title = null;
      spec.insts = uniq([...spec.insts, ...P.albumById.get(home).palette.slice(0, 3)]);
    }
    notes.push(fill(m.note)); skills.push(fill(m.skill));
  }
  // a calmer, pristine take is no longer "wild" in mood either
  if (spec.texture === "pristine" && spec.emotion === "wild") spec.emotion = "wonder";
  const A = P.albumById.get(spec.album);
  for (const id of add) {
    if (A.solo) continue;
    if (!spec.insts.includes(id)) { spec.insts.splice(Math.min(2, spec.insts.length), 0, id); notes.push(`Added ${P.instById.get(id).short}`); }
  }
  if (!moves.length && !add.length) {
    const note = String(feedback || "").trim().replace(/\s+/g, " ").slice(0, 160);
    // new words need a writer: the built-in engine reshapes sound, so lyric requests go to Claude
    if (note && LYRIC_ASK.test(note)) return { pack: { ...pack }, changeNote: `Needs new words: “${note}”. Press Refine with Claude.`, skill: "", moves: [], needsClaude: true };
    if (note) { spec.notes.push(cap(note)); notes.push(`Added your note: “${note}”`); }
  }
  const next = renderPack(spec, P, { ...opts, used: opts.used });
  // an edited or pasted version: keep its words, apply only the tempo, key and notes changes
  if (pack.manual && A.id === A0.id) {
    let p = pack.prompt;
    if (spec.bpm !== pack.spec.bpm) p = p.replace(/\b\d{2,3}(\s*)BPM\b/, `${spec.bpm}$1BPM`);
    if (spec.key !== pack.spec.key) p = p.replace(pack.spec.key, spec.key);
    const fresh = spec.notes.filter((n) => !pack.spec.notes.includes(n)).map(end).join(" ");
    if (fresh) { const cut = p.search(/\nTimeline:/); p = cut >= 0 ? `${p.slice(0, cut)} ${fresh}${p.slice(cut)}` : `${p} ${fresh}`; }
    let ly = pack.lyrics;
    if (spec.trim && !pack.spec.trim) ly = ly.replace(/\n\n\[Verse 2\][\s\S]*?(?=\n\n\[Chorus\])/, "").replace(/(\[Pre-Chorus\][\s\S]*?\n\n)(?=\[Chorus\][\s\S]*\[Pre-Chorus\])/, "$1");
    return { pack: { ...next, prompt: p.trim(), lyrics: ly, manual: true }, changeNote: notes.join("; ") || "No change", skill: skills.join(" ") , moves };
  }
  return { pack: next, changeNote: notes.join("; ") || "No change", skill: skills.join(" "), moves };
}

// ---------- 4. quality ----------
/** How singable the lines are: open-vowel or sonorant line endings, and words per line. */
export function tonality(lyrics) {
  const lines = String(lyrics || "").split("\n").map((l) => l.trim()).filter((l) => l && !/^\[|^lyrics:/i.test(l));
  if (!lines.length) return { lines: 0, openPct: 100, avgWords: 0 };
  const endW = (l) => (fold(l).match(/[a-z']+(?=[^a-z']*$)/) || [""])[0];
  // open vowels and sonorants ring; so do sung "-ah/-oh", a silent b (tomb) and long-vowel plurals (skies, trees)
  const open = (w) => /(a|e|i|o|u|y|w|l|m|n|r|gh|ng|ah|oh|eh|mb|ies|ees|yes|oes|ues|ays|eys|oys|ows|ews|aws)$/.test(w);
  const openN = lines.filter((l) => open(endW(l))).length;
  return { lines: lines.length, openPct: Math.round((100 * openN) / lines.length), avgWords: Math.round((lines.reduce((s, l) => s + words(l), 0) / lines.length) * 10) / 10 };
}

/** The rubric critic plus the Prompter's own checks. */
export function packChecks(pack, P, { catalog = null, settings = DEFAULT_SETTINGS } = {}) {
  const S = { ...DEFAULT_SETTINGS, ...settings };
  const A = P.albumById.get(pack.album);
  const rub = E.critique(pack.prompt, pack.lyrics);
  // a pristine solo track names one instrument on purpose
  if (A.solo) {
    const c = rub.checks.find((x) => x.id === "instruments");
    if (c && !c.ok && /\bsolo\b|\balone\b/i.test(pack.prompt)) { c.ok = true; c.fix = ""; c.detail = "solo by design"; }
    const total = rub.checks.reduce((s, x) => s + x.weight, 0);
    rub.score = Math.round((rub.checks.reduce((s, x) => s + (x.ok ? x.weight : 0), 0) / total) * 100) - (rub.checks.find((x) => x.id === "conflicts")?.ok ? 0 : 10);
    rub.grade = rub.score >= 90 ? "A" : rub.score >= 75 ? "B" : rub.score >= 60 ? "C" : rub.score >= 40 ? "D" : "E";
  }
  const ly = String(pack.lyrics || "");
  const tags = ["[Verse 1]", "[Pre-Chorus]", "[Chorus]", "[Bridge]"];
  const t = tonality(ly);
  const checks = [
    { id: "soundFirst", label: "Sound-first: the sounds themselves are named", ok: /Sound-first[,:]/i.test(pack.prompt) },
    { id: "thread", label: "Names what it continues", ok: /\bIt (continues|begins)\b/.test(pack.prompt) },
    { id: "albumRule", label: A.lyrical ? "Lyrical album: lyrics with structure" : "Instrumental album: no lyrics, a timeline", ok: A.lyrical ? (pack.spec?.short ? ["[Verse 1]", "[Chorus]"] : tags).every((x) => ly.includes(x)) : !ly.trim() && /\binstrumental\b/i.test(pack.prompt) && /\[\d{2}:\d{2}\]/.test(pack.prompt), detail: A.lyrical ? "verse · pre-chorus · chorus · bridge" : "instrumental directive" },
  ];
  if (pack.album === S.bibleAlbum) checks.push({ id: "bible", label: "Bible-rooted, uproaring and cheerful", ok: (pack.spec?.energy ?? 5) >= 4 && new RegExp(`\\b(${P.sacred.words.join("|")}|He|King|sower|sparrow|grave|tomb|risen)\\b`, "i").test(ly) });
  if (A.lyrical) checks.push({ id: "tonality", label: "Word tonality: open, singable line endings", ok: t.openPct >= 55 && t.avgWords <= 11, detail: `${t.openPct}% open endings, ${t.avgWords} words a line` });
  return { score: rub.score, grade: rub.grade, rubric: rub, checks, ok: rub.score >= 75 && checks.every((c) => c.ok), tonality: t };
}

/** Prompt and lyrics as one block (what goes into Flow's "Let's create..." box). */
export const packText = (pack) => (pack.lyrics ? `${pack.prompt}\n\n${pack.lyrics}` : pack.prompt);

/** Claude's pack, held to the house rules: sound-first and thread sentences kept, tuning exact, instrumental means no lyrics. */
export function enforcePack(draft, o) {
  if (!o || typeof o !== "object") throw Object.assign(new Error("The answer wasn't a pack."), { code: "invalid_answer" });
  let prompt = String(o.prompt || "").trim();
  let lyrics = String(o.lyrics || "").trim();
  const split = prompt.match(/\n\s*lyrics:\s*\n?/i);
  if (split) { lyrics = lyrics || "Lyrics:\n" + prompt.slice(split.index + split[0].length).trim(); prompt = prompt.slice(0, split.index).trim(); }
  if (!prompt) throw Object.assign(new Error("The answer had no prompt."), { code: "invalid_answer" });
  const keep = (re, sentence, afterRe) => {
    if (re.test(prompt) || !sentence) return;
    const m = afterRe && afterRe.exec(prompt);
    if (m) { const at = m.index + m[0].length; prompt = `${prompt.slice(0, at)} ${sentence}${prompt.slice(at)}`; } else prompt = `${prompt} ${sentence}`;
  };
  const dSound = (draft.prompt.match(/Sound-first[,:][^\n]*?\.(?=\s|$)/) || [""])[0];
  const dThread = (draft.prompt.match(/It (?:continues|begins)[^\n]*?\.(?=\s|$)/) || [""])[0];
  const cut = prompt.search(/\nTimeline:/);
  const tail = cut >= 0 ? prompt.slice(cut) : "";
  prompt = cut >= 0 ? prompt.slice(0, cut) : prompt;
  keep(/Sound-first[,:]/i, dSound, /Featuring[^\n]*?\.(?=\s|$)/);
  keep(/\bIt (?:continues|begins)\b/, dThread, /The mood is[^\n]*?\.(?=\s|$)/);
  if (draft.instrumental) {
    lyrics = "";
    if (!/\binstrumental\b/i.test(prompt)) prompt = `Instrumental. ${prompt}`;
    prompt = (prompt + (tail || (draft.prompt.match(/\nTimeline:[\s\S]*$/) || [""])[0])).trim();
  } else {
    prompt = (prompt + tail).trim();
    if (lyrics && !/^lyrics:/i.test(lyrics)) lyrics = "Lyrics:\n" + lyrics;
    lyrics = E.formatLyrics(lyrics) || "";
    if (!/\[Chorus\]/i.test(lyrics) || !/\[Verse/i.test(lyrics)) lyrics = draft.lyrics;
  }
  // the solfeggio maths is the app's: the draft's sentence goes back word for word (from parts, or read off a stored version)
  const tuning = draft.parts?.tuning || (draft.prompt.match(/Solfeggio tuning:[^\n]*?\.(?=\s|$)/) || [""])[0];
  if (tuning) prompt = E.withTuning(prompt, tuning);
  return { ...draft, title: String(o.title || draft.title).trim().slice(0, 60), prompt, lyrics, why: String(o.why || "").trim(), manual: true, source: "claude", changeNote: String(o.changeNote || "").trim(), skill: String(o.skill || "").trim() };
}

export const PROMPTER_PLAYBOOK = [
  "Ed's directive, sound-first: hear just the sounds being played, not just the playing of the sounds. Every prompt names how each instrument physically sounds (breath, bow hair and rosin, reed buzz, hammer felt, fingertips on strings, wood and body resonance, the room) and asks for a pristine, close-miked presentation. Keep the sentence that starts 'Sound-first' (improve its details if you can) and keep it positive.",
  "Continuity: the five albums share one thread, the Seed of Potentiality (bird, seed, light). Keep the sentence that starts 'It continues' or 'It begins' so each song names what it continues. Never bring in material from other projects.",
  "The five-album spectrum: Folk & Americana, Jazz/Big Band/Lounge, Rock & Indie Pop and Electronic/Ambient/Chill always carry original lyrics with [Verse 1], [Pre-Chorus], [Chorus], [Verse 2], [Bridge], [Final Chorus] and [Outro] tags. Instrumental: Pristine Solo Instruments is the only instrumental album: one instrument alone, 'Instrumental' stated plainly, a [mm:ss] timeline, and an empty lyrics field.",
  "The Bible-rooted album is uproaring and cheerful: lyrics rooted in scripture (resurrection, the sower, the sparrow, the mustard seed, the light of the world) in your own original words; quote only public-domain translations, and only a few words.",
  "Exquisite word tonality: short lines with clear stresses, open vowels on held notes (oh, ay, ee, oo) and sonorant line endings (l, m, n, ng, r), clean rhymes, concrete images over abstractions.",
  "Make every pack copy-ready: the prompt alone in 'prompt' (60-210 words, Google's order), the lyrics alone in 'lyrics' under 'Lyrics:'.",
];

// ---------- 5. continuity + the album tracker ----------
/** The track this new song continues: newest prompted track in the same project (same album first). */
export function continuityFor(tracker, P, { album = null, excludeId = null } = {}) {
  if (!tracker) return null;
  const mine = (tracker.tracks || []).filter((t) => t.project === P.project.id && t.id !== excludeId && t.versions?.length);
  const newest = (xs) => [...xs].sort((a, b) => String(b.updatedAt || "").localeCompare(String(a.updatedAt || "")))[0];
  const prev = (album && newest(mine.filter((t) => t.album === album))) || newest(mine);
  if (!prev) return null;
  const last = prev.versions[prev.versions.length - 1];
  return { trackId: prev.id, title: prev.title, album: prev.album, slot: prev.slot, stepIndex: ((last.spec?.continues?.stepIndex ?? 0) + 1) % P.project.steps.length };
}

export function blankTracker(P, settings = {}) {
  const now = new Date().toISOString();
  return { kind: "flowsmith.prompter", v: 1, project: P.project.id, settings: { ...DEFAULT_SETTINGS, ...settings }, albums: P.albums.map((a) => ({ id: a.id, title: a.title })),
    tracks: [], queue: [], skills: [], release: {}, ticks: {}, createdAt: now, updatedAt: now };
}
export const slotsOf = (tracker, albumId) => clamp(tracker.albumSlots?.[albumId] || tracker.settings?.slots || 15, SLOT_RANGE[0], SLOT_RANGE[1]);
export const albumTracks = (tracker, albumId) => tracker.tracks.filter((t) => t.album === albumId).sort((a, b) => a.slot - b.slot);
export function freeSlot(tracker, albumId) {
  const taken = new Set(albumTracks(tracker, albumId).map((t) => t.slot));
  for (let s = 1; s <= SLOT_RANGE[1]; s++) if (!taken.has(s)) return s;
  return null;
}
export const titlesInUse = (tracker, exceptId = null) => new Set((tracker?.tracks || []).filter((t) => t.id !== exceptId).map((t) => fold(t.title)));

/** Seal a pack as the track's next version (SHA-256 chained, like every FLOWSMITH version). */
export async function addVersion(track, pack, meta = {}) {
  const prev = track.versions[track.versions.length - 1];
  const v = {
    n: (prev?.n || 0) + 1, title: pack.title, prompt: pack.prompt, lyrics: pack.lyrics || "", chips: [...(pack.spec?.insts || [])],
    settings: { album: pack.album, energy: pack.spec?.energy ?? null, bpm: pack.spec?.bpm ?? null, key: pack.spec?.key ?? "", instrumental: !!pack.instrumental },
    spec: pack.spec || null, manual: !!pack.manual, source: meta.source || pack.source || "engine",
    changeNote: meta.changeNote || "", feedback: meta.feedback || "", learned: meta.learned || "", createdAt: meta.createdAt || new Date().toISOString(),
  };
  const sealed = await E.sealVersion(v, prev?.hash);
  track.versions.push(sealed);
  track.title = pack.title;
  track.updatedAt = sealed.createdAt;
  if (track.status === "seed") track.status = "prompted";
  return sealed;
}
export const verifyTrack = (track) => E.verifyChain(track.versions || []);
/** A version back as a pack (for refine, copy and compare). */
export const packOf = (track, n = null) => {
  const v = n ? track.versions.find((x) => x.n === n) : track.versions[track.versions.length - 1];
  return v ? { title: v.title, prompt: v.prompt, lyrics: v.lyrics, spec: v.spec, album: v.settings?.album || track.album, instrumental: !!v.settings?.instrumental, manual: v.manual, parts: null } : null;
};

/** Put a new track in an album slot (first free one unless given). */
export function placeTrack(tracker, { album, slot = null, title = "", intake = "", status = "seed", id = null, pack = "", suggested = false }) {
  const s = slot && !albumTracks(tracker, album).some((t) => t.slot === slot) ? slot : freeSlot(tracker, album);
  if (!s) throw Object.assign(new Error(`The ${album} album is full (20 songs).`), { code: "full" });
  const now = new Date().toISOString();
  const t = { id: id || `t-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 7)}`, project: tracker.project, album, slot: s, title: title || `Song ${s}`, status, intake, pack, suggested, versions: [], createdAt: now, updatedAt: now };
  tracker.tracks.push(t);
  if (s > slotsOf(tracker, album)) tracker.albumSlots = { ...(tracker.albumSlots || {}), [album]: s };
  return t;
}
export function setStatus(tracker, track, status) {
  if (!STATUS_IDS.includes(status)) return;
  track.status = status; track.updatedAt = new Date().toISOString();
  if (STATUS_IDS.indexOf(status) >= 2) tracker.queue = tracker.queue.filter((id) => id !== track.id);
}
export function enqueue(tracker, id) { if (!tracker.queue.includes(id)) tracker.queue.push(id); }
export function moveInQueue(tracker, id, delta) {
  const i = tracker.queue.indexOf(id), j = i + delta;
  if (i < 0 || j < 0 || j >= tracker.queue.length) return;
  [tracker.queue[i], tracker.queue[j]] = [tracker.queue[j], tracker.queue[i]];
}
export const queueTracks = (tracker) => tracker.queue.map((id) => tracker.tracks.find((t) => t.id === id)).filter((t) => t && t.versions.length);

/** Counts per status for an album. */
export function albumSummary(tracker, albumId) {
  const ts = albumTracks(tracker, albumId);
  const by = Object.fromEntries(STATUS_IDS.map((s) => [s, 0]));
  for (const t of ts) by[t.status] = (by[t.status] || 0) + 1;
  return { slots: slotsOf(tracker, albumId), filled: ts.length, by };
}

/** The queue as numbered copy blocks, in generation order. */
export function queueText(tracker, P) {
  return queueTracks(tracker).map((t, i) => {
    const v = t.versions[t.versions.length - 1];
    return `${String(i + 1).padStart(2, "0")}. ${t.title} (${P.albumById.get(t.album).short} #${t.slot})\n${v.prompt}${v.lyrics ? `\n\n${v.lyrics}` : ""}`;
  }).join("\n\n----------\n\n");
}
/** An album object the Conductor's buildJob understands: the lyrics ride in the same box after "Lyrics:". */
export function queueAlbum(tracker, P, title = "") {
  const ts = queueTracks(tracker);
  return { title: title || `Prompter queue ${new Date().toISOString().slice(0, 10)}`, concept: P.project.summary,
    tracks: ts.map((t, i) => { const v = t.versions[t.versions.length - 1]; return { n: i + 1, title: t.title, prompt: v.lyrics ? `${v.prompt}\n\n${v.lyrics}` : v.prompt, trackId: t.id }; }) };
}

/** Free-release gate: every terms item ticked and every track on the album Kept. Publishing is always Ed's own act. */
export function releaseGate(tracker, albumId, P, { tracks = null, expected = 0 } = {}) {
  const rel = tracker.release?.[albumId] || {};
  const terms = P.release.terms.filter((t) => !rel.terms?.[t.id]?.ok);
  const ts = tracks || albumTracks(tracker, albumId);
  const notKept = ts.filter((t) => t.status !== "kept");
  const missing = [];
  if (!ts.length) missing.push("No tracks yet");
  else if (expected && ts.length < expected) missing.push(`${expected - ts.length} of the ${expected} songs not in FLOWSMITH yet`);
  if (notKept.length) missing.push(`${notKept.length} track${notKept.length > 1 ? "s" : ""} not Kept yet`);
  if (terms.length) missing.push(`${terms.length} terms item${terms.length > 1 ? "s" : ""} to verify`);
  const slots = slotsOf(tracker, albumId);
  const short = ts.length < SLOT_RANGE[0] ? `${ts.length} of the ${SLOT_RANGE[0]}-${SLOT_RANGE[1]} songs planned` : "";
  return { ready: !missing.length, missing, terms, notKept, slots, short };
}

/** Skills: proposed from refines (quarantine), approved by Ed into the ledger. */
export function proposeSkill(tracker, { name, evidence = "", trackId = null, n = null }) {
  const nm = String(name || "").trim().slice(0, 200);
  if (!nm || tracker.skills.some((s) => fold(s.name) === fold(nm))) return null;
  const s = { id: `k-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 6)}`, name: nm, evidence: String(evidence).slice(0, 300), trackId, n, status: "pending", createdAt: new Date().toISOString() };
  tracker.skills.unshift(s);
  return s;
}

/** First run: the tracker seeded with Ed's existing packs, each a sealed v1 chained along the thread. */
export async function seedTracker(P, seeds, opts = {}) {
  const tracker = blankTracker(P, opts.settings);
  const S = tracker.settings;
  for (const sd of seeds.tracks || []) {
    const album = sd.album === "@bible" ? S.bibleAlbum : sd.album;
    if (!P.albumById.has(album)) continue;
    const intent = comprehend(sd.intake, P, { settings: S, album, title: sd.title || null });
    const t = placeTrack(tracker, { album, slot: sd.slot, title: sd.title || "", intake: sd.intake, status: "seed", id: sd.id, pack: sd.pack || "", suggested: !!sd.suggested });
    if (sd.status === "seed") { t.title = sd.title || intent.fragments[0] || t.title; continue; }
    const continues = continuityFor(tracker, P, { excludeId: t.id });
    const pack = sd.prompt ? { ...buildPack(intent, P, { ...opts, settings: S, continues }), title: sd.title, prompt: sd.prompt, lyrics: sd.lyrics || "", manual: true } : buildPack(intent, P, { ...opts, settings: S, continues, used: titlesInUse(tracker, t.id) });
    await addVersion(t, pack, { source: sd.prompt ? "original" : "seed", changeNote: `Seeded from “${sd.pack || sd.intake}”` });
    t.status = sd.status || "prompted";
    if (t.status === "prompted") enqueue(tracker, t.id);
  }
  return tracker;
}

/** A Studio state for "Open in Studio": the album's genre pad, the mood, the instruments, BPM, key and the lyrics. */
export function studioStateOf(pack, P, intakeText = "") {
  const A = P.albumById.get(pack.album);
  const sp = pack.spec || {};
  const emo = P.emotionById.get(sp.emotion);
  const chips = uniq([A.genreChips[0], emo?.moodChip, ...(sp.insts || []).map((id) => P.instById.get(id)?.chip), pack.instrumental ? "vo-instrumental" : null].filter(Boolean));
  return { ...E.blankState(), query: intakeText || sp.intake || "", brief: (sp.fragments || []).join(", "), chips, bpm: sp.bpm || null, key: sp.key || "",
    vocals: pack.instrumental ? "instrumental" : "vocals", lyricsMode: pack.lyrics ? "mine" : "theme", lyrics: pack.lyrics ? pack.lyrics.replace(/^Lyrics:\s*/i, "") : "", length: "full" };
}
