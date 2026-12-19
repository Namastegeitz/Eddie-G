// FLOWSMITH side of the agent crew that makes whole albums in Flow Music.
// Producer, Songwriter and Critic run here; Operator and Librarian run in the Resonara Conductor browser
// extension (apps/flowsmith/conductor/), which pastes each prompt into flowmusic.app and files the MP3s.
// Pure logic only (no DOM), so Node tests can run it.
import { albumAsText, critique, planAlbum } from "./engine.js";

export const ROOT = "Flow Music Albums";
export const JOB_KIND = "resonara.conductor.job";
export const CONDUCTOR_ZIP = "conductor.zip";
export const TAKES = 2;

// Keep identical to conductor/lib.js (tests/conductor.test.mjs checks they match).
const RESERVED = /^(con|prn|aux|nul|com[0-9]|lpt[0-9])$/i;
export function safeSegment(s, max = 50) {
  let t = String(s ?? "").normalize("NFC")
    .replace(/[\u0000-\u001f\u007f<>:"/\\|?*]+/g, " ")
    .replace(/[​-‏‪-‮⁦-⁩﻿]/g, "")
    .replace(/\s+/g, " ").trim()
    .replace(/^[.\s]+/, "");
  if (t.length > max) t = t.slice(0, max);
  t = t.replace(/[.\s]+$/, "");
  if (!t) t = "Untitled";
  if (RESERVED.test(t.split(".")[0])) t = `_${t}`;
  return t;
}
export const songFolder = (no, title) => `${String(no).padStart(2, "0")} - ${safeSegment(title, 50)}`;

/** The five agents, in hand-off order. */
export const CREW = [
  { id: "producer", name: "Producer", icon: "🎚", job: "Plans the album from your words: song order, each song's role, key, tempo, featured sound and the recurring motif." },
  { id: "songwriter", name: "Songwriter", icon: "✍", job: "Writes one self-contained Flow Music prompt per song (Claude when it's connected, otherwise the built-in writer)." },
  { id: "critic", name: "Critic", icon: "🔎", job: "Checks every prompt against the rubric and the album checks, and swaps a weak prompt for a stronger version." },
  { id: "operator", name: "Operator", icon: "🎛", job: "Pastes each prompt into Flow Music's “Let's create…” box, one song at a time, and waits for both takes." },
  { id: "librarian", name: "Librarian", icon: "🗂", job: "Downloads both takes as MP3 and files them with the prompt in Downloads › Flow Music Albums › your album." },
];

const COUNT_RE = /\b(\d{1,2})\s*-?\s*(songs?|tracks?|tunes|cuts)\b/i;
/** "6 songs", "12-track", "10 tracks" → the number (1-20); otherwise null. */
export function parseCount(text) {
  const m = COUNT_RE.exec(String(text || ""));
  if (!m) return null;
  const n = parseInt(m[1], 10);
  return n >= 1 && n <= 20 ? n : null;
}
/** The words without the song count, so "6 songs" never ends up inside a prompt. */
export const stripCount = (text) => String(text || "").replace(COUNT_RE, " ").replace(/\s+,/g, ",").replace(/,(\s*,)+/g, ",").replace(/\s{2,}/g, " ").replace(/^[\s,;.]+|[\s,;]+$/g, "");

/**
 * Critic agent (deterministic, free): grade every prompt; when a Claude-written prompt scores under the bar
 * and the built-in writer's version of the same track scores higher, use that one instead.
 */
export function criticPass(album, catalog, { state = null, blend = null, bar = 75 } = {}) {
  const plan = album.source === "claude" && state ? planAlbum(state, catalog, blend, album.tracks.length, { title: album.title }) : null;
  const fixed = [], weak = [];
  const tracks = album.tracks.map((t) => {
    const score = critique(t.prompt, "", t.state || null, t.state ? catalog : null).score;
    if (score >= bar) return { ...t, score };
    const alt = plan?.tracks[t.n - 1];
    const altScore = alt ? critique(alt.prompt, "", alt.state, catalog).score : -1;
    if (alt && altScore > score) { fixed.push(t.n); return { ...t, prompt: alt.prompt, state: alt.state, score: altScore, fixedBy: "critic" }; }
    weak.push(t.n);
    return { ...t, score };
  });
  const scores = tracks.map((t) => t.score);
  return { tracks, fixed, weak, bar, average: scores.length ? Math.round(scores.reduce((a, b) => a + b, 0) / scores.length) : 0, low: scores.length ? Math.min(...scores) : 0 };
}

/** Pick an album folder name that isn't used by an earlier run. */
export function freshFolder(title, usedFolders = []) {
  const base = safeSegment(title || "Untitled album", 50);
  const used = new Set(usedFolders.map((f) => String(f).toLowerCase()));
  if (!used.has(base.toLowerCase())) return base;
  for (let i = 2; i < 100; i++) { const f = safeSegment(`${base.slice(0, 44)} (${i})`, 50); if (!used.has(f.toLowerCase())) return f; }
  return `${base.slice(0, 40)} ${Date.now() % 100000}`;
}

/** The job the Conductor runs. Only text goes in: titles, prompts and brief.json files. */
export function buildJob(album, { brief = () => null, usedFolders = [], takes = TAKES, now = new Date(), rand = Math.random, confirmEach = false, project = "" } = {}) {
  const title = String(album.title || "").trim() || "Untitled album";
  return {
    kind: JOB_KIND, v: 1,
    jobId: `job-${now.getTime().toString(36)}-${Math.floor(rand() * 1e6).toString(36)}`,
    createdAt: now.toISOString(),
    // a fixed folder (an album made over several runs, one song at a time) is reused; otherwise a fresh one
    album: { title, folder: album.folder ? safeSegment(album.folder, 50) : freshFolder(title, usedFolders), concept: String(album.concept || ""), ...(Number.isInteger(album.no) ? { no: album.no } : {}) },
    takes,
    ...(confirmEach ? { confirmEach: true } : {}),
    ...(project ? { project: String(project) } : {}),
    albumText: albumAsText(album),
    songs: album.tracks.map((t) => {
      const b = brief(t);
      return { ...(Number.isInteger(t.no) ? { no: t.no } : {}), title: String(t.title || `Song ${t.n}`), prompt: String(t.prompt || "").replace(/\r\n?/g, "\n").replace(/[ \t]+$/gm, "").trim(), files: b ? { "brief.json": `${JSON.stringify(b, null, 2)}\n` } : {} };
    }),
  };
}

/** Where the files land, for showing the person. */
export const albumPath = (job) => `Downloads › ${ROOT} › ${job.album.folder}`;

/** Status lights for the five agents, computed from the plan and the Conductor's live state (never set by hand). */
export function crewLights({ phase = "idle", album = null, critic = null, run = null } = {}) {
  const L = { producer: "idle", songwriter: "idle", critic: "idle", operator: "idle", librarian: "idle" };
  if (phase === "planning") L.producer = "work";
  if (phase === "writing") { L.producer = "done"; L.songwriter = "work"; }
  if (phase === "checking") { L.producer = L.songwriter = "done"; L.critic = "work"; }
  if (album?.tracks?.length && !["planning", "writing", "checking"].includes(phase)) { L.producer = L.songwriter = "done"; L.critic = critic ? (critic.weak.length ? "warn" : "done") : "idle"; }
  if (run && run.status !== "idle") {
    const cur = run.songs?.[run.i];
    const ph = cur?.status;
    const anyFiled = run.songs?.some((s) => s.status === "filed");
    if (run.status === "running") {
      L.operator = run.need ? "you" : ["pasting", "generating"].includes(ph) ? "work" : "done";
      L.librarian = ph === "downloading" ? "work" : anyFiled ? "done" : "idle";
      if (run.need && ph === "downloading") { L.librarian = "you"; L.operator = "done"; }
    } else if (run.status === "paused") { L.operator = "warn"; L.librarian = anyFiled ? "done" : "idle"; }
    else if (run.status === "done") { L.operator = "done"; L.librarian = run.songs.every((s) => s.status === "filed") ? "done" : "warn"; }
    else if (run.status === "stopped") { L.operator = "idle"; L.librarian = anyFiled ? "done" : "idle"; }
  }
  return L;
}

/** One line per agent for the crew strip. */
export function crewNotes({ phase = "idle", album = null, critic = null, run = null, songwriter = "" } = {}) {
  const n = album?.tracks?.length || 0;
  const cur = run?.songs?.[run.i];
  const filed = run?.songs?.filter((s) => s.status === "filed").length || 0;
  return {
    producer: phase === "planning" ? "planning…" : n ? `${n}-song plan` : "waiting for your words",
    songwriter: phase === "writing" ? "writing the prompts…" : n ? `${n} prompts${songwriter ? ` · ${songwriter}` : ""}` : "",
    critic: phase === "checking" ? "checking…" : critic ? (critic.weak.length ? `songs ${critic.weak.join(", ")} could be stronger` : `all ${n} pass${critic.fixed.length ? ` · fixed ${critic.fixed.join(", ")}` : ""}`) : "",
    operator: !run || run.status === "idle" ? "" : run.need ? "needs you in the Flow window" : run.status === "running" && cur ? `song ${run.i + 1} of ${run.total}: ${cur.note || cur.status}` : run.status === "paused" ? "paused" : run.status === "done" ? "all prompts sent" : run.status === "stopped" ? "stopped" : "",
    librarian: !run || run.status === "idle" ? "" : `${filed} of ${run.total} songs filed`,
  };
}
