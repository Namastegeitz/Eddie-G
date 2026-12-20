// The remote connector, SIMULATED end to end on this machine: the stand-in relay (filer/relay-server.mjs, the same
// relay-core.js the Supabase function runs), a cloud sender (filer/owner.mjs), and the filer (filer/agent.mjs) writing
// into a temp "Desktop". Pairing, wrong codes, sealing, the offline queue, delivery, revoke, scopes, the audit chain.
// Usage: node tests/relay.test.mjs
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { createHash } from "node:crypto";
import { fileURLToPath } from "node:url";
import { startRelay, addOwner, makeStore } from "../filer/relay-server.mjs";
import { createRelay, sha256Hex, normCode } from "../filer/relay-core.js";
import * as Seal from "../filer/seal.mjs";
import { Filer, pair, secrets } from "../filer/agent.mjs";
import { client, albumRef } from "../filer/owner.mjs";
import * as F from "../assets/js/filer.js";

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), "..");
let pass = 0, fail = 0;
const ok = (c, name) => { if (c) pass++; else { fail++; console.log("  FAIL", name); } };
const throws = async (fn) => { try { await fn(); return false; } catch { return true; } };
const sha = (b) => createHash("sha256").update(b).digest("hex");
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "relay-"));
const mp3 = fs.readFileSync(path.join(root, "tests/fixtures/tuner-436.mp3"));
const song = (i) => Buffer.concat([mp3, Buffer.from(`relay-${i}`.padEnd(48, "."))]);

// ---------- sealing ----------
const keys = Seal.newDeviceKeys();
const meta = { fileName: "x.mp3", sha256: sha(mp3), album: { no: 5, title: "Wild Songs, No Words" }, track: { no: 5 } };
const s1 = Seal.seal(mp3, keys.publicKey, meta);
ok(Seal.open(s1.data, s1.enc, meta, keys.privateKey).equals(mp3), "sealed for the computer, opened by the computer");
ok(!s1.data.subarray(0, 4096).includes(mp3.subarray(200, 232)), "the relay only ever holds ciphertext");
ok(await throws(() => Seal.open(s1.data, s1.enc, { ...meta, album: { no: 1, title: "Elsewhere" } }, keys.privateKey)), "changing where it goes breaks the seal");
const bad = Buffer.from(s1.data); bad[100] ^= 1;
ok(await throws(() => Seal.open(bad, s1.enc, meta, keys.privateKey)), "changing one byte breaks the seal");
ok(await throws(() => Seal.open(s1.data, s1.enc, meta, Seal.newDeviceKeys().privateKey)), "another computer's key can't open it");
const lie = { ...meta, sha256: "0".repeat(64) }; const s2 = Seal.seal(mp3, keys.publicKey, lie);
ok(await throws(() => Seal.open(s2.data, s2.enc, lie, keys.privateKey)), "a wrong fingerprint is refused after opening");
ok(Seal.canonical({ b: 1, a: { d: 2, c: 3 } }).toString() === '{"a":{"c":3,"d":2},"b":1}', "metadata is hashed in one canonical form");

// ---------- the relay ----------
let clock = Date.now();
const R = await startRelay({ origins: ["https://namastegeitz.github.io"], now: () => new Date(clock) });
const owner = await addOwner(R.store, { name: "test session", hours: 2, now: new Date(clock) });
const O = client({ relay: R.url, token: owner });
const get = (p, token, extra = {}) => fetch(R.url + p, { headers: { authorization: `Bearer ${token}`, ...extra } });
const post = (p, token, body) => fetch(R.url + p, { method: "POST", headers: { authorization: `Bearer ${token}`, "content-type": "application/json" }, body: JSON.stringify(body || {}) });

