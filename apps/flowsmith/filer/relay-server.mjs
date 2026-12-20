#!/usr/bin/env node
// A stand-in relay you can run anywhere Node runs (the tests use it; the real one is the Supabase Edge Function
// in supabase/functions/flowsmith-relay, which runs the same relay-core.js). Files live in a folder or in memory.
//   node filer/relay-server.mjs --port 8787 --dir ./relay-data
//   node filer/relay-server.mjs --owner   (prints a 2-hour owner token and stores only its hash)
import http from "node:http";
import { createHmac, randomBytes, timingSafeEqual } from "node:crypto";
import { mkdirSync, readFileSync, writeFileSync, existsSync, readdirSync, rmSync, statSync } from "node:fs";
import { join } from "node:path";
import { createRelay, ownerToken } from "./relay-core.js";

const safeKey = (s) => String(s).replace(/[^A-Za-z0-9_.-]/g, "_");

/** Records and blobs in memory (tests) or in a folder (kind/id.json, blobs/id). */
export function makeStore({ dir = null, base = () => "", secret = randomBytes(32) } = {}) {
  const mem = new Map(), blobs = new Map();
  const file = (kind, id) => join(dir, kind, `${safeKey(id)}.json`);
  const sign = (id, verb, exp) => createHmac("sha256", secret).update(`${verb}:${id}:${exp}`).digest("base64url");
  const store = {
    async get(kind, id) {
      if (!dir) { const v = mem.get(`${kind}/${id}`); return v ? structuredClone(v) : null; }
      try { return JSON.parse(readFileSync(file(kind, id), "utf8")); } catch { return null; }
    },
    async put(kind, id, obj) {
      const { _id, ...o } = obj;
      if (!dir) { mem.set(`${kind}/${id}`, structuredClone({ ...o, _id: id })); return; }
      mkdirSync(join(dir, kind), { recursive: true }); writeFileSync(file(kind, id), JSON.stringify({ ...o, _id: id }));
    },
    async del(kind, id) { if (!dir) mem.delete(`${kind}/${id}`); else rmSync(file(kind, id), { force: true }); },
    async list(kind) {
      if (!dir) return [...mem.entries()].filter(([k]) => k.startsWith(`${kind}/`)).sort(([a], [b]) => a.localeCompare(b)).map(([, v]) => structuredClone(v));
      const d = join(dir, kind); if (!existsSync(d)) return [];
      return readdirSync(d).sort().map((f) => { try { return JSON.parse(readFileSync(join(d, f), "utf8")); } catch { return null; } }).filter(Boolean);
    },
    async signUpload(id) { const exp = Date.now() + 3600e3; return { url: `${base()}/blob/${encodeURIComponent(id)}?exp=${exp}&sig=${sign(id, "PUT", exp)}`, method: "PUT", headers: { "content-type": "application/octet-stream" } }; },
    async signDownload(id) { const exp = Date.now() + 3600e3; return { url: `${base()}/blob/${encodeURIComponent(id)}?exp=${exp}&sig=${sign(id, "GET", exp)}`, method: "GET" }; },
    async hasBlob(id) { return dir ? existsSync(join(dir, "blobs", safeKey(id))) : blobs.has(id); },
    async delBlob(id) { if (dir) rmSync(join(dir, "blobs", safeKey(id)), { force: true }); else blobs.delete(id); },
    // used by the HTTP layer below
    _check(id, verb, exp, sig) { if (!(Number(exp) > Date.now())) return false; const a = Buffer.from(sign(id, verb, exp)), b = Buffer.from(String(sig || "")); return a.length === b.length && timingSafeEqual(a, b); },
    _putBlob(id, buf) { if (dir) { mkdirSync(join(dir, "blobs"), { recursive: true }); writeFileSync(join(dir, "blobs", safeKey(id)), buf); } else blobs.set(id, Buffer.from(buf)); },
    _getBlob(id) { if (dir) { const p = join(dir, "blobs", safeKey(id)); return existsSync(p) ? readFileSync(p) : null; } return blobs.get(id) || null; },
  };
  return store;
}

const readBody = (req, max = 60 * 1024 * 1024) => new Promise((ok, no) => {
  const parts = []; let n = 0;
  req.on("data", (c) => { n += c.length; if (n > max) { no(Object.assign(new Error("too large"), { status: 413 })); req.destroy(); } else parts.push(c); });
  req.on("end", () => ok(Buffer.concat(parts))); req.on("error", no);
});

/** Start a relay on 127.0.0.1 (port 0 = any free port). Returns { url, store, relay, close, now } */
export async function startRelay({ port = 0, host = "127.0.0.1", dir = null, origins = [], now = () => new Date() } = {}) {
  let url = "";
  const store = makeStore({ dir, base: () => url });
  const relay = createRelay({ store, now, origins });
  const server = http.createServer(async (req, res) => {
    try {
      const u = new URL(req.url, "http://x");
      const m = u.pathname.match(/^\/blob\/([^/]+)$/);
      if (m) {
        const id = decodeURIComponent(m[1]);
        if (!store._check(id, req.method, u.searchParams.get("exp"), u.searchParams.get("sig"))) { res.writeHead(403).end("expired or wrong link"); return; }
        if (req.method === "PUT") { store._putBlob(id, await readBody(req)); res.writeHead(200).end("ok"); return; }
        const b = store._getBlob(id); if (!b) { res.writeHead(404).end(); return; }
        res.writeHead(200, { "content-type": "application/octet-stream", "content-length": b.length }).end(b); return;
      }
      const raw = req.method === "POST" ? await readBody(req, 1024 * 1024) : Buffer.alloc(0);
      let body = null; if (raw.length) { try { body = JSON.parse(raw.toString("utf8")); } catch { res.writeHead(400).end("{\"error\":\"not JSON\"}"); return; } }
      const out = await relay.handle({ method: req.method, path: u.pathname, query: Object.fromEntries(u.searchParams), headers: req.headers, json: body });
      res.writeHead(out.status, out.headers).end(out.body);
    } catch (e) { res.writeHead(e.status || 500).end(JSON.stringify({ error: e.message })); }
  });
  await new Promise((ok) => server.listen(port, host, ok));
  url = `http://${host}:${server.address().port}`;
  return { url, store, relay, close: () => new Promise((ok) => server.close(ok)), server };
}

/** An owner token for this stand-in relay (the token is returned once; only its hash is stored). */
export async function addOwner(store, opts) {
  const o = await ownerToken(opts);
  await store.put("token", o.hash, o.record);
  return o.token;
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const arg = (k, d) => { const i = process.argv.indexOf(k); return i > 0 ? process.argv[i + 1] : d; };
  const dir = arg("--dir", "relay-data");
  if (process.argv.includes("--owner")) { const store = makeStore({ dir }); console.log(await addOwner(store, { name: "local owner", hours: 2 })); process.exit(0); }
  const r = await startRelay({ port: Number(arg("--port", 8787)), dir, host: arg("--host", "127.0.0.1") });
  console.log(`FLOWSMITH relay (stand-in) on ${r.url}, data in ${dir}`);
}
