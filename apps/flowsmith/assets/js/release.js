// Release production (pure): the itinerary from data/release-plan.json with deadlines worked out from the store
// release date, "is this album complete?", and the Release kit Ed copies into the upload forms. FLOWSMITH never
// signs up, logs in, uploads, publishes or pays: every step that touches an account is Ed's (gate: true).
import { xmasTracks, laneStatus } from "./christmas.js";
import { songFolder } from "./conductor.js";

export const ROUTES = [
  { id: "A", label: "A: free channels only (YouTube, SoundCloud, Internet Archive), $0" },
  { id: "B", label: "B: A plus the stores through RouteNote Free, $0 (they keep 15%)" },
  { id: "C", label: "C: A plus the stores through DistroKid, $24.99 a year or more" },
];

/** The rules every agent follows for release work (Claude Code skill, daily report, Release clerk). */
export const RELEASE_PLAYBOOK = `Release rules (FLOWSMITH):
- Never sign up, log in, upload, publish, pay, accept terms or enter payout/tax details: those are Ed's clicks. Prepare, check and remind.
- Be honest about AI: the music and vocals are made with Google Flow Music; lyrics are written with AI assistance under Ed's direction. Tick every AI disclosure a form offers. Never present the songs as entirely human-made, never invent a human persona.
- Closed to fully AI-made music (Dec 2026): Bandcamp, CD Baby, TuneCore, TIDAL (rejects from 9 Dec 2026). Open: Spotify, Apple Music/iTunes, Amazon, YouTube/YouTube Music, Deezer (labels and demonetises), SoundCloud, Internet Archive, through RouteNote Free or DistroKid.
- Before any store release, Ed must have confirmed that Flow Music's terms allow distributing the songs; until then, free channels only.
- Stores: upload 3-4 weeks before the release date; pitch Spotify at least 7 days before, Apple about 10 days before.
- Audio: WAV 16-bit 44.1 kHz preferred; cover 3000x3000 JPG RGB, artist name and album title only.
- One album at a time; never duplicate uploads (spam rules). Solfeggio descriptions make no health claims.`;

export function loadReleasePlan(json) {
  const R = JSON.parse(JSON.stringify(json));
  R.stepById = new Map(R.steps.map((s) => [s.id, s]));
  R.phaseById = new Map(R.phases.map((p) => [p.id, p]));
  return R;
}

const DAY = 86400000;
const iso = (d) => new Date(d).toISOString().slice(0, 10);
/** Deadlines from a store release date ("2027-11-05"): upload by, Apple pitch by, Spotify pitch by. */
export function releaseDates(date) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(String(date || ""))) return null;
  const t = Date.parse(`${date}T12:00:00Z`);
  if (Number.isNaN(t)) return null;
  return { release: date, uploadBy: iso(t - 21 * DAY), applePitchBy: iso(t - 10 * DAY), spotifyPitchBy: iso(t - 7 * DAY), friday: new Date(t).getUTCDay() === 5 };
}
export const dueFor = (step, date) => {
  if (!Number.isInteger(step.offset)) return null;
  const d = releaseDates(date); if (!d) return null;
  return iso(Date.parse(`${date}T12:00:00Z`) + step.offset * DAY);
};

/**
 * The itinerary for one album (or the once-only steps): each phase with its steps, ticked or not, hidden when the
 * route or the album doesn't need them, and its deadline when a release date is set.
 * rel = tracker.release[lane] (ticks in rel.steps), once = tracker.releaseOnce (route, ticks in once.steps).
 */
export function itinerary(R, { rel = {}, once = {}, lyrical = true, today = new Date() } = {}) {
  const route = once.route || null;
  const ticks = { ...(once.steps || {}), ...(rel.steps || {}) };
  const todayIso = iso(today);
  const phases = R.phases.map((p) => {
    const steps = R.steps.filter((s) => s.phase === p.id).map((s) => {
      const hidden = (s.route && route && !s.route.includes(route)) || (s.lyrical && !lyrical);
      const due = dueFor(s, rel.date);
      const done = !!ticks[s.id]?.ok;
      return { ...s, hidden: !!hidden, done, due, late: !!(due && !done && due < todayIso) };
    });
    const shown = steps.filter((s) => !s.hidden);
    return { ...p, steps, done: shown.filter((s) => s.done).length, total: shown.length };
  });
  const shown = phases.flatMap((p) => p.steps.filter((s) => !s.hidden));
  const next = shown.find((s) => !s.done) || null;
  return { phases, next, done: shown.filter((s) => s.done).length, total: shown.length, route, dates: releaseDates(rel.date) };
}

/** Complete = every song of the album kept. Filed = every kept song written to the Desktop and re-checked. */
export function albumComplete(tracker, X, albumNo) {
  const st = laneStatus(tracker, X, albumNo);
  const ts = xmasTracks(tracker, albumNo).filter((t) => t.slot <= st.total);
  const filed = ts.filter((t) => t.filed?.verified).length;
  return { complete: st.kept === st.total, kept: st.kept, total: st.total, filed, allFiled: filed === st.total, status: st };
}