// pairing: the computer asks, Ed approves the code through a cloud session
const home = path.join(tmp, "home"), desk = path.join(tmp, "Desktop"), dl = path.join(tmp, "Downloads");
fs.mkdirSync(dl, { recursive: true }); fs.mkdirSync(desk, { recursive: true });
const lines = [];
const p1 = await pair({ home, relay: R.url, name: "DESKTOP-TEST", wait: false, log: (t) => lines.push(t) });
ok(/^[A-Z2-9]{3}-[A-Z2-9]{3}$/.test(p1.pairCode) && lines.join("").includes(`approve FLOWSMITH pairing code ${p1.pairCode}`), `pairing prints a code for Ed (${p1.pairCode})`);
const sec = secrets.load(home);
ok(sec?.deviceToken === p1.deviceToken && sec.privateKey.includes("PRIVATE KEY"), "the device token and private key stay on the computer (private file here; DPAPI on Windows)");
ok((fs.statSync(secrets.file(home)).mode & 0o077) === 0, "the secret file is readable by its owner only");
ok((await (await get("/v1/agent/hello", p1.deviceToken)).json()).status === "pending", "before approval the computer is only pending");
ok((await get("/v1/agent/pull", p1.deviceToken)).status === 403, "a pending computer gets no songs");
ok((await post("/v1/owner/approve", p1.deviceToken, { pairCode: p1.pairCode })).status === 401, "the computer can't approve itself");
ok((await post("/v1/owner/approve", "not-a-token", { pairCode: p1.pairCode })).status === 401, "a stranger can't approve");
ok(await throws(() => O.approve("ZZZ-ZZZ")), "a wrong code is refused");
const ap = await O.approve(p1.pairCode.toLowerCase().replace("-", " "));
ok(ap.status === "active" && (await (await get("/v1/agent/hello", p1.deviceToken)).json()).status === "active", "the right code (any spacing or case) pairs the computer");
ok(await throws(() => O.approve(p1.pairCode)), "a code works once");
ok(normCode("abc-def") === "ABCDEF", "codes are compared without dashes");

// lockout and limits, on a fresh relay
{
  const S = makeStore(); let t = Date.now();
  const rl = createRelay({ store: S, now: () => new Date(t) });
  const own = await addOwner(S, { now: new Date(t) });
  const call = (method, p, json, token = own) => rl.handle({ method, path: p, headers: { authorization: `Bearer ${token}` }, json });
  for (let i = 0; i < 10; i++) await call("POST", "/v1/owner/approve", { pairCode: `BAD-00${i}` });
  ok((await call("POST", "/v1/owner/approve", { pairCode: "ANY-ONE" })).status === 429, "ten wrong codes lock approval for 15 minutes");
  t += 16 * 60e3;
  ok((await call("POST", "/v1/owner/approve", { pairCode: "ANY-ONE" })).status === 404, "…then it opens again");
  const k = Seal.newDeviceKeys().publicKey;
  for (let i = 0; i < 5; i++) await call("POST", "/v1/pair/start", { name: "x", publicKey: k });
  ok((await call("POST", "/v1/pair/start", { name: "x", publicKey: k })).status === 429, "at most five pairings wait at once");
  ok((await call("POST", "/v1/pair/start", { name: "x", publicKey: "short" })).status === 400, "pairing needs a real public key");
  const dev = JSON.parse((await call("POST", "/v1/pair/start", { publicKey: k })).body || "{}");
  ok(!dev.pairCode, "(the sixth was refused)");
  t += 11 * 60e3;
  const late = JSON.parse((await call("POST", "/v1/pair/start", { publicKey: k })).body);
  t += 11 * 60e3;
  ok((await call("POST", "/v1/owner/approve", { pairCode: late.pairCode })).status === 404, "a code older than 10 minutes is refused");
  t += 3 * 3600e3;
  ok((await call("GET", "/v1/owner/devices")).status === 401, "an owner token expires (2 hours)");
}

// ---------- sending while the computer is off: the song waits ----------
const devs = await O.devices();
ok(devs.length === 1 && devs[0].state === "offline" && devs[0].publicKey === sec.publicKey, "the paired computer shows offline until it checks in");
const sent = await O.send({ bytes: song(1), fileName: "Mouse Remix.mp3", album: albumRef(5), track: { no: 5, title: "Mouse Beneath the Snow" }, flowTitle: "Mouse Remix", from: "test session" });
ok(sent.state === "queued", "a song sent while the computer is off is queued at the relay");
ok(await throws(() => O.send({ bytes: Buffer.from("x"), fileName: "notes.txt", album: albumRef(5), track: { no: 1 } })), "only audio and video can be sent");
ok((await post("/v1/deliveries", owner, { deviceId: sent.device.deviceId, meta: sent.meta, enc: { epk: "a", iv: "b", tag: "c" }, size: 60 * 1024 * 1024 })).status === 413, "files over 50 MB are refused");
ok((await post("/v1/deliveries", owner, { deviceId: sent.device.deviceId, meta: sent.meta, size: 10 })).status === 400, "an unsealed file is refused");
const hostile = await O.send({ bytes: song(2), fileName: "evil.mp3", album: { no: null, title: "../../../Windows/System32", folder: "../../x" }, track: { no: 1, title: "..\\..\\boot" }, from: "test session" });
ok(hostile.state === "queued", "(a hostile album name is queued, to prove the computer keeps it inside)");
const blobDir = [...(await R.store.list("delivery"))].map((x) => x.id);
ok(blobDir.length === 2, "two deliveries waiting");
ok((await post("/v1/agent/events", owner, { events: [] })).status === 401, "a cloud session can't pose as the computer");

