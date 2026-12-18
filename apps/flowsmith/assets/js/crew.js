// FLOWSMITH Crew (pure logic, no DOM, no network). One round per new song:
//   purpose card → focus group (every agent's take, no rules yet) → the Moderator's plan → a task board where
//   agents hand work to each other (every hand-off is a SHA-256 chained log entry) → the song checklist →
//   learn and re-prompt the next song. After a few songs, what keeps working becomes a standard (Ed says yes),
//   and each new song is held to the standards or challenges one.
// Daily practice (the Coach): a look back, one better way to try today, three questions for Ed with suggested
// answers, question research (which questions lead to changes), and the how-we-work journal.
// Safety: nothing here spends Flow credits, posts, publishes or sends; tasks like that always go to Ed.
import { sha256Hex } from "./engine.js";
import { fold } from "./prompter.js";

export const DEFAULT_SETTINGS = { standardAfter: 3, questionsPerDay: 3, maxTasks: 8, maxHops: 3, staleDays: 2, keepDays: 21 };
export const CREW_IDS = ["moderator", "intake", "packer", "critic", "refiner", "librarian", "release", "coach", "ed"];
export const TAKERS = ["intake", "packer", "critic", "refiner", "librarian", "release", "coach"];
const RISKY = /\b(publish\w*|post|posts|posting|upload\w*|spend\w*|credits?|pay|paid|buy|purchase|send|sends|email\w*|delete\w*|sign up|subscribe\w*|go live)\b/i;
const DAY = 864e5;

const now = () => new Date().toISOString();
const clip = (s, n) => { const t = String(s ?? "").replace(/\s+/g, " ").trim(); return t.length > n ? t.slice(0, n - 1).trimEnd() + "…" : t; };
const avg = (xs) => (xs.length ? xs.reduce((s, x) => s + x, 0) / xs.length : null);
const round1 = (x) => (x == null ? null : Math.round(x * 10) / 10);
const newId = (p) => `${p}-${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 6)}`;
export const dayOf = (d = new Date()) => { const x = new Date(d); return `${x.getFullYear()}-${String(x.getMonth() + 1).padStart(2, "0")}-${String(x.getDate()).padStart(2, "0")}`; };
const daysBetween = (a, b) => Math.floor((new Date(b) - new Date(a)) / DAY);
/** Whole days since an ISO time (at = now in ms; tests pass their own). */
const ageDays = (iso, at = Date.now()) => Math.floor((at - Date.parse(iso)) / DAY);

/** Fill {placeholders}; a missing value leaves the placeholder (canFill says whether all are present). */
export const fill = (tpl, vars) => String(tpl || "").replace(/\{(\w+)\}/g, (m, k) => (vars[k] === undefined || vars[k] === null || vars[k] === "" ? m : String(vars[k])));
export const canFill = (tpl, vars) => [...String(tpl || "").matchAll(/\{(\w+)\}/g)].every(([, k]) => vars[k] !== undefined && vars[k] !== null && vars[k] !== "");

// ---------- data ----------
export function loadCrew(json) {
  const C = { ...json, settings: { ...DEFAULT_SETTINGS, ...(json.settings || {}) } };
  C.agentById = new Map(json.agents.map((a) => [a.id, a]));
  C.questionById = new Map(json.questions.map((q) => [q.id, q]));
  C.topicById = new Map(json.topics.map((t) => [t.id, t]));
  C.items = json.stages.flatMap((s) => s.items.map((i) => ({ ...i, stage: s.id })));
  return C;
}
export function blankCrew(C) {
  const t = now();
  return { kind: "flowsmith.crew", v: 1, settings: { ...C.settings }, standards: [], deferred: {}, nextEnergy: "",
    questions: { stats: {}, custom: [], log: [] }, practice: { days: {}, cadence: "", formula: "", era: "" }, notes: [], createdAt: t, updatedAt: t };
}
export const agentName = (C, id) => C.agentById.get(id)?.name || id;

/** Which stage the crew is in: open (no rules yet), learning (candidates waiting) or standards (some in force). */
export function phaseOf(crew, rounds) {
  const closed = rounds.filter((r) => r.status === "closed").length;
  const active = crew.standards.filter((s) => s.status === "active").length;
  const need = crew.settings?.standardAfter ?? DEFAULT_SETTINGS.standardAfter;
  if (active) return { id: "standards", closed, need, active, text: `${active} standard${active > 1 ? "s" : ""} in force. Each new song is held to them, or challenges one.` };
  if (closed >= need) return { id: "learning", closed, need, active, text: `${closed} songs in: the crew can now propose standards from what kept working. You decide.` };
  return { id: "open", closed, need, active, text: `Open rounds, no rules yet: ${closed} of the first ${need} songs closed. Standards can form after that.` };
}

// ---------- purpose card ----------
export function threadStep(P, continues) {
  const steps = P.project.steps;
  return steps[continues?.stepIndex ?? 0] || steps[0];
}
function leadOf(intent, P) {
  const id = intent.instruments?.[0] || P.albumById.get(intent.album)?.palette?.[0];
  return P.instById.get(id)?.short || P.instById.get(id)?.name || "lead instrument";
}
/** The purpose card, filled from what the Intake reader understood. listener, after and promise are Ed's. */
export function purposeOf(intent, P, { continues = null, prev = null } = {}) {
  const emo = P.emotionById.get(intent.emotion);
  const en = P.energy.find((e) => e.level === intent.energy);
  return {
    feeling: emo?.label || en?.label?.toLowerCase() || "",
    energy: intent.energy ?? 3,
    album: intent.album,
    thread: threadStep(P, continues),
    lead: leadOf(intent, P),
    listener: prev?.listener || "",
    after: prev?.after || "",
    promise: "",
  };
}
const slimIntent = (it) => ({ text: it.text, album: it.album, energy: it.energy, emotion: it.emotion, images: it.images || [], instruments: it.instruments || [], sacred: !!it.sacred, instrumental: !!it.instrumental });

