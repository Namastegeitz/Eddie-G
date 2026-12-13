# Live-ops fix rubric (the verifier's critic pass)

A fix ships only when every item is **yes**, with evidence written in the verdict.

| Item | Yes means | Evidence |
|---|---|---|
| `repro_proven` | The new test fails on the parent commit for the reported reason and passes on the fix. | Both runs: command, failing line, passing line. |
| `suites_green` | The project's full unit and end-to-end suites pass on the fix commit, run by the verifier. | Commands and counts. |
| `cause_matches` | The root cause explains the incident's evidence: stack frames, versions, platforms, devices. | One sentence linking cause to each piece of evidence. |
| `diff_clean` | Minimal and on topic; no skipped, deleted or loosened tests; no secrets; ids and storage keys unchanged; old saves load; no new permissions or data collection; no debug leftovers. | `git show --stat` and the lines checked. |
| `survives_attack` | One or two hostile inputs near the fix (empty, null, old save, offline, slow device, double tap) do not break it. | What was tried and what happened. |

Findings:
- **blocker**: fails an item above, or could lose saves, money or store standing. FAIL.
- **major**: likely to break something players use. FAIL.
- **minor**: style or a small follow-up. Can PASS; the lead lists it.