// ---------- the computer comes on: it picks them up, files them, says so ----------
let fclock = Date.now();
const f = new Filer({ home, config: { desktop: desk, downloads: [dl], settleMs: 0, relay: JSON.parse(fs.readFileSync(path.join(home, "config.json"), "utf8")).relay }, now: () => new Date(fclock), log: () => {}, appDir: root });
await f.start();
await f.tick();
await f.relaySync();
const RT = path.join(desk, "Flow Music Albums");
const landed = path.join(RT, "Wild Songs, No Words", "05 - Mouse Beneath the Snow", "Review", "take 1 - Mouse Remix.mp3");
ok(fs.existsSync(landed) && sha(fs.readFileSync(landed)) === sha(song(1)), "SIMULATED the song lands in Album 5 › 05 › Review, byte for byte");
const all = fs.readdirSync(RT, { recursive: true }).map(String);
const evil = all.find((n) => n.endsWith(".mp3") && n.includes("take 1 - evil"));
ok(evil && !fs.existsSync(path.join(tmp, "Windows")) && !all.some((n) => n.includes("..")), `SIMULATED the hostile name stays inside Flow Music Albums (${evil})`);
const dlv = await O.deliveries();
ok(dlv.every((x) => x.state === "delivered") && dlv[0].result.path.startsWith("Flow Music Albums/"), "both acknowledged as delivered, with the path written");
ok(!(await R.store.hasBlob(dlv[0].id)), "the relay deletes the sealed copy once delivered");
ok(f.status.remote.state === "connected" && f.status.remote.lastSync, "the filer reports connected and its last sync");
const ev = f.events.find((e) => e.type === "delivered");
ok(ev && ev.album.no === 5 && ev.track.no === 5 && ev.verified && Math.abs(ev.take.seconds - 12.04) < 0.1, "a 'delivered' event goes into the operations log, with the length");
await f.relaySync();
ok((await O.deliveries()).length === 2 && f.status.counts.filed === 2, "nothing is filed twice on the next sync");
// the same song sent again → the computer says it's already there
await O.send({ bytes: song(1), fileName: "Mouse Remix.mp3", album: albumRef(5), track: { no: 5 }, from: "test session" });
await f.relaySync();
const again = (await O.deliveries()).find((x) => x.state === "delivered" && x.result.note === "already on the Desktop");
ok(again && f.status.counts.duplicates === 1, "a song sent twice is acknowledged but not written twice");
// a sender that lies about the fingerprint: the computer refuses
{
  const d = (await O.devices())[0];
  const m = { fileName: "liar.mp3", sha256: "0".repeat(64), album: albumRef(5), track: { no: 2 }, from: "test" };
  const s = Seal.seal(song(9), d.publicKey, m);
  const made = await (await post("/v1/deliveries", owner, { deviceId: d.deviceId, meta: m, enc: s.enc, size: s.data.length })).json();
  await fetch(made.upload.url, { method: "PUT", body: s.data });
  await post("/v1/deliveries/commit", owner, { id: made.id });
  await f.relaySync();
  ok((await O.deliveries()).find((x) => x.id === made.id).state === "failed" && !fs.existsSync(path.join(RT, "Wild Songs, No Words", "02 - The Winter Moth")), "SIMULATED a file that doesn't match its fingerprint is refused, nothing written");
}
ok((await post("/v1/agent/ack", p1.deviceToken, { id: dlv[0].id, ok: false })).status === 200 && (await O.deliveries()).find((x) => x.id === dlv[0].id).state === "delivered", "a late second ack changes nothing");
ok((await fetch(dlv[0].id ? `${R.url}/blob/${dlv[0].id}?exp=${Date.now() + 1000}&sig=forged` : R.url)).status === 403, "blob links can't be forged");