// ---------- rounds ----------
export function openRound(rounds, { intake = "", intent, purpose, title = "" }) {
  return {
    id: newId("r"), n: rounds.length + 1, title: clip(title, 80) || "New song", trackId: null, album: purpose.album,
    intake: clip(intake, 2000), intent: slimIntent(intent), purpose: { ...purpose }, seed: 0,
    takes: [], plan: null, question: null, tasks: [], log: [], ticks: {}, checks: [], held: {},
    rating: null, ratingWhy: "", worked: "", tryNext: "", topics: { worked: [], tryNext: [] },
    reprompt: "", seeded: false, status: "open", source: "engine", createdAt: now(), updatedAt: now(), closedAt: null,
  };
}

function takeVars(round, C, ctx) {
  const P = ctx.P, p = round.purpose;
  const A = P.albumById.get(p.album);
  const active = (ctx.crew?.standards || []).filter((s) => s.status === "active");
  const best = [...active].sort((a, b) => (b.k || 0) - (a.k || 0))[0];
  const last = (ctx.rounds || []).filter((r) => r.status === "closed" && r.id !== round.id).sort((a, b) => String(b.closedAt).localeCompare(String(a.closedAt)))[0];
  const words = [...(round.intent.images || []), ...(round.intent.instruments || []), round.intent.emotion].filter(Boolean).slice(0, 4).join(", ")
    || String(round.intake).split(/\s+/).slice(0, 6).join(" ");
  const energy = P.energy.find((e) => e.level === p.energy);
  const move = p.energy <= 2 ? C.moves.low : p.energy >= 4 ? C.moves.high : C.moves.mid;
  return {
    title: round.title === "New song" ? "this song" : `“${round.title}”`, feeling: p.feeling, energy: energy?.label?.toLowerCase(), album: A?.title,
    thread: p.thread, lead: p.lead, words, move, after: p.after ? p.after.replace(/^./, (c) => c.toLowerCase()) : "come back for the next song",
    n: (ctx.phase?.closed ?? 0) + 1, need: ctx.phase?.need ?? DEFAULT_SETTINGS.standardAfter,
    k: active.length || null, standard: best?.text, worked: last?.worked,
    tryNext: ctx.tryNext, question: ctx.question,
  };
}
const TAKE_ORDER = { standards: 0, worked: 1, open: 2 };
/** Every crew member's take, offline: no rules, just each voice. A new seed rotates the wording. */
export function focusTakes(round, C, ctx) {
  const vars = takeVars(round, C, ctx);
  const ok = (w) => !w || (w === "open" && ctx.phase?.id !== "standards") || (w === "standards" && vars.k) || (w === "worked" && vars.worked);
  return TAKERS.map((agent, i) => {
    const pool = C.takes.filter((t) => t.agent === agent && ok(t.when) && canFill(t.text, vars))
      .sort((a, b) => (TAKE_ORDER[a.when] ?? 3) - (TAKE_ORDER[b.when] ?? 3));
    if (!pool.length) return null;
    const t = agent === "librarian" ? pool[0] : pool[(round.seed + i) % pool.length];
    return { agent, text: fill(t.text, vars) };
  }).filter(Boolean);
}

/** The Moderator's synthesis: what the takes agree on, where they differ, and one question for Ed. */
export function moderate(round, C, ctx) {
  const v = takeVars(round, C, ctx), p = round.purpose;
  const agree = [
    `It is about ${p.feeling || "one clear feeling"}, made for ${v.album}, at ${v.energy || "its"} energy.`,
    `The ${p.lead} opens it alone, and the chorus states the feeling plainly.`,
    `Nothing goes to Flow Music until the checks are green, and only you spend the credits.`,
  ];
  const differ = [ctx.phase?.id === "standards"
    ? `${v.k} standard${v.k > 1 ? "s" : ""} apply; this song may challenge one if it has a reason, and the rating decides.`
    : "No standards yet: anyone may try something new on this song."];
  differ.push(`Pack writer starts plain; Refiner already wants ${v.move} if take one misses.`);
  const q = !p.listener ? C.questionById.get("q-listener") : !p.after ? C.questionById.get("q-after") : null;
  const question = q ? { id: q.id, text: fill(q.ask, v), suggestions: [...q.suggestions], answer: null } : null;
  return { plan: { agree, differ, by: "engine" }, question };
}

// ---------- the task board ----------
/** State of the song the round is about (track = the Prompter track, if a pack was placed). */
export function songState(round, { track = null, tracker = null } = {}) {
  const v = track?.versions?.length || 0;
  const last = round.checks[round.checks.length - 1];
  const st = track?.status || "seed";
  const order = ["seed", "prompted", "generated", "listened", "kept"];
  return {
    hasPack: v > 0, v, checkedV: last?.v || 0, checksOk: !!last?.ok && last.v === v, problems: last?.v === v ? last.problems : [],
    generated: order.indexOf(st) >= 2, queued: !!tracker?.queue?.includes(track?.id), status: st,
    rated: round.rating != null, closed: round.status === "closed",
  };
}
const holds = (when, st) => ({
  "no-pack": !st.hasPack,
  unchecked: st.hasPack && st.checkedV !== st.v,
  "checks-fail": st.hasPack && st.checkedV === st.v && !st.checksOk,
  "has-pack": st.hasPack,
  "checks-pass": st.checksOk && !st.generated,
  generated: st.generated && !st.rated,
  rated: st.rated && !st.closed,
  closed: st.closed,
})[when];
const keyOf = (hdef, st) => (["check", "fix", "make"].includes(hdef.id) ? `${hdef.id}@${st.v}` : hdef.id);
/** When a task's work is visibly done, it closes itself (lights come from state, never by hand). */
function finished(task, st, round) {
  const [id, at] = task.key.split("@");
  const v = +at || 0;
  return ({
    write: st.hasPack, check: st.checkedV >= v && v > 0, fix: st.v > v, make: st.generated, rate: st.rated,
    learn: st.closed, seed: round.seeded, release: releaseDone(round),
  })[id] ?? false;
}
const releaseDone = (round) => Object.keys(round.ticks).filter((k) => k.startsWith("x-") && round.ticks[k]).length >= 6;

