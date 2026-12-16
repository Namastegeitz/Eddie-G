// Logs one run of the FLOWSMITH eval set to Arize Phoenix, so quality has a history you can chart.
// Free: works with the open-source Phoenix server (`phoenix serve`, http://localhost:6006) or a Phoenix Cloud
// free space. Nothing private is sent: only the saved eval cases (tests/evals/cases.json) and the prompts the
// offline engine writes for them.
//
//   PHOENIX_BASE_URL=http://localhost:6006 npm run phoenix
//   PHOENIX_BASE_URL=https://app.phoenix.arize.com/s/<space> npm run phoenix   (key from PHOENIX_API_KEY, or added
//   by the cloud session's network proxy when Eddie saved it as a network secret)
//
// The dataset "flowsmith-evals" holds one example per case (new cases are appended when cases.json grows). Each run
// is an experiment named "<date> v<version> <commit>": one experiment run per case (output = the prompt) with two
// code evaluations, "score" (the rubric's score as 0-1, labelled 0-100) and "pass" (1/0, problems as the explanation).
import { execSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { runEngineEvals } from "../tests/evals/engine-evals.mjs";

const BASE = (process.env.PHOENIX_BASE_URL || "").replace(/\/+$/, "");
const KEY = process.env.PHOENIX_API_KEY || "";
const DATASET = process.env.PHOENIX_DATASET || "flowsmith-evals";

export async function logToPhoenix({ base = BASE, key = KEY, dataset = DATASET, run = runEngineEvals(), name } = {}) {
  if (!base) throw new Error("set PHOENIX_BASE_URL to your Phoenix address (http://localhost:6006, or your Phoenix Cloud space link)");
  const api = async (method, path, body) => {
    const res = await fetch(base + path, {
      method,
      headers: { "content-type": "application/json", ...(key ? { authorization: `Bearer ${key}` } : {}) },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
    const text = await res.text();
    if (!res.ok) throw new Error(`${method} ${path} answered ${res.status}: ${text.slice(0, 300)}`);
    return text ? JSON.parse(text) : {};
  };

  // 1. The dataset: create it once, then append any case it doesn't have yet (matched by case id).
  const caseRow = (r) => ({ input: { case: r.id, query: r.query, chips: r.chips }, output: { expect: r.expect }, metadata: { case_id: r.id } });
  const upload = (action, rows) => api("POST", "/v1/datasets/upload?sync=true", {
    action, name: dataset,
    description: "FLOWSMITH saved eval cases: typed words and sound pads in, a Flow Music prompt out, scored by the rubric.",
    inputs: rows.map((x) => x.input), outputs: rows.map((x) => x.output), metadata: rows.map((x) => x.metadata),
  });
  const findDataset = async () => ((await api("GET", `/v1/datasets?name=${encodeURIComponent(dataset)}`)).data || []).find((d) => d.name === dataset) || null;
  const examples = async (id) => (await api("GET", `/v1/datasets/${id}/examples`)).data?.examples || [];
  let ds = await findDataset();
  if (!ds) { await upload("create", run.results.map(caseRow)); ds = await findDataset(); }
  if (!ds) throw new Error(`the dataset "${dataset}" wasn't created`);
  let exs = await examples(ds.id);
  const have = new Set(exs.map((e) => e.metadata?.case_id));
  const missing = run.results.filter((r) => !have.has(r.id));
  if (missing.length) { await upload("append", missing.map(caseRow)); exs = await examples(ds.id); }
  const byCase = new Map(exs.map((e) => [e.metadata?.case_id, e]));

  // 2. The experiment: one run per case, each with a score and a pass/fail evaluation.
  const version = (readFileSync(new URL("../assets/js/app.js", import.meta.url), "utf8").match(/const VERSION = "([^"]+)"/) || [])[1] || "?";
  let commit = "";
  try { commit = execSync("git rev-parse --short HEAD", { stdio: ["ignore", "pipe", "ignore"] }).toString().trim(); } catch {}
  const day = new Date().toISOString().slice(0, 10);
  const exp = (await api("POST", `/v1/datasets/${ds.id}/experiments`, {
    name: name || `${day} v${version}${commit ? ` ${commit}` : ""}`,
    description: `FLOWSMITH eval set: ${run.passed}/${run.results.length} passed, average score ${run.average}`,
    metadata: { app: "flowsmith", version, commit, passed: run.passed, cases: run.results.length, average: run.average, min_score: run.minScore },
    repetitions: 1,
  })).data;
  for (const r of run.results) {
    const ex = byCase.get(r.id);
    if (!ex) throw new Error(`case ${r.id} has no example in the dataset`);
    const at = new Date().toISOString();
    const done = (await api("POST", `/v1/experiments/${exp.id}/runs`, {
      dataset_example_id: ex.id, output: { prompt: r.prompt, lyrics: r.lyrics }, repetition_number: 1, start_time: at, end_time: at,
    })).data;
    const evaluation = (evalName, result) => api("POST", "/v1/experiment_evaluations", {
      experiment_run_id: done.id, name: evalName, annotator_kind: "CODE", start_time: at, end_time: at, result,
    });
    // 0-1 like "pass", so both share one chart in Phoenix; the label keeps the familiar 0-100 number.
    await evaluation("score", { score: r.score / 100, label: String(r.score) });
    await evaluation("pass", { score: r.ok ? 1 : 0, label: r.ok ? "pass" : "fail", explanation: r.problems.join("; ") || "all expectations met" });
  }
  return { datasetId: ds.id, experimentId: exp.id, name: exp.name || name, passed: run.passed, cases: run.results.length, average: run.average, link: `${base}/datasets/${ds.id}/experiments` };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  logToPhoenix().then((r) => {
    console.log(`phoenix: logged "${r.name}": ${r.passed}/${r.cases} passed, average score ${r.average}`);
    console.log(`phoenix: ${r.link}`);
  }).catch((e) => { console.error(`phoenix: ${e.message}`); process.exit(1); });
}