const pad2 = (n) => String(n).padStart(2, "0");
const mmss = (s) => { const t = Math.max(0, Math.round(+s || 0)); return `${Math.floor(t / 60)}:${pad2(t % 60)}`; };
/** A kept song's length: the measured kept take, else what was noted when it was made. */
export function songLength(t) {
  const k = (t.keptTakes || []).find((x) => x.seconds) || null;
  if (k) return mmss(k.seconds);
  const n = (t.takesKnown || [])[0];
  return n?.duration || "";
}

/** Everything the upload forms ask, in order, as text Ed copies. Unknowns are written as [ED: ...]. */
export function releaseKit(tracker, X, albumNo, { rel = {}, once = {}, plan = null } = {}) {
  const A = X.byNo.get(albumNo);
  const ts = new Map(xmasTracks(tracker, albumNo).map((t) => [t.slot, t]));
  const artist = once.artist || "[ED: artist name]";
  const licence = once.licence || "[ED: licence, e.g. CC0]";
  const d = releaseDates(rel.date);
  const genre2 = { folk: "Folk", jazz: "Jazz", rock: "Rock", electronic: "Electronic", pristine: "Classical" }[A.lane] || A.genre;
  const free = rel.channels?.archive?.url || rel.channels?.page?.url || "[the Internet Archive link, once it is up]";
  const ai = A.lyrical
    ? `Music and vocals generated with Google Flow Music (AI) from prompts written and chosen by ${artist}; lyrics written with AI assistance under ${artist}'s direction; every song chosen, reviewed and sequenced by ${artist}.`
    : `Music generated with Google Flow Music (AI) from prompts written and chosen by ${artist}; every piece chosen, reviewed and sequenced by ${artist}. Instrumental.`;
  const desc = `${A.title}: Album ${A.no} of five free Christmas albums (${A.genre}, ${A.tracks} songs). ${X.project.promise} Made with AI (Google Flow Music) and directed by ${artist}. Free to share under ${licence}. Free download: ${free}`;
  const out = [
    `RELEASE KIT · Album ${A.no}: ${A.title}`,
    "For Ed to copy into each form. FLOWSMITH uploads nothing; [ED: ...] marks what only you can fill in.",
    "",
    `Artist: ${artist}`,
    `Album title: ${A.title}`,
    `Release type: Album, ${A.tracks} tracks`,
    `Primary genre: Holiday · Secondary genre: ${genre2}`,
    `Language: ${A.lyrical ? "English" : "Instrumental (no lyrics)"}`,
    "Explicit: No",
    `Store release date: ${d ? `${d.release}${d.friday ? " (a Friday)" : ""} · upload by ${d.uploadBy} · Apple pitch by ${d.applePitchBy} · Spotify pitch by ${d.spotifyPitchBy}` : "[ED: pick it in Release → Release date]"}`,
    `Licence: ${licence}`,
    "Songwriter and composer fields: the distributor asks for a real person's name. [ED: your name], and declare the AI parts in its AI questions.",
    "ISRC and UPC codes: leave blank; the distributor gives them free.",
    "Stores: Spotify, Apple Music and iTunes, Amazon Music, YouTube Music, Deezer, TikTok and Instagram. Untick TIDAL (it rejects fully AI-made music).",
    "",
    "AI disclosure (paste wherever a form asks how AI was used; tick the AI boxes too):",
    ai,
    "",
    "Tracks:",
  ];
  for (let n = 1; n <= A.tracks; n++) {
    const t = ts.get(n);
    out.push(`${pad2(n)}. ${t ? t.title : "[not made yet]"}${t && songLength(t) ? `  (${songLength(t)})` : ""}${t && t.status !== "kept" ? "  [not kept yet]" : ""}`);
  }
  out.push("", "Description (YouTube, SoundCloud, Internet Archive):", desc, "",
    "Cover brief (3000 x 3000 px, JPG, RGB; text: the artist name and album title only; no logos, store names or web addresses):",
    `${A.title}, ${A.genre}, Christmas Eve. ${(A.design && A.design[0]) || A.packNote || ""}`.trim(), "",
    "YouTube video per song (free ffmpeg; run in the song's folder on your computer):",
    `ffmpeg -loop 1 -i "../cover.jpg" -i "take 1 - <name>.wav" -c:v libx264 -tune stillimage -c:a aac -b:a 320k -pix_fmt yuv420p -shortest "${songFolder(1, "Song")}.mp4"`,
    "YouTube: Details → Altered or synthetic content → Yes. Monetisation off if you want it free.");
  if (A.lyrical) {
    out.push("", "Lyrics (for Musixmatch after release):");
    for (let n = 1; n <= A.tracks; n++) {
      const t = ts.get(n); const v = t?.versions?.[t.versions.length - 1];
      if (v?.lyrics) out.push("", `${pad2(n)}. ${t.title}`, v.lyrics);
    }
  }
  return out.join("\n");
}