async function chain(log, entry) {
  const prev = log.length ? log[log.length - 1].hash : "genesis";
  const e = { at: now(), ...entry };
  e.prevHash = prev;
  e.hash = await sha256Hex(prev + "|" + JSON.stringify([e.at, e.kind, e.from || "", e.to || "", e.text || ""]));
  log.push(e);
  return e;
}
/** Check the hand-off log has not been edited: {ok, brokenAt}. */
export async function verifyLog(log) {
  let prev = "genesis";
  for (let i = 0; i < (log || []).length; i++) {
    const e = log[i];
    if (e.prevHash !== prev) return { ok: false, brokenAt: i + 1 };
    if (await sha256Hex(prev + "|" + JSON.stringify([e.at, e.kind, e.from || "", e.to || "", e.text || ""])) !== e.hash) return { ok: false, brokenAt: i + 1 };
    prev = e.hash;
  }
  return { ok: true, brokenAt: null };
}

/** Add a task from one agent to another. Anything that spends, posts, sends or deletes goes to Ed. */
export async function assign(round, C, { from, to, text, why = "", run = null, key = null, by = "engine" }) {
  if (!C.agentById.has(from) || !C.agentById.has(to)) throw Object.assign(new Error(`Unknown crew member: ${C.agentById.has(from) ? to : from}`), { code: "bad_agent" });
  if (from === to) throw Object.assign(new Error("An agent can't hand a task to itself."), { code: "self" });
  const open = round.tasks.filter((t) => t.status === "open").length;
  if (open >= (C.settings.maxTasks || 8)) throw Object.assign(new Error(`The board is full (${C.settings.maxTasks} open tasks). Close some first.`), { code: "full" });
  let target = to, body = clip(text, 160);
  if (to !== "ed" && RISKY.test(body)) { target = "ed"; body = `Your call: ${body}`; }
  const t = { id: newId("t"), key: key || newId("k"), from, to: target, text: body, why: clip(why, 160), run, status: "open", hops: [], by, createdAt: now(), doneAt: null };
  round.tasks.push(t);
  await chain(round.log, { kind: "assign", from, to: target, text: body });
  round.updatedAt = now();
  return t;
}
/** Hand a task on. Hop limit and no ping-pong: the same pair can't pass a task back and forth twice. */
export async function handOn(round, C, taskId, to, note = "") {
  const t = round.tasks.find((x) => x.id === taskId);
  if (!t || t.status !== "open") throw Object.assign(new Error("That task isn't open."), { code: "closed" });
  if (!C.agentById.has(to) || to === t.to) throw Object.assign(new Error("Pick someone else to hand it to."), { code: "bad_agent" });
  if (t.hops.length >= (C.settings.maxHops || 3)) throw Object.assign(new Error(`This task has been handed on ${t.hops.length} times. Do it, or drop it.`), { code: "hops" });
  const back = t.hops.filter((h) => h.from === to && h.to === t.to).length;
  if (back >= 1) throw Object.assign(new Error("That would pass the task back and forth again. Do it, or drop it."), { code: "loop" });
  if (to !== "ed" && RISKY.test(t.text)) throw Object.assign(new Error("Only you can do this one (it spends, posts or sends)."), { code: "gate" });
  t.hops.push({ from: t.to, to, at: now(), note: clip(note, 120) });
  const from = t.to; t.to = to;
  await chain(round.log, { kind: "handoff", from, to, text: t.text + (note ? ` (${clip(note, 120)})` : "") });
  round.updatedAt = now();
  return t;
}
export async function setTask(round, taskId, status, who = "ed") {
  const t = round.tasks.find((x) => x.id === taskId);
  if (!t || t.status === status) return t;
  t.status = status; t.doneAt = status === "open" ? null : now();
  await chain(round.log, { kind: status, from: who, to: t.to, text: t.text });
  round.updatedAt = now();
  return t;
}
/**
 * The Moderator as router: close tasks whose work is done, then hand out what is due next, in order.
 * Returns the tasks it added. Called after every change to the song.
 */
export async function settle(round, C, st) {
  for (const t of round.tasks) if (t.status === "open" && t.key && finished(t, st, round)) {
    t.status = "done"; t.doneAt = now();
    await chain(round.log, { kind: "done", from: t.to, to: t.to, text: t.text });
  }
  const added = [];
  const have = new Set(round.tasks.map((t) => t.key));
  const vars = { title: round.title === "New song" ? "the song" : `“${round.title}”`, v: st.v, k: st.problems.length, problems: st.problems.slice(0, 3).join("; ").toLowerCase(), std: round.heldCount ? ` and ${round.heldCount} standards` : "" };
  for (const hd of C.handoffs) {
    if (!holds(hd.when, st)) continue;
    const key = keyOf(hd, st);
    if (have.has(key)) continue;
    if (round.tasks.filter((t) => t.status === "open").length >= (C.settings.maxTasks || 8)) break;
    added.push(await assign(round, C, { from: hd.from, to: hd.to, text: fill(hd.task, vars), why: fill(hd.why, vars), run: hd.run, key }));
  }
  return added;
}
/** Record a check of version v (from packChecks). */
export function recordChecks(round, v, checks) {
  const problems = [...(checks.rubric?.checks || []).filter((c) => !c.ok).map((c) => c.label), ...(checks.checks || []).filter((c) => !c.ok).map((c) => c.label)];
  const entry = { v, ok: !!checks.ok, score: checks.score, problems: problems.slice(0, 8), at: now() };
  round.checks = [...round.checks.filter((c) => c.v !== v), entry].slice(-12);
  round.updatedAt = now();
  return entry;
}

