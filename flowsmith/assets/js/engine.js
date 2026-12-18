// FLOWSMITH prompt engine: pure functions, no DOM. Runs in the browser and in Node (tests).
// Builds Flow Music prompts in Google's order, critiques them against a written rubric,
// diffs versions, hash-chains history, and fills offline "next step" templates.

import { blueprint, maestroLines, tuningSentence, harmonySentence, chordLine, chordsInPrompt, solfeggioFromPrompt, romanOf, solfeggio as solfeggioInfo, CONCERT_PITCH, KEY_CHIPS, solfeggioLadder, hzForMood, familyOf, keyName, keyOf as theoryKey, pcOf, tuneFor, matchSolfeggio, cents as centsBetween } from "./theory.js";

export const FLOW_URL = "https://flowmusic.app";
export const LABS_URL = "https://labs.google";

// Google's prompt order (Lyria guide, still the order for Lyria 4): genre & style, mood, instrumentation,
// tempo & rhythm, vocal style & language, then lyrics. Structure and mix notes follow.
export const SLOTS = ["genre", "mood", "instruments", "tempo", "vocals", "structure", "production"];

export const CATEGORIES = [
  { id: "genre", label: "Genre & style", slot: "genre", tone: "red" },
  { id: "era", label: "Era", slot: "genre", tone: "red" },
  { id: "usecase", label: "Use it for", slot: "genre", tone: "red" },
  { id: "mood", label: "Mood", slot: "mood", tone: "orange" },
  { id: "energy", label: "Energy", slot: "mood", tone: "orange" },
  { id: "drums", label: "Drums & percussion", slot: "instruments", tone: "yellow" },
  { id: "bass", label: "Bass", slot: "instruments", tone: "yellow" },
  { id: "synths", label: "Synths", slot: "instruments", tone: "yellow" },
  { id: "keys", label: "Keys & piano", slot: "instruments", tone: "yellow" },
  { id: "guitars", label: "Guitars", slot: "instruments", tone: "yellow" },
  { id: "orchestral", label: "Strings, brass & choir", slot: "instruments", tone: "yellow" },
  { id: "world", label: "World instruments", slot: "instruments", tone: "yellow" },
  { id: "tuning", label: "Tunings", slot: "instruments", tone: "yellow" },
  { id: "groove", label: "Groove & rhythm", slot: "tempo", tone: "cream" },
  { id: "key", label: "Key, scale & mode", slot: "tempo", tone: "cream" },
  { id: "vocals", label: "Vocals", slot: "vocals", tone: "cream" },
  { id: "structure", label: "Song structure", slot: "structure", tone: "cream" },
  { id: "production", label: "Production & mix", slot: "production", tone: "cream" },
];
export const CAT_BY_ID = Object.fromEntries(CATEGORIES.map((c) => [c.id, c]));

export const LENGTHS = [
  { id: "clip", label: "30-second clip", seconds: 30, text: "a 30-second piece" },
  { id: "1m", label: "About 1 minute", seconds: 60, text: "about 1 minute long" },
  { id: "2m", label: "About 2 minutes", seconds: 120, text: "about 2 minutes long" },
  { id: "full", label: "Full song (~3 min)", seconds: 180, text: "a full song of about 3 minutes" },
];
export const LANGUAGES = ["English", "Spanish", "Portuguese", "French", "German", "Hindi", "Japanese", "Korean"];
export const NOTE_NAMES = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"];
const NOTE_INDEX = { C: 0, "B#": 0, "C#": 1, Db: 1, D: 2, "D#": 3, Eb: 3, E: 4, Fb: 4, F: 5, "E#": 5, "F#": 6, Gb: 6, G: 7, "G#": 8, Ab: 8, A: 9, "A#": 10, Bb: 10, B: 11, Cb: 11 };

// Shorthand people type that should light up a button.
export const ALIASES = {
  "808 drums": "dr-tr808", "909 drums": "dr-tr909", "505 drums": "dr-tr505", "707 drums": "dr-tr707", "606 drums": "dr-tr606",
  "808 drum machine": "dr-tr808", "505 drum machine": "dr-tr505",
  "808": "dr-tr808", "808s": "ba-808-sub", "909": "dr-tr909", "505": "dr-tr505", "707": "dr-tr707",
  "606": "dr-tr606", "303": "ba-acid-303", "sp1200": "dr-sp1200", "sp-1200": "dr-sp1200", "mpc": "dr-mpc",
  "linn": "dr-linndrum", "linndrum": "dr-linndrum", "rhodes": "kb-rhodes", "wurli": "kb-wurlitzer",
  "b3": "kb-hammond-b3", "hammond": "kb-hammond-b3", "dx7": "sy-dx7-epiano", "juno": "sy-juno-pad",
  "supersaw": "sy-supersaw", "lofi": "g-lofi-hiphop", "lo-fi": "g-lofi-hiphop", "boombap": "g-boom-bap",
  "lo-fi hip hop": "g-lofi-hiphop", "lofi hip hop": "g-lofi-hiphop", "lo fi hip hop": "g-lofi-hiphop", "lo-fi hiphop": "g-lofi-hiphop", "lofi hiphop": "g-lofi-hiphop", "lofi hip-hop": "g-lofi-hiphop", "lo fi": "g-lofi-hiphop",
  "boom bap": "g-boom-bap", "trap": "g-trap", "drill": "g-drill-uk", "dnb": "g-dnb",
  "drum and bass": "g-dnb", "drum n bass": "g-dnb", "rnb": "g-contemporary-rnb",
  "r&b": "g-contemporary-rnb", "neo soul": "g-neo-soul", "neosoul": "g-neo-soul", "house": "g-house",
  "techno": "g-techno", "synthwave": "g-synthwave", "amapiano": "g-amapiano", "afrobeats": "g-afrobeats",
  "reggaeton": "g-reggaeton", "phonk": "g-phonk", "instrumental": "vo-instrumental",
  "50s": "er-1950s", "60s": "er-1960s", "70s": "er-1970s", "80s": "er-1980s", "90s": "er-1990s", "y2k": "er-2000s", "2000s": "er-2000s",
  "sul ponticello strings": "or-sul-ponticello", "col legno strings": "or-col-legno", "choir": "vo-choir", "vocalise": "vo-vocalise",
  "singing bowl": "wo-singing-bowls", "tibetan bowls": "wo-singing-bowls", "crystal bowl": "wo-crystal-bowls", "wind chime": "wo-wind-chimes", "church bell": "or-church-bells", "temple bell": "wo-temple-bells", "gongs": "wo-gong",
  "birdsong": "pr-forest", "fireplace": "pr-fireplace", "crickets": "pr-night-crickets", "thunder": "pr-thunderstorm", "cathedral": "pr-cathedral", "celtic": "g-celtic-folk", "irish folk": "g-celtic-folk",
  "432 hz": "ke-432hz", "432hz": "ke-432hz", "throat singer": "vo-throat-singing", "handpan": "wo-hang-drum", "tongue drum": "wo-tongue-drum", "english horn": "or-cor-anglais", "tam-tam": "wo-gong", "tam tam": "wo-gong",
  "female vocals": "vo-solo-female", "female vocal": "vo-solo-female", "female singer": "vo-solo-female", "female voice": "vo-solo-female",
  "male vocals": "vo-solo-male", "male vocal": "vo-solo-male", "male singer": "vo-solo-male", "male voice": "vo-solo-male", "duet": "vo-duet",
};
// Buttons that free text should never light up (ambiguous words, or handled by their own setting).
const NO_TEXT_MATCH = /^(vo-bass-voice|vo-lang-.+)$/;

const NEG_RE = /\b(no|not|without|avoid|don't|dont|never|exclude|minus|less of)\b/i;
const ARTIST_HINT_RE = /\b(in the style of|sounds? like|like)\s+([A-Z][\w'.&-]+(?:\s+[A-Z][\w'.&-]+){0,3})/;
const ARTISTS = /\b(drake|beyonc|taylor swift|kanye|dilla|dr\.? dre|metro boomin|travis scott|billie eilish|weeknd|daft punk|skrillex|aphex|zimmer|beatles|michael jackson|madonna|eminem|kendrick|rihanna|adele|ed sheeran|bad bunny|burna|wizkid|bob marley|nirvana|radiohead|tame impala|frank ocean|sza|post malone|calvin harris|avicii|deadmau5|kraftwerk|vangelis|john williams|morricone|pink floyd|led zeppelin|metallica|miles davis|coltrane|ariana|dua lipa|bruno mars|the beatles|bts|blackpink|lil |young thug|future\b(?![ -](?:bass|garage|funk|house|pop|beats?|soul))|21 savage|playboi carti|juice wrld|xxxtentacion)\b/i;

// ---------- catalog ----------

/** Merge chip files into one catalog with lookup maps. */
export function makeCatalog(chipLists) {
  const chips = [];
  for (const list of chipLists) for (const c of (list && list.chips) || []) chips.push(c);
  const byId = new Map(chips.map((c) => [c.id, c]));
  const byCat = new Map(CATEGORIES.map((c) => [c.id, []]));
  for (const c of chips) (byCat.get(c.cat) || byCat.set(c.cat, []).get(c.cat)).push(c);
  return { chips, byId, byCat };
}

