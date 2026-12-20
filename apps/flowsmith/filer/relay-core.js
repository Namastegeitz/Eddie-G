// FLOWSMITH relay: the meeting point between cloud sessions and the filer on Ed's computer. The filer only ever
// calls out to it (no port is opened on Ed's computer); cloud sessions leave songs here; the filer picks them up,
// files them and says so. Plain web-standard JavaScript (Web Crypto, no Node or Deno imports) so the same code runs
// in the local stand-in (filer/relay-server.mjs, used by the tests) and in the Supabase Edge Function.
//
// Who can do what:
//   device  (the filer on one computer; token made at pairing, stored on that computer): pull its own queue (songs and
//           instructions), download its own deliveries, acknowledge them, report status, events and records (album
//           manifests, the song list, packs, Unsorted, settings: the backend database), mint a read-only phone link,
//           revoke itself.
//   owner   (a cloud session acting for Ed; short-lived token whose hash Ed's own Supabase connector inserts): approve a
//           pairing code, send songs and instructions (song list, now making, assign, keep/dispose), list devices,
//           deliveries, instructions and records, revoke a device, read the audit log.
//   viewer  (Ed's phone/dashboard link, minted by the filer): read status, events and records. Nothing else.
// Files are encrypted end to end (filer/seal.mjs): the relay stores ciphertext it cannot read, and the metadata that
// says where a song goes is bound into the encryption, so the relay can't redirect a file either.

export const API = "flowsmith.relay/1";
const PAIR_MINUTES = 10, MAX_PENDING = 5, MAX_BAD_CODES = 10, MAX_BYTES = 50 * 1024 * 1024, CONNECTED_SECONDS = 90;
export const MESSAGE_KINDS = ["routes", "now-making", "rule", "assign", "adopt"];
export const RECORD_KINDS = ["manifest", "routes", "pack", "intake", "settings"];
const MAX_MESSAGE = 64 * 1024, MAX_RECORD = 512 * 1024;
const CODE_ALPHABET = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"; // no 0/O, 1/I/L