// ---------- the checklist ----------
export function checklist(round, C, { st, crew, track = null, tracker = null }) {
  const active = (crew?.standards || []).filter((s) => s.status === "active");
  const p = round.purpose;
  const skillsOk = () => {
    const learned = (track?.versions || []).filter((v) => v.learned).length;
    if (!learned) return true;
    return !(tracker?.skills || []).some((s) => s.trackId === track.id && s.status === "pending");
  };
  const auto = {
    words: !!round.intake.trim(), feeling: !!p.feeling, listener: !!p.listener, album: !!p.album, after: !!p.after, promise: !!p.promise,
    takes: round.takes.length >= 5, plan: !!round.plan, tasks: round.tasks.length > 0, question: !round.question || !!round.question.answer,
    pack: st.hasPack, checks: st.checksOk, standards: active.every((s) => round.held[s.id] === "held" || round.held[s.id] === "challenged"),
    queued: st.queued || st.generated, generated: st.generated, rated: round.rating != null,
    worked: !!round.worked, tryNext: !!round.tryNext, skill: skillsOk(), seed: !!round.reprompt,
  };
  let done = 0, total = 0;
  const stages = C.stages.map((s) => {
    const items = s.items.filter((i) => i.phase !== "standards" || active.length).map((i) => {
      const ok = i.auto ? !!auto[i.auto] : !!round.ticks[i.id];
      total++; if (ok) done++;
      return { ...i, ok, manual: !i.auto };
    });
    return { id: s.id, label: s.label, who: s.who, items, done: items.filter((i) => i.ok).length, total: items.length };
  });
  return { stages, done, total, pct: total ? Math.round((100 * done) / total) : 0, standards: active };
}

// ---------- learn, standards, re-prompt ----------
export function topicsOf(text, C) {
  const t = ` ${fold(text).replace(/[^a-z0-9 -]+/g, " ")} `;
  return C.topics.filter((tp) => tp.words.some((w) => t.includes(` ${fold(w)} `))).map((tp) => tp.id);
}
/** Close a round with Ed's rating and his two lines. Challenges to standards are scored here. */
export async function closeRound(round, C, crew, { rating = round.rating, why = round.ratingWhy, worked = "", tryNext = "" } = {}) {
  if (!(rating >= 1 && rating <= 5)) throw Object.assign(new Error("Rate the song from 1 to 5 first."), { code: "rating" });
  if (!String(worked).trim() && !String(tryNext).trim()) throw Object.assign(new Error("Write one thing that worked, or one better way to try next."), { code: "empty" });
  Object.assign(round, { rating: Math.round(rating), ratingWhy: clip(why, 200), worked: clip(worked, 200), tryNext: clip(tryNext, 200) });
  round.topics = { worked: topicsOf(round.worked, C), tryNext: topicsOf(round.tryNext, C) };
  round.status = "closed"; round.closedAt = now(); round.updatedAt = now();
  for (const s of crew.standards.filter((x) => x.status === "active" && round.held[x.id] === "challenged")) {
    if (round.rating >= Math.floor(s.avg || 4)) s.challenges = [...(s.challenges || []), { round: round.id, title: round.title, rating: round.rating, at: now() }];
  }
  await chain(round.log, { kind: "closed", from: "librarian", to: "intake", text: `Closed at ${round.rating}/5. Worked: ${round.worked || "-"}. Next: ${round.tryNext || "-"}` });
  return round;
}
/** Candidate standards: a topic that "worked" in N or more closed songs, with its evidence and the critic's check. */
export function candidates(crew, rounds, C) {
  const N = crew.settings?.standardAfter ?? DEFAULT_SETTINGS.standardAfter;
  const closed = rounds.filter((r) => r.status === "closed");
  if (closed.length < N) return [];
  const by = new Map();
  for (const r of closed) for (const tp of new Set(r.topics?.worked || [])) by.set(tp, [...(by.get(tp) || []), r]);
  const out = [];
  for (const [topic, rs] of by) {
    if (rs.length < N) continue;
    if (crew.standards.some((s) => s.topic === topic && s.status === "active")) continue;
    if ((crew.deferred?.[topic] || 0) > rs.length) continue;
    const rated = (xs) => xs.map((r) => r.rating).filter((x) => Number.isFinite(x));
    const avgWith = avg(rated(rs));
    const others = rated(closed.filter((r) => !rs.includes(r)));
    const avgWithout = avg(others);
    const latest = [...rs].sort((a, b) => String(b.closedAt).localeCompare(String(a.closedAt)))[0];
    out.push({ id: `c-${topic}`, topic, label: C.topicById.get(topic)?.label || topic, text: latest.worked, k: rs.length,
      avgWith: round1(avgWith), avgWithout: round1(avgWithout), verified: avgWithout == null ? (avgWith ?? 0) >= 3.5 : (avgWith ?? 0) >= avgWithout,
      evidence: rs.map((r) => ({ id: r.id, title: r.title, rating: r.rating, line: r.worked })) });
  }
  return out.sort((a, b) => b.k - a.k || (b.avgWith ?? 0) - (a.avgWith ?? 0));
}
export function approveStandard(crew, cand, text = cand.text) {
  const s = { id: newId("s"), topic: cand.topic, text: clip(text || cand.text, 200), k: cand.k, avg: cand.avgWith, evidence: cand.evidence.map((e) => e.id), verified: cand.verified, status: "active", challenges: [], approvedAt: now() };
  crew.standards = [...crew.standards.filter((x) => !(x.topic === cand.topic && x.status === "active")), s];
  return s;
}
/** "Not yet": ask again after two more songs. "No": after five. */
export function deferCandidate(crew, cand, songs = 2) { crew.deferred = { ...(crew.deferred || {}), [cand.topic]: cand.k + songs }; }
export function retireStandard(crew, id, why = "") { const s = crew.standards.find((x) => x.id === id); if (s) Object.assign(s, { status: "retired", retiredAt: now(), why: clip(why, 160) }); return s; }
export function holdStandard(round, stdId, state) { round.held = { ...round.held, [stdId]: state }; round.heldCount = Object.values(round.held).filter((x) => x === "held").length; round.updatedAt = now(); }
/** The standards as plain lines, for every Claude agent and the checklist. */
export function standardsBrief(crew) {
  const act = (crew?.standards || []).filter((s) => s.status === "active");
  return act.length ? act.map((s) => `- ${s.text} (standard after ${s.k} songs${s.avg ? `, avg ${s.avg}/5` : ""})`).join("\n") : "";
}
/** The next song's raw words, written from what this round taught (Ed edits them before they go to Intake). */
export function reprompt(round, crew, P) {
  const steps = P.project.steps;
  const i = steps.indexOf(round.purpose.thread);
  const next = steps[(i + 1) % steps.length] || steps[0];
  const A = P.albumById.get(round.album);
  const shift = crew.nextEnergy || (round.rating != null && round.rating <= 2 ? (round.purpose.energy >= 4 ? "calmer" : "wilder") : "");
  return [
    `next in the thread: ${next}`,
    round.purpose.feeling ? `${round.purpose.feeling}${shift && shift !== "the same" ? `, ${shift}` : ""}` : shift,
    A ? A.short.toLowerCase() : "",
    round.worked ? `keep ${round.worked.replace(/[.!]+$/, "").toLowerCase()}` : "",
    round.tryNext ? `try ${round.tryNext.replace(/[.!]+$/, "").toLowerCase()}` : "",
  ].filter(Boolean).join(", ");
}

