// The saved eval cases run through the offline engine and the rubric (free, no network).
// Used by run-engine-evals.mjs (CI, before release) and scripts/phoenix-evals.mjs (logs each run to Arize Phoenix).
import { readFileSync } from "node:fs";
import * as E from "../../assets/js/engine.js";

const here = new URL(".", import.meta.url);
const data = (f) => JSON.parse(readFileSync(new URL("../../data/" + f, here)));

/** Runs every case; returns per-case results plus the totals the reports quote. */
export function runEngineEvals() {
  const cat = E.makeCatalog(["chips-sound.json", "chips-instruments.json", "chips-voice-mix.json"].map(data));
  const blend = data("transitions.json");
  const { cases, minScore } = JSON.parse(readFileSync(new URL("cases.json", here)));
  const results = cases.map((c) => {
    const missingIds = c.chips.filter((id) => !cat.byId.has(id));
    const p = E.parseQuery(c.query, cat);
    const st = { ...E.blankState(), query: c.query, brief: p.rest, bpm: p.bpm, key: p.key || "", length: p.length || "2m", language: p.language || "English", vocals: p.vocals || "auto", chips: [...new Set([...p.chipIds, ...c.chips.filter((id) => cat.byId.has(id))])], mode: p.mode || "fusion", journey: p.genreOrder.map((id) => ({ id, bpm: null, trans: "", mood: "", note: "" })), glue: p.genreOrder.length > 1 ? ["gl-same-key"] : [] };
    const { prompt, lyrics } = E.buildPrompt(st, cat, blend);
    const crit = E.critique(prompt, lyrics, st, cat);
    const problems = [];
    if (missingIds.length) problems.push(`unknown chip ids ${missingIds.join(",")}`);
    for (const s of c.expect.includes || []) if (!prompt.toLowerCase().includes(s.toLowerCase())) problems.push(`missing "${s}"`);
    if (c.expect.vocals && c.expect.vocals !== "auto" && E.vocalIntent(st) !== c.expect.vocals) problems.push(`vocals ${E.vocalIntent(st)} != ${c.expect.vocals}`);
    if (c.expect.mode && E.blendMode(st, cat) !== c.expect.mode) problems.push(`mode ${E.blendMode(st, cat)} != ${c.expect.mode}`);
    if (!crit.checks.find((x) => x.id === "positive").ok) problems.push("negative wording");
    if (!crit.checks.find((x) => x.id === "artists").ok) problems.push("artist name");
    if (crit.score < minScore) problems.push(`score ${crit.score} < ${minScore}`);
    return { id: c.id, query: c.query, chips: c.chips, expect: c.expect, prompt, lyrics, score: crit.score, checks: crit.checks.map((x) => ({ id: x.id, ok: !!x.ok })), problems, ok: problems.length === 0 };
  });
  const passed = results.filter((r) => r.ok).length;
  const average = Math.round(results.reduce((t, r) => t + r.score, 0) / results.length);
  return { minScore, results, passed, average };
}
