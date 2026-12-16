// scripts/phoenix-evals.mjs against a stand-in Phoenix (the six REST endpoints it uses, with the required fields of
// Phoenix 23's OpenAPI). The real server was checked by hand: open-source Phoenix 23.0.0, `phoenix serve`.
import { createServer } from "node:http";
import { logToPhoenix } from "../scripts/phoenix-evals.mjs";
import { runEngineEvals } from "./evals/engine-evals.mjs";

let pass = 0, fail = 0;
const ok = (c, m) => { if (c) pass++; else { fail++; console.log("  FAIL " + m); } };

const db = { datasets: [], examples: [], experiments: [], runs: [], evals: [], auth: new Set() };
const need = (body, keys) => keys.filter((k) => body[k] === undefined || body[k] === null);
const server = createServer(async (req, res) => {
  let raw = ""; for await (const ch of req) raw += ch;
  const body = raw ? JSON.parse(raw) : {};
  const url = new URL(req.url, "http://x");
  const send = (code, data) => { res.writeHead(code, { "content-type": "application/json" }); res.end(JSON.stringify(data)); };
  db.auth.add(req.headers.authorization || "");
  let m;
  if (req.method === "GET" && url.pathname === "/v1/datasets") return send(200, { data: db.datasets.filter((d) => !url.searchParams.get("name") || d.name === url.searchParams.get("name")), next_cursor: null });
  if (req.method === "POST" && url.pathname === "/v1/datasets/upload") {
    const miss = need(body, ["name", "inputs"]); if (miss.length) return send(422, { detail: miss });
    let ds = db.datasets.find((d) => d.name === body.name);
    if (body.action === "create" || !body.action) { if (ds) return send(409, { detail: "exists" }); ds = { id: `ds${db.datasets.length + 1}`, name: body.name }; db.datasets.push(ds); }
    else if (!ds) return send(404, { detail: "no dataset" });
    body.inputs.forEach((input, i) => db.examples.push({ id: `ex${db.examples.length + 1}`, ds: ds.id, input, output: body.outputs?.[i], metadata: body.metadata?.[i] }));
    return send(200, { data: { dataset_id: ds.id, version_id: "v1" } });
  }
  if (req.method === "GET" && (m = url.pathname.match(/^\/v1\/datasets\/([^/]+)\/examples$/))) return send(200, { data: { dataset_id: m[1], version_id: "v1", examples: db.examples.filter((e) => e.ds === m[1]) } });
  if (req.method === "POST" && (m = url.pathname.match(/^\/v1\/datasets\/([^/]+)\/experiments$/))) { const e = { id: `exp${db.experiments.length + 1}`, dataset_id: m[1], ...body }; db.experiments.push(e); return send(200, { data: e }); }
  if (req.method === "POST" && (m = url.pathname.match(/^\/v1\/experiments\/([^/]+)\/runs$/))) {
    const miss = need(body, ["dataset_example_id", "output", "repetition_number", "start_time", "end_time"]); if (miss.length) return send(422, { detail: miss });
    const r = { id: `run${db.runs.length + 1}`, experiment: m[1], ...body }; db.runs.push(r); return send(200, { data: { id: r.id } });
  }
  if (req.method === "POST" && url.pathname === "/v1/experiment_evaluations") {
    const miss = need(body, ["experiment_run_id", "name", "annotator_kind", "start_time", "end_time"]); if (miss.length) return send(422, { detail: miss });
    db.evals.push(body); return send(200, { data: { id: `ev${db.evals.length}` } });
  }
  send(404, { detail: `no route ${req.method} ${url.pathname}` });
});
await new Promise((r) => server.listen(0, "127.0.0.1", r));
const base = `http://127.0.0.1:${server.address().port}`;

try {
  const full = runEngineEvals();
  const part = { ...full, results: full.results.slice(0, 20) };
  const a = await logToPhoenix({ base, key: "test-key", run: part });
  ok(db.datasets.length === 1 && db.datasets[0].name === "flowsmith-evals", "first run creates the flowsmith-evals dataset");
  ok(db.examples.length === 20, "one example per case");
  ok(db.examples.every((e) => e.metadata?.case_id && e.input?.query && e.output?.expect), "examples hold the case id, the typed words and the expectations");
  const b = await logToPhoenix({ base, key: "test-key", run: full });
  ok(b.datasetId === a.datasetId && db.datasets.length === 1, "later runs reuse the dataset");
  ok(db.examples.length === 26, "new cases are appended, old ones not duplicated");
  ok(db.experiments.length === 2 && /^\d{4}-\d\d-\d\d v\d+\.\d+\.\d+/.test(db.experiments[1].name), `each run is an experiment named by date and version (${db.experiments[1].name})`);
  ok(db.experiments[1].metadata?.passed === full.passed && db.experiments[1].metadata?.average === full.average, "experiment metadata carries passed and average");
  const runs = db.runs.filter((r) => r.experiment === b.experimentId);
  ok(runs.length === 26 && runs.every((r) => r.output?.prompt?.length > 50 && r.repetition_number === 1), "26 runs, each storing its prompt");
  ok(new Set(runs.map((r) => r.dataset_example_id)).size === 26, "each run points at its own example");
  const evs = db.evals.filter((e) => runs.some((r) => r.id === e.experiment_run_id));
  const scores = evs.filter((e) => e.name === "score"), passes = evs.filter((e) => e.name === "pass");
  ok(scores.length === 26 && passes.length === 26 && evs.every((e) => e.annotator_kind === "CODE"), "a score and a pass evaluation per run, by code");
  ok(scores.every((e) => e.result.score >= 0 && e.result.score <= 1 && e.result.label === String(Math.round(e.result.score * 100))), "score is 0-1 with the 0-100 number as its label");
  ok(Math.round(scores.reduce((t, e) => t + e.result.score, 0) / 26 * 100) === full.average, "scores average to the eval average");
  ok(passes.every((e) => (e.result.score === 1) === (e.result.label === "pass") && e.result.explanation), "pass is 1/0 with an explanation");
  ok(db.auth.has("Bearer test-key") && db.auth.size === 1, "the key goes in a Bearer header on every call");
  ok(b.link === `${base}/datasets/${b.datasetId}/experiments`, "returns the experiments link");
  await logToPhoenix({ base, run: full });
  ok(db.auth.has(""), "without a key no Authorization header is sent (the cloud proxy adds the saved one)");
  let threw = false; try { await logToPhoenix({ base: "", run: full }); } catch (e) { threw = /PHOENIX_BASE_URL/.test(e.message); }
  ok(threw, "no address: a clear error, nothing sent");
  threw = false; try { await logToPhoenix({ base: base + "/nowhere", run: full }); } catch (e) { threw = /404/.test(e.message); }
  ok(threw, "a Phoenix error stops the run with the status in the message");
} finally { server.close(); }

console.log(`phoenix: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
