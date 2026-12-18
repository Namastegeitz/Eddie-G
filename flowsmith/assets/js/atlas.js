// FLOWSMITH Genre Atlas + Lyria 4 remix toolkit (pure: no DOM, no storage).
// A folder for every genre and subgenre (data/genres.json), the Flow prompt each one builds,
// where your saved songs belong, the remix moves Lyria 4 added (December 15, 2026), and the
// "FLOWSMITH Genres" folder tree for the zip download.

import { namesGenre } from "./engine.js";

// Lyria 4's prompt guide: tempo from 50 to 200 BPM; edits work best on a full section or 10+ seconds.
export const BPM_MIN = 50;
export const BPM_MAX = 200;
export const MIN_EDIT_SECONDS = 10;
export const MAX_SECONDS = 300; // Lyria 4 tracks run from 45 seconds to about 5 minutes
export const LENGTH_TEXT = "a full song of about 3 minutes"; // Flow's default length; Lyria 4 runs to about 5 minutes
export const LANGUAGES = ["English", "Spanish", "Portuguese", "French", "German", "Hindi", "Japanese", "Korean"];

const cap = (s) => (s ? s[0].toUpperCase() + s.slice(1) : "");
const clamp = (n, lo, hi) => Math.max(lo, Math.min(hi, n));
const end = (s) => String(s || "").trim().replace(/[.;,\s]+$/, "");
const safe = (s) => String(s || "Untitled").replace(/[\\/:*?"<>|\u0000-\u001f]+/g, " ").replace(/\s+/g, " ").trim().slice(0, 80) || "Untitled";
const two = (n) => String(n).padStart(2, "0");

/** Index the atlas once: genres in order, every subgenre by id (with its genre), pads → subgenre, moves. */
export function indexAtlas(data) {
  const genres = (data?.genres || []).map((g) => ({ ...g, subs: g.subs || [] }));
  const subs = new Map(), byPad = new Map();
  for (const g of genres) for (const s of g.subs) {
    const sub = { ...s, genre: g.id, genreLabel: g.label };
    subs.set(s.id, sub);
    if (s.pad && !byPad.has(s.pad)) byPad.set(s.pad, sub);
  }
  for (const g of genres) g.subs = g.subs.map((s) => subs.get(s.id));
  const moves = new Map((data?.moves || []).map((m) => [m.id, m]));
  return { genres, subs, byPad, moves, updated: data?.updated || "", count: subs.size };
}

/** The one tempo a prompt names: the middle of the style's range, inside Lyria 4's 50-200 BPM. */
export const midBpm = (sub) => clamp(Math.round(((sub.bpm?.[0] || 100) + (sub.bpm?.[1] || 100)) / 2), BPM_MIN, BPM_MAX);

/** A self-contained Flow prompt in Google's order: style, mood, instruments, rhythm + tempo, vocals, mix. */
export function subPrompt(sub) {
  const style = namesGenre(sub.label) ? sub.label : `${sub.label} ${sub.genreLabel || ""}`.trim();
  return [`${style}, ${end(sub.feel)}.`, `${cap(end(sub.sounds))}.`, `${cap(end(sub.groove))}, ${midBpm(sub)} BPM.`, `${cap(end(sub.vocals))}.`, `${cap(end(sub.mix))}, ${LENGTH_TEXT}.`].join(" ");
}

/** Plain notes for a subgenre folder. */
export function subNotes(sub, padLabel = "") {
  return [
    `${sub.label} · ${sub.genreLabel}`,
    `Tempo: ${sub.bpm[0]}-${sub.bpm[1]} BPM (the prompt uses ${midBpm(sub)})`,
    `Feel: ${sub.feel}`, `Sounds: ${sub.sounds}`, `Groove: ${sub.groove}`, `Vocals: ${sub.vocals}`, `Mix: ${sub.mix}`,
    padLabel ? `FLOWSMITH pad: ${padLabel}` : "",
  ].filter(Boolean).join("\n");
}

const lower = (s) => String(s || "").replace(/^([A-Z])(?=[a-z])/, (m) => m.toLowerCase());

/** Fill a move's template; returns the text and what is still missing or off. */
export function remixText(move, fields = {}, idx = null) {
  if (!move) return { text: "", problems: ["Pick a remix move."] };
  const f = { ...fields };
  const target = f.target && idx ? idx.subs.get(f.target) : null;
  if (target) {
    f.target = lower(namesGenre(target.label) ? target.label : `${target.label} (${target.genreLabel})`);
    f.sound = `${cap(end(target.sounds))}, ${end(target.groove)}`;
    f.bpm = String(midBpm(target));
  }
  const problems = [];
  for (const k of move.needs || []) if (!String(f[k] ?? "").trim()) problems.push(`Fill in: ${k}`);
  if (move.id === "section") {
    const a = parseTime(f.start), b = parseTime(f.end);
    if (f.start && a === null) problems.push("Start time looks off: use m:ss, like 1:15.");
    if (f.end && b === null) problems.push("End time looks off: use m:ss, like 1:45.");
    if (a !== null && b !== null) {
      if (b <= a) problems.push("The end comes before the start.");
      else if (b - a < MIN_EDIT_SECONDS) problems.push(`That window is ${b - a} seconds. Lyria 4 edits land best on a whole section or ${MIN_EDIT_SECONDS}+ seconds.`);
      if (b > MAX_SECONDS) problems.push("Lyria 4 songs run to about 5:00.");
    }
  }
  if (move.id === "translate" && f.language && !LANGUAGES.includes(f.language)) problems.push(`Google lists ${LANGUAGES.join(", ")} for vocals.`);
  const text = String(move.template || "").replace(/\{(\w+)\}/g, (m, k) => (String(f[k] ?? "").trim() ? end(f[k]) : m)).replace(/\s+/g, " ").trim();
  if (/\b(no|not|without|avoid|don't|never)\b/i.test(Object.entries(fields).filter(([k]) => k !== "target").map(([, v]) => v).join(" "))) problems.push("Lyria has no negative prompts: say what to play instead of what to leave out.");
  return { text, problems };
}

/** "1:15" or "75" → seconds; null when it isn't a time. */
export function parseTime(t) {
  const s = String(t ?? "").trim();
  let m = s.match(/^(\d{1,2}):([0-5]\d)$/);
  if (m) return Number(m[1]) * 60 + Number(m[2]);
  m = s.match(/^(\d{1,3})$/);
  return m ? Number(m[1]) : null;
}

/** This subgenre's own flip: take a song in this style somewhere new, keeping the melody and the voice. */
export function flipText(sub, idx) {
  const to = idx.subs.get(sub.flip?.to);
  if (!to) return "";
  return `Genre flip into ${lower(to.label)}: keep the melody, the lead vocal and the lyrics, and ${end(sub.flip.how)}.`;
}

/** Flip any song into this subgenre (the genre-flip move with this subgenre as the target). */
export function flipInto(sub, idx) {
  const move = idx.moves.get("genre-flip");
  return move ? remixText(move, { target: sub.id }, idx).text : "";
}

/** The cover move: keep the vocal take, rebuild the band in this subgenre. */
export function coverInto(sub, idx) {
  const move = idx.moves.get("cover");
  return move ? remixText(move, { target: sub.id }, idx).text : "";
}

/** Everything in a subgenre's remix.txt. */
export function remixSheet(sub, idx) {
  const to = idx.subs.get(sub.flip?.to);
  return [
    `Remix with Lyria 4 (Flow Music, from December 15, 2026)`,
    ``, `Flip any song into ${sub.label} (the melody, voice and words stay):`, flipInto(sub, idx),
    ``, `Cover with the same vocals:`, coverInto(sub, idx),
    to ? `\nTake a ${sub.label} song somewhere new (${to.label}):\n${flipText(sub, idx)}` : "",
    ``, `Rework one part: name the section or a window of ${MIN_EDIT_SECONDS}+ seconds, for example`,
    `From 1:15 to 1:45 (the bridge), strip back to the bass and one lead instrument, then build back in. Keep the rest of the song exactly as it is.`,
  ].join("\n").replace(/\n{3,}/g, "\n\n").trim();
}

/** Search across every subgenre (label, genre, feel, sounds). */
export function searchAtlas(idx, q) {
  const words = String(q || "").toLowerCase().split(/\s+/).filter(Boolean);
  if (!words.length) return [];
  return [...idx.subs.values()].filter((s) => { const t = [s.label, s.genreLabel, s.feel, s.sounds, s.groove, s.vocals].join(" ").toLowerCase(); return words.every((w) => t.includes(w)); });
}

/**
 * File saved songs into subgenre folders. A song goes where its genre pad points; otherwise where the
 * first sentence of its prompt names a subgenre (the longest name wins). Returns Map(subId → songs).
 */
export function fileSongs(songs, idx, catalog) {
  const labelToPad = new Map();
  for (const c of catalog?.chips || []) if (c.cat === "genre") labelToPad.set(c.label.toLowerCase(), c.id);
  const names = [...idx.subs.values()].map((s) => ({ s, re: new RegExp(`(^|[^a-z0-9])${s.label.toLowerCase().replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}($|[^a-z0-9])`) })).sort((a, b) => b.s.label.length - a.s.label.length);
  const out = new Map();
  const add = (id, song) => { if (!out.has(id)) out.set(id, []); out.get(id).push(song); };
  for (const song of songs || []) {
    const fromPad = (song.tags || []).map((t) => idx.byPad.get(labelToPad.get(String(t).toLowerCase()))).find(Boolean);
    if (fromPad) { add(fromPad.id, song); continue; }
    const head = String(song.preview || "").split(/(?<=[.!?])\s/)[0].toLowerCase();
    const hit = head && names.find((n) => n.re.test(head));
    if (hit) add(hit.s.id, song);
  }
  return out;
}

/** Songs filed under a whole genre. */
export const genreSongs = (g, filed) => g.subs.flatMap((s) => filed.get(s.id) || []);

/**
 * The "FLOWSMITH Genres" folder tree: NN - Genre/NN - Subgenre/prompt.txt, remix.txt, notes.txt,
 * plus "My songs/<title>.txt" for every filed song whose text is given (songText: id → text).
 */
export function atlasFiles(idx, { filed = new Map(), songText = new Map(), padLabel = () => "" } = {}) {
  const root = "FLOWSMITH Genres";
  const files = [{ name: `${root}/README.txt`, text: [
    `FLOWSMITH Genres: ${idx.genres.length} genres, ${idx.count} subgenres.`,
    `Each subgenre folder holds prompt.txt (paste into Flow Music), remix.txt (Lyria 4 flips, covers and section edits)`,
    `and notes.txt (tempo range, sounds, groove, vocals, mix). "My songs" lists your saved songs that belong there.`,
    `No artist names and no negative prompts: Lyria follows what you ask for.`,
  ].join("\n") }];
  idx.genres.forEach((g, gi) => {
    const gdir = `${root}/${two(gi + 1)} - ${safe(g.label)}`;
    files.push({ name: `${gdir}/about.txt`, text: `${g.label}\n${g.about}\n\nSubgenres:\n${g.subs.map((s, i) => `${two(i + 1)} ${s.label} (${s.bpm[0]}-${s.bpm[1]} BPM)`).join("\n")}` });
    g.subs.forEach((s, si) => {
      const dir = `${gdir}/${two(si + 1)} - ${safe(s.label)}`;
      files.push({ name: `${dir}/prompt.txt`, text: subPrompt(s) });
      files.push({ name: `${dir}/remix.txt`, text: remixSheet(s, idx) });
      files.push({ name: `${dir}/notes.txt`, text: subNotes(s, padLabel(s.pad)) });
      const used = new Set();
      for (const song of filed.get(s.id) || []) {
        const text = songText.get(song.id);
        if (!text) continue;
        let n = safe(song.title); let k = 2; while (used.has(n.toLowerCase())) n = `${safe(song.title)} (${k++})`; used.add(n.toLowerCase());
        files.push({ name: `${dir}/My songs/${n}.txt`, text });
      }
    });
  });
  return files.map((f) => ({ name: f.name, text: f.text.trim() + "\n" }));
}

/** Remix a whole album into one subgenre: one genre-flip per song, in track order. */
export function albumRemix(songs, sub, idx) {
  const line = flipInto(sub, idx);
  return (songs || []).map((s, i) => ({ n: i + 1, title: s.title, text: line }));
}

export const albumRemixText = (album, rows, sub) => [`Remix “${album}” into ${sub.label} with Lyria 4`, `Open each song in Flow Music and use this as its edit prompt.`, "", ...rows.map((r) => `${two(r.n)} ${r.title}\n${r.text}\n`)].join("\n").trim() + "\n";