// ---------- questions for Ed (and the research into better ones) ----------
const URGENCY = { candidate: 3.2, "low-rated": 3, challenged: 2.5, "stale-task": 2, "no-listener": 2, "no-after": 1.6, "closed-round": 1.5, "bible-open": 1.4, "slots-open": 1.2, "high-rated": 1, "no-cadence": 1, "no-formula": 1, "no-era": 0.9, always: 0.4, custom: 0.8 };
const statOf = (crew, key) => crew.questions.stats[key] || (crew.questions.stats[key] = { asked: 0, answered: 0, changed: 0, skipped: 0, good: 0, bad: 0 });
/** How useful a question has been: answers that changed something count most; a thumbs-down costs. 0.5 until asked. */
export function usefulness(s) {
  if (!s || !s.asked) return 0.5;
  return Math.max(0, Math.min(1.5, (s.answered + 2 * s.changed + 2 * s.good - 2 * s.bad) / (s.asked + 1) / 2));
}
/** Plain or sharper wording: try each twice, then keep the one that leads to changes (ties go to the sharper one). */
export function variantFor(crew, qid) {
  const a = crew.questions.stats[`${qid}:plain`] || { asked: 0 }, b = crew.questions.stats[`${qid}:sharp`] || { asked: 0 };
  if (a.asked < 2 || b.asked < 2) return a.asked <= b.asked ? "plain" : "sharp";
  return usefulness(a) > usefulness(b) ? "plain" : "sharp";
}
export const retiredQuestion = (crew, qid) => ["plain", "sharp"].every((v) => { const s = crew.questions.stats[`${qid}:${v}`]; return s && s.asked >= 3 && usefulness(s) < 0.15; });

