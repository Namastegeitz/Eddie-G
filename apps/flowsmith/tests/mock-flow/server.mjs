// A stand-in for flowmusic.app, for testing the Resonara Conductor offline. It copies the parts the Conductor
// uses, as seen in Eddie's screenshots: the "Let's create..." box with + / settings / audio / send buttons, a
// session page where two takes appear, and a song page whose ⋯ menu has Download › MP3 / WAV. It also has
// traps: a music player bar at the bottom with its own ⋯ and song link, and "Try something new" song cards.
// It is NOT the real site; the real one may differ, which is why the Conductor can be taught a button.
//
//   import { startMockFlow } from "./mock-flow/server.mjs"; const m = await startMockFlow(8791);
//   m.config({ signedIn: false, editor: "contenteditable", creditsAfter: 99, genMs: 1500, unlabeledSend: false });
import { createServer } from "node:http";
import { readFileSync } from "node:fs";
import { randomUUID } from "node:crypto";

const here = new URL(".", import.meta.url);
const page = () => readFileSync(new URL("index.html", here), "utf8");
const mp3 = readFileSync(new URL("../fixtures/mock-take.mp3", here));
const TITLES = ["Neon Rain", "Glass Harbor", "Velvet Static", "Low Tide Lights", "Paper Satellites", "Midnight Ferry", "Copper Skyline", "Slow Comet", "Ghost Arcade", "Amber Signal", "Quiet Engine", "Night Bus Home", "Silver Hours", "Dust and Chrome", "Afterglow Lane", "Moth Radio", "Cold Brass", "Northern Wires", "Soft Machines", "Late Bloom", "Echo Garden", "Iron Lullaby"];

export async function startMockFlow(port) {
  const state = { cfg: { signedIn: true, editor: "contenteditable", creditsAfter: 999, genMs: 1500, unlabeledSend: false, linkEarly: false }, creates: [], sessions: new Map(), songs: new Map(), downloads: [] };
  const json = (res, code, obj) => { res.writeHead(code, { "content-type": "application/json", "cache-control": "no-store" }); res.end(JSON.stringify(obj)); };
  const body = (req) => new Promise((r) => { let b = ""; req.on("data", (c) => { b += c; }); req.on("end", () => { try { r(JSON.parse(b || "{}")); } catch { r({}); } }); });
  const server = createServer(async (req, res) => {
    const url = new URL(req.url, `http://127.0.0.1:${port}`);
    const p = url.pathname;
    if (p === "/api/config") return json(res, 200, state.cfg);
    if (p === "/api/session-state") return json(res, 200, { signedIn: state.cfg.signedIn });
    if (p === "/api/login" && req.method === "POST") { state.cfg.signedIn = true; return json(res, 200, { ok: true }); }
    if (p === "/api/create" && req.method === "POST") {
      const { prompt } = await body(req);
      if (!state.cfg.signedIn) return json(res, 401, { error: "Sign in to create" });
      if (state.creates.length >= state.cfg.creditsAfter) return json(res, 402, { error: "You're out of credits. Upgrade your plan to keep creating." });
      const sid = randomUUID();
      const ids = [randomUUID(), randomUUID()];
      const readyAt = Date.now() + state.cfg.genMs;
      ids.forEach((id, k) => state.songs.set(id, { id, title: TITLES[(state.songs.size + k) % TITLES.length], readyAt: readyAt + k * 300, sid }));
      state.sessions.set(sid, { prompt, ids });
      state.creates.push({ prompt, sid, ids, at: Date.now() });
      return json(res, 200, { sid });
    }
    let m;
    if ((m = /^\/api\/session\/([\w-]+)$/.exec(p))) {
      const s = state.sessions.get(m[1]); if (!s) return json(res, 404, {});
      return json(res, 200, { prompt: s.prompt, songs: s.ids.map((id) => { const x = state.songs.get(id); return { id, title: x.title, ready: Date.now() >= x.readyAt }; }) });
    }
    if ((m = /^\/api\/song\/([\w-]+)$/.exec(p))) {
      const x = state.songs.get(m[1]);
      if (!x) return json(res, 200, { id: m[1], title: "Angels in the Drill", ready: true, author: "someone else" });
      return json(res, 200, { id: x.id, title: x.title, ready: Date.now() >= x.readyAt, author: "Waisen" });
    }
    if ((m = /^\/audio\/([\w-]+)\.mp3$/.exec(p))) {
      state.downloads.push(m[1]);
      res.writeHead(200, { "content-type": "audio/mpeg", "content-length": mp3.length }); return res.end(mp3);
    }
    if (p === "/favicon.ico") { res.writeHead(204); return res.end(); }
    res.writeHead(200, { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" });
    res.end(page());
  });
  await new Promise((r) => server.listen(port, "127.0.0.1", r));
  return {
    url: `http://127.0.0.1:${port}/`, state,
    config: (c) => Object.assign(state.cfg, c),
    login: () => { state.cfg.signedIn = true; },
    close: () => new Promise((r) => server.close(r)),
  };
}
