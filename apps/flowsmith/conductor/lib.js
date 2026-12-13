// Resonara Conductor: pure helpers (no DOM, no chrome.*), shared by the background worker and the tests.
// FLOWSMITH has its own copy of safeSegment/songFolder in assets/js/conductor.js; a test keeps them identical.

export const VERSION = "0.1.0";
export const ROOT = "Flow Music Albums";
export const JOB_KIND = "resonara.conductor.job";
export const MAX_SONGS = 20;
export const MAX_PROMPT = 4000;
export const MAX_TAKES = 4;
export const MAX_FILE_TEXT = 200000;
export const DEFAULT_SETTINGS = { realClicks: false, paceSec: 8, maxWaitMin: 8, dailyCap: 40, takes: 2 };

const RESERVED = /^(con|prn|aux|nul|com[0-9]|lpt[0-9])$/i;

/** One Windows-safe folder or file name part (no slashes, no reserved names, no trailing dots). */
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

export const pad2 = (n) => String(n).padStart(2, "0");
export const songFolder = (no, title) => `${pad2(no)} - ${safeSegment(title, 50)}`;
export const takeFile = (k, flowTitle, ext = "mp3") => `take ${k} - ${safeSegment(flowTitle || "Flow song", 40)}.${safeExt(ext)}`;
export const safeExt = (ext) => (/^[a-z0-9]{1,5}$/i.test(String(ext || "")) ? String(ext).toLowerCase() : "mp3");
export const extOf = (name) => { const m = /\.([a-z0-9]{1,5})$/i.exec(String(name || "")); return m ? m[1].toLowerCase() : ""; };

/**
 * Check and normalise a job from FLOWSMITH (or pasted into the popup). Paths are always rebuilt here from
 * titles, never taken from the job, so a job can only ever write inside Downloads/Flow Music Albums/.
 */
export function validateJob(job, settings = DEFAULT_SETTINGS) {
  const errors = [];
  if (!job || typeof job !== "object") return { ok: false, errors: ["That isn't a Conductor job."] };
  if (job.kind !== JOB_KIND) errors.push("That isn't a Conductor job (copy it again from FLOWSMITH's Agents tab).");
  const songs = Array.isArray(job.songs) ? job.songs : [];
  if (!songs.length) errors.push("The job has no songs.");
  if (songs.length > MAX_SONGS) errors.push(`At most ${MAX_SONGS} songs per run.`);
  const albumTitle = String(job.album?.title || "").trim() || "Untitled album";
  const out = {
    kind: JOB_KIND, v: 1, jobId: String(job.jobId || `job-${Date.now()}`).replace(/[^\w.-]/g, "").slice(0, 60) || `job-${Date.now()}`,
    createdAt: String(job.createdAt || new Date().toISOString()).slice(0, 40),
    album: { title: albumTitle.slice(0, 120), folder: safeSegment(job.album?.folder || albumTitle, 50), concept: String(job.album?.concept || "").slice(0, 2000) },
    takes: Math.max(1, Math.min(MAX_TAKES, Math.round(Number(job.takes) || settings.takes || 2))),
    albumText: typeof job.albumText === "string" ? job.albumText.slice(0, MAX_FILE_TEXT) : "",
    songs: [],
  };
  const used = new Set();
  songs.slice(0, MAX_SONGS).forEach((s, i) => {
    const prompt = String(s?.prompt ?? "").replace(/\r\n?/g, "\n").trim();
    const title = String(s?.title || `Song ${i + 1}`).trim().slice(0, 120);
    if (!prompt) errors.push(`Song ${i + 1} has no prompt.`);
    if (prompt.length > MAX_PROMPT) errors.push(`Song ${i + 1}'s prompt is longer than ${MAX_PROMPT} characters.`);
    let folder = songFolder(i + 1, title);
    while (used.has(folder.toLowerCase())) folder = `${folder} (2)`;
    used.add(folder.toLowerCase());
    const files = {};
    for (const [name, text] of Object.entries(s?.files || {})) {
      if (["lyrics.txt", "brief.json"].includes(name) && typeof text === "string" && text.length <= MAX_FILE_TEXT) files[name] = text;
    }
    out.songs.push({ no: i + 1, title, folder, prompt, files });
  });
  return { ok: !errors.length, errors, job: out };
}