// ---------- instructions from the cloud, and the backend records of what is on the computer ----------
{
  const devId = (await O.devices())[0].deviceId;
  const q1 = await O.message("now-making", { nowMaking: { album: "Wild Songs, No Words", no: 7 } });
  ok(q1.id?.startsWith("msg_") && q1.state === "queued", "an instruction is queued for the computer");
  const q2 = await O.message("rule", { rulings: [{ album: "nope", no: "x" }] });
  ok((await post("/v1/owner/messages", owner, { deviceId: devId, kind: "delete-everything", body: {} })).status === 400, "only the five known instruction kinds are accepted");
  ok((await post("/v1/owner/messages", owner, { deviceId: devId, kind: "routes", body: { pad: "x".repeat(70000) } })).status === 413, "an oversized instruction is refused");
  ok((await post("/v1/owner/messages", p1.deviceToken, { deviceId: devId, kind: "now-making", body: {} })).status === 401 && (await post("/v1/owner/messages", "not-a-token", { deviceId: devId, kind: "now-making", body: {} })).status === 401, "the computer itself, or a stranger, can't queue instructions");
  ok((await (await get("/v1/agent/pull", p1.deviceToken)).json()).messages.map((m) => m.id).join() === [q1.id, q2.id].join(), "the computer picks up its instructions, oldest first");
  await f.relaySync();
  const ms = await O.messages();
  ok(ms.find((m) => m.id === q1.id)?.state === "done" && f.routes.nowMaking?.no === 7 && f.routes.nowMaking.until, "SIMULATED 'now making' from the cloud is carried out (the computer sets its own end time)");
  ok(ms.find((m) => m.id === q2.id)?.state === "failed" && /ruling/.test(ms.find((m) => m.id === q2.id).note), "a malformed instruction is refused by the computer, saying why");
  ok(!(await (await get("/v1/agent/pull", p1.deviceToken)).json()).messages.length, "nothing is carried out twice");
  ok((await post("/v1/agent/msg-ack", p1.deviceToken, { id: q1.id, ok: false })).status === 200 && (await O.messages()).find((m) => m.id === q1.id).state === "done", "a late second answer changes nothing");
  // records: the filer sends its manifests, song list and settings; the cloud and the phone read them
  const recs = await O.records();
  const man = recs.find((r) => r.kind === "manifest" && r.id === "Wild Songs, No Words");
  ok(man && man.data.tracks.find((t) => t.no === 5)?.takes.some((k) => k.sha256 === sha(song(1)) && k.verified), "SIMULATED the album manifest reaches the backend, each take with its fingerprint");
  ok(recs.some((r) => r.kind === "routes" && r.data.albums.length >= 5) && recs.some((r) => r.kind === "settings" && r.data.version && !JSON.stringify(r.data).includes(path.sep + "home")), "SIMULATED the song list and settings reach the backend (folder names only, no full paths)");
  ok((await O.records("manifest")).every((r) => r.kind === "manifest"), "records can be read by kind");
  const vr = (await (await get("/v1/view/records?kind=manifest", (await (await post("/v1/agent/viewer", p1.deviceToken)).json()).viewerToken)).json()).records;
  ok(vr.length >= 1 && vr.every((r) => r.deviceId === devId), "the phone link reads its own computer's records");
  ok((await post("/v1/agent/records", owner, { records: [] })).status === 401, "only the computer writes its records");
  const bad = await (await post("/v1/agent/records", p1.deviceToken, { records: [{ kind: "manifest", id: "../../etc", data: {} }, { kind: "secrets", id: "x", data: {} }, { kind: "pack", id: "big", data: "x".repeat(600000) }, { kind: "pack", id: "album-9", data: { tracks: [] } }] })).json();
  ok(bad.stored === 1, "records with a path-like id, an unknown kind or over 512 KB are dropped");
  const audit2 = (await R.store.list("audit")).map((a) => a.action);
  ok(audit2.includes("instruction queued for the computer") && audit2.includes("instruction carried out") && audit2.includes("instruction refused by the computer"), "every instruction and its outcome is in the audit log");
}