/** Every question that could be asked today, with its context. */
function openQuestions(crew, rounds, C, { tracker, day, at = Date.now() }) {
  const out = [];
  const add = (qid, when, vars, key, target = null) => out.push({ qid, when, vars, key, target });
  const tt = (r) => (r.title === "New song" ? "this new song" : `“${r.title}”`);
  const open = rounds.filter((r) => r.status === "open");
  for (const r of open) { if (!r.purpose.listener) add("q-listener", "no-listener", { title: tt(r) }, `q-listener:${r.id}`, r.id); if (!r.purpose.after) add("q-after", "no-after", { title: tt(r) }, `q-after:${r.id}`, r.id); }
  const week = rounds.filter((r) => r.rating != null && ageDays(r.updatedAt || r.createdAt, at) <= 7);
  for (const r of week) { if (r.rating <= 2) add("q-low", "low-rated", { title: tt(r) }, `q-low:${r.id}`, r.id); if (r.rating === 5) add("q-high", "high-rated", { title: tt(r) }, `q-high:${r.id}`, r.id); }
  for (const c of candidates(crew, rounds, C)) add("q-standard", "candidate", { standard: c.text, k: c.k, avg: c.avgWith ?? "-" }, `q-standard:${c.topic}:${c.k}`, c.topic);
  for (const s of crew.standards.filter((x) => x.status === "active" && (x.challenges || []).length >= 2)) add("q-retire", "challenged", { standard: s.text, k: s.challenges.length }, `q-retire:${s.id}:${s.challenges.length}`, s.id);
  for (const r of open) for (const t of r.tasks.filter((x) => x.status === "open")) {
    const d = ageDays(t.createdAt, at);
    if (d >= (crew.settings?.staleDays ?? 2)) add("q-stuck", "stale-task", { task: clip(t.text, 70), days: d }, `q-stuck:${t.id}:${t.to}`, `${r.id}/${t.id}`);
  }
  if (tracker && !tracker.settings?.bibleConfirmed) add("q-bible", "bible-open", {}, "q-bible");
  if (tracker && !tracker.settings?.slotsConfirmed) add("q-slots", "slots-open", {}, "q-slots");
  if (!crew.practice.cadence) add("q-cadence", "no-cadence", {}, "q-cadence");
  if (!crew.practice.formula) add("q-formula", "no-formula", {}, "q-formula");
  if (!crew.practice.era) add("q-era", "no-era", {}, "q-era");
  const last = rounds.filter((r) => r.status === "closed").sort((a, b) => String(b.closedAt).localeCompare(String(a.closedAt)))[0];
  if (last && !last.seeded) add("q-energy", "closed-round", { title: tt(last) }, `q-energy:${last.id}`, last.id);
  for (const q of crew.questions.custom || []) add(q.id, "custom", {}, `${q.id}:${day}`);
  add("q-improve", "always", {}, `q-improve:${day}`);
  return out;
}
/** Today's questions: the most urgent and most useful, never one Ed already answered, at most N (default 3). */
export function pickQuestions(crew, rounds, C, ctx) {
  const N = crew.settings?.questionsPerDay ?? 3;
  const answered = new Set(crew.questions.log.filter((l) => l.answer != null).map((l) => l.key));
  const recent = new Map(crew.questions.log.map((l) => [l.key, l.day]));
  const seen = new Set();
  return openQuestions(crew, rounds, C, ctx)
    .filter((q) => !answered.has(q.key) && !retiredQuestion(crew, q.qid))
    .filter((q) => { const d = recent.get(q.key); return !d || (URGENCY[q.when] ?? 0) >= 3 || daysBetween(d, ctx.day) >= 2; })
    .map((q) => { const custom = (crew.questions.custom || []).find((c) => c.id === q.qid); const variant = custom ? "plain" : variantFor(crew, q.qid); return { ...q, variant, score: (URGENCY[q.when] ?? 0.5) + usefulness(crew.questions.stats[`${q.qid}:${variant}`]) }; })
    .sort((a, b) => b.score - a.score)
    .filter((q) => (seen.has(q.qid) ? false : (seen.add(q.qid), true)))
    .slice(0, N)
    .map((q) => {
      const custom = (crew.questions.custom || []).find((c) => c.id === q.qid);
      const def = custom || C.questionById.get(q.qid);
      const tpl = custom ? custom.ask : q.variant === "sharp" ? def.sharper : def.ask;
      return { key: q.key, qid: q.qid, variant: q.variant, when: q.when, target: q.target, effect: def.effect || "journal",
        text: fill(tpl, q.vars), suggestions: [...(def.suggestions || [])], answer: null };
    });
}
export function markAsked(crew, qs, day) {
  for (const q of qs) { statOf(crew, `${q.qid}:${q.variant}`).asked++; crew.questions.log.push({ key: q.key, qid: q.qid, variant: q.variant, text: q.text, day, answer: null, changed: false, at: now() }); }
  crew.questions.log = crew.questions.log.slice(-150);
}
export function answerQuestion(crew, q, answer, { changed = false, day = dayOf() } = {}) {
  const s = statOf(crew, `${q.qid}:${q.variant}`);
  const entry = [...crew.questions.log].reverse().find((l) => l.key === q.key && l.answer == null);
  const a = clip(answer, 200);
  if (entry) Object.assign(entry, { answer: a, changed, answeredAt: now() }); else crew.questions.log.push({ key: q.key, qid: q.qid, variant: q.variant, text: q.text, day, answer: a, changed, at: now() });
  s.answered++; if (changed) s.changed++;
  q.answer = a;
}
export function skipQuestion(crew, q) { statOf(crew, `${q.qid}:${q.variant}`).skipped++; q.answer = ""; q.skipped = true; }
/** Thumbs up keeps a question (Claude's questions join the bank); thumbs down teaches the Coach to ask less like it. */
export function rateQuestion(crew, q, good) {
  const s = statOf(crew, `${q.qid}:${q.variant}`);
  if (good) s.good++; else s.bad++;
  q.rated = good ? "good" : "bad";
  if (good && q.qid === "claude" && !(crew.questions.custom || []).some((c) => fold(c.ask) === fold(q.text))) {
    crew.questions.custom = [...(crew.questions.custom || []), { id: newId("qc"), ask: clip(q.text, 200), suggestions: (q.suggestions || []).slice(0, 3), effect: "journal", addedAt: now() }].slice(-12);
  }
}