const norm = (s) => String(s || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/[^a-z0-9&#+ -]+/g, " ").replace(/\s+/g, " ").trim();

/** Pull BPM, key, length, language and matching chips out of the words someone typed. */
export function parseQuery(q, catalog) {
  const text = String(q || "");
  const out = { bpm: null, key: null, chipIds: [], length: null, language: null, vocals: null, solfeggio: null, rest: "" };
  let rest = " " + text + " ";
  const bpm = text.match(/\b(\d{2,3})\s*(?:bpm|beats per minute)\b/i);
  if (bpm) { const n = +bpm[1]; if (n >= 40 && n <= 220) { out.bpm = n; rest = rest.replace(bpm[0], " "); } }
  const key = text.match(/\b([A-G])\s?(#|b|sharp|flat)?\s?(major|minor|maj|min|m)\b/);
  if (key) {
    const acc = key[2] === "sharp" ? "#" : key[2] === "flat" ? "b" : key[2] || "";
    const q2 = /^(minor|min|m)$/.test(key[3]) ? "minor" : "major";
    out.key = `${key[1]}${acc} ${q2}`;
    rest = rest.replace(key[0], " ");
  }
  const len = text.match(/\b(30\s*(?:s|sec|second)s?|1\s*min(?:ute)?|2\s*min(?:ute)?s?|3\s*min(?:ute)?s?|full song)\b/i);
  if (len) {
    const t = len[1].toLowerCase();
    out.length = t.startsWith("30") ? "clip" : t.startsWith("1") ? "1m" : t.startsWith("2") ? "2m" : "full";
    rest = rest.replace(len[0], " ");
  }
  for (const L of LANGUAGES) if (new RegExp(`\\b(in\\s+)?${L}\\b`, "i").test(text) && L !== "English") { out.language = L; rest = rest.replace(new RegExp(`\\b(in\\s+)?${L}\\b`, "i"), " "); }
  if (/\binstrumental\b/i.test(text)) out.vocals = "instrumental";
  else if (/\b(vocals?|singer|singing|sung|rap|rapper|lyrics)\b/i.test(text.replace(/\bsinging (bowls?|saw)\b/gi, " "))) out.vocals = "vocals"; // singing bowls are not a singer
  // "528 Hz" (or "solfeggio 528") picks the song's solfeggio frequency
  const hz = text.match(/\b(?:solfeggio\s+)?(174|285|396|417|528|639|741|852|963)\s*(?:hz|hertz)\b|\bsolfeggio\s+(174|285|396|417|528|639|741|852|963)\b/i);
  if (hz) { out.solfeggio = +(hz[1] || hz[2]); rest = rest.replace(hz[0], " "); }

  const found = new Set();
  let lower = " " + norm(rest) + " "; // BPM, key, length and language are already taken out
  const esc = (s) => s.replace(/[.*+?^${}()|[\]\\&]/g, "\\$&");
  // Button labels and typed shorthand, longest phrase first, so "deep house" wins over "house".
  const phrases = Object.entries(ALIASES).filter(([, id]) => !catalog || catalog.byId.has(id)).map(([l, id]) => ({ id, l }));
  if (catalog) phrases.push(...catalog.chips.filter((c) => !NO_TEXT_MATCH.test(c.id)).map((c) => ({ id: c.id, l: norm(c.label) })).filter((x) => x.l.length >= 3));
  phrases.sort((a, b) => b.l.length - a.l.length);
  const pos = new Map();
  for (const { id, l } of phrases) {
    if (!lower.includes(" " + l + " ")) continue;
    found.add(id);
    pos.set(id, lower.indexOf(" " + l + " "));
    lower = lower.replace(" " + l + " ", " " + "_".repeat(l.length) + " "); // keep positions for ordering
    rest = rest.replace(new RegExp(`(^|[^a-z0-9])${esc(l)}(?=$|[^a-z0-9])`, "i"), "$1 ");
  }
  out.chipIds = [...found];
  // Several genres: "X into Y", "X then Y", "from X to Y", "X -> Y" = take turns; "X meets Y", "X x Y", "fusion" = blend.
  out.genreOrder = catalog ? out.chipIds.filter((id) => catalog.byId.get(id)?.cat === "genre").sort((a, b) => pos.get(a) - pos.get(b)) : [];
  out.mode = null;
  if (out.genreOrder.length >= 2) {
    if (/\b(into|then|switch(es|ing)?\s+(in)?to|turns?\s+into|flows?\s+into|morph(s|ing)?\s+into|transition(s|ing)?\s+(in)?to|followed by|journey|genre[- ]?(shift|switch)\w*)\b|->|→|=>|\bfrom\b[\s\S]+\bto\b/i.test(text)) out.mode = "journey";
    else if (/\b(meets|fused? with|fusion|blend(ed|ing)?|mix(ed)? with|mash-?up|hybrid|crossed with|crossover|x)\b|\s\+\s/i.test(text)) out.mode = "fusion";
  }
  out.rest = tidyRest(rest);
  return out;
}

// Little words left dangling once BPM, keys and buttons are pulled out ("in", "with", "and"...).
const GLUE = new Set(["in", "with", "and", "at", "a", "an", "the", "of", "on", "for", "plus", "&", "some", "using", "featuring", "feat", "w/", "to", "by", "around", "about",
  "into", "then", "meets", "x", "+", "->", "→", "=>", "from", "fusion", "fused", "blend", "blended", "mixed", "hybrid", "followed", "switches", "switching", "flows", "turns", "morphs", "crossed", "mashup", "mash-up", "start", "starts", "starting", "begin", "begins", "end", "ends", "ending", "finish", "finishes", "switch"]);
export function tidyRest(text) {
  return String(text || "").split(/[,;]+/).map((seg) => {
    let w = seg.trim().split(/\s+/).filter(Boolean);
    w = w.filter((x, i) => !(GLUE.has(x.toLowerCase()) && i + 1 < w.length && GLUE.has(w[i + 1].toLowerCase())));
    while (w.length && GLUE.has(w[0].toLowerCase())) w.shift();
    while (w.length && GLUE.has(w[w.length - 1].toLowerCase())) w.pop();
    if (w.length === 1 && /^(drums?|beats?|music|song|track|vibes?|bpm|key)$/i.test(w[0])) return "";
    return w.join(" ");
  }).filter(Boolean).join(", ");
}

// ---------- keys ----------

export function parseKey(k) {
  const m = String(k || "").match(/^([A-G])(#|b)?\s*(major|minor)$/i);
  if (!m) return null;
  return { root: m[1].toUpperCase() + (m[2] || ""), minor: /minor/i.test(m[3]) };
}
export function transposeKey(k, semis) {
  const p = parseKey(k); if (!p) return k;
  const i = (NOTE_INDEX[p.root] + semis + 120) % 12;
  return `${NOTE_NAMES[i]} ${p.minor ? "minor" : "major"}`;
}
export function relativeKey(k) {
  const p = parseKey(k); if (!p) return k;
  return p.minor ? transposeKey(`${p.root} major`, 3) : transposeKey(`${p.root} minor`, -3);
}
export const ALL_KEYS = NOTE_NAMES.flatMap((n) => [`${n} major`, `${n} minor`]);

// ---------- building ----------

/** A Studio state. Everything optional except chips (array of ids). */
export function blankState() {
  return {
    query: "", brief: null, chips: [], bpm: null, key: "", length: "2m", vocals: "auto", language: "English",
    lyricsMode: "theme", lyricTheme: "", lyrics: "", format: "prose", timestamps: false, notes: "",
    mode: "single", journey: [], glue: [], roles: {},
    albumOn: false, albumCount: 8, albumTitle: "",
    // Maestro: chords, who-plays-what, arc and mix in every prompt ("basic" leaves them out).
    // Solfeggio: "auto" (fits the key, or picks the key), "off", "ladder" (albums) or a frequency like "528".
    depth: "maestro", solfeggio: "auto", solTone: true, progPick: 0,
  };
}

/** Word budget for engine prompts (the rubric allows 25-220, journeys 320). */
export const PROMPT_WORDS = { single: 205, journey: 300 };
const countWords = (s) => String(s || "").trim().split(/\s+/).filter(Boolean).length;

const cap = (s) => (s ? s.charAt(0).toUpperCase() + s.slice(1) : s);
const joinList = (xs) => xs.length <= 1 ? xs.join("") : xs.slice(0, -1).join(", ") + " and " + xs[xs.length - 1];
const end = (s) => (/[.!?]$/.test(s) ? s : s + ".");

/** Group the chosen chips into Google's slots, in catalog order. */
export function slotFragments(state, catalog) {
  const by = Object.fromEntries(SLOTS.map((s) => [s, []]));
  const cats = Object.fromEntries(CATEGORIES.map((c) => [c.id, []]));
  for (const id of state.chips || []) {
    const c = catalog.byId.get(id); if (!c) continue;
    const cat = CAT_BY_ID[c.cat]; if (!cat) continue;
    cats[c.cat].push(c.prompt.trim().replace(/\.$/, ""));
  }
  for (const c of CATEGORIES) by[c.slot].push(...cats[c.id]);
  return { by, cats };
}

/** Vocal intent after looking at chips: "instrumental" | "vocals" | "auto". */
export function vocalIntent(state) {
  if (state.vocals === "instrumental" || (state.chips || []).includes("vo-instrumental")) return "instrumental";
  if (state.vocals === "vocals") return "vocals";
  if ((state.chips || []).some((id) => id.startsWith("vo-") && id !== "vo-instrumental")) return "vocals";
  return state.vocals || "auto";
}

/** Build the Flow Music prompt (and a separate lyrics block) from a Studio state. */
export function buildPrompt(state, catalog, blend = null) {
  const mode = blendMode(state, catalog);
  const maestro = state.depth !== "basic";
  const solOn = String(state.solfeggio ?? "auto") !== "off" || !!state.solHz;
  const bp = maestro || solOn ? blueprint(state, catalog, { hz: state.solHz || null, genreRoles: genreRoles(state, catalog), albumRole: state.albumRole || null }) : null;
  // a solfeggio tuning replaces any concert-pitch button (A=432, A=440...) so the prompt has one tuning
  const textState = bp && bp.sol ? { ...state, chips: (state.chips || []).filter((id) => !CONCERT_PITCH.includes(id)) } : state;
  const { by, cats } = slotFragments(textState, catalog);
  const fusion = mode === "fusion" ? fusionText(state, catalog, blend) : null;
  const journey = mode === "journey" ? journeyText(state, catalog, blend) : null;
  // `brief` = the typed words left after BPM/key/buttons were pulled out; Claude still gets `query`.
  const brief = String(state.brief ?? state.query ?? "").trim();
  const voc = vocalIntent(state);
  const len = LENGTHS.find((l) => l.id === state.length);
  const parts = {};

  // 1 genre & style (+ era, use case). Blends lead with the primary genre, as Google's guide advises.
  const lead = fusion ? [fusion.head] : journey ? [journey.concept] : cats.genre;
  const genre = [...lead, ...cats.era, ...cats.usecase];
  parts.genre = genre.length ? genre.join(", ") : "";
  parts.fusion = fusion ? fusion.rest.join("; ") : "";
  parts.glue = journey ? glueText(state, blend).join("; ") : "";
  // 2 mood
  parts.mood = by.mood.join(", ");
  // 3 instrumentation
  parts.instruments = by.instruments.length ? by.instruments.join("; ") : "";
  // 4 tempo & rhythm (+ key: the user's, else the Maestro's or the solfeggio frequency's)
  const tempoBits = [];
  if (fusion && fusion.bpm) tempoBits.push(`${fusion.bpm} BPM${fusion.riders.length ? `, with ${joinList(fusion.riders)}` : ""}`);
  else if (state.bpm && !journey) tempoBits.push(`${state.bpm} BPM`);
  else if (bp && maestro && !journey && bp.tempoAuto) tempoBits.push(`around ${bp.tempoAuto} BPM`);
  tempoBits.push(...cats.groove);
  const keyChip = (state.chips || []).some((id) => KEY_CHIPS[id]);
  const keyText = state.key || (bp && !journey && !keyChip && (maestro || bp.keySet) ? bp.key : "");
  if (keyText && !(journey && (state.glue || []).includes("gl-same-key"))) tempoBits.push(`in ${keyText}`);
  tempoBits.push(...cats.key);
  parts.tempo = tempoBits.join(", ");
  // 5 vocals & language
  if (voc === "instrumental") parts.vocals = "instrumental";
  else {
    const v = [...by.vocals.filter((f) => !/^instrumental/i.test(f))];
    const lang = state.language && state.language !== "English" ? `sung in ${state.language}` : (v.length ? "sung in English" : "");
    if (lang) v.push(lang);
    if (state.lyricsMode === "theme" && state.lyricTheme) v.push(`lyrics about ${state.lyricTheme.trim().replace(/\.$/, "")}`);
    parts.vocals = v.join(", ");
  }
  // 6 structure & length
  const st = [...by.structure];
  if (len) st.push(len.text);
  parts.structure = st.join(", ");
  // 7 production & mix
  parts.production = by.production.join(", ");

  // Maestro lines: roles after the instruments, harmony and tuning after tempo and key, arc after structure, mix last
  const M = bp && maestro && !journey ? maestroLines(bp, state, catalog) : {};
  if (bp && bp.sol) M.tuning = tuningSentence(bp); else delete M.tuning;

  const entries = []; // {k, t, drop}: drop 1..4 = which Maestro line goes first when the prompt runs long
  const push = (k, t, drop = 0) => { if (t) entries.push({ k, t, drop }); };
  if (state.format === "labeled") {
    const L = { genre: "Genre & style", fusion: "Blend", glue: "Glue", mood: "Mood", instruments: "Instruments", tempo: "Tempo & rhythm", vocals: "Vocals", structure: "Structure", production: "Production" };
    if (brief) push("brief", end(cap(brief)));
    for (const s of ["genre", "fusion", "glue", "mood", "instruments"]) if (parts[s]) push(s, `${L[s]}: ${end(cap(parts[s]))}`);
    push("roles", M.roles && `Roles: ${end(M.roles)}`, 3);
    if (parts.tempo) push("tempo", `${L.tempo}: ${end(cap(parts.tempo))}`);
    push("harmony", M.harmony && `Harmony: ${end(M.harmony)}`, 4);
    push("tuning", M.tuning && end(M.tuning));
    for (const s of ["vocals", "structure"]) if (parts[s]) push(s, `${L[s]}: ${end(cap(parts[s]))}`);
    push("arc", M.arc && `Arc: ${end(M.arc)}`, 2);
    if (parts.production) push("production", `${L.production}: ${end(cap(parts.production))}`);
    push("mix", M.mix && end(M.mix), 1);
  } else {
    if (brief && parts.genre) push("genre", end(`${cap(parts.genre)}, inspired by: ${brief}`));
    else if (brief) push("genre", end(cap(brief)));
    else if (parts.genre) push("genre", end(cap(parts.genre)));
    if (parts.fusion) push("fusion", end(cap(parts.fusion)));
    if (parts.glue) push("glue", end(`Holding it together: ${parts.glue}`));
    if (parts.mood) push("mood", end(`The mood is ${parts.mood}`));
    if (parts.instruments) push("instruments", end(`Featuring ${parts.instruments}`));
    push("roles", M.roles && end(M.roles), 3);
    if (parts.tempo) push("tempo", end(cap(parts.tempo)));
    push("harmony", M.harmony && end(M.harmony), 4);
    push("tuning", M.tuning && end(M.tuning));
    if (parts.vocals) push("vocals", end(voc === "instrumental" ? "Instrumental, with the lead melody carried by the instruments" : cap(parts.vocals)));
    if (parts.structure) push("structure", end(cap(parts.structure)));
    push("arc", M.arc && end(M.arc), 2);
    if (parts.production) push("production", end(`Production: ${parts.production}`));
    push("mix", M.mix && end(M.mix), 1);
  }
  if (state.notes) push("notes", end(cap(state.notes.trim())));
  // timelines go on their own lines at the end: a journey always has one; a single genre on request
  const block = journey ? `Timeline:\n${journey.timeline}` : state.timestamps ? timeline(state, catalog) : "";

  // keep inside the word budget: drop the mix line, then the arc, then the roles, then the colour clause, then the chords
  const limit = journey ? PROMPT_WORDS.journey : PROMPT_WORDS.single;
  const total = () => entries.reduce((n, e) => n + countWords(e.t), 0) + countWords(block);
  const dropped = [];
  for (const pri of [1, 2, 3]) {
    if (total() <= limit) break;
    const i = entries.findIndex((e) => e.drop === pri);
    if (i >= 0) dropped.push(entries.splice(i, 1)[0].k);
  }
  const h = entries.find((e) => e.k === "harmony");
  if (h && total() > limit) { h.t = (state.format === "labeled" ? "Harmony: " : "") + end(harmonySentence(bp, { color: false })); dropped.push("colour"); }
  if (h && total() > limit) { entries.splice(entries.indexOf(h), 1); dropped.push("harmony"); }

  const body = entries.map((e) => e.t).join(state.format === "labeled" ? "\n" : " ").replace(/\s+\./g, ".").trim();
  const prompt = block ? `${body}\n${block}` : body;

  let lyrics = "";
  if (voc !== "instrumental" && state.lyricsMode === "mine" && state.lyrics.trim()) lyrics = formatLyrics(state.lyrics);
  return { prompt, lyrics, parts, mode, legs: journey ? journey.legs : null, bp, maestro: { lines: Object.keys(M).filter((k) => !dropped.includes(k)), dropped } };
}

/** Make sure pasted lyrics sit under a "Lyrics:" header with [Section] tags. */
export function formatLyrics(text) {
  let t = String(text || "").replace(/\r/g, "").trim();
  if (!t) return "";
  t = t.replace(/^lyrics:\s*/i, "");
  // "Verse 1:" or "(Chorus)" on their own line become [Verse 1] / [Chorus]
  t = t.replace(/^[(\[]?\s*(intro|verse(?:\s*\d+)?|pre-?chorus|chorus|hook|post-?chorus|bridge|outro|breakdown|drop|refrain)\s*[)\]:]?\s*$/gim,
    (_, s) => `[${s.replace(/\b\w/g, (c) => c.toUpperCase()).replace(/Pre-?chorus/i, "Pre-Chorus").replace(/Post-?chorus/i, "Post-Chorus")}]`);
  if (!/^\[/.test(t)) t = "[Verse 1]\n" + t;
  return "Lyrics:\n" + t;
}

/** Section plan in bars for a length, used for timestamp prompts. */
const PLANS = {
  clip: [["Intro", 2], ["Hook", 8], ["Ending", 2]],
  "1m": [["Intro", 4], ["Verse", 8], ["Chorus", 8], ["Outro", 4]],
  "2m": [["Intro", 4], ["Verse 1", 8], ["Chorus", 8], ["Verse 2", 8], ["Chorus", 8], ["Outro", 4]],
  full: [["Intro", 8], ["Verse 1", 16], ["Pre-Chorus", 4], ["Chorus", 8], ["Verse 2", 16], ["Pre-Chorus", 4], ["Chorus", 8], ["Bridge", 8], ["Final chorus", 8], ["Outro", 8]],
};
export function timeline(state, catalog) {
  const bpm = state.bpm || 100;
  const plan = PLANS[state.length] || PLANS["2m"];
  const barSec = (60 / bpm) * 4;
  const len = LENGTHS.find((l) => l.id === state.length) || LENGTHS[2];
  const total = plan.reduce((s, [, b]) => s + b, 0) * barSec;
  const scale = total > len.seconds * 1.25 ? len.seconds / total : 1; // squeeze slow songs into the target length
  let t = 0;
  const lines = [];
  for (const [name, bars] of plan) {
    const what = /intro/i.test(name) ? "sparse intro, main motif enters" : /verse/i.test(name) ? "verse, groove settles, room for the vocal" : /pre/i.test(name) ? "pre-chorus lift, tension builds" : /chorus|hook/i.test(name) ? "full chorus, biggest energy and the hook" : /bridge/i.test(name) ? "bridge, new chords and a change of texture" : "outro, elements drop away to a clean ending";
    const next = t + bars * barSec * scale;
    lines.push(`[${mmss(t)} - ${mmss(next)}] ${name}: ${what}`);
    t = next;
  }
  return lines.join("\n");
}
export const mmss = (s) => { const r = Math.round(s); return `${String(Math.floor(r / 60)).padStart(2, "0")}:${String(r % 60).padStart(2, "0")}`; };

// ---------- blending genres (fusion and journeys) ----------
// Fusion: several genres at once, each with a job. Journey: genres take turns, joined by transitions,
// timed with [mm:ss - mm:ss] ranges (Google's timestamp prompting for genre shifts).

export const BLEND_MODES = [
  { id: "fusion", label: "Blend them", hint: "All genres at once: one leads, the others add drums, chords, bass, vocals or texture." },
  { id: "journey", label: "Take turns", hint: "One genre after another, each flowing into the next at a set point." },
];

/** Genre buttons in the order the user arranged them (journey order first, then any new ones). */
export function genreOrder(state, catalog) {
  const picked = (state.chips || []).filter((id) => catalog.byId.get(id)?.cat === "genre");
  const set = new Set(picked);
  const ordered = (state.journey || []).map((l) => l.id).filter((id) => set.has(id));
  for (const id of picked) if (!ordered.includes(id)) ordered.push(id);
  return ordered;
}
/** Keep the journey list in step with the genre buttons (keeps per-section settings). */
export function syncJourney(state, catalog) {
  const old = new Map((state.journey || []).map((l) => [l.id, l]));
  return genreOrder(state, catalog).map((id) => old.get(id) || { id, bpm: null, trans: "", mood: "", note: "" });
}
/** "single" with fewer than two genres; otherwise the chosen blend (fusion by default). */
export function blendMode(state, catalog) {
  if (genreOrder(state, catalog).length < 2) return "single";
  return state.mode === "journey" ? "journey" : "fusion";
}

/** Producer tempo math: keep it, halve or double it, ramp small moves, reset big unrelated jumps. */
export function relateTempo(prev, range) {
  const [lo, hi] = range || [prev, prev];
  const inR = (b) => b >= lo && b <= hi;
  if (inR(prev)) return { bpm: prev, rel: "same" };
  if (inR(prev * 2)) return { bpm: prev * 2, rel: "double" };
  if (inR(Math.round(prev / 2))) return { bpm: Math.round(prev / 2), rel: "half" };
  const near = Math.min(hi, Math.max(lo, prev));
  if (Math.abs(near - prev) <= 12) return { bpm: near, rel: "ramp" };
  return { bpm: Math.round((lo + hi) / 2), rel: "reset" };
}
export function tempoRelation(a, b) {
  if (!a || !b) return "same";
  const r = b / a;
  if (Math.abs(r - 1) <= 0.035) return "same";
  if (Math.abs(r - 2) <= 0.12) return "double";
  if (Math.abs(r - 0.5) <= 0.03) return "half";
  if (Math.abs(b - a) <= 12) return "ramp";
  return "reset";
}
const REL_WORDS = { same: "same tempo", double: "double-time", half: "half-time", ramp: "tempo ramp", reset: "new tempo" };
const DEFAULT_TRANS = { same: "tr-blend", double: "tr-double-time", half: "tr-half-time", ramp: "tr-tempo-ramp", reset: "tr-breakdown" };
const gname = (c) => (c ? c.label.replace(/\s*\/\s*/g, " / ") : "");
// "modern trap: booming 808 bass..." -> "booming 808 bass..." (the genre is already named)
const sound = (frag) => { const f = String(frag || "").replace(/\.$/, ""); const m = f.match(/^[^:]{2,40}:\s+(.+)$/); return m ? m[1] : f; };
const lowerName = (c) => { const n = gname(c); return /^[A-Z0-9]{2,}|^[A-Z]-/.test(n) ? n : n.charAt(0).toLowerCase() + n.slice(1); };

/** Section plan for a journey: tempo, timing and the transition into the next section. */
export function planJourney(state, catalog, blend = null) {
  const legsIn = syncJourney(state, catalog);
  const lenSec = (LENGTHS.find((l) => l.id === state.length) || LENGTHS[3]).seconds;
  const trans = new Map(((blend && blend.transitions) || []).map((t) => [t.id, t]));
  const legs = [];
  let prev = null;
  const rangeOf = (id) => catalog.byId.get(id)?.bpm || [90, 120];
  // Pick the opening tempo that lines up the most sections (87 so drum & bass lands on 174),
  // unless the user set one. Score: resets cost most, ramps a little, distance from the middle least.
  let firstBpm = null;
  const r0 = legsIn.length ? rangeOf(legsIn[0].id) : [90, 120];
  if (legsIn[0]?.bpm) firstBpm = legsIn[0].bpm;
  else if (state.bpm && state.bpm >= r0[0] - 15 && state.bpm <= r0[1] + 15) firstBpm = state.bpm;
  else if (legsIn.length) {
    const mid = (r0[0] + r0[1]) / 2;
    let best = Infinity;
    for (let b = r0[0]; b <= r0[1]; b++) {
      let p = b, cost = Math.abs(b - mid) * 0.05;
      for (const L of legsIn.slice(1)) { const r = L.bpm ? { bpm: L.bpm, rel: tempoRelation(p, L.bpm) } : relateTempo(p, rangeOf(L.id)); cost += r.rel === "reset" ? 10 : r.rel === "ramp" ? 2 : 0; p = r.bpm; }
      if (cost < best) { best = cost; firstBpm = b; }
    }
  }
  for (const [i, L] of legsIn.entries()) {
    const chip = catalog.byId.get(L.id);
    const range = rangeOf(L.id);
    let bpm, rel;
    if (i === 0) { bpm = firstBpm; rel = "same"; }
    else if (L.bpm) { bpm = L.bpm; rel = tempoRelation(prev, bpm); }
    else ({ bpm, rel } = relateTempo(prev, range));
    legs.push({ ...L, chip, label: gname(chip), name: lowerName(chip), bpm, rel, mood: L.mood ? catalog.byId.get(L.mood) : null });
    prev = bpm;
  }
  // time: equal shares rounded to whole 4-bar phrases at each section's tempo; transitions sit at the end
  const share = lenSec / Math.max(1, legs.length);
  let t = 0;
  for (const [i, L] of legs.entries()) {
    const barSec = 240 / L.bpm;
    const bars = Math.max(8, Math.round(share / barSec / 4) * 4);
    L.start = t;
    L.end = i === legs.length - 1 ? Math.max(t + bars * barSec, lenSec) : t + bars * barSec;
    if (i < legs.length - 1) {
      const next = legs[i + 1];
      const tid = legsIn[i].trans || DEFAULT_TRANS[next.rel] || "tr-filter-riser";
      const tr = trans.get(tid);
      const tBars = Math.min(tr?.bars || 4, Math.max(1, Math.floor(bars / 3)));
      L.transition = { id: tid, label: tr?.label || "Transition", start: L.end - tBars * barSec, end: L.end,
        text: fillTemplate(tr?.prompt || "{from} flows into {to}", { from: L.name, to: next.name, fromBpm: L.bpm, toBpm: next.bpm }) };
    }
    t = L.end;
  }
  const total = legs.length ? legs[legs.length - 1].end : 0;
  // squeeze slow plans into the chosen length (timing is approximate in Lyria anyway)
  if (total > lenSec * 1.2) {
    const k = lenSec / total;
    for (const L of legs) { L.start *= k; L.end *= k; if (L.transition) { L.transition.start *= k; L.transition.end *= k; } }
  }
  return legs;
}

/** Glue lines (what stays the same in every section). */
function glueText(state, blend) {
  const g = new Map(((blend && blend.glue) || []).map((x) => [x.id, x]));
  return (state.glue || []).map((id) => g.get(id)).filter(Boolean).map((x) => fillTemplate(x.prompt, { key: state.key || "one key" }));
}

/** Fusion sentence: the lead genre first (Google: lead with the primary genre), then each genre's job. */
/** Which genre does which job: {lead, harmony, rhythm, vocals, texture, bass} → genre id (same rules as fusionText). */
export function genreRoles(state, catalog) {
  const ids = genreOrder(state, catalog);
  if (blendMode(state, catalog) !== "fusion") return ids.length ? { lead: ids[0] } : {};
  const order = ["harmony", "rhythm", "vocals", "texture", "bass"];
  const used = new Set(["lead"]), out = {};
  ids.forEach((id, i) => { const role = i === 0 ? "lead" : state.roles?.[id] || order.find((r) => !used.has(r)) || "texture"; used.add(role); if (!out[role]) out[role] = id; });
  return out;
}

export function fusionText(state, catalog, blend = null) {
  const ids = genreOrder(state, catalog);
  const roles = new Map(((blend && blend.roles) || []).map((r) => [r.id, r]));
  const order = ["harmony", "rhythm", "vocals", "texture", "bass"];
  const used = new Set(["lead"]);
  const parts = ids.map((id, i) => {
    const chip = catalog.byId.get(id);
    let role = state.roles?.[id] || (i === 0 ? "lead" : order.find((r) => !used.has(r)) || "texture");
    if (i === 0) role = "lead";
    used.add(role);
    return { id, chip, role };
  });
  const lead = parts[0];
  const names = parts.map((p) => lowerName(p.chip));
  const head = `A ${joinList(names)} fusion, led by ${names[0]}: ${sound(lead.chip.prompt)}`;
  const rest = parts.slice(1).map((p) => {
    const phrase = (roles.get(p.role)?.phrase || "{genre} adds its character").replace("{genre}", lowerName(p.chip));
    return `${phrase} (${sound(p.chip.prompt)})`;
  });
  // tempo note: other genres riding in half/double time over the shared pulse
  const bpm = state.bpm || Math.round((lead.chip.bpm?.[0] + lead.chip.bpm?.[1]) / 2) || null;
  const riders = bpm ? parts.slice(1).map((p) => { const r = p.chip.bpm; if (!r || (bpm >= r[0] && bpm <= r[1])) return null; if (bpm * 2 >= r[0] && bpm * 2 <= r[1]) return `${lowerName(p.chip)} elements in double-time`; if (bpm / 2 >= r[0] && bpm / 2 <= r[1]) return `${lowerName(p.chip)} elements in half-time`; return null; }).filter(Boolean) : [];
  return { head, rest, riders, bpm };
}

/** Journey lines: concept sentence, then a timeline with one range per section and per transition. */
export function journeyText(state, catalog, blend = null) {
  const legs = planJourney(state, catalog, blend);
  const route = legs.map((l) => l.name);
  const concept = `A genre-shifting track that journeys from ${route.length > 2 ? `${route[0]} through ${route.slice(1, -1).join(" and ")} into ${route[route.length - 1]}` : `${route[0]} into ${route[1]}`}, each style flowing into the next`;
  const lines = [];
  for (const [i, L] of legs.entries()) {
    const sectEnd = L.transition ? L.transition.start : L.end;
    const rel = i && L.rel !== "same" ? ` (${REL_WORDS[L.rel]})` : "";
    const bits = [sound(L.chip.prompt)];
    if (L.mood) bits.push(L.mood.prompt.replace(/\.$/, ""));
    if (L.note) bits.push(String(L.note).trim().replace(/\.$/, ""));
    lines.push(`[${mmss(L.start)} - ${mmss(sectEnd)}] ${cap(L.label)} at ${L.bpm} BPM${rel}: ${bits.join("; ")}.`);
    if (L.transition) lines.push(`[${mmss(L.transition.start)} - ${mmss(L.transition.end)}] Transition: ${L.transition.text}.`);
  }
  return { concept, timeline: lines.join("\n"), legs };
}

// ---------- critic (deterministic rubric) ----------

export const RUBRIC = [
  { id: "genre", label: "Names a genre and style", weight: 16, fix: "Add a genre button (Genre & style) or name the style in your words." },
  { id: "mood", label: "Sets a mood with clear adjectives", weight: 12, fix: "Pick a Mood button, e.g. melancholic or euphoric." },
  { id: "instruments", label: "Names at least two instruments", weight: 16, fix: "Pick drums plus one more instrument so Lyria doesn't fall back on genre defaults." },
  { id: "tempo", label: "Gives a tempo (BPM or feel)", weight: 12, fix: "Set the BPM slider or pick a Groove button." },
  { id: "vocals", label: "Says vocals or instrumental", weight: 10, fix: "Choose Vocals or Instrumental, and describe the voice." },
  { id: "positive", label: "Describes what to include (no negatives)", weight: 12, fix: "Lyria has no negative prompts. Rewrite 'no drums' as what you want, e.g. 'only piano and strings'." },
  { id: "artists", label: "Describes sounds, not artist names", weight: 10, fix: "Swap the name for what you like about it: era, instruments, voice, mood." },
  { id: "lyricsApart", label: "Keeps lyrics apart from production notes", weight: 6, fix: "Put lyrics under a 'Lyrics:' header with [Verse]/[Chorus] tags." },
  { id: "length", label: "Detailed but focused (25-220 words)", weight: 6, fix: "Very short prompts sound generic; very long ones blur. Aim for 60-200 words." },
  { id: "conflicts", label: "No clashing instructions", weight: 0, fix: "Two BPMs, two keys, or 'instrumental' plus a singer confuse the model." },
];

const GENRE_WORDS = /\b(hip[- ]?hop|trap|drill|r&b|rnb|soul|funk|disco|pop|house|techno|trance|dubstep|drum (?:&|and) bass|dnb|jungle|garage|ambient|synthwave|lo-?fi|jazz|blues|rock|metal|punk|indie|folk|country|reggae|reggaeton|dancehall|afrobeats?|amapiano|gospel|classical|orchestral|cinematic|score|ballad|edm|electronic|bossa|salsa|cumbia|phonk|grunge|shoegaze|chiptune|k-pop|j-pop|hyperpop|bluegrass|trip-hop|idm|breakbeat|electro|rap|grime|bassline|footwork|jersey club|riddim|breakcore|glitch|downtempo|chillwave|chillhop|chillstep|vaporwave|darksynth|outrun|new wave|psytrance|hardstyle|hardcore|eurodance|emo|britpop|djent|ska|rocksteady|calypso|soca|kompa|latin|bachata|merengue|tango|samba|mariachi|corridos|flamenco|fado|klezmer|polka|chanson|tarantella|highlife|kwaito|gqom|soukous|qawwali|gamelan|rai|dabke|bhangra|bollywood|mandopop|baroque|neoclassical|opera|gregorian|hymn|worship|choral|bebop|big band|lounge|ragtime|boogie-woogie|zydeco|cajun|americana|honky-tonk|countrypolitan|rockabilly|new age|lullaby|showtune|cabaret|barbershop|marching band|mpb|forr[oó]|dembow|motown|newgrass|dub reggae|dub techno|neo-soul|boom bap|quiet storm|new jack swing|boogie|electropop|future bass|dreamwave|metalcore|western swing|son cubano)\b/i;
/** True when the text names a genre or style the critic recognizes. */
export const namesGenre = (text) => GENRE_WORDS.test(String(text || ""));
const MOOD_WORDS = /\b(happy|sad|dark|bright|melanchol\w*|euphoric|dreamy|moody|calm|peaceful|aggressive|angry|romantic|nostalgic|uplifting|epic|eerie|haunting|chill|relaxed|energetic|intense|playful|hopeful|brooding|mysterious|tense|joyful|bittersweet|wistful|triumphant|menacing|cozy|warm|lonely|gritty|sensual|smooth|emotional|anthemic|hypnotic|uneasy|somber|soulful)\b/i;
const INSTRUMENT_WORDS = /\b(drums?|kick|snare|hi-?hats?|808s?|909|505|percussion|bass|sub|synths?|pads?|leads?|arp\w*|piano|keys|rhodes|organ|guitars?|strings?|violin|cello|viola|brass|horns?|trumpet|trombone|sax\w*|flute|clarinet|choir|harp|bells?|marimba|vibraphone|sitar|tabla|kalimba|banjo|mandolin|ukulele|accordion|harmonica|congas?|bongos?|shaker|claps?|wurlitzer|mellotron|moog|juno|dx7|303|log drum|steel pan|orchestra|oboe|bassoon|cor anglais|english horn|euphonium|flugelhorn|tuba|piccolo|celesta|glockenspiel|xylophone|timpani|crotales|harpsichord|clavinet|theremin|ondes martenot|glass harmonica|music box|melodica|vocoder|bowls?|gongs?|chimes|tanpura|shruti box|didgeridoo|rainstick|ocean drum|tongue drum|handpan|hang drum|sarangi|sarod|veena|mridangam|dhol|bansuri|shehnai|santoor|guqin|guzheng|koto|shamisen|shakuhachi|erhu|pipa|dizi|gayageum|morin khuur|fiddle|oud|qanun|darbuka|riq|kamancheh|ney|duduk|bouzouki|ba[gğ]lama|kora|mbira|balafon|talking drum|udu|shekere|ngoni|djembe|cajon|charango|quena|pan flutes?|bombo|bandoneon|berimbau|bagpipes|tin whistle|uilleann pipes|bodhr[aá]n|hurdy-gurdy|balalaika|nyckelharpa|cimbalom|lute|kantele|dulcimer|gamelan|taiko|frame drum|tambourine|castanets|cowbell|timbales)\b/gi;
const TEMPO_WORDS = /\b(\d{2,3}\s*bpm|slow|mid-?tempo|uptempo|up-tempo|fast|driving|laid-?back|half-?time|double-?time|swing\w*|shuffle|groove|four-on-the-floor|waltz|6\/8|3\/4|tempo)\b/i;

/** Score a prompt against the rubric. Returns {score, grade, checks}. */
export function critique(prompt, lyrics = "", state = null, catalog = null) {
  const text = String(prompt || "");
  const body = text.split(/\n\s*lyrics:/i)[0];
  const chips = new Set((state && state.chips) || []);
  const hasCat = (cat) => catalog ? [...chips].some((id) => catalog.byId.get(id)?.cat === cat) : false;
  const words = body.trim().split(/\s+/).filter(Boolean).length;
  const instruments = new Set((body.match(INSTRUMENT_WORDS) || []).map((w) => w.toLowerCase().replace(/s$/, "")));
  const checks = [];
  const add = (id, ok, detail = "") => { const r = RUBRIC.find((x) => x.id === id); checks.push({ id, label: r.label, ok: !!ok, weight: r.weight, fix: ok ? "" : r.fix, detail }); };
  const addX = (id, label, weight, ok, detail, fix) => checks.push({ id, label, ok: !!ok, weight, fix: ok ? "" : fix, detail });

  add("genre", hasCat("genre") || GENRE_WORDS.test(body));
  add("mood", hasCat("mood") || MOOD_WORDS.test(body));
  add("instruments", instruments.size >= 2, `${instruments.size} found`);
  add("tempo", (state && state.bpm) || hasCat("groove") || TEMPO_WORDS.test(body));
  add("vocals", /\binstrumental\b/i.test(body) || /\b(vocal|voice|sung|sing|singer|rap|rapper|choir|falsetto|croon|belt|harmonies)\w*/i.test(body) || !!String(lyrics).trim());
  const neg = body.match(NEG_RE);
  add("positive", !neg, neg ? `found "${neg[0]}"` : "");
  const art = body.match(ARTISTS) || (body.match(ARTIST_HINT_RE) && !/\b(TR|SP|MPC|DX|Juno|Moog|Prophet|Rhodes|Hammond|Roland|Yamaha|Korg)\b/.test(body.match(ARTIST_HINT_RE)[2]) ? body.match(ARTIST_HINT_RE) : null);
  add("artists", !art, art ? `found "${(art[2] || art[0]).trim()}"` : "");
  add("lyricsApart", !/\[(verse|chorus|bridge|hook|pre-chorus)[^\]]*\]/i.test(body) || /^\s*\[\d{1,2}:\d{2}\]/m.test(body));
  const isJourney = !!(state && catalog && blendMode(state, catalog) === "journey");
  add("length", words >= 25 && words <= (isJourney ? 320 : 220), `${words} words`);
  // conflicts
  const conflicts = [];
  const bpms = [...new Set((body.match(/\b(\d{2,3})\s*bpm/gi) || []).map((s) => parseInt(s, 10)))];
  if (bpms.length > 1 && !isJourney) conflicts.push(`${bpms.length} different BPMs (${bpms.join(", ")})`);
  const keys = [...new Set((body.match(/\bin [A-G](?:#|b)? (?:major|minor)\b/g) || []))];
  if (keys.length > 1 && !isJourney) conflicts.push(`${keys.length} keys`);
  if (/\binstrumental\b/i.test(body) && (/\b(sung in|singer|rapper|vocals? (?:are|with)|female vocal|male vocal)\b/i.test(body) || String(lyrics).trim())) conflicts.push("instrumental plus a singer");
  add("conflicts", !conflicts.length, conflicts.join("; "));

  // blends: every genre named; journeys also need timed sections, transitions, musical tempo moves
  const mode = state && catalog ? blendMode(state, catalog) : "single";
  if (mode !== "single") {
    const gs = genreOrder(state, catalog).map((id) => catalog.byId.get(id));
    const lowerBody = body.toLowerCase();
    const missing = gs.filter((c) => !lowerBody.includes(c.label.toLowerCase().split(/[\s/(]/)[0].replace(/[^a-z0-9&-]/g, "")));
    addX("blendNamed", "Names every genre in the blend", 10, !missing.length, missing.length ? `missing ${missing.map((c) => c.label).join(", ")}` : "", "Name each genre you picked so Lyria knows what to mix.");
    if (mode === "journey") {
      const ranges = (String(prompt).match(/\[\d{1,2}:\d{2}\s*[-–]\s*\d{1,2}:\d{2}\]/g) || []).length;
      addX("blendTimeline", "Gives each genre a timed section", 14, ranges >= gs.length, `${ranges} timed ranges`, "Add [mm:ss - mm:ss] ranges, one per genre: Google's guide uses timestamps for genre shifts.");
      const moves = (String(prompt).match(/transition|flows? into|switch|drops? in|builds? (back )?in|blend|hand-off|takes over|fades|slams in|hits on the downbeat|accelerates into/gi) || []).length;
      addX("blendTransitions", "Says how each genre flows into the next", 12, moves >= gs.length - 1, `${moves} transition cues`, "Describe each switch: a riser, drum fill, breakdown, beat switch, half-time pivot or tape stop.");
      const bpmSeq = (String(prompt).match(/\b(\d{2,3})\s*BPM/gi) || []).map((x) => parseInt(x, 10));
      const resetWords = /breakdown|silence|tape[- ]stop|ramp|beat switch|impact|a cappella|riser/i.test(prompt);
      const bad = bpmSeq.slice(1).map((b, i) => tempoRelation(bpmSeq[i], b)).filter((r) => r === "reset");
      addX("blendTempo", "Tempo changes are musical", 8, !bad.length || resetWords, bad.length ? `${bad.length} unrelated tempo jump(s)` : "", "Keep the tempo, use half or double time, ramp small changes, or reset through a breakdown, silence or tape stop.");
      const lenSec = (LENGTHS.find((l) => l.id === state.length) || LENGTHS[3]).seconds;
      const room = Math.max(2, Math.floor(lenSec / 40));
      addX("blendCount", "Leaves each genre room to breathe", 6, gs.length <= room, `${gs.length} genres in ${Math.round(lenSec / 60 * 10) / 10} min`, `Aim for about one genre per 40 seconds (${room} here), or make the song longer.`);
    } else {
      const roles = /led by|come[s]? from|from the|drums|groove|chords|bass line|vocal style|textures/i.test(body);
      addX("blendRoles", "Gives each genre a job in the blend", 10, roles, "", "Say what each genre brings: which one leads, which supplies drums, chords, bass, vocals or texture.");
    }
  }

  const total = checks.reduce((s, c) => s + c.weight, 0);
  let score = Math.round((checks.reduce((s, c) => s + (c.ok ? c.weight : 0), 0) / total) * 100);
  if (conflicts.length) score = Math.max(0, score - 10 * conflicts.length);
  const grade = score >= 90 ? "A" : score >= 75 ? "B" : score >= 60 ? "C" : score >= 40 ? "D" : "E";
  return { score, grade, checks, words };
}

// ---------- diff ----------

/** Word-level diff (LCS). Returns [{t:"same"|"add"|"del", s}] */
export function diffWords(a, b) {
  const A = String(a || "").split(/(\s+)/).filter((x) => x !== "");
  const B = String(b || "").split(/(\s+)/).filter((x) => x !== "");
  const n = A.length, m = B.length;
  if (n * m > 4_000_000) return [{ t: "del", s: a }, { t: "add", s: b }];
  const dp = Array.from({ length: n + 1 }, () => new Uint16Array(m + 1));
  for (let i = n - 1; i >= 0; i--) for (let j = m - 1; j >= 0; j--) dp[i][j] = A[i] === B[j] ? dp[i + 1][j + 1] + 1 : Math.max(dp[i + 1][j], dp[i][j + 1]);
  const out = [];
  const push = (t, s) => { const last = out[out.length - 1]; if (last && last.t === t) last.s += s; else out.push({ t, s }); };
  let i = 0, j = 0;
  while (i < n && j < m) {
    if (A[i] === B[j]) { push("same", A[i]); i++; j++; }
    else if (dp[i + 1][j] >= dp[i][j + 1]) push("del", A[i++]);
    else push("add", B[j++]);
  }
  while (i < n) push("del", A[i++]);
  while (j < m) push("add", B[j++]);
  return out;
}
export function chipDiff(aIds, bIds) {
  const A = new Set(aIds || []), B = new Set(bIds || []);
  return { added: [...B].filter((x) => !A.has(x)), removed: [...A].filter((x) => !B.has(x)) };
}

// ---------- history chain (tamper-evident) ----------

export async function sha256Hex(str) {
  const data = new TextEncoder().encode(str);
  const buf = await globalThis.crypto.subtle.digest("SHA-256", data);
  return [...new Uint8Array(buf)].map((x) => x.toString(16).padStart(2, "0")).join("");
}
const canon = (v) => JSON.stringify({ n: v.n, prompt: v.prompt || "", lyrics: v.lyrics || "", chips: [...(v.chips || [])].sort(), settings: v.settings || {}, createdAt: v.createdAt || "" });
export async function sealVersion(version, prevHash) {
  const prev = prevHash || "genesis";
  return { ...version, prevHash: prev, hash: await sha256Hex(prev + "|" + canon(version)) };
}
/** Returns {ok, brokenAt} — brokenAt is the version number where the chain stops matching. */
export async function verifyChain(versions) {
  let prev = "genesis";
  for (const v of [...versions].sort((a, b) => a.n - b.n)) {
    if (v.prevHash !== prev) return { ok: false, brokenAt: v.n };
    const h = await sha256Hex(prev + "|" + canon(v));
    if (h !== v.hash) return { ok: false, brokenAt: v.n };
    prev = v.hash;
  }
  return { ok: true, brokenAt: null };
}

// ---------- quick tweaks (offline) ----------

/** Deterministic one-tap tweaks. Returns a new state and a change note. */
export function quickTweak(state, op, catalog) {
  const s = { ...state, chips: [...(state.chips || [])] };
  const has = (id) => s.chips.includes(id);
  const addChip = (id) => { if (catalog.byId.has(id) && !has(id)) s.chips.push(id); };
  const dropCat = (cat) => { s.chips = s.chips.filter((id) => catalog.byId.get(id)?.cat !== cat); };
  let note = "";
  switch (op) {
    case "bpm+5": s.bpm = Math.min(220, (s.bpm || 100) + 5); note = `Tempo up to ${s.bpm} BPM`; break;
    case "bpm-5": s.bpm = Math.max(40, (s.bpm || 100) - 5); note = `Tempo down to ${s.bpm} BPM`; break;
    case "halftime": s.bpm = s.bpm ? Math.max(40, Math.round(s.bpm / 2)) : s.bpm; addChip("gr-half-time"); note = "Half-time feel"; break;
    case "doubletime": s.bpm = s.bpm ? Math.min(220, s.bpm * 2) : s.bpm; addChip("gr-double-time"); note = "Double-time feel"; break;
    case "key+1": s.key = transposeKey(s.key || "C minor", 1); note = `Key up a half step to ${s.key}`; break;
    case "key-1": s.key = transposeKey(s.key || "C minor", -1); note = `Key down a half step to ${s.key}`; break;
    case "relative": s.key = relativeKey(s.key || "A minor"); note = `Switched to the relative key, ${s.key}`; break;
    case "instrumental": s.vocals = "instrumental"; s.chips = s.chips.filter((id) => !id.startsWith("vo-")); note = "Made it instrumental"; break;
    case "vocals": s.vocals = "vocals"; s.chips = s.chips.filter((id) => id !== "vo-instrumental"); note = "Added vocals"; break;
    case "darker": dropCat("mood"); ["mo-brooding", "mo-menacing", "mo-haunting"].some((id) => catalog.byId.has(id) && (addChip(id), true)); if (s.key && !parseKey(s.key)?.minor) s.key = relativeKey(s.key); note = "Darker mood"; break;
    case "brighter": dropCat("mood"); ["mo-euphoric", "mo-hopeful", "mo-playful"].some((id) => catalog.byId.has(id) && (addChip(id), true)); if (s.key && parseKey(s.key)?.minor) s.key = relativeKey(s.key); note = "Brighter mood"; break;
    case "stripback": s.chips = s.chips.filter((id) => !["synths", "orchestral", "world"].includes(catalog.byId.get(id)?.cat)); note = "Stripped back to the core instruments"; break;
    case "longer": { const order = ["clip", "1m", "2m", "full"]; s.length = order[Math.min(3, order.indexOf(s.length) + 1)] || "full"; note = "Longer"; break; }
    case "shorter": { const order = ["clip", "1m", "2m", "full"]; s.length = order[Math.max(0, order.indexOf(s.length) - 1)] || "clip"; note = "Shorter"; break; }
    default: note = "";
  }
  return { state: s, note };
}
export const QUICK_TWEAKS = [
  ["bpm+5", "BPM +5"], ["bpm-5", "BPM −5"], ["halftime", "Half-time"], ["doubletime", "Double-time"],
  ["key+1", "Key up"], ["key-1", "Key down"], ["relative", "Relative key"], ["darker", "Darker"],
  ["brighter", "Brighter"], ["stripback", "Strip back"], ["instrumental", "Instrumental"], ["vocals", "Add vocals"],
  ["longer", "Longer"], ["shorter", "Shorter"],
];

// ---------- next steps (offline templates) ----------

/** Fill {placeholders} in an edit template from a song/version. */
export function fillTemplate(tpl, ctx) {
  return String(tpl || "").replace(/\{(\w+)\}/g, (m, k) => (ctx[k] !== undefined && ctx[k] !== "" ? String(ctx[k]) : m));
}

/** Offline additive prompts for a song: Flow edits plus next songs in the series. */
export function offlineNextSteps(version, catalog, recipes) {
  const st = version.state || blankState();
  const labels = (cat) => (st.chips || []).map((id) => catalog.byId.get(id)).filter((c) => c && c.cat === cat).map((c) => c.label);
  const genre = labels("genre")[0] || "the same style";
  const inst = [...labels("drums"), ...labels("synths"), ...labels("keys")].slice(0, 3).join(", ") || "the same core instruments";
  const ctx = { section: "chorus", style: "acoustic", instrument: labels("keys")[0] || labels("synths")[0] || "piano", bars: 4, mood: labels("mood")[0] || "hopeful", genre, bpm: st.bpm || "", key: st.key || "" };
  const items = [];
  for (const e of (recipes && recipes.edits) || []) {
    if (["extend", "cover", "replace", "compose", "stems", "lyrics"].includes(e.mode)) items.push({ kind: e.mode, label: e.label, prompt: fillTemplate(e.template, ctx), why: e.when });
  }
  const bpm = st.bpm || 100;
  const rel = st.key ? relativeKey(st.key) : "";
  const base = version.prompt || "";
  items.push({ kind: "next-song", label: "Next track, same world, more energy", prompt: `Companion track to the last song: ${genre} with ${inst}, same sonic palette and mix character, pushed to ${bpm + 8} BPM${rel ? ` in ${rel}` : ""} with a bigger, more driving chorus and a hookier lead melody.`, why: "Keeps the sound of the series while the energy rises, like track 2 of an EP." });
  items.push({ kind: "next-song", label: "Next track, the slow one", prompt: `Slow companion piece in the same world: ${genre} textures with ${inst}, around ${Math.max(60, bpm - 25)} BPM, sparse arrangement, more space and reverb, intimate and reflective, building gently to one emotional peak.`, why: "Every EP needs a breather; reusing the palette keeps it cohesive." });
  items.push({ kind: "next-song", label: "Interlude / intro track", prompt: `Short 30-second interlude built from the same palette: ${inst}, free-time ambient intro that hints at the main melody, field-recording texture, ending on a sustained chord.`, why: "Ties the songs together and gives Flow a short, cheap generation to test the palette." });
  const gens = (st.chips || []).map((id) => catalog.byId.get(id)).filter((c) => c && c.cat === "genre");
  if (gens.length) {
    const last = gens[gens.length - 1];
    // a suggested pairing first, else the genre whose tempo relates best (same group preferred)
    const nextGenre = (last.pairs || []).map((id) => catalog.byId.get(id)).find((c) => c && c.cat === "genre" && !gens.includes(c))
      || (catalog.byCat.get("genre") || []).filter((c) => !gens.includes(c) && c.bpm)
        .map((c) => ({ c, score: (c.group === last.group ? 0 : 1) + ({ same: 0, double: 0.5, half: 0.5, ramp: 1, reset: 3 })[relateTempo(bpm, c.bpm).rel] }))
        .sort((a, b) => a.score - b.score)[0]?.c;
    if (nextGenre) {
      const rel = relateTempo(bpm, nextGenre.bpm || [bpm, bpm]);
      items.push({ kind: "extend", label: `Extend into ${nextGenre.label}`, prompt: `Extend the song into a new ${nextGenre.label.toLowerCase()} section at ${rel.bpm} BPM${rel.rel !== "same" ? ` (${REL_WORDS[rel.rel]})` : ""}: keep the same key and main hook, ${rel.rel === "reset" ? "let the beat fall away to a short breakdown first" : "build with a riser"}, then ${sound(nextGenre.prompt)}.`, why: "Extend is the cleanest way to add a genre switch to a song you already like." });
      items.push({ kind: "replace", label: `Turn the bridge into ${nextGenre.label}`, prompt: `Replace the bridge with a ${nextGenre.label.toLowerCase()} section: ${sound(nextGenre.prompt)}, same key and melody, then return to the original style for the final chorus.`, why: "A genre detour in the bridge adds surprise without losing the song." });
    }
  }
  if (base) items.push({ kind: "variation", label: "Same prompt, different era", prompt: base.replace(/\b(19\d0s|20\d0s|modern|futuristic)\b/i, "1980s") + (/(1980s)/.test(base) ? "" : " Reimagined with 1980s analog synths and gated reverb drums."), why: "Era swaps keep the song idea but change every sound choice." });
  return items;
}

// ---------- albums: 1 to 20 songs from one brief ----------
// Flow Music makes one song per prompt, so an album is a set of self-contained prompts that share a
// sonic DNA and a recurring motif, each with its own role, featured sound, mood, tempo and key.

export const MAX_ALBUM = 20;
export const ALBUM_ROLES = {
  single:    { label: "Single", energy: 0.8, motif: "is the main hook", mood: ["mo-euphoric", "mo-swagger", "mo-hopeful"] },
  opener:    { label: "Opener", energy: 0.6, motif: "is stated in full here and sets the sonic world", mood: ["mo-mysterious", "mo-hopeful", "mo-cinematic-awe"] },
  lead:      { label: "Lead single", energy: 0.85, motif: "becomes the chorus hook, the catchiest moment of the album", mood: ["mo-euphoric", "mo-swagger", "mo-joyful"] },
  title:     { label: "Title track", energy: 0.75, motif: "appears in its boldest, most complete form", mood: ["mo-triumphant", "mo-determined", "mo-defiant"] },
  deep:      { label: "Deep cut", energy: 0.65, motif: "hides in the bassline or a counter-melody", mood: ["mo-brooding", "mo-nostalgic", "mo-dreamy", "mo-sensual", "mo-mysterious", "mo-wistful"] },
  second:    { label: "Second single", energy: 0.8, motif: "flips into a new rhythm for a second hook", mood: ["mo-playful", "mo-carefree", "mo-swagger"] },
  interlude: { label: "Interlude", energy: 0.3, motif: "is slowed down on a single instrument, like a memory", mood: ["mo-dreamy", "mo-meditative", "mo-otherworldly"] },
  slow:      { label: "The slow one", energy: 0.35, motif: "becomes a slow, exposed melody", mood: ["mo-melancholic", "mo-tender", "mo-yearning"] },
  peak:      { label: "Peak", energy: 1, motif: "returns at full power, a whole step higher, over the biggest drums of the album", mood: ["mo-triumphant", "mo-euphoric", "mo-urgent"] },
  closer:    { label: "Closer", energy: 0.45, motif: "comes back as it was in the opener and resolves on the home chord", mood: ["mo-bittersweet", "mo-peaceful", "mo-hopeful"] },
};

/** Track roles for an album of n songs, sequenced like a real record. */
export function albumRoles(n) {
  n = Math.max(1, Math.min(MAX_ALBUM, Math.round(n || 1)));
  if (n === 1) return ["single"];
  if (n === 2) return ["lead", "closer"];
  if (n === 3) return ["opener", "lead", "closer"];
  if (n === 4) return ["opener", "lead", "slow", "closer"];
  if (n === 5) return ["opener", "lead", "deep", "slow", "closer"];
  const roles = Array(n).fill(null);
  const at = (frac) => Math.min(n - 2, Math.max(1, Math.round(frac * (n - 1))));
  const place = (i, r) => { let k = i; while (roles[k] && k < n - 1) k++; if (!roles[k]) roles[k] = r; };
  roles[0] = "opener"; roles[1] = "lead"; roles[n - 1] = "closer"; roles[n - 2] = "peak";
  if (n >= 7) place(at(0.3), "title");
  place(at(0.55), "slow");
  if (n >= 8) place(at(0.42), "interlude");
  if (n >= 9) place(at(0.66), "second");
  if (n >= 14) place(at(0.8), "interlude");
  if (n >= 17) place(at(0.18), "interlude");
  return roles.map((r) => r || "deep");
}

/** The recurring motif, spelled from the album's key: root, fifth, octave. */
export function albumMotif(key) {
  const p = parseKey(key) || { root: "A", minor: true };
  const i = NOTE_INDEX[p.root] ?? 9;
  const n = (k) => NOTE_NAMES[(i + k) % 12];
  return { notes: [n(0), n(7), n(0)], text: `a rising three-note motif (${n(0)}, ${n(7)}, then ${n(0)} an octave up)` };
}

/** Plan an album: shared DNA plus one self-contained Flow prompt per track. */
export function planAlbum(state, catalog, blend = null, count = 8, opts = {}) {
  const n = Math.max(1, Math.min(MAX_ALBUM, Math.round(count || 1)));
  const roles = albumRoles(n);
  const chipsOf = (cat) => (state.chips || []).filter((id) => catalog.byId.get(id)?.cat === cat);
  const genres = genreOrder(state, catalog);
  const home = genres[0] ? catalog.byId.get(genres[0]) : null;
  const homeRange = home?.bpm || [85, 110];
  const base = state.bpm || Math.round((homeRange[0] + homeRange[1]) / 2);
  // Solfeggio: "auto" = each song gets the frequency that fits its key; a frequency = every song shares it
  // (keys stay where that note is a home-chord tone); "ladder" = one frequency per song, rising.
  const sol = String(state.solfeggio ?? "auto");
  const fixedHz = /^\d+$/.test(sol) ? +sol : null;
  const ladder = sol === "ladder" ? solfeggioLadder(n) : null;
  const darkHome = !!(home && /trap|drill|phonk|dubstep|techno|metal|lofi|lo-fi|ambient|trip|dark/i.test(home.label + home.id));
  const chipKey = (state.chips || []).map((id) => KEY_CHIPS[id]).find(Boolean) || "";
  const homeHz = sol === "off" ? null : fixedHz || (ladder ? ladder[0] : hzForMood(state.chips || []));
  const homeKey = state.key || chipKey || (homeHz ? keyName(pcOf(tuneFor(homeHz).name), darkHome) : darkHome ? "A minor" : "C major");
  const motif = albumMotif(homeKey);
  // Shared DNA: everything except genres and moods (those vary per track); first melodic instrument is the signature
  const melodic = (state.chips || []).filter((id) => ["synths", "keys", "guitars", "orchestral", "world"].includes(catalog.byId.get(id)?.cat));
  const signature = melodic[0] || null;
  const dnaIds = (state.chips || []).filter((id) => { const c = catalog.byId.get(id)?.cat; return c && !KEY_CHIPS[id] && !["genre", "mood", "energy", "structure", "usecase"].includes(c) && !(c !== "drums" && c !== "bass" && melodic.includes(id) && id !== signature); });
  // Featured sounds rotate: the user's other melodic picks first, then the genres' suggested pairings
  const pool = [...melodic.filter((id) => id !== signature)];
  for (const g of genres.map((id) => catalog.byId.get(id))) for (const p of g?.pairs || []) { const c = catalog.byId.get(p); if (c && ["synths", "keys", "guitars", "orchestral", "world"].includes(c.cat) && !pool.includes(p) && p !== signature) pool.push(p); }
  for (const cat of ["keys", "synths", "guitars", "orchestral"]) for (const c of (catalog.byCat.get(cat) || []).slice(0, 4)) if (pool.length < n && !pool.includes(c.id) && c.id !== signature) pool.push(c.id);
  // Genres: the home genre carries the album; the others each get at least one track (deep cuts, singles, peak first)
  // Genres: the home genre opens, closes and carries the interludes; the others share the rest fairly,
  // and a more energetic genre (faster tempo range) lands on the peak and singles first.
  const trackGenre = roles.map(() => genres[0] || null);
  const free = roles.map((r, i) => i).filter((i) => !["opener", "closer", "interlude"].includes(roles[i]));
  const mid = (id) => { const r = catalog.byId.get(id)?.bpm || homeRange; return (r[0] + r[1]) / 2; };
  const share = genres.length > 1 ? Math.max(1, Math.floor(free.length / genres.length)) : 0;
  for (const g of genres.slice(1)) {
    const hot = mid(g) > mid(genres[0]) * 1.2;
    const pref = hot ? { peak: 0, second: 1, lead: 2, title: 3, deep: 4, slow: 9 } : { deep: 0, slow: 1, title: 2, second: 3, lead: 4, peak: 9 };
    const avail = free.filter((i) => trackGenre[i] === genres[0]).sort((a, b) => (pref[roles[a]] ?? 5) - (pref[roles[b]] ?? 5) || a - b);
    for (const i of avail.slice(0, share)) trackGenre[i] = g;
  }
  const userMoods = chipsOf("mood");
  let deepN = 0, fi = 0;
  const tracks = roles.map((role, i) => {
    const R = ALBUM_ROLES[role];
    const gid = trackGenre[i];
    const g = gid ? catalog.byId.get(gid) : null;
    const range = g?.bpm || homeRange;
    // tempo by role, kept inside the track's genre (half/double time when that lines up)
    let bpm = base;
    if (role === "lead" || role === "second") bpm = base + 4;
    else if (role === "deep") bpm = base + ((deepN % 2) ? -6 : 6);
    else if (role === "slow") bpm = Math.round(base / 2) >= range[0] ? Math.round(base / 2) : base - 18;
    else if (role === "peak") bpm = base * 2 <= range[1] && base * 2 >= range[0] ? base * 2 : base + 8;
    else if (role === "closer") bpm = base - 8;
    if (gid && gid !== genres[0]) bpm = relateTempo(bpm, range).bpm;
    bpm = Math.max(40, Math.min(220, Math.round(bpm)));
    // keys walk through close relatives of home
    const keyBy = { single: homeKey, opener: homeKey, lead: relativeKey(homeKey), title: homeKey, slow: relativeKey(homeKey), peak: transposeKey(homeKey, 2), closer: homeKey, second: transposeKey(homeKey, 7), interlude: homeKey };
    let key = role === "deep" ? transposeKey(homeKey, deepN % 2 ? 5 : 7) : keyBy[role];
    if (role === "deep") deepN++;
    if (fixedHz) key = nearestKeyFor(key, fixedHz);
    if (ladder) key = keyName(pcOf(tuneFor(ladder[i]).name), !!parseKey(key)?.minor);
    const moodId = userMoods.length && (role === "opener" || role === "title" || role === "single") ? userMoods[0] : (R.mood.find((m) => catalog.byId.has(m) && !userMoods.includes(m)) && R.mood[(i + deepN) % R.mood.length]);
    const mood = moodId && catalog.byId.has(moodId) ? moodId : null;
    const featured = role === "interlude" ? (signature || pool[0] || null) : pool.length ? pool[fi++ % pool.length] : null;
    const instrumental = role === "interlude" || state.vocals === "instrumental" || (state.chips || []).includes("vo-instrumental");
    const length = role === "interlude" ? "clip" : state.length === "clip" ? "1m" : state.length || "full";
    const chips = [...new Set([...(gid ? [gid] : []), ...dnaIds.filter((id) => !(instrumental && id.startsWith("vo-"))), ...(featured ? [featured] : []), ...(mood ? [mood] : []), ...(instrumental ? ["vo-instrumental"].filter((id) => catalog.byId.has(id)) : [])])];
    const theme = state.lyricTheme ? `${state.lyricTheme.trim()}, ${({ opener: "the opening scene", lead: "the main feeling, said simply", title: "the album's big statement", deep: "a side of the story told up close", second: "a lighter angle", interlude: "", slow: "the lowest moment", peak: "the turning point", closer: "how it resolves", single: "the whole story in one song" })[role]}` : "";
    const ts = { ...blankState(), chips, bpm, key, length, vocals: instrumental ? "instrumental" : state.vocals, language: state.language, lyricsMode: "theme", lyricTheme: theme, format: state.format,
      notes: `The album's recurring motif, ${motif.text}, ${R.motif}`,
      depth: state.depth ?? "maestro", solfeggio: ladder ? "auto" : sol, solHz: ladder ? ladder[i] : fixedHz, solTone: state.solTone !== false, progPick: i, albumRole: role };
    const built = buildPrompt(ts, catalog, blend);
    const bp = built.bp;
    return { n: i + 1, role, roleLabel: R.label, title: `${R.label}${roles.filter((r) => r === role).length > 1 ? ` ${roles.slice(0, i + 1).filter((r) => r === role).length}` : ""}`,
      genre: g?.label || "", featured: featured ? catalog.byId.get(featured)?.label : "", mood: mood ? catalog.byId.get(mood)?.label : "", bpm, key, length, instrumental, lyricTheme: theme,
      hz: bp?.sol?.hz || null, aRef: bp?.sol ? Math.round(bp.sol.aRef * 10) / 10 : null, tuning: bp?.sol ? tuningSentence(bp) : "",
      chords: bp ? chordLine(bp.progression.chords).text : "", progression: bp?.progression.name || "",
      prompt: built.prompt, state: ts };
  });
  const dna = [home ? lowerName(home) : "", ...dnaIds.map((id) => catalog.byId.get(id)?.label).filter(Boolean)].filter(Boolean);
  return { count: n, title: opts.title || "", homeKey, base, motif, dna, signature: signature ? catalog.byId.get(signature)?.label : "", tracks, solfeggio: sol, homeHz };
}

/** The key closest to `key` (on the circle of fifths) in which `hz` lands on the home note, third or fifth. */
export function nearestKeyFor(key, hz) {
  const fits = (k) => { const m = matchSolfeggio(k, hz); return m && Math.abs(m.cents) <= 50; };
  if (fits(key)) return key;
  const p = parseKey(key) || { root: "C", minor: false };
  const pos = (k) => { const q = parseKey(k); return ((NOTE_INDEX[q.root] + (q.minor ? 3 : 0)) * 7) % 12; };
  const dist = (a, b) => { const d = Math.abs(pos(a) - pos(b)); return Math.min(d, 12 - d) + (parseKey(a).minor !== parseKey(b).minor ? 0.5 : 0); };
  return ALL_KEYS.filter(fits).sort((a, b) => dist(key, a) - dist(key, b) || (parseKey(a).minor === p.minor ? -1 : 1))[0] || key;
}

/** Album-level checks: every track self-contained and distinct, the set cohesive and varied. */
export function albumChecks(album, catalog) {
  const words = (s) => new Set(String(s).toLowerCase().match(/[a-z0-9#]+/g) || []);
  const sets = album.tracks.map((t) => words(t.prompt));
  let maxSim = 0;
  for (let i = 0; i < sets.length; i++) for (let j = i + 1; j < sets.length; j++) {
    const a = sets[i], b = sets[j]; let inter = 0; for (const w of a) if (b.has(w)) inter++;
    maxSim = Math.max(maxSim, inter / (a.size + b.size - inter || 1));
  }
  const motifCount = album.tracks.filter((t) => /motif/i.test(t.prompt)).length;
  const bpms = new Set(album.tracks.map((t) => t.bpm)), keys = new Set(album.tracks.map((t) => t.key));
  const lowGrades = album.tracks.filter((t) => critique(t.prompt, "", t.state || null, t.state ? catalog : null).score < 70).map((t) => t.n);
  const checks = [
    { id: "count", label: `${album.tracks.length} songs, one prompt each`, ok: album.tracks.length === album.count },
    { id: "motif", label: "Every song carries the album motif", ok: motifCount === album.tracks.length, detail: `${motifCount} of ${album.tracks.length}` },
    { id: "distinct", label: "Songs are different enough from each other", ok: album.tracks.length < 2 || maxSim < 0.85, detail: `closest pair ${Math.round(maxSim * 100)}% alike` },
    { id: "variety", label: "Tempos and keys move across the album", ok: album.tracks.length < 3 || (bpms.size >= Math.min(3, album.tracks.length) && keys.size >= 2), detail: `${bpms.size} tempos, ${keys.size} keys` },
    { id: "quality", label: "Every prompt passes the prompt check", ok: !lowGrades.length, detail: lowGrades.length ? `check tracks ${lowGrades.join(", ")}` : "" },
  ];
  if (album.solfeggio && album.solfeggio !== "off") {
    const tuned = album.tracks.filter((t) => t.hz && /solfeggio tuning/i.test(t.prompt)).length;
    const hzs = [...new Set(album.tracks.map((t) => t.hz).filter(Boolean))].sort((a, b) => a - b);
    checks.push({ id: "tuning", label: "Every song has its solfeggio tuning", ok: tuned === album.tracks.length, detail: `${tuned} of ${album.tracks.length}${hzs.length ? `, ${hzs.join(" / ")} Hz` : ""}` });
  }
  return { ok: checks.every((c) => c.ok), checks };
}

/** Numbered list of every track prompt, ready to paste into Flow one at a time. */
export function albumAsText(album) {
  const head = album.title ? `${album.title}\n` : "";
  return head + album.tracks.map((t) => `${String(t.n).padStart(2, "0")}. ${t.title}${t.genre ? ` (${t.genre}, ${t.bpm} BPM, ${t.key})` : ""}\n${t.prompt}${t.lyrics ? `\n\n${t.lyrics}` : ""}`).join("\n\n");
}

// ---------- producer playbooks for Claude ----------
export const PRODUCER_PLAYBOOK = [
  "Decide the song's identity in one line (genre, era, mood, signature sound) and make every choice serve it.",
  "Give every part a job and a space: one owner of the low end (kick plus bass or 808, tuned to the key), one lead voice or instrument, a harmony bed, and texture. Name the lead first.",
  "Arrangement is contrast: sparse verses, full choruses, a drop or breakdown before the last chorus. Say where the energy rises and falls.",
  "Land the hook early (within about 20 seconds for short-form) and bring it back.",
  "Use sonic adjectives a producer would use (dusty, glassy, saturated, wide, punchy, side-chained, tape-warm) instead of generic ones (nice, good, cool).",
  "Match tempo, groove and key to the genre's real conventions, and state BPM and key.",
];
export const BLEND_PLAYBOOK = [
  "Fusion (genres at the same time): lead with the primary genre, then say exactly what each other genre contributes: drums and groove, chords and instruments, bass, vocals and melody, or texture. Two or three genres at most.",
  "Journey (genres one after another): open with one sentence naming the route ('journeys from lo-fi hip-hop through trap into ambient'), then a timeline with one [mm:ss - mm:ss] range per section, each naming its genre, BPM and signature sounds, plus a short transition range at every boundary. Google's Lyria guide recommends timestamp prompting for genre shifts.",
  "Give each section at least about 30 seconds: two to four genres fit a 3-minute song. Timing in Lyria is approximate, so make transitions musical rather than split-second.",
  "Tempo math: keep the tempo, or switch by half or double time (80 and 160, 87 and 174, 70 and 140). Ramp small changes of about 10 BPM. Unrelated jumps need a reset: a breakdown, a beat of silence, a tape stop or a beat switch.",
  "Key: stay in one key, move to the relative major or minor, or lift a whole step for the final section.",
  "Glue: carry at least one constant through every section, such as the same key, a recurring hook, the same chords re-voiced, the same singer, or a shared texture.",
  "Name the transition device at each boundary: filter sweep and riser, drum fill, breakdown, beat switch, half-time or double-time pivot, tape stop, reverse swell, 8-bar blend, melody hand-off, or impact hit.",
  "In Flow Music, if one prompt can't land a big switch, generate the first style, then use Extend to continue into the next genre or Replace section to restyle one part.",
];

export const ALBUM_PLAYBOOK = [
  "Flow Music makes one song per prompt, so write one complete, self-contained prompt per track: each restates the album's sonic DNA (genre, era, core drums, signature instrument, voice, mix) so it works pasted on its own.",
  "Give the album one recurring motif (a short melody or lyric phrase) and say in every prompt how that track uses it: stated in the opener, as the hook in the singles, hidden in the bass in deep cuts, slowed in interludes, lifted at the peak, resolved in the closer.",
  "Each track gets its own reason to exist: a featured sound, a mood, a tempo and a key that differ from its neighbours. Change one or two things per track, never everything.",
  "Sequence like a record: strong opener, lead single at track 2, a breather near the middle, interludes on longer albums, the biggest moment second to last, a closer that resolves.",
  "Keys move to close relatives (relative major or minor, the fifth, the fourth, a whole step up for the peak) and return home for the closer. Tempos vary with the energy curve.",
  "Titles: short, evocative and consistent with the album's world. Lyrics are original; each song tells one chapter of the concept.",
];

export const MAESTRO_PLAYBOOK = [
  "Harmony: name the real chord progression with chord symbols (for example 'The chords move Fm9 – Dbmaj7 – Abmaj7 – Eb6') plus one colour move: a borrowed minor iv, a pedal point, a whole-step lift into the last chorus, a deceptive cadence, a tritone substitute or a chromatic mediant. Use the blueprint's chords unless the request asks for something else, and keep every chord in the stated key.",
  "Orchestration: give each instrument one job in its own register: who owns the low end, who carries the chords and how they are voiced, who sings or plays the lead, what sparkles on top. Two parts never fight for the same register.",
  "Arrangement: one sentence for the energy arc: what starts alone, where the drums land, where it strips back, how the last chorus or drop gets bigger.",
  "Mix: one sentence on space and depth: what sits upfront, what is wide, what is dry, how the kick and bass share the low end.",
  "Solfeggio: when the blueprint gives a 'Solfeggio tuning' sentence, put it word for word right after the harmony sentence. It sets the concert pitch so the named note rings at exactly that frequency. It is a tuning choice: never claim health or healing effects.",
  "Every sentence must change how the song sounds. Cut anything that is only a label.",
];

/** The blueprint for a Studio state, with the same options buildPrompt uses. */
export function songBlueprint(state, catalog) {
  return blueprint(state, catalog, { hz: state.solHz || null, genreRoles: genreRoles(state, catalog), albumRole: state.albumRole || null });
}

/** The solfeggio sentence for this state (with `key` as the final key), or "" when solfeggio is off. */
export function tuningFor(state, catalog, key = null) {
  if (String(state.solfeggio ?? "auto") === "off" && !state.solHz) return "";
  const bp = songBlueprint(key ? { ...state, key } : state, catalog);
  return bp.sol ? tuningSentence(bp) : "";
}

/** Put the solfeggio sentence into a prompt: replace one that is there, else after the chords, else after BPM/key. */
export function withTuning(prompt, sentence) {
  const re = /(^|[ \t])Solfeggio tuning:[^\n]*?(?:\.(?=\s|$)|$)/i;
  let p = String(prompt || "").trim();
  if (!sentence) return p.replace(re, "$1").replace(/[ \t]{2,}/g, " ").replace(/ +\n/g, "\n").trim();
  const s = end(sentence.trim());
  if (re.test(p)) return p.replace(re, (m, pre) => `${pre}${s}`);
  const cut = p.search(/\n(?:Timeline:|\[\d{1,2}:\d{2})/);
  const body = cut >= 0 ? p.slice(0, cut) : p, tail = cut >= 0 ? p.slice(cut) : "";
  if (/^(Genre & style|Mood|Instruments|Tempo & rhythm|Vocals):/m.test(body)) {
    const lines = body.split("\n");
    let at = lines.findIndex((l) => /^Harmony:/i.test(l));
    if (at < 0) at = lines.findIndex((l) => /^Tempo & rhythm:/i.test(l));
    lines.splice(at < 0 ? lines.length : at + 1, 0, s);
    return lines.join("\n") + tail;
  }
  const after = (re2) => { const m = re2.exec(body); return m ? m.index + m[0].length : -1; };
  let at = after(/The chords [^\n]*?\.(?=\s|$)/i);
  if (at < 0) at = after(/[^.\n]*\b(?:\d{2,3} ?BPM|in [A-G](?:#|b)? (?:major|minor))\b[^\n]*?\.(?=\s|$)/i);
  if (at < 0) return `${body} ${s}${tail}`.trim();
  return `${body.slice(0, at)} ${s}${body.slice(at)}${tail}`.replace(/[ \t]{2,}/g, " ").trim();
}

/** Put a harmony sentence into a prompt: replace "The chords ..." if there, else add it after the tempo/key sentence. */
export function withHarmony(prompt, sentence) {
  const p = String(prompt || "").trim();
  const s = end(sentence.trim());
  const re = /(^|[ \t]|Harmony: )The chords [^\n]*?\.(?=\s|$)/;
  if (re.test(p)) return p.replace(re, (m, pre) => `${pre}${s}`);
  const m = /[^.\n]*\b(?:\d{2,3} ?BPM|in [A-G](?:#|b)? (?:major|minor))\b[^\n]*?\.(?=\s|$)/i.exec(p);
  if (!m) return `${p} ${s}`;
  const at = m.index + m[0].length;
  return `${p.slice(0, at)} ${s}${p.slice(at)}`.replace(/[ \t]{2,}/g, " ");
}

/**
 * What a prompt actually asks for, musically: key, chords (with numerals), tuning and the theory engine's
 * plan for the rest. Reads the prompt first (Claude may have changed things), then falls back on the state.
 */
export function songInsight(prompt, state, catalog) {
  const st = state || blankState();
  const bp = songBlueprint(st, catalog);
  const text = String(prompt || "");
  const keys = [...new Set((text.match(/\b[Ii]n ([A-G](?:#|b)? (?:major|minor))\b/g) || []).map((x) => x.slice(3)))];
  const key = (keys.length === 1 && theoryKey(keys[0])) || theoryKey(bp.key);
  const sent = chordsInPrompt(text);
  // the prompt's chords are the plan's when they read the same (the plan may hold a chord for two bars)
  const planMatch = sent.length > 0 && chordLine(sent).text === chordLine(bp.progression.chords).text;
  const chords = sent.length && !planMatch ? sent.map((c) => ({ ...c, ...romanOf(c, key) })) : bp.progression.chords;
  const COLOR_RE = { borrowedIv: /minor iv\b|borrowed/i, picardy: /picardy|final chord turning major/i, lift: /whole[- ]step|key change|modulat/i, pedal: /pedal/i, suspension: /suspen|sus[24]/i, deceptive: /deceptive/i, tritone: /tritone/i, mediant: /mediant/i, phrygian: /flat-?II\b|phrygian|half-step rub/i, dorian: /dorian/i, secondary: /secondary dominant|V of V/i, walkdown: /walk(?:s|ing)? (?:down|bass)|stepwise bass|bass line walking/i, mixolydian: /flat-?VII|mixolydian/i, quartal: /quartal|fourths/i, gospelPassing: /passing chords/i, neapolitan: /neapolitan/i, harmonicV: /harmonic minor|major V\b/i };
  const colorInPrompt = !!(bp.color && COLOR_RE[bp.color.id]?.test(text));
  const tun = solfeggioFromPrompt(text);
  const sol = tun ? { ...tun, ...(solfeggioInfo(tun.hz) || {}), hz: tun.hz, cents: centsBetween(440, tun.aRef) } : null;
  return { bp, key: key.name, keyFromPrompt: keys.length === 1, chords, chordsFromPrompt: sent.length > 0, planMatch, colorInPrompt, sol, solPlanned: bp.sol, aRef: sol ? sol.aRef : bp.tuning.aRef };
}

/** Musicianship checks (no weight in the score): does the prompt think like a producer and a composer? */
export function musicianship(prompt) {
  const t = String(prompt || "");
  return [
    { id: "chords", label: "Names real chords", ok: chordsInPrompt(t).length >= 2 || /\b(chords?|progression)\b[^.]*\b[A-G](?:#|b)?(?:m|maj|min|dim|sus|7|9|6)/.test(t) },
    { id: "roles", label: "Gives each part a job", ok: /\b(owns the low end|carr(?:y|ies) the chords|(?:sings|plays) the lead|drives? the rhythm|counter-?melod)/i.test(t) },
    { id: "arc", label: "Shapes the energy arc", ok: /\b(opens|builds?|drop|strips? back|swells?|last chorus|final chorus|crescendo|breakdown|fades?)\b/i.test(t) },
    { id: "mix", label: "Places the mix", ok: /\b(mix|upfront|wide|centered|stereo|reverb|close-mic|dry)\b/i.test(t) },
    { id: "tuning", label: "Solfeggio tuning", ok: !!solfeggioFromPrompt(t) },
  ];
}

// ---------- house rules for Claude ----------

export const HOUSE_RULES = [
  "Write for Google Flow Music (Google Labs, running DeepMind's Lyria 4, released December 15, 2026).",
  "Order the prompt the way Google's Lyria guide does: genre and style (with era), then mood, then instrumentation, then tempo and rhythm (BPM, groove, key), then vocal style and language. Arrangement/length and mix notes may follow.",
  "Be specific and descriptive: vivid adjectives, named instruments with tone and playing style, BPM and key. Vague prompts get generic songs.",
  "Lyria has no negative prompts. Never write 'no X', 'without X' or 'avoid X'; describe what to include instead. For no vocals, write 'instrumental'.",
  "Never name artists, bands, producers, or songs. Translate any reference into era, instruments, production, voice and mood. Gear names (TR-808, Rhodes, Juno-60) are fine.",
  "Write only original lyrics. Never reproduce or closely paraphrase existing lyrics.",
  "Lyrics go in a separate block that starts with 'Lyrics:' and uses section tags like [Intro], [Verse 1], [Pre-Chorus], [Chorus], [Bridge], [Outro]. Keep production notes out of the lyrics.",
  "Vocals: describe gender, range, timbre and delivery (e.g. 'warm female alto, breathy, close-mic, conversational phrasing'). Supported vocal languages: English, Spanish, Portuguese, French, German, Hindi, Japanese, Korean.",
  "Songs run up to about 3 minutes. State the length; timestamp lines like '[00:00] ...' can script the arrangement.",
  "Keep the main prompt between 60 and 200 words.",
];
