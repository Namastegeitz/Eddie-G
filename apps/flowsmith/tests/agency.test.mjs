// The agency board (agency/board.json) and handoffs (agency/handoffs/): the real board must be clean, and the checks
// must catch the mistakes that lose instructions: two live directives on one topic, a dangling supersede, private details.
import { loadBoard, loadHandoffs, checkAgency, boardText } from "../scripts/agency.mjs";

let pass = 0, fail = 0;
const ok = (c, name) => { if (c) pass++; else { fail++; console.log("  FAIL", name); } };
const b = loadBoard(), hs = loadHandoffs();
const real = checkAgency(b, hs);
ok(real.length === 0, `the real board and handoffs are clean${real.length ? `: ${real.join("; ")}` : ""}`);
ok(b.team.some((t) => t.id === "ed") && b.directives.some((d) => d.status === "active"), "the board has Ed and his directives");
ok(hs.length >= 1 && hs.every((h) => h.parts.Did && h.parts.Next), "every handoff says what was done and what's next");
const copy = () => JSON.parse(JSON.stringify(b));
let x = copy(); x.directives.push({ ...x.directives.find((d) => d.status === "active"), id: "D-new" });
ok(checkAgency(x).some((p) => /two active directives/.test(p)), "an old and a new instruction both in force is caught");
x = copy(); x.directives.find((d) => d.status === "superseded").status = "active";
ok(checkAgency(x).some((p) => /two active directives on "album-4-sound"/.test(p)), "un-superseding Album 4's first direction is caught (the corrected one wins)");
x = copy(); x.directives[0].supersedes = ["D-nope"];
ok(checkAgency(x).some((p) => /D-nope/.test(p)), "superseding a directive that doesn't exist is caught");
x = copy(); x.directives[0].from = "stranger";
ok(checkAgency(x).some((p) => /isn't on the team/.test(p)), "a directive from someone not on the team is caught");
x = copy(); x.queue[0].after = ["Q99"];
ok(checkAgency(x).some((p) => /Q99/.test(p)), "a work-order step after a missing step is caught");
x = copy(); x.directives[0].says += " Call 856 555 0100.";
ok(checkAgency(x).some((p) => /phone/.test(p)), "a phone number on the board is caught");
x = copy(); x.team[0].reach += " me@example.com";
ok(checkAgency(x).some((p) => /email/.test(p)), "an email address on the board is caught");
ok(checkAgency(b, [{ file: "notes.md", session: "", parts: {} }]).length >= 4, "a handoff without a name, session, Did, Verified and Next is caught");
const t = boardText(b, hs, { today: b.updated });
ok(t.includes("WAITING ON ED") && t.includes("WORK ORDER") && t.includes("ACTIVE DIRECTIVES") && t.includes("LATEST HANDOFFS"), "the board prints every section");
ok(!t.includes("mix pop, hip-hop and alt-rock Christmas on the same album"), "a superseded directive isn't shown as live");
const s = boardText(b, hs, { short: true, today: "2026-12-21" });
ok(s.length < t.length && !s.includes("TEAM AND HOW"), "the short board (for the daily report) leaves out the team");
console.log(`agency: ${pass} passed, ${fail} failed`);
if (fail) process.exit(1);