// ---------- the how-we-work journal ----------
/** What the numbers say about each crew member: one strength and one thing to watch, computed, never typed in. */
export function selfKnowledge(crew, rounds, C, { tracker = null, at = Date.now() } = {}) {
  const all = rounds.flatMap((r) => r.tasks.map((t) => ({ ...t, round: r })));
  const firsts = rounds.map((r) => r.checks.find((c) => c.v === 1)).filter(Boolean);
  const fails = new Map();
  for (const r of rounds) for (const c of r.checks) for (const p of c.problems) fails.set(p, (fails.get(p) || 0) + 1);
  const worst = [...fails.entries()].sort((a, b) => b[1] - a[1])[0];
  const closed = rounds.filter((r) => r.status === "closed");
  const refined = closed.filter((r) => (tracker?.tracks?.find((t) => t.id === r.trackId)?.versions?.length || 1) > 1);
  const waits = (who) => all.filter((t) => t.to === who && t.status === "open").map((t) => (at - Date.parse(t.createdAt)) / 36e5);
  const doneTasks = all.filter((t) => t.status === "done");
  const hours = avg(doneTasks.filter((t) => t.doneAt).map((t) => (new Date(t.doneAt) - new Date(t.createdAt)) / 36e5));
  const qs = Object.entries(crew.questions.stats);
  const asked = qs.reduce((s, [, x]) => s + x.asked, 0), answered = qs.reduce((s, [, x]) => s + x.answered, 0), changed = qs.reduce((s, [, x]) => s + x.changed, 0);
  const bestQ = qs.filter(([, x]) => x.asked >= 2).sort((a, b) => usefulness(b[1]) - usefulness(a[1]))[0];
  const pct = (a, b) => (b ? `${Math.round((100 * a) / b)}%` : "-");
  const releaseTicks = avg(closed.map((r) => Object.keys(r.ticks).filter((k) => k.startsWith("x-") && r.ticks[k]).length));
  const lines = [
    { agent: "packer", text: firsts.length ? `${firsts.filter((c) => c.ok).length} of ${firsts.length} first drafts passed the checks (${pct(firsts.filter((c) => c.ok).length, firsts.length)}).` : "No first drafts checked yet.", watch: worst ? `Most missed check: ${worst[0]} (${worst[1]}×).` : "" },
    { agent: "critic", text: `Caught ${[...fails.values()].reduce((s, x) => s + x, 0)} problem(s) before any Flow credits were spent.`, watch: "" },
    { agent: "refiner", text: refined.length ? `${refined.filter((r) => r.rating >= 4).length} of ${refined.length} refined songs ended at 4 stars or more.` : "No refined songs closed yet.", watch: "" },
    { agent: "moderator", text: all.length ? `${doneTasks.length} of ${all.length} tasks done${hours != null ? `, ${Math.round(hours)} h on average` : ""}; ${all.filter((t) => t.hops.length).length} handed on.` : "No tasks yet.", watch: all.filter((t) => t.status === "dropped").length ? `${all.filter((t) => t.status === "dropped").length} dropped.` : "" },
    { agent: "release", text: closed.length ? `About ${Math.round(releaseTicks || 0)} of 8 release steps ticked per closed song.` : "No songs closed yet.", watch: "" },
    { agent: "coach", text: asked ? `${answered} of ${asked} questions answered; ${changed} changed something (${pct(changed, asked)}).` : "No questions asked yet.", watch: bestQ ? `Most useful so far: ${bestQ[0].replace(/:(plain|sharp)$/, " ($1 wording)")}.` : "" },
    { agent: "librarian", text: `${crew.standards.filter((s) => s.status === "active").length} standard(s) in force, ${candidates(crew, rounds, C).length} waiting, ${crew.standards.reduce((s, x) => s + (x.challenges || []).length, 0)} challenge(s) logged.`, watch: "" },
  ];
  const slow = CREW_IDS.map((id) => ({ id, w: avg(waits(id)) })).filter((x) => x.w != null).sort((a, b) => b.w - a.w)[0];
  const lesson = slow && slow.w >= 24
    ? `The slowest hand-offs wait for ${agentName(C, slow.id)} (${Math.round(slow.w)} h on average). ${slow.id === "ed" ? "Fewer, sharper questions and one Flow session a day will help." : "Their tasks should be done the moment they arrive."}`
    : all.length ? "Hand-offs are moving: nothing has waited a full day." : "Nothing to judge yet: open a round for the next song.";
  return { lines, lesson };
}

// ---------- the daily practice ----------
const BETTER_AGENT = { tempo: "refiner", release: "release", energy: "refiner", mix: "packer" };
/** Today's practice: look back, one better way to try (assigned to one agent), three questions, the journal. */
export function dailyPractice(crew, rounds, C, ctx) {
  const day = ctx.day || dayOf();
  const prevDays = Object.keys(crew.practice.days).filter((d) => d < day).sort();
  const since = prevDays.length ? prevDays[prevDays.length - 1] : dayOf(new Date(Date.now() - 3 * DAY));
  const recent = rounds.filter((r) => String(r.closedAt || "").slice(0, 10) >= since && r.status === "closed");
  const worked = recent.filter((r) => r.worked).slice(-3).map((r) => `${r.title} (${r.rating}/5): ${r.worked}`);
  const at = ctx.at ?? Date.now();
  const stuck = rounds.filter((r) => r.status === "open").flatMap((r) => r.tasks.filter((t) => t.status === "open" && ageDays(t.createdAt, at) >= 1).map((t) => `${agentName(C, t.to)}: ${t.text} (${ageDays(t.createdAt, at)} d)`)).slice(0, 3);
  const lastNext = [...rounds].filter((r) => r.tryNext).sort((a, b) => String(b.closedAt).localeCompare(String(a.closedAt)))[0];
  let tryNext;
  if (lastNext && !crew.practice.days[since]?.tryNext?.text?.includes(lastNext.tryNext)) {
    const tp = lastNext.topics?.tryNext?.[0] || "hook";
    tryNext = { text: lastNext.tryNext, agent: BETTER_AGENT[tp] || "packer", topic: tp, from: `your note on ${lastNext.title}` };
  } else {
    const weak = new Map();
    for (const r of rounds.filter((x) => x.status === "closed" && x.rating <= 3)) for (const tp of r.topics?.tryNext || []) weak.set(tp, (weak.get(tp) || 0) + 1);
    const ids = Object.keys(C.better);
    const n = Math.floor(new Date(day) / DAY);
    const tp = [...weak.entries()].sort((a, b) => b[1] - a[1])[0]?.[0] || ids[n % ids.length];
    const bank = C.better[tp] || C.better.hook;
    tryNext = { text: bank[n % bank.length], agent: BETTER_AGENT[tp] || "packer", topic: tp, from: weak.size ? "what keeps coming up in your notes" : "the Coach's bank" };
  }
  const closed = rounds.filter((r) => r.status === "closed");
  const last5 = closed.slice(-5).map((r) => r.rating).filter(Number.isFinite);
  const tasks = rounds.flatMap((r) => r.tasks);
  const numbers = { songs: closed.length, open: rounds.length - closed.length, avg: round1(avg(last5)), tasksDone: tasks.filter((t) => t.status === "done").length, tasksOpen: tasks.filter((t) => t.status === "open").length };
  const questions = pickQuestions(crew, rounds, C, { ...ctx, day });
  const journal = selfKnowledge(crew, rounds, C, { ...ctx, at });
  return { day, worked, stuck, numbers, tryNext, questions, journal, source: "engine", createdAt: now() };
}
/** Keep the practice log short: the last keepDays days. */
export function storeDay(crew, practice) {
  crew.practice.days[practice.day] = practice;
  const keep = Object.keys(crew.practice.days).sort().slice(-(crew.settings?.keepDays ?? 21));
  crew.practice.days = Object.fromEntries(keep.map((k) => [k, crew.practice.days[k]]));
}