/** Text Flow Music shows when something blocks the run. Kinds: credits (pause), captcha (wait for the user), error (skip the song). */
export function classifyBlocker(text) {
  const t = String(text || "").replace(/\s+/g, " ").trim();
  if (!t) return null;
  if (/out of credits|not enough credits|no credits (left|remaining)|insufficient credits|run out of|credit limit|daily limit|limit reached|reached your limit|quota|upgrade (to|your plan) (to )?(keep|continue|create|generate|get more)/i.test(t)) return { kind: "credits", text: t.slice(0, 200) };
  if (/captcha|verify (that )?you.?re (a )?human|unusual traffic|are you a robot/i.test(t)) return { kind: "captcha", text: t.slice(0, 200) };
  if (/something went wrong|couldn.?t (generate|create|make)|unable to (generate|create|make)|failed to (generate|create)|generation failed|violat|against (our|the) (policy|policies|guidelines)|not allowed|try a different prompt/i.test(t)) return { kind: "error", text: t.slice(0, 200) };
  return null;
}

/** Is this browser download one of Flow's audio files (and not something else the person is downloading)? */
export function isFlowAudio(item, flowHosts = ["www.flowmusic.app", "flowmusic.app"]) {
  const name = String(item?.filename || "");
  const fromFlow = [item?.url, item?.referrer, item?.finalUrl].some((u) => { try { return flowHosts.includes(new URL(String(u).replace(/^blob:/, "")).hostname); } catch { return false; } });
  const audio = /^audio\//i.test(item?.mime || "") || /\.(mp3|wav|m4a|aac|flac|ogg)$/i.test(name);
  return audio || (fromFlow && !/\.(zip|png|jpe?g|webp|mp4|webm|gif)$/i.test(name));
}

/** Song id from a Flow song address like /song/cbe4002b-5a27-4a2b-b4a2-1dc1edb49d8f */
export function songIdFromUrl(url) {
  const m = /\/song\/([0-9a-z][0-9a-z-]{7,})/i.exec(String(url || ""));
  return m ? m[1] : null;
}

/** The new takes for this prompt: ids seen now that weren't there before it was sent, in page order. */
export function newTakes(before, now, takes = 2) {
  const seen = new Set(before || []);
  const out = [];
  for (const s of now || []) if (s?.id && !seen.has(s.id) && !out.some((x) => x.id === s.id)) out.push(s);
  return out.slice(0, takes);
}

export const today = (d = new Date()) => d.toISOString().slice(0, 10);

/** Hash-chained receipt line (Eddie Agent Kernel step 3b). */
export async function receipt(prevHash, entry) {
  const body = { ts: new Date().toISOString(), ...entry, prev: prevHash || "" };
  const data = new TextEncoder().encode(JSON.stringify(body));
  const buf = await crypto.subtle.digest("SHA-256", data);
  const hash = [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
  return { ...body, hash };
}

/** Check a receipts list: every line points at the one before and its hash matches its content. */
export async function verifyReceipts(lines) {
  let prev = "";
  for (const r of lines) {
    const { hash, ...body } = r;
    if (body.prev !== prev) return false;
    const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(JSON.stringify(body)));
    const h = [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
    if (h !== hash) return false;
    prev = hash;
  }
  return true;
}

/** What the person sees for each song state. */
export const SONG_STATUS = {
  queued: "waiting its turn", pasting: "pasting the prompt into Flow", generating: "Flow is making both takes",
  downloading: "downloading the MP3s", filed: "filed", failed: "didn't work", skipped: "skipped",
};

/** Small, UI-ready copy of a run. */
export function publicState(run, settings = DEFAULT_SETTINGS) {
  if (!run) return { status: "idle", version: VERSION, settings };
  return {
    version: VERSION, settings, jobId: run.job.jobId, status: run.status, need: run.need || null, message: run.message || "",
    album: { title: run.job.album.title, path: `${ROOT}/${run.job.album.folder}` }, i: run.i, total: run.job.songs.length, takes: run.job.takes,
    songs: run.songs.map((s) => ({ no: s.no, title: s.title, folder: s.folder, status: s.status, note: s.note || "", error: s.error || "",
      takes: (s.takes || []).map((t) => ({ k: t.k, id: t.id, url: t.url, title: t.title || "", file: t.file || "", ok: !!t.ok, error: t.error || "" })) })),
    startedAt: run.startedAt, updatedAt: run.updatedAt, endedAt: run.endedAt || null,
  };
}
