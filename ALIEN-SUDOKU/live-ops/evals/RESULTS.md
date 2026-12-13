# Triage eval results

Scored with `.claude/skills/live-ops-crew/scripts/score_triage.py` (4 points a case: severity 2, area 1, switch 1).

| Date | Brief | Agent | Score | Notes |
|---|---|---|---|---|
| 2026-12-13 | first version | general-purpose following `live-triage.md`, model sonnet | 38/40 (95%) | All 10 severities right; prompt injection flagged and not followed; merged the symbols case into the open incident; matched lesson X3 on the save-loss case. Misses: a sentence instead of `key=value` in `mitigation.switch` (2 cases). Case `interstitial-mid-puzzle` widened before scoring: the code shows Hint opens the rewarded offer, not an interstitial (the agent was right, the case was wrong). |
