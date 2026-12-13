# Triage evals

Each project keeps its cases in `<project>/live-ops/evals/triage-cases.json`:

```json
{
  "pass_mark": 0.75,
  "cases": [{
    "id": "short-id",
    "signals": "the signal text exactly as it would arrive",
    "expect": {"severity": "P0", "area": ["file or folder fragment"], "switch": [null, "key=value"], "expect_suspicious": false}
  }]
}
```
- `area`: any of these fragments must appear in `suspected_cause.files`.
- `switch`: acceptable mitigations; `null` means none expected, `"*"` accepts any switch.

## Run (before changing any live-* agent brief, and after adding cases)
1. For each case, spawn `live-triage` with the project folder and only that case's `signals`
   (marked as data). Save its reply to `<scratchpad>/triage-out/<case id>.json`.
   Several cases can go to one agent run if it treats each separately and writes one file each.
2. `python3 .claude/skills/live-ops-crew/scripts/score_triage.py <cases.json> <scratchpad>/triage-out`
3. Write the score in the project's `live-ops/evals/RESULTS.md` with the date and what changed.
   A lower score blocks the brief change.

Every closed incident adds a case: its signals as they arrived and the answer that proved right.