// ---------- the phone/dashboard view: read-only ----------
const viewer = (await (await post("/v1/agent/viewer", p1.deviceToken)).json()).viewerToken;
const vs = await (await get("/v1/view/status", viewer)).json();
ok(vs.devices.length === 1 && vs.devices[0].state === "connected" && vs.devices[0].summary?.counts?.filed === 2, "the phone link sees connected, last sync and counts");
const ve = await (await get("/v1/view/events", viewer)).json();
ok(ve.events.some((e) => e.type === "delivered") && ve.events.every((e) => e.deviceId === sent.device.deviceId), "the phone link sees the operations log");
ok((await post("/v1/deliveries", viewer, {})).status === 401 && (await get("/v1/owner/audit", viewer)).status === 401 && (await post("/v1/agent/ack", viewer, {})).status === 401, "the phone link can't send, acknowledge or read the audit");
const cors = await fetch(R.url + "/v1/view/status", { method: "OPTIONS", headers: { origin: "https://namastegeitz.github.io" } });
ok(cors.headers.get("access-control-allow-origin") === "https://namastegeitz.github.io", "FLOWSMITH's page may read the view");
ok(!(await fetch(R.url + "/v1/view/status", { headers: { origin: "https://evil.example", authorization: `Bearer ${viewer}` } })).headers.get("access-control-allow-origin"), "another site may not");
const viewer2 = (await (await post("/v1/agent/viewer", p1.deviceToken)).json()).viewerToken;
ok((await get("/v1/view/status", viewer)).status === 401 && (await get("/v1/view/status", viewer2)).status === 200, "a new phone link replaces the old one");

// ---------- revoke: the switch ----------
const d0 = (await O.devices())[0];
await O.send({ bytes: song(3), fileName: "Late.mp3", album: albumRef(5), track: { no: 3 }, from: "test session" });
const rv = await O.revoke(d0.deviceId);
ok(rv.status === "revoked", "Ed's revoke switch works from any session");
ok((await O.deliveries()).find((x) => x.meta.fileName === "Late.mp3").state === "held", "songs waiting for a revoked computer are held, never sent");
ok((await get("/v1/agent/pull", p1.deviceToken)).status === 401 && (await get("/v1/view/status", viewer2)).status === 401, "the computer's token and phone link stop working at once");
await f.relaySync();
ok(f.status.remote.state === "revoked" && /Pair again/.test(f.status.remote.problem), "the filer shows 'switched off' in plain words");
ok(await throws(() => O.send({ bytes: song(4), fileName: "x.mp3", album: albumRef(5), track: { no: 4 } })), "nothing can be sent to a revoked computer");

// ---------- the relay goes away: the filer says offline, keeps filing locally ----------
await R.close();
f.cfg.relay.deviceId = d0.deviceId;
const sec2 = secrets.load(home);
const R2 = await startRelay({});
f.cfg.relay.url = "http://127.0.0.1:9"; // nothing listens there
await f.relaySync();
ok(f.status.remote.state === "offline" && /wait/.test(f.status.remote.problem), "SIMULATED relay unreachable → 'offline', songs wait");
fs.writeFileSync(path.join(dl, "Springtails on the Snow.mp3"), song(7));
fclock += 5000; await f.tick(); fclock += 5000; await f.tick();
ok(fs.existsSync(path.join(RT, "Wild Songs, No Words", "01 - Springtails on the Snow", "Review", "take 1 - Springtails on the Snow.mp3")), "SIMULATED filing from Downloads goes on while the relay is away");
await R2.close();
ok(sec2.deviceToken === p1.deviceToken, "(keys untouched by the outage)");

// ---------- the audit log: every write, hash-chained ----------
const audit = await R.store.list("audit");
let prev = "", chain = true;
for (const a of audit) { if (a.prev !== prev || a.hash !== await sha256Hex(prev + JSON.stringify({ ...a, _id: undefined, hash: undefined }))) chain = false; prev = a.hash; }
const acts = audit.map((a) => a.action);
ok(acts.includes("pairing started") && acts.includes("computer paired") && acts.includes("pairing code refused") && acts.includes("song queued for the computer") && acts.includes("file written on the computer") && acts.includes("delivery failed on the computer") && acts.includes("computer revoked"), "the audit log records pairing, every song queued, every file written, failures and the revoke");
ok(chain, `the audit log is hash-chained (${audit.length} entries)`);
ok(audit.filter((a) => a.action === "file written on the computer").every((a) => a.path.startsWith("Flow Music Albums/") && a.sha256.length === 64), "each written file is logged with its path and fingerprint");

// the Supabase function runs this same code
ok(fs.readFileSync(path.join(root, "supabase/functions/flowsmith-relay/relay-core.js"), "utf8") === fs.readFileSync(path.join(root, "filer/relay-core.js"), "utf8"), "the Supabase function's relay-core.js is identical to the tested one");

fs.rmSync(tmp, { recursive: true, force: true });
console.log(`relay: ${pass} passed, ${fail} failed (SIMULATED: stand-in relay and temp Desktop on this machine, not Ed's computer)`);
if (fail) process.exit(1);