const enc = new TextEncoder();
const hex = (buf) => [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
export const sha256Hex = async (s) => hex(await crypto.subtle.digest("SHA-256", typeof s === "string" ? enc.encode(s) : s));
const b64url = (bytes) => btoa(String.fromCharCode(...bytes)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
export const newToken = (n = 32) => b64url(crypto.getRandomValues(new Uint8Array(n)));
const newId = (p) => `${p}_${Date.now().toString(36)}${b64url(crypto.getRandomValues(new Uint8Array(6)))}`;
function newCode() {
  const r = crypto.getRandomValues(new Uint8Array(6));
  const c = [...r].map((x) => CODE_ALPHABET[x % CODE_ALPHABET.length]).join("");
  return `${c.slice(0, 3)}-${c.slice(3)}`;
}
export const normCode = (c) => String(c || "").toUpperCase().replace(/[^A-Z0-9]/g, "");
const json = (status, body, extra = {}) => ({ status, headers: { "content-type": "application/json", "cache-control": "no-store", ...extra }, body: JSON.stringify(body) });
const err = (status, message) => json(status, { error: message });
const clean = (s, n = 200) => String(s ?? "").replace(/[\u0000-\u001f\u007f]/g, " ").slice(0, n);

/**
 * store: { get(kind,id), put(kind,id,obj), del(kind,id), list(kind), signUpload(id,size), signDownload(id), hasBlob(id), delBlob(id) }
 * (all may be async). origins: browser origins allowed to read /v1/view/* (the dashboard pages).
 */
export function createRelay({ store, now = () => new Date(), origins = [] } = {}) {
  const at = () => now().toISOString();

  async function audit(actor, action, detail = {}) {
    const head = (await store.get("meta", "audit-head")) || { hash: "", n: 0 };
    const entry = { at: at(), actor, action, ...detail, n: head.n + 1, prev: head.hash };
    entry.hash = await sha256Hex(head.hash + JSON.stringify({ ...entry, hash: undefined }));
    await store.put("audit", `${String(entry.n).padStart(9, "0")}`, entry);
    await store.put("meta", "audit-head", { hash: entry.hash, n: entry.n });
    return entry;
  }

  async function who(headers) {
    const m = String(headers.authorization || "").match(/^Bearer\s+(\S+)$/i);
    if (!m) return null;
    const t = await store.get("token", await sha256Hex(m[1]));
    if (!t || t.revoked || (t.expiresAt && new Date(t.expiresAt) <= now())) return null;
    if (t.role === "device" || t.role === "viewer") {
      const d = await store.get("device", t.deviceId);
      if (!d) return null;
      return { ...t, device: d };
    }
    return t;
  }
  const need = (w, ...roles) => (w && roles.includes(w.role) ? null : err(401, "Not signed in for this, or the link was revoked."));
  const deviceView = async (d) => {
    const queued = (await store.list("delivery")).filter((x) => x.deviceId === d.id && x.state === "queued").length;
    const age = d.lastSeen ? (now() - new Date(d.lastSeen)) / 1000 : Infinity;
    const state = d.status === "active" ? (age <= CONNECTED_SECONDS ? "connected" : "offline") : d.status;
    return { deviceId: d.id, name: d.name, state, status: d.status, lastSync: d.lastSeen || null, queued, summary: d.summary || null, createdAt: d.createdAt, approvedAt: d.approvedAt || null };
  };

  const routes = {
    // ----- pairing (the filer starts it; Ed approves the code it shows, through a cloud session) -----
    "POST /v1/pair/start": async (req) => {
      const { name, publicKey } = req.json || {};
      if (!/^[A-Za-z0-9_-]{43}$/.test(String(publicKey || ""))) return err(400, "publicKey must be the device's X25519 public key (base64url).");
      const pending = (await store.list("device")).filter((d) => d.status === "pending" && new Date(d.pairExpires) > now());
      if (pending.length >= MAX_PENDING) return err(429, "Too many pairings waiting. Try again in 10 minutes.");
      const id = newId("dev"), code = newCode(), token = newToken();
      const d = { id, name: clean(name || "Ed's computer", 80), publicKey, status: "pending", pairCodeHash: await sha256Hex(normCode(code)), pairExpires: new Date(now().getTime() + PAIR_MINUTES * 60000).toISOString(), createdAt: at() };
      await store.put("device", id, d);
      await store.put("token", await sha256Hex(token), { role: "device", deviceId: id, createdAt: at() });
      await audit("device", "pairing started", { deviceId: id, name: d.name });
      return json(201, { api: API, deviceId: id, pairCode: code, deviceToken: token, expiresAt: d.pairExpires });
    },
    "GET /v1/agent/hello": async (req, w) => {
      if (!w || w.role !== "device") return err(401, "Unknown device.");
      return json(200, { api: API, deviceId: w.device.id, status: w.device.status, name: w.device.name });
    },
    "POST /v1/owner/approve": async (req, w) => {
      const no = need(w, "owner"); if (no) return no;
      const lock = (await store.get("meta", "bad-codes")) || { n: 0, since: at() };
      if (lock.n >= MAX_BAD_CODES && now() - new Date(lock.since) < 15 * 60000) return err(429, "Too many wrong codes. Wait 15 minutes.");
      const h = await sha256Hex(normCode(req.json?.pairCode));
      const d = (await store.list("device")).find((x) => x.status === "pending" && x.pairCodeHash === h);
      if (!d || new Date(d.pairExpires) <= now()) {
        await store.put("meta", "bad-codes", now() - new Date(lock.since) > 15 * 60000 ? { n: 1, since: at() } : { n: lock.n + 1, since: lock.since });
        await audit(w.name || "owner", "pairing code refused");
        return err(404, "That code isn't waiting (wrong, used, or older than 10 minutes). Start pairing again on the computer.");
      }
      Object.assign(d, { status: "active", approvedAt: at(), approvedBy: clean(w.name || "owner", 80), pairCodeHash: "", pairExpires: "" });
      await store.put("device", d.id, d);
      await audit(w.name || "owner", "computer paired", { deviceId: d.id, name: d.name });
      return json(200, { deviceId: d.id, name: d.name, status: d.status });
    },
    "GET /v1/owner/devices": async (req, w) => {
      const no = need(w, "owner"); if (no) return no;
      return json(200, { devices: await Promise.all((await store.list("device")).map(async (d) => ({ ...(await deviceView(d)), publicKey: d.publicKey }))) });
    },
    "POST /v1/owner/revoke": async (req, w) => {
      const no = need(w, "owner"); if (no) return no;
      return revoke(req.json?.deviceId, w.name || "owner");
    },
    "POST /v1/agent/revoke": async (req, w) => {
      const no = need(w, "device"); if (no) return no;
      return revoke(w.device.id, "the computer itself");
    },
    // ----- deliveries: a cloud session sends a song, the filer picks it up -----
    "POST /v1/deliveries": async (req, w) => {
      const no = need(w, "owner"); if (no) return no;
      const { deviceId, meta, enc: e, size } = req.json || {};
      const d = await store.get("device", deviceId);
      if (!d || d.status !== "active") return err(409, d ? `That computer is ${d.status}.` : "No such computer.");
      if (!meta?.fileName || !meta?.sha256 || !meta?.album?.title || !Number.isInteger(meta?.track?.no)) return err(400, "meta needs fileName, sha256, album.title and track.no.");
      if (!e?.epk || !e?.iv || !e?.tag) return err(400, "The file must be sealed for the computer (enc.epk, iv, tag).");
      if (!(size > 0 && size <= MAX_BYTES)) return err(413, `Files up to ${MAX_BYTES / 1048576} MB.`);
      const id = newId("dlv");
      await store.put("delivery", id, { id, deviceId, meta, enc: e, size, state: "uploading", createdAt: at(), from: clean(w.name || "owner", 80) });
      return json(201, { id, upload: await store.signUpload(id, size) });
    },
    "POST /v1/deliveries/commit": async (req, w) => {
      const no = need(w, "owner"); if (no) return no;
      const x = await store.get("delivery", req.json?.id);
      if (!x || x.state !== "uploading") return err(404, "No upload waiting with that id.");
      if (!(await store.hasBlob(x.id))) return err(409, "The file hasn't arrived yet.");
      x.state = "queued"; x.queuedAt = at();
      await store.put("delivery", x.id, x);
      await audit(x.from, "song queued for the computer", { deliveryId: x.id, deviceId: x.deviceId, album: x.meta.album.title, track: x.meta.track.no, file: x.meta.fileName, bytes: x.size });
      return json(200, { id: x.id, state: x.state });
    },
    "GET /v1/owner/deliveries": async (req, w) => {
      const no = need(w, "owner"); if (no) return no;
      return json(200, { deliveries: (await store.list("delivery")).map(({ enc: _e, ...x }) => x) });
    },
    "GET /v1/owner/audit": async (req, w) => {
      const no = need(w, "owner"); if (no) return no;
      return json(200, { audit: await store.list("audit") });
    },
    "GET /v1/agent/pull": async (req, w) => {
      const no = need(w, "device"); if (no) return no;
      if (w.device.status !== "active") return err(403, `This computer is ${w.device.status}.`);
      w.device.lastSeen = at(); await store.put("device", w.device.id, w.device);
      const q = (await store.list("delivery")).filter((x) => x.deviceId === w.device.id && x.state === "queued").slice(0, 10);
      const msgs = (await store.list("message")).filter((x) => x.deviceId === w.device.id && x.state === "queued").sort((a, b) => String(a.createdAt).localeCompare(String(b.createdAt))).slice(0, 20);
      return json(200, { now: at(), deliveries: await Promise.all(q.map(async (x) => ({ id: x.id, meta: x.meta, enc: x.enc, size: x.size, download: await store.signDownload(x.id) }))), messages: msgs.map((x) => ({ id: x.id, kind: x.kind, body: x.body })) });
    },
    // ----- instructions: a cloud session tells the filer something (song list, now making, assign, keep/dispose) -----
    "POST /v1/owner/messages": async (req, w) => {
      const no = need(w, "owner"); if (no) return no;
      const { deviceId, kind, body } = req.json || {};
      const d = await store.get("device", deviceId);
      if (!d || d.status !== "active") return err(409, d ? `That computer is ${d.status}.` : "No such computer.");
      if (!MESSAGE_KINDS.includes(kind)) return err(400, `kind must be one of ${MESSAGE_KINDS.join(", ")}.`);
      const text = JSON.stringify(body ?? {});
      if (text.length > MAX_MESSAGE) return err(413, "Instruction too large.");
      const id = newId("msg");
      await store.put("message", id, { id, deviceId, kind, body: JSON.parse(text), state: "queued", createdAt: at(), from: clean(w.name || "owner", 80) });
      await audit(clean(w.name || "owner", 80), "instruction queued for the computer", { messageId: id, deviceId, kind });
      return json(201, { id, state: "queued" });
    },
    "GET /v1/owner/messages": async (req, w) => {
      const no = need(w, "owner"); if (no) return no;
      return json(200, { messages: await store.list("message") });
    },
    "POST /v1/agent/msg-ack": async (req, w) => {
      const no = need(w, "device"); if (no) return no;
      const { id, ok, note } = req.json || {};
      const x = await store.get("message", id);
      if (!x || x.deviceId !== w.device.id) return err(404, "Not one of this computer's instructions.");
      if (x.state !== "queued") return json(200, { id, state: x.state });
      Object.assign(x, { state: ok === true ? "done" : "failed", doneAt: at(), note: clean(note, 300) });
      await store.put("message", id, x);
      await audit("the computer", ok === true ? "instruction carried out" : "instruction refused by the computer", { messageId: id, deviceId: w.device.id, kind: x.kind, note: x.note });
      return json(200, { id, state: x.state });
    },
    // ----- records: the backend database of what is on the computer (manifests, song list, packs, Unsorted, settings) -----
    "POST /v1/agent/records": async (req, w) => {
      const no = need(w, "device"); if (no) return no;
      const list = (req.json?.records || []).slice(0, 20);
      let n = 0;
      for (const r of list) {
        if (!RECORD_KINDS.includes(r?.kind) || !/^[^\u0000-\u001f|/\\]{1,120}$/.test(String(r.id || ""))) continue;
        const text = JSON.stringify(r.data ?? null);
        if (text.length > MAX_RECORD) continue;
        await store.put("record", `${w.device.id}|${r.kind}|${r.id}`, { deviceId: w.device.id, kind: r.kind, id: String(r.id), data: JSON.parse(text), updatedAt: at() }); n++;
      }
      w.device.lastSeen = at(); await store.put("device", w.device.id, w.device);
      return json(200, { stored: n });
    },
    "GET /v1/view/records": async (req, w) => {
      const no = need(w, "viewer", "owner", "device"); if (no) return no;
      const kind = String(req.query?.kind || "");
      const all = (await store.list("record")).filter((r) => (w.role === "owner" || r.deviceId === w.deviceId) && (!kind || r.kind === kind));
      return json(200, { now: at(), records: all.map(({ _id, ...r }) => r) });
    },
    "POST /v1/agent/ack": async (req, w) => {
      const no = need(w, "device"); if (no) return no;
      const { id, ok, sha256, bytes, path, note } = req.json || {};
      const x = await store.get("delivery", id);
      if (!x || x.deviceId !== w.device.id) return err(404, "Not one of this computer's deliveries.");
      if (x.state !== "queued") return json(200, { id, state: x.state });
      const good = ok === true && sha256 === x.meta.sha256;
      Object.assign(x, { state: good ? "delivered" : "failed", deliveredAt: at(), result: { sha256: clean(sha256, 64), bytes: Number(bytes) || 0, path: clean(path, 400), note: clean(note, 300) } });
      await store.put("delivery", id, x);
      if (good) await store.delBlob(id);
      await audit("the computer", good ? "file written on the computer" : "delivery failed on the computer", { deliveryId: id, deviceId: w.device.id, path: x.result.path, sha256: x.result.sha256, bytes: x.result.bytes, note: x.result.note });
      return json(200, { id, state: x.state });
    },
    "POST /v1/agent/status": async (req, w) => {
      const no = need(w, "device"); if (no) return no;
      const s = JSON.stringify(req.json?.summary ?? null);
      if (s.length > 64 * 1024) return err(413, "Status summary too large.");
      Object.assign(w.device, { lastSeen: at(), summary: JSON.parse(s) });
      await store.put("device", w.device.id, w.device);
      return json(200, { ok: true });
    },
    "POST /v1/agent/events": async (req, w) => {
      const no = need(w, "device"); if (no) return no;
      const list = (req.json?.events || []).slice(0, 500);
      let n = 0;
      for (const e of list) {
        if (!e?.id || JSON.stringify(e).length > 8192) continue;
        if (await store.get("event", e.id)) continue;
        await store.put("event", e.id, { ...e, deviceId: w.device.id, receivedAt: at() }); n++;
      }
      w.device.lastSeen = at(); await store.put("device", w.device.id, w.device);
      return json(200, { stored: n });
    },
    "POST /v1/agent/viewer": async (req, w) => {
      const no = need(w, "device"); if (no) return no;
      for (const t of await store.list("token")) if (t.role === "viewer" && t.deviceId === w.device.id && !t.revoked) await store.put("token", t._id, { ...t, revoked: true });
      const token = newToken();
      await store.put("token", await sha256Hex(token), { role: "viewer", deviceId: w.device.id, createdAt: at() });
      await audit("the computer", "phone link made (read-only)", { deviceId: w.device.id });
      return json(201, { viewerToken: token });
    },
    // ----- read-only views for the dashboards -----
    "GET /v1/view/status": async (req, w) => {
      const no = need(w, "viewer", "owner", "device"); if (no) return no;
      const devs = await store.list("device");
      const mine = w.role === "owner" ? devs : devs.filter((d) => d.id === w.deviceId);
      return json(200, { now: at(), devices: await Promise.all(mine.map(deviceView)) });
    },
    "GET /v1/view/events": async (req, w) => {
      const no = need(w, "viewer", "owner", "device"); if (no) return no;
      const since = String(req.query?.since || "");
      const all = (await store.list("event")).filter((e) => (w.role === "owner" || e.deviceId === w.deviceId) && (!since || String(e.receivedAt || e.at) > since));
      all.sort((a, b) => String(a.receivedAt || a.at).localeCompare(String(b.receivedAt || b.at)));
      return json(200, { now: at(), events: all.slice(-2000) });
    },
  };

  async function revoke(deviceId, by) {
    const d = await store.get("device", deviceId);
    if (!d) return err(404, "No such computer.");
    d.status = "revoked"; d.revokedAt = at();
    await store.put("device", d.id, d);
    for (const t of await store.list("token")) if (t.deviceId === d.id && !t.revoked) await store.put("token", t._id, { ...t, revoked: true });
    for (const x of await store.list("delivery")) if (x.deviceId === d.id && (x.state === "queued" || x.state === "uploading")) { x.state = "held"; await store.put("delivery", x.id, x); }
    await audit(by, "computer revoked", { deviceId: d.id, name: d.name });
    return json(200, { deviceId: d.id, status: d.status });
  }

  async function handle(req) {
    const path = String(req.path || "/").replace(/^.*?\/v1\//, "/v1/").replace(/\/+$/, "");
    const origin = req.headers?.origin || "";
    const cors = origins.includes(origin) ? { "access-control-allow-origin": origin, vary: "Origin" } : {};
    if (req.method === "OPTIONS") return { status: 204, headers: { ...cors, "access-control-allow-methods": "GET, POST", "access-control-allow-headers": "authorization, content-type", "access-control-max-age": "600" }, body: "" };
    const fn = routes[`${req.method} ${path}`];
    if (!fn) return err(404, "Not here.");
    try {
      const w = await who(req.headers || {});
      const out = await fn(req, w);
      return { ...out, headers: { ...out.headers, ...cors } };
    } catch (e) {
      return err(500, `The relay hit a problem: ${clean(e?.message, 200)}`);
    }
  }
  return { handle, audit };
}

/** Make an owner token: the token stays with the cloud session; only its hash goes into the store (via Ed's connector). */
export async function ownerToken({ name = "cloud session", hours = 2, now = new Date() } = {}) {
  const token = newToken();
  return { token, hash: await sha256Hex(token), record: { role: "owner", name: clean(name, 80), createdAt: now.toISOString(), expiresAt: new Date(now.getTime() + hours * 3600000).toISOString() } };
}
