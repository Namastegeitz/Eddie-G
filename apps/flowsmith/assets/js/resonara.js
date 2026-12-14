// FLOWSMITH <-> Resonara Studio bridge (prompts/claude/resonara-studio.md).
// - toSongBrief: a FLOWSMITH song as Resonara's Song Brief JSON contract (section 4 of its build prompt).
// - libraryZip: songs/albums in Resonara's library layout, one folder per song with prompt.txt + brief.json.
// - flowPromptsZip / readPromptFiles: Eddie's "FLOW MUSIC prompts" folder format (numbered subfolders,
//   one .txt per prompt), exported from saved songs and imported as Library presets. Import only reads.
import { LENGTHS, blendMode, planJourney, genreOrder, vocalIntent, mmss, songBlueprint } from "./engine.js";
import { solfeggioFromPrompt, chordLine, chordsInPrompt, solfeggio as solfeggioInfo } from "./theory.js";
import { unzip, zipStore, isZip } from "./stems.js";

const LANG = { English: "en", Spanish: "es", Portuguese: "pt", French: "fr", German: "de", Hindi: "hi", Japanese: "ja", Korean: "ko" };
const SECTION_PLANS = {
  clip: [["Intro", 2], ["Hook", 8], ["Outro", 2]],
  "1m": [["Intro", 4], ["Verse 1", 8], ["Chorus", 8], ["Outro", 4]],
  "2m": [["Intro", 4], ["Verse 1", 8], ["Chorus", 8], ["Verse 2", 8], ["Chorus", 8], ["Outro", 4]],
  full: [["Intro", 8], ["Verse 1", 16], ["Pre-Chorus", 4], ["Chorus", 8], ["Verse 2", 16], ["Pre-Chorus", 4], ["Chorus", 8], ["Bridge", 8], ["Final Chorus", 8], ["Outro", 8]],
};
const DIRECTIONS = { Intro: "sparse intro; the main motif enters", Hook: "the hook at full energy", Verse: "groove settles, room for the vocal", "Pre-Chorus": "lift and build tension", Chorus: "full energy and the hook", "Final Chorus": "biggest chorus, everything in", Bridge: "new chords and a change of texture", Outro: "elements drop away to a clean ending" };
const mss = (s) => mmss(s).replace(/^0/, ""); // Resonara writes 0:12, not 00:12

/** Lyrics block ("Lyrics:\n[Verse 1]\n...") -> {"Verse 1": "line\nline", ...} */
export function lyricsBySection(lyrics) {
  const out = {};
  let cur = null;
  for (const line of String(lyrics || "").replace(/^lyrics:\s*/i, "").split(/\r?\n/)) {
    const m = line.match(/^\s*\[([^\]]+)\]\s*$/);
    if (m) { cur = m[1].trim(); out[cur] = out[cur] ? out[cur] + "\n" : ""; continue; }
    if (cur === null) { cur = "Verse 1"; out[cur] = ""; }
    out[cur] = (out[cur] ? out[cur] + "\n" : "") + line;
  }
  for (const k of Object.keys(out)) { out[k] = out[k].trim(); if (!out[k]) delete out[k]; }
  return out;
}

