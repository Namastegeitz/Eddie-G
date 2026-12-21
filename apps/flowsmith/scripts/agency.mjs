// The agency board: who does what, Ed's instructions still in force, the work order and the latest handoffs.
// Every Claude session runs it first; the daily report reads it. Data: agency/board.json + agency/handoffs/*.md (never published).
// Usage: npm run board [-- --short | --json | --check | --fetch]
//   --short  what waits on Ed, the work order and directives from the last 3 days (for the daily report)
//   --check  validate the board and the handoffs (exit 1 on a problem; npm test runs it)
//   --fetch  git fetch the work branch first, so "behind" is current
import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
export const BOARD = path.join(ROOT, "agency", "board.json"); // not in data/: publishing copies data/*.json to the public site
export const HANDOFFS = path.join(ROOT, "agency", "handoffs");
export const BRANCH = "claude/ai-music-google-flow-app-fup0ia";
const DIRECTIVE_STATUS = ["active", "superseded", "done"];
const QUEUE_STATUS = ["open", "doing", "waiting", "blocked", "hold", "done"];
const HANDOFF_PARTS = ["Did", "Verified", "Next"];

export function loadBoard(file = BOARD) { return JSON.parse(fs.readFileSync(file, "utf8")); }

/** Handoffs, newest first: { file, date, session, title, parts: { Did: "...", ... } }. */
export function loadHandoffs(dir = HANDOFFS) {
  let names = []; try { names = fs.readdirSync(dir).filter((n) => n.endsWith(".md")); } catch { return []; }
  return names.sort().reverse().map((file) => {
    const text = fs.readFileSync(path.join(dir, file), "utf8");
    const parts = {}; let cur = null;
    for (const line of text.split(/\r?\n/)) {
      const h = line.match(/^##\s+(.+?)\s*$/);
      if (h) { cur = h[1]; parts[cur] = ""; continue; }
      if (cur) parts[cur] += (parts[cur] ? "\n" : "") + line;
    }
    for (const k of Object.keys(parts)) parts[k] = parts[k].trim();
    return { file, date: file.slice(0, 10), session: (text.match(/^session:\s*(.+)$/m) || [])[1]?.trim() || "", title: (text.match(/^#\s+(.+)$/m) || [])[1]?.trim() || file, parts };
  });
}

/** Everything wrong with the board and the handoffs (an empty list = fine). */
export function checkAgency(b, handoffs = []) {
  const p = [];
  if (b?.format !== "flowsmith.agency/1") p.push("format must be flowsmith.agency/1");
  const dupes = (xs, what) => { const seen = new Set(); for (const x of xs) { if (seen.has(x.id)) p.push(`${what} id ${x.id} is used twice`); seen.add(x.id); } };
  const team = b.team || [], dirs = b.directives || [], queue = b.queue || [];
  dupes(team, "team"); dupes(dirs, "directive"); dupes(queue, "queue");
  const who = new Set(team.map((t) => t.id)), byId = new Map(dirs.map((d) => [d.id, d]));
  for (const t of team) if (!t.id || !t.name || !t.role || !t.reach) p.push(`team ${t.id || "?"}: needs id, name, role and reach`);
  for (const d of dirs) {
    if (!DIRECTIVE_STATUS.includes(d.status)) p.push(`${d.id}: status must be ${DIRECTIVE_STATUS.join(", ")}`);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(d.date || "")) p.push(`${d.id}: date must be YYYY-MM-DD`);
    if (!who.has(d.from)) p.push(`${d.id}: from "${d.from}" isn't on the team`);
    if (d.via && !who.has(d.via)) p.push(`${d.id}: via "${d.via}" isn't on the team`);
    if (!d.topic || !String(d.says || "").trim()) p.push(`${d.id}: needs a topic and what it says`);
    if (d.status === "superseded" && !byId.get(d.supersededBy)?.supersedes?.includes(d.id)) p.push(`${d.id}: superseded, but no directive says it supersedes it`);
    for (const s of d.supersedes || []) if (byId.get(s)?.status !== "superseded") p.push(`${d.id}: supersedes ${s}, which must exist and be marked superseded`);
  }
  // the clash rule: one active instruction per topic, never an old and a new one both in force
  const topics = new Map();
  for (const d of dirs.filter((x) => x.status === "active")) { if (topics.has(d.topic)) p.push(`two active directives on "${d.topic}": ${topics.get(d.topic)} and ${d.id} (mark the older one superseded)`); topics.set(d.topic, d.id); }
  const qIds = new Set(queue.map((q) => q.id));
  for (const q of queue) {
    if (!QUEUE_STATUS.includes(q.status)) p.push(`${q.id}: status must be ${QUEUE_STATUS.join(", ")}`);
    if (!who.has(q.owner)) p.push(`${q.id}: owner "${q.owner}" isn't on the team`);
    if (!String(q.what || "").trim()) p.push(`${q.id}: says nothing`);
    for (const a of q.after || []) if (!qIds.has(a)) p.push(`${q.id}: after ${a}, which isn't in the queue`);
  }
  for (const h of handoffs) {
    if (!/^\d{4}-\d{2}-\d{2}-[a-z0-9-]+\.md$/.test(h.file)) p.push(`handoff ${h.file}: name it YYYY-MM-DD-<who>-<what>.md`);
    if (!h.session) p.push(`handoff ${h.file}: needs a "session:" line`);
    for (const part of HANDOFF_PARTS) if (!h.parts[part]) p.push(`handoff ${h.file}: needs a "## ${part}" section`);
  }
  // privacy: no phone numbers, email addresses or tokens on the board or in handoffs
  const text = JSON.stringify(b) + handoffs.map((h) => JSON.stringify(h.parts)).join("");
  if (/\+?\d[\d ().-]{8,}\d/.test(text.replace(/\d{4}-\d{2}-\d{2}(T[\d:.]+Z?)?/g, ""))) p.push("something like a phone number is on the board or in a handoff");
  if (/[\w.+-]+@[\w-]+\.[\w.]+/.test(text)) p.push("an email address is on the board or in a handoff");
  if (/\b(sk-|eyJ)[A-Za-z0-9_-]{16,}/.test(text)) p.push("something like a key or token is on the board or in a handoff");
  return p;
}

function gitSync() {
  try {
    const [ahead, behind] = execFileSync("git", ["rev-list", "--left-right", "--count", `HEAD...origin/${BRANCH}`], { cwd: ROOT, encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] }).trim().split(/\s+/).map(Number);
    return behind ? `${behind} commit(s) behind origin: merge before you build (git merge origin/${BRANCH})` : ahead ? `${ahead} commit(s) not pushed yet` : "up to date with origin";
  } catch { return "branch sync unknown (run with --fetch)"; }
}

/** The board as text. short: for the daily report. */
export function boardText(b, handoffs, { short = false, today = new Date().toISOString().slice(0, 10), sync = "" } = {}) {
  const name = (id) => b.team.find((t) => t.id === id)?.name || id;
  const out = [];
  out.push(`FLOWSMITH agency board (updated ${b.updated})${sync ? ` · ${sync}` : ""}`);
  const waiting = b.queue.filter((q) => q.owner === "ed" && ["waiting", "open", "blocked"].includes(q.status));
  out.push("", `WAITING ON ED (${waiting.length})`);
  for (const q of waiting) out.push(`  ${q.id} ${q.what}${q.evidence ? `\n       (${q.evidence})` : ""}`);
  out.push("", "WORK ORDER");
  for (const q of b.queue.filter((x) => x.status !== "done")) out.push(`  ${q.id} [${q.status}] ${name(q.owner)}: ${q.what}${q.after?.length ? ` (after ${q.after.join(", ")})` : ""}`);
  const days = (d) => (new Date(today) - new Date(d)) / 864e5;
  const active = b.directives.filter((d) => d.status === "active").filter((d) => !short || days(d.date) <= 3);
  out.push("", short ? `DIRECTIVES FROM THE LAST 3 DAYS (${active.length})` : `ACTIVE DIRECTIVES (${active.length}; newest wins, superseded ones are kept for the record)`);
  for (const d of active.sort((a, c) => c.date.localeCompare(a.date))) out.push(`  [${d.topic}] ${d.date} ${name(d.from)}${d.via ? ` via ${name(d.via)}` : ""}: ${d.says}`);
  if (!short) {
    out.push("", "TEAM AND HOW TO REACH THEM");
    for (const t of b.team) out.push(`  ${t.name}${t.ref ? ` (${t.ref})` : ""}: ${t.role} Reach: ${t.reach}`);
  }
  out.push("", "LATEST HANDOFFS");
  if (!handoffs.length) out.push("  none yet");
  for (const h of handoffs.slice(0, short ? 1 : 3)) out.push(`  ${h.date} ${h.title} [${h.file}]\n    Next: ${(h.parts.Next || "").split("\n").filter(Boolean).slice(0, 4).join(" | ")}`);
  return out.join("\n");
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const args = process.argv.slice(2);
  if (args.includes("--fetch")) { try { execFileSync("git", ["fetch", "-q", "origin", BRANCH], { cwd: ROOT, stdio: "ignore" }); } catch { /* offline */ } }
  const b = loadBoard(), hs = loadHandoffs();
  if (args.includes("--check")) {
    const p = checkAgency(b, hs);
    console.log(p.length ? p.map((x) => `  PROBLEM ${x}`).join("\n") : `agency board: ${b.team.length} on the team, ${b.directives.filter((d) => d.status === "active").length} active directives, ${b.queue.filter((q) => q.status !== "done").length} open in the work order, ${hs.length} handoffs, 0 problems`);
    process.exit(p.length ? 1 : 0);
  }
  if (args.includes("--json")) { console.log(JSON.stringify({ board: b, handoffs: hs }, null, 2)); process.exit(0); }
  console.log(boardText(b, hs, { short: args.includes("--short"), sync: gitSync() }));
}