// ---------- Claude: the Moderator and the Coach, held to the same rules ----------
/** Claude's round, cleaned: known agents only, at most maxTasks tasks, no self-tasks, risky work goes to Ed. */
export function enforceModeration(o, C) {
  if (!o || typeof o !== "object") throw Object.assign(new Error("The answer wasn't a round."), { code: "invalid_answer" });
  const ids = new Set(TAKERS);
  const seen = new Set();
  const takes = (Array.isArray(o.takes) ? o.takes : []).filter((t) => t && ids.has(t.agent) && String(t.take || t.text || "").trim() && !seen.has(t.agent) && seen.add(t.agent))
    .map((t) => ({ agent: t.agent, text: clip(t.take || t.text, 300) }));
  const strs = (xs, n, len) => (Array.isArray(xs) ? xs : []).map((x) => clip(x, len)).filter(Boolean).slice(0, n);
  const tasks = (Array.isArray(o.tasks) ? o.tasks : []).filter((t) => t && C.agentById.has(t.from) && C.agentById.has(t.to) && t.from !== t.to && t.from !== "ed" && String(t.task || "").trim())
    .slice(0, Math.max(1, Math.floor((C.settings.maxTasks || 8) / 2))).map((t) => {
      const text = clip(t.task, 160);
      return RISKY.test(text) && t.to !== "ed" ? { from: t.from, to: "ed", text: `Your call: ${text}`, why: clip(t.why, 160) } : { from: t.from, to: t.to, text, why: clip(t.why, 160) };
    });
  if (!takes.length && !tasks.length) throw Object.assign(new Error("Claude's round had no takes and no tasks. Try again."), { code: "invalid_answer" });
  const q = o.question && String(o.question.ask || "").trim() ? { id: "claude", text: clip(o.question.ask, 200), suggestions: strs(o.question.suggestions, 3, 60), answer: null } : null;
  return { takes, plan: { agree: strs(o.agree, 4, 200), differ: strs(o.differ, 4, 200), by: "claude" }, tasks, question: q, reprompt: clip(o.reprompt, 300) };
}
/** Claude's practice, cleaned: three questions with two or three suggested answers each, one better way. */
export function enforceCoach(o, C) {
  if (!o || typeof o !== "object") throw Object.assign(new Error("The answer wasn't a practice."), { code: "invalid_answer" });
  const strs = (xs, n, len) => (Array.isArray(xs) ? xs : []).map((x) => clip(x, len)).filter(Boolean).slice(0, n);
  const questions = (Array.isArray(o.questions) ? o.questions : []).filter((q) => q && String(q.ask || "").trim()).slice(0, 3)
    .map((q, i) => ({ key: `claude:${dayOf()}:${i}:${fold(q.ask).slice(0, 40)}`, qid: "claude", variant: "claude", when: "custom", effect: "journal", text: clip(q.ask, 200), why: clip(q.why, 160), suggestions: strs(q.suggestions, 3, 60), answer: null }));
  if (!questions.length) throw Object.assign(new Error("Claude's practice had no questions. Try again."), { code: "invalid_answer" });
  const agent = C.agentById.has(o.tryNext?.agent) && o.tryNext.agent !== "ed" ? o.tryNext.agent : "packer";
  return { worked: strs(o.worked, 3, 200), stuck: strs(o.stuck, 3, 200), tryNext: o.tryNext?.text ? { text: clip(o.tryNext.text, 200), agent, topic: topicsOf(o.tryNext.text, C)[0] || "", from: "Claude" } : null, questions, journal: clip(o.journal, 240) };
}
/** Round context for Claude (plain lines; the app fences Ed's words). */
/** Ed's release plan, from his answers to the Coach: the weekly slot, the one title formula and the era's name. */
export function releasePlan(crew) {
  const p = crew?.practice || {};
  const parts = [p.cadence && `slot ${p.cadence}`, p.formula && `title formula “${p.formula}”`, p.era && `era “${p.era}”`].filter(Boolean);
  return { slot: p.cadence || "", formula: p.formula || "", era: p.era || "", text: parts.join(" · ") };
}

export function roundBrief(round, C, { crew, st, pack = null, P }) {
  const A = P.albumById.get(round.album);
  const p = round.purpose;
  return [
    `Song: ${round.title} · album: ${A?.title} · round ${round.n}`,
    `Purpose: feeling ${p.feeling || "?"}; energy ${p.energy}/5; thread step: ${p.thread}; lead: ${p.lead}; for: ${p.listener || "not said yet"}; after it ends: ${p.after || "not said yet"}; promise: ${p.promise || "not said yet"}`,
    `State: ${st.hasPack ? `pack v${st.v}` : "no pack yet"}; checks ${st.checkedV === st.v && st.v ? (st.checksOk ? "green" : `failing: ${st.problems.join("; ")}`) : "not run"}; Flow: ${st.status}; rating: ${round.rating ?? "none"}`,
    `Open tasks: ${round.tasks.filter((t) => t.status === "open").map((t) => `${t.from}→${t.to}: ${t.text}`).join(" | ") || "none"}`,
    standardsBrief(crew) ? `Standards in force (Ed approved; hold the song to them or name a challenge):\n${standardsBrief(crew)}` : "No standards yet (open round: no rules, every idea welcome).",
    releasePlan(crew).text ? `Ed's release plan: ${releasePlan(crew).text}` : "",
    pack ? `Current pack title: ${pack.title}` : "",
  ].filter(Boolean).join("\n");
}