/** A FLOWSMITH song version as a Resonara Song Brief (exact contract fields; FLOWSMITH extras under x_flowsmith). */
export function toSongBrief({ title, prompt, lyrics = "", state, parentId = null, songId = null }, catalog, blend = null) {
  const st = state || {};
  const chips = (st.chips || []).map((id) => catalog.byId.get(id)).filter(Boolean);
  const of = (...cats) => chips.filter((c) => cats.includes(c.cat));
  const genres = genreOrder(st, catalog).map((id) => catalog.byId.get(id)).filter(Boolean);
  const len = LENGTHS.find((l) => l.id === st.length) || LENGTHS[2];
  let bp = null;
  try { bp = songBlueprint(st, catalog); } catch { bp = null; }
  // the tempo as sent: yours, else the one in the prompt ("around 80 BPM"), else the style's typical tempo
  const promptBpm = +((/\b(\d{2,3})\s*BPM\b/i.exec(prompt || "") || [])[1] || 0);
  const bpm = st.bpm || (promptBpm >= 40 && promptBpm <= 220 ? promptBpm : 0) || bp?.tempo || (genres[0]?.bpm ? Math.round((genres[0].bpm[0] + genres[0].bpm[1]) / 2) : 100);
  const voc = vocalIntent(st);
  const vocChips = of("vocals").filter((c) => c.id !== "vo-instrumental" && !c.id.startsWith("vo-lang-"));
  const mode = voc === "instrumental" ? "instrumental" : chips.some((c) => c.id === "vo-duet") ? "duet" : chips.some((c) => /choir|gang/.test(c.id)) ? "choir" : "lead";
  const timeSig = of("groove").some((c) => /12-?8|shuffle/.test(c.id + c.label)) ? "12/8" : of("groove").some((c) => /6-?8/.test(c.id + c.label)) ? "6/8" : of("groove").some((c) => /waltz|3-?4/.test(c.id + c.label)) ? "3/4" : "4/4";
  // structure: journey sections when genres take turns, else a standard form timed at the song's tempo
  let structure;
  if (blendMode(st, catalog) === "journey") {
    structure = [];
    for (const L of planJourney(st, catalog, blend)) {
      const sectEnd = L.transition ? L.transition.start : L.end;
      structure.push({ section: L.label, start: mss(L.start), end: mss(sectEnd), direction: `${L.label} at ${L.bpm} BPM: ${L.chip.prompt.replace(/\.$/, "")}`, lyrics: null });
      if (L.transition) structure.push({ section: "Transition", start: mss(L.transition.start), end: mss(L.transition.end), direction: L.transition.text, lyrics: null });
    }
  } else {
    const plan = SECTION_PLANS[st.length] || SECTION_PLANS["2m"];
    const barSec = 240 / bpm;
    const total = plan.reduce((s, [, b]) => s + b, 0) * barSec;
    const k = total > len.seconds * 1.25 ? len.seconds / total : 1;
    let t = 0;
    structure = plan.map(([name, bars]) => { const s = { section: name, start: mss(t), end: mss(t + bars * barSec * k), direction: DIRECTIONS[name.replace(/ \d+$/, "")] || "", lyrics: null }; t += bars * barSec * k; return s; });
  }
  const sung = voc === "instrumental" ? {} : lyricsBySection(lyrics);
  for (const [name, text] of Object.entries(sung)) {
    const hit = structure.find((s) => s.section.toLowerCase() === name.toLowerCase() && s.lyrics === null) || structure.find((s) => s.section.toLowerCase().replace(/ \d+$/, "") === name.toLowerCase().replace(/ \d+$/, "") && s.lyrics === null);
    if (hit) hit.lyrics = text; else structure.push({ section: name, start: null, end: null, direction: "", lyrics: text });
  }
  // Maestro: the key, chords and solfeggio tuning the prompt asked for (read from the prompt first, so a
  // prompt Claude rewrote is described as it was sent), else the theory engine's plan for this state.
  const sol = solfeggioFromPrompt(prompt) || (bp?.sol && /solfeggio/i.test(prompt || "") ? { hz: bp.sol.hz, aRef: Math.round(bp.sol.aRef * 100) / 100, note: bp.sol.note, degree: bp.sol.degree, tone: bp.sol.drone } : null);
  const chordsSent = chordsInPrompt(prompt).map((c) => c.name);
  const keyOut = st.key || ((prompt || "").match(/\bin ([A-G](?:#|b)? (?:major|minor))\b/) || [])[1] || (bp && st.depth !== "basic" ? bp.key : "");
  return {
    title: title || "",
    genre: genres[0]?.label || "",
    subgenre: genres[1]?.label || of("era")[0]?.label || "",
    mood: of("mood", "energy").map((c) => c.label),
    era: of("era")[0]?.label || "",
    bpm, key: keyOut, time_signature: timeSig, duration_s: len.seconds,
    language: LANG[st.language] || "en",
    vocals: { mode, description: voc === "instrumental" ? "Instrumental only" : vocChips.map((c) => c.prompt.replace(/\.$/, "")).join("; ") },
    instrumentation: of("drums", "bass", "synths", "keys", "guitars", "orchestral", "world", "tuning").map((c) => c.label),
    production: of("production").map((c) => c.prompt.replace(/\.$/, "")).join("; "),
    mix_notes: bp && st.depth !== "basic" && !of("production").length ? bp.mix : "",
    structure,
    avoid: [], images: [], reference_audio: null,
    parent_song_id: parentId || null, taste_hints: [], engine: "auto",
    x_flowsmith: {
      prompt: prompt || "", song_id: songId || null, chips: st.chips || [], mode: blendMode(st, catalog), exported_at: new Date().toISOString(),
      solfeggio: sol ? { ...sol, name: solfeggioInfo(sol.hz)?.name || "", a4_hz: sol.aRef } : null,
      harmony: chordsSent.length ? { chords: chordLine(chordsSent.map((n) => ({ name: n }))).names, progression: bp && chordLine(bp.progression.chords).names.join(" ") === chordLine(chordsSent.map((n) => ({ name: n }))).names.join(" ") ? bp.progression.name : "" } : null,
    },
  };
}

const safe = (s) => String(s || "Untitled").replace(/[\\/:*?"<>|\u0000-\u001f]+/g, " ").replace(/\s+/g, " ").trim().slice(0, 80) || "Untitled";
const enc = (s) => new TextEncoder().encode(s);

/** Songs in Resonara's library layout: "<Title>/prompt.txt", "brief.json", "lyrics.txt". */
export function libraryZip(items, root = "") {
  const files = [];
  const used = new Set();
  for (const it of items) {
    let name = safe(it.folder || it.brief.title);
    let k = 2; while (used.has(name.toLowerCase())) name = `${safe(it.folder || it.brief.title)} (${k++})`;
    used.add(name.toLowerCase());
    const dir = (root ? safe(root) + "/" : "") + name + "/";
    files.push({ name: dir + "prompt.txt", data: enc(it.prompt.trim() + "\n") });
    files.push({ name: dir + "brief.json", data: enc(JSON.stringify(it.brief, null, 2)) });
    if (it.lyrics) files.push({ name: dir + "lyrics.txt", data: enc(it.lyrics.trim() + "\n") });
  }
  return zipStore(files);
}

/** Saved songs as a "FLOW MUSIC prompts" folder: numbered subfolder per genre, one .txt per prompt. */
export function flowPromptsZip(songs) {
  const groups = new Map();
  for (const s of songs) { const g = s.group || "Other"; if (!groups.has(g)) groups.set(g, []); groups.get(g).push(s); }
  const files = [];
  [...groups.keys()].sort((a, b) => a.localeCompare(b)).forEach((g, i) => {
    const dir = `FLOW MUSIC prompts/${String(i + 1).padStart(2, "0")} ${safe(g)}/`;
    const used = new Set();
    for (const s of groups.get(g).sort((a, b) => a.title.localeCompare(b.title))) {
      let n = safe(s.title); let k = 2; while (used.has(n.toLowerCase())) n = `${safe(s.title)} (${k++})`; used.add(n.toLowerCase());
      files.push({ name: `${dir}${n}.txt`, data: enc(s.text.trim() + "\n") });
    }
  });
  return zipStore(files);
}

/**
 * Read a "FLOW MUSIC prompts" folder picked as a folder (files carry webkitRelativePath), as .txt files,
 * or as a .zip. Returns [{group, title, text}]; the group is the first numbered subfolder ("03 Boom bap").
 */
export async function readPromptFiles(files) {
  const entries = [];
  for (const f of files) {
    const bytes = new Uint8Array(await f.arrayBuffer());
    if (/\.zip$/i.test(f.name) || isZip(bytes)) for (const e of await unzip(bytes)) entries.push({ path: e.name, bytes: e.data });
    else entries.push({ path: f.webkitRelativePath || f.name, bytes });
  }
  const out = [];
  for (const e of entries) {
    if (!/\.txt$/i.test(e.path)) continue;
    const parts = e.path.split(/[\\/]/).filter(Boolean);
    const file = parts.pop();
    // skip the top folder ("FLOW MUSIC prompts"); the next folder down is the group
    const dirs = parts.length > 1 ? parts.slice(1) : parts;
    const group = (dirs[0] || "Imported").trim();
    const text = new TextDecoder("utf-8").decode(e.bytes).replace(/^﻿/, "").replace(/\r\n?/g, "\n").trim();
    if (!text) continue;
    out.push({ group, title: file.replace(/\.txt$/i, "").trim(), text });
  }
  return out.sort((a, b) => a.group.localeCompare(b.group, undefined, { numeric: true }) || a.title.localeCompare(b.title, undefined, { numeric: true }));
}
