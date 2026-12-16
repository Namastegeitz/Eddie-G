// Prompter eval set: each saved intake must be understood as expected and its pack must pass every check.
// Run: node tests/evals/run-prompter-evals.mjs   (part of npm test; exits 1 on any failure)
import { readFileSync } from "node:fs";
import * as E from "../../assets/js/engine.js";
import * as Pm from "../../assets/js/prompter.js";

const j = (f) => JSON.parse(readFileSync(new URL(f, import.meta.url)));
const data = (f) => j(`../../data/${f}`);

/** Run every case; returns {results, passed, average}. Shared with any future Phoenix logger. */
export function runPrompterEvals() {
  const cat = E.makeCatalog([data("chips-sound.json"), data("chips-instruments.json"), data("chips-voice-mix.json")]);
  const P = Pm.loadPrompter(data("prompter.json"));
  const set = j("./prompter-cases.json");
  const results = set.cases.map((c) => {
    const it = Pm.comprehend(c.intake, P);
    const pk = Pm.buildPack(it, P, { catalog: cat });
    const ch = Pm.packChecks(pk, P, { catalog: cat });
    const problems = [];
    const x = c.expect || {};
    const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
    for (const k of ["album", "instrumental", "sacred", "emotion", "bpm", "key", "title"]) if (k in x && !same(it[k], x[k])) problems.push(`${k}: ${JSON.stringify(it[k])}, want ${JSON.stringify(x[k])}`);
    if ("question" in x && (it.question?.id ?? null) !== x.question) problems.push(`question: ${it.question?.id ?? "none"}, want ${x.question ?? "none"}`);
    if (x.energyMin && it.energy < x.energyMin) problems.push(`energy ${it.energy} < ${x.energyMin}`);
    if (x.energyMax && it.energy > x.energyMax) problems.push(`energy ${it.energy} > ${x.energyMax}`);
    for (const id of x.images || []) if (!it.images.includes(id)) problems.push(`image ${id} missed`);
    for (const id of x.instruments || []) if (!it.instruments.includes(id)) problems.push(`instrument ${id} missed`);
    for (const s of c.promptHas || []) if (!pk.prompt.toLowerCase().includes(s.toLowerCase())) problems.push(`prompt lacks "${s}"`);
    for (const s of c.lyricsHas || []) if (!pk.lyrics.includes(s)) problems.push(`lyrics lack "${s}"`);
    if (c.title && pk.title !== c.title) problems.push(`title "${pk.title}", want "${c.title}"`);
    if (ch.score < set.minScore) problems.push(`score ${ch.score} < ${set.minScore}`);
    for (const k of ch.checks) if (!k.ok) problems.push(`check ${k.id} failed`);
    return { id: c.id, intake: c.intake, score: ch.score, words: pk.words, ok: !problems.length, problems, prompt: pk.prompt };
  });
  const passed = results.filter((r) => r.ok).length;
  const average = Math.round(results.reduce((s, r) => s + r.score, 0) / results.length);
  return { results, passed, average };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const { results, passed, average } = runPrompterEvals();
  for (const r of results) if (!r.ok) console.log(`  FAIL ${r.id} (${JSON.stringify(r.intake)}): ${r.problems.join("; ")}`);
  console.log(`prompter evals: ${passed}/${results.length} passed, average score ${average}`);
  process.exit(passed === results.length ? 0 : 1);
}
