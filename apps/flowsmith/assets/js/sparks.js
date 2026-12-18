// FLOWSMITH Sparks (pure): three short ideas a day from data/sparks.json, one per lane:
// "add" (a sound or move that lifts a song), "remix" (a Lyria 4 remix) and "lyria4" (a new-model move).
// The same day gives the same three on every device and in the daily report; a spark doesn't come back
// within a week; "Not for me" hides that spark and makes ones with the same tags rarer.

export const LANES = ["add", "remix", "lyria4"];
export const WINDOW = 7;       // days before a spark may repeat (when the lane has enough sparks)
export const KEEP_DAYS = 21;   // days of "seen" history kept
const LESS = 0.6;              // each "Not for me" on a tag multiplies that tag's weight by this (3 at most)

export const blankSparks = () => ({ kind: "flowsmith.sparks", seen: {}, nope: {}, less: {}, saved: [], used: {} });

/** "2026-12-18" → whole days since 1970-01-01 (UTC calendar, so every device agrees). */
export function dayNumber(day) {
  const m = String(day || "").match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (!m) throw new Error(`Not a day: ${day}`);
  return Math.floor(Date.UTC(+m[1], +m[2] - 1, +m[3]) / 86400000);
}
export const dayFromNumber = (n) => new Date(n * 86400000).toISOString().slice(0, 10);
/** Today on this device's own calendar. */
export const localDay = (d = new Date()) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;

/** Deterministic 0..1 from a string (FNV-1a, then a final avalanche). */
function rand(s) {
  let h = 0x811c9dc5;
  for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 0x01000193); }
  h ^= h >>> 16; h = Math.imul(h, 0x85ebca6b); h ^= h >>> 13; h = Math.imul(h, 0xc2b2ae35); h ^= h >>> 16;
  return ((h >>> 0) + 0.5) / 4294967296;
}

export function weightOf(spark, state) {
  if (state?.nope?.[spark.id]) return 0;
  let w = 1;
  for (const t of spark.tags || []) w *= LESS ** Math.min(3, state?.less?.[t] || 0);
  return w;
}

/**
 * The day's sparks: one per lane, in lane order. One weighted draw per day along a single chain that starts
 * three weeks before EPOCH (the same start for every day from EPOCH on), skipping the picks of the week before,
 * so every day agrees with the days around it.
 */
export const EPOCH = "2026-12-01";
let memo = { key: "", out: null };
export function sparksForDay(list, day, state = blankSparks(), lanes = LANES) {
  const key = JSON.stringify([day, lanes, state?.nope || {}, state?.less || {}, (list || []).length, list?.[0]?.id]);
  if (memo.key === key) return memo.out;
  const n0 = dayNumber(day), start = Math.min(dayNumber(EPOCH), n0) - 3 * WINDOW;
  const out = [];
  for (const lane of lanes) {
    const pool = (list || []).filter((s) => s.lane === lane && weightOf(s, state) > 0).map((s) => ({ s, w: weightOf(s, state) }));
    if (!pool.length) continue;
    const keep = Math.min(WINDOW, pool.length - 1);
    const recent = [];
    let pick = null;
    for (let n = start; n <= n0; n++) {
      const avoid = new Set(keep > 0 ? recent.slice(-keep) : []);
      let best = null, bestKey = -1;
      for (const { s, w } of pool) {
        if (avoid.has(s.id)) continue;
        const k = rand(`${n}|${s.id}`) ** (1 / w);
        if (k > bestKey) { bestKey = k; best = s; }
      }
      recent.push(best.id); if (recent.length > WINDOW) recent.shift();
      pick = best;
    }
    out.push(pick);
  }
  memo = { key, out };
  return out;
}

const copyState = (state) => ({ ...blankSparks(), ...(state || {}), seen: { ...(state?.seen || {}) }, nope: { ...(state?.nope || {}) }, less: { ...(state?.less || {}) }, saved: [...(state?.saved || [])], used: { ...(state?.used || {}) } });

export const unseen = (state, day, picks) => picks.filter((p) => !(state?.seen?.[day] || []).includes(p.id));

export function markSeen(state, day, ids) {
  const s = copyState(state);
  s.seen[day] = [...new Set([...(s.seen[day] || []), ...ids])];
  const cutoff = dayNumber(day) - KEEP_DAYS;
  for (const d of Object.keys(s.seen)) if (!/^\d{4}-\d{2}-\d{2}$/.test(d) || dayNumber(d) < cutoff) delete s.seen[d];
  return s;
}

/** "Not for me": hide this spark; sparks sharing its tags come up less often. */
export function sayNope(state, spark, day) {
  const s = copyState(state);
  if (s.nope[spark.id]) return s;
  s.nope[spark.id] = day;
  for (const t of spark.tags || []) s.less[t] = Math.min(3, (s.less[t] || 0) + 1);
  return s;
}

export function undoNope(state, spark) {
  const s = copyState(state);
  if (!s.nope[spark.id]) return s;
  delete s.nope[spark.id];
  for (const t of spark.tags || []) { s.less[t] = Math.max(0, (s.less[t] || 0) - 1); if (!s.less[t]) delete s.less[t]; }
  return s;
}

export const saveSpark = (state, id) => { const s = copyState(state); if (!s.saved.includes(id)) s.saved = [id, ...s.saved].slice(0, 200); return s; };
export const useSpark = (state, id, day) => { const s = copyState(state); s.used[id] = day; return s; };

/** Plain text for the terminal and the daily report. */
export function sparksText(picks, lanesMeta = [], day = "") {
  const name = (id) => lanesMeta.find((l) => l.id === id)?.label || id;
  return [`⚡ Today's sparks${day ? ` (${day})` : ""}`, ...picks.map((p, i) => `${i + 1}. ${name(p.lane)}: ${p.title}. ${p.text}\n   Paste: ${p.prompt}`)].join("\n");
}
