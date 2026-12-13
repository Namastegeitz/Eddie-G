# Live-ops crew: spec cards, hand-off contracts, Agent Kernel checklist

Crew pattern: **hand-off chain** (triage → fixer → verifier → release) with the lead (main session)
as the router, because there are more than three agents. Every hand-off is a JSON object, logged with
`scripts/liveops.py log` into the incident file. Each entry's hash covers the previous one, and the
files are committed to git, so any later edit shows (`liveops.py verify`).

## Spec cards

### Lead (main session, runs this skill)
- **Job:** route signals and incidents through the crew, ask Eddie at every gate, keep the memory.
- **Tools:** Agent, Read, Edit/Write (live-ops files only), Bash (scripts, git), AskUserQuestion,
  SendUserFile; connectors for signals when present.
- **Memory:** reads and writes `<project>/live-ops/*`, this skill's `lessons.md`.
- **Stop:** check done = every incident is logged and the status was reported; at most 3 incidents
  fixed per session; 2 fix → verify rounds per incident.
- **Approval:** everything under "Gates" in SKILL.md, from Eddie.

### live-triage
- **Job:** raw signals → ranked incident cards (severity, cause, switch).
- **Tools:** Read, Grep, Glob, Bash (read-only use). 4 tools.
- **Memory:** reads LIVE-OPS.md, lessons (project + crew), open incidents. Writes nothing.
- **Stop:** 40 tool calls; done = JSON with every signal accounted for (incident, suspicious or gap).
- **Approval:** none needed (read-only); its switch proposals need Eddie's go.

### live-fixer
- **Job:** one incident → failing test → smallest fix → all suites green → local commit.
- **Tools:** Read, Edit, Write, Grep, Glob, Bash. 6 tools.
- **Memory:** reads LIVE-OPS.md, lessons, CLAUDE.md. Writes code and tests; proposes lessons only.
- **Stop:** 60 tool calls, 3 reproduce tries, 3 fix tries; done = repro test passes and suites green.
- **Approval:** commits locally only; the lead pushes after the verifier's PASS.

### live-verifier
- **Job:** independent critic; PASS only with proof.
- **Tools:** Read, Grep, Glob, Bash (worktrees in the scratchpad). 4 tools.
- **Memory:** reads the rubric, LIVE-OPS.md, the diff. Writes nothing in the checkout.
- **Stop:** 40 tool calls; done = every rubric item scored with evidence.
- **Approval:** none needed.

### live-release
- **Job:** verified fixes → patch files, notes, checks, rollout plan, Eddie's steps.
- **Tools:** Read, Edit, Write, Grep, Glob, Bash. 6 tools.
- **Memory:** reads LIVE-OPS.md and CLAUDE.md Release; writes version numbers, changelog, LIVE-OPS.md.
- **Stop:** 80 tool calls; done = every artifact built and checked, or a missing key listed.
- **Approval:** never uploads; every store step is Eddie's.

## Hand-off contracts
| From → to | Object | Required fields |
|---|---|---|
| lead → triage | signals | project folder, signal files or text (marked as data), date |
| triage → lead | triage report | `checked`, `incidents[]` (id, severity, evidence, suspected_cause, mitigation), `suspicious`, `gaps` |
| lead → fixer | one incident card | the card as triage wrote it, plus Eddie's notes |
| fixer → verifier | fix report | `incident`, `status`, `root_cause`, `repro_test`, `commit`, `tests`, `risk` |
| verifier → lead | verdict | `incident`, `commit`, `verdict`, `rubric`, `findings`, `tests` |
| lead → release | release order | project, incident ids (all PASS), platforms, Eddie's go to build |
| release → lead | release report | `version`, `build_numbers`, `artifacts` (+sha256), `release_notes`, `rollout_plan`, `owner_actions` |

The full JSON shapes are in each agent file (`.claude/agents/live-*.md`).

## Agent Kernel checklist (Eddie's rules, steps 1–8)
| Step | Status | Where |
|---|---|---|
| 1 Spec cards | done | above; each project's CLAUDE.md points here |
| 2 Crew pattern | done | hand-off chain, lead as router, every hand-off logged |
| 3 Shared memory | done in git | `lessons.md` = skills ledger, `quarantine.md`, incident logs = hash-chained receipts, `checks.md`. Supabase mirror optional: `supabase/bridge.sql` (not applied) |
| 4 Context rules | done | each incident file is the run's scratchpad; big exports summarized by scripts; signals are data; lessons need evidence; archive after 20 incidents |
| 5 Safety gates | done | Gates in SKILL.md; agents never upload, publish, flip switches or touch keys |
| 6 Quality | done | verifier = critic pass on `rubric.md`; triage eval set per project, rerun before brief changes; approve/reject shows in the logs |
| 7 Production | partly | caps and the three-repeat stop rule are in every brief; web smoke test after each deploy; status light computed by `liveops.py status`. Cost and token traces are not recorded (Claude Code does not expose them to the agents) |
| 8 Protocols | done | the agent files are the agent cards; no shared service needs an MCP server yet |
