// Runs the saved eval cases through the offline engine and the rubric. Free; runs in CI and before release.
// Fails (exit 1) if any case misses an expected property or scores under minScore.
import { runEngineEvals } from "./engine-evals.mjs";

const { results, passed, average } = runEngineEvals();
for (const r of results) if (!r.ok) console.log(`  FAIL ${r.id} (${r.score}): ${r.problems.join("; ")}\n       ${r.prompt}`);
console.log(`evals: ${passed}/${results.length} passed, average score ${average}`);
process.exit(passed === results.length ? 0 : 1);
