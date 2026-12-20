#!/usr/bin/env node
// The cloud side of the remote connector: what a Claude session (acting for Ed) runs to approve a pairing code and
// send songs to the filer on Ed's computer. Needs FLOWSMITH_RELAY (the relay address; default the Supabase one) and
// FLOWSMITH_OWNER_TOKEN (a 2-hour owner token: `mint` makes one and prints the SQL that stores only its hash, which
// the session runs with Ed's own Supabase connector; the token itself is never written to the repo or a file).
//
//   node filer/owner.mjs mint [--name "cloud session"] [--hours 2]
//   node filer/owner.mjs approve ABC-DEF
//   node filer/owner.mjs devices
//   node filer/owner.mjs send <file> --album <no or title> --track <no> [--title "Song"] [--take K] [--device dev_...]
//   node filer/owner.mjs deliveries | audit | revoke <deviceId>
//   node filer/owner.mjs routes [--album N]                  send FLOWSMITH's song list (data/christmas-albums.json)
//   node filer/owner.mjs now-making --album N --track N      the next Flow download it can't name goes to that song
//   node filer/owner.mjs assign <unsorted file> --album N --track N [--title "Song"]
//   node filer/owner.mjs rule --album N --track N --take K keep|dispose
//   node filer/owner.mjs messages                            instructions sent and whether the computer carried them out
//   node filer/owner.mjs records [kind]                      the backend database: manifest, routes, pack, intake, settings
//   node filer/owner.mjs report                              per album: songs, takes, lengths, kept, checked on the Desktop
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { ownerToken } from "./relay-core.js";
import * as Seal from "./seal.mjs";
import { DEFAULT_RELAY } from "./agent.mjs";
import * as F from "../assets/js/filer.js";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");

export function client({ relay = DEFAULT_RELAY, token, fetch = globalThis.fetch } = {}) {
  const base = relay.replace(/\/+$/, "");
  async function call(method, p, body) {
    const r = await fetch(base + p, { method, headers: { authorization: `Bearer ${token}`, "content-type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) throw Object.assign(new Error(j.error || `relay answered ${r.status}`), { status: r.status });
    return j;
  }
  return {
    call,
    approve: (code) => call("POST", "/v1/owner/approve", { pairCode: code }),
    devices: () => call("GET", "/v1/owner/devices").then((j) => j.devices),
    deliveries: () => call("GET", "/v1/owner/deliveries").then((j) => j.deliveries),
    audit: () => call("GET", "/v1/owner/audit").then((j) => j.audit),
    revoke: (deviceId) => call("POST", "/v1/owner/revoke", { deviceId }),
    messages: () => call("GET", "/v1/owner/messages").then((j) => j.messages),
    records: (kind = "") => call("GET", `/v1/view/records${kind ? `?kind=${encodeURIComponent(kind)}` : ""}`).then((j) => j.records),
    /** An instruction for the filer (routes, now-making, rule, assign, adopt); carried out when it next checks in. */
    async message(kind, body, deviceId = null) {
      const devs = (await this.devices()).filter((d) => d.status === "active" && (!deviceId || d.deviceId === deviceId));
      if (devs.length !== 1) throw new Error(devs.length ? `More than one computer is paired; say which: ${devs.map((d) => d.deviceId).join(", ")}` : "No paired computer.");
      return { ...(await call("POST", "/v1/owner/messages", { deviceId: devs[0].deviceId, kind, body })), device: devs[0] };
    },
    /** Seal a song for the computer and leave it at the relay; it is filed when the computer next checks in. */
    async send({ bytes, fileName, album, track, take = null, flowTitle = "", from = "a Claude session", deviceId = null }) {
      if (!F.MEDIA.test(fileName)) throw new Error("Only audio and video files (MP3, WAV, MP4...) can be sent.");
      const devs = (await this.devices()).filter((d) => d.status === "active" && (!deviceId || d.deviceId === deviceId));
      if (!devs.length) throw new Error(deviceId ? `Computer ${deviceId} isn't paired.` : "No paired computer. Pair the filer first (node filer/agent.mjs pair).");
      if (devs.length > 1 && !deviceId) throw new Error(`More than one computer is paired; say which: ${devs.map((d) => `${d.deviceId} (${d.name})`).join(", ")}`);
      const dev = devs[0];
      const meta = { fileName: path.basename(fileName), sha256: Seal.sha256(bytes), bytes: bytes.length, album, track, take, flowTitle, from };
      const sealed = Seal.seal(bytes, dev.publicKey, meta);
      const made = await call("POST", "/v1/deliveries", { deviceId: dev.deviceId, meta, enc: sealed.enc, size: sealed.data.length });
      const up = await fetch(made.upload.url, { method: made.upload.method || "PUT", headers: made.upload.headers || { "content-type": "application/octet-stream" }, body: sealed.data });
      if (!up.ok) throw new Error(`The upload was refused (${up.status}).`);
      const done = await call("POST", "/v1/deliveries/commit", { id: made.id });
      return { id: made.id, state: done.state, device: dev, meta };
    },
  };
}

/** The album reference a cloud session sends: Album 1-5 by number (title from FLOWSMITH's data), or a new title. */
export function albumRef(v) {
  const XM = JSON.parse(fs.readFileSync(path.join(ROOT, "data", "christmas-albums.json"), "utf8"));
  const a = XM.albums.find((x) => String(x.no) === String(v) || x.title === v);
  return a ? { no: a.no, title: a.title, folder: F.safeSegment(a.title, 50) } : { no: null, title: String(v), folder: F.safeSegment(String(v), 50) };
}

/** What is on Ed's Desktop, per album, from the manifests his filer reported (counts and lengths, checked or not). */
export function report(manifests, intake = []) {
  const mmss = (s) => (s ? `${Math.floor(s / 60)}:${String(Math.round(s % 60)).padStart(2, "0")}` : "?:??");
  const out = [];
  for (const r of [...manifests].sort((a, b) => (a.data.album.no ?? 99) - (b.data.album.no ?? 99))) {
    const m = r.data, tr = m.tracks || [];
    const takes = tr.flatMap((t) => t.takes || []), onDesk = takes.filter((k) => !String(k.file).startsWith("@data/"));
    const secs = onDesk.reduce((n, k) => n + (k.seconds || 0), 0);
    out.push(`${m.album.no ? `Album ${m.album.no}, ` : ""}${m.album.title}: ${tr.length} song folders, ${onDesk.length} takes on the Desktop (${onDesk.filter((k) => k.verified).length} checked byte for byte), ${tr.filter((t) => t.status === "kept").length} songs kept, ${mmss(secs)} in all (updated ${r.updatedAt})`);
    for (const t of tr) out.push(`   ${String(t.no).padStart(2, "0")} ${t.title || "(no title yet)"}: ${(t.takes || []).map((k) => `take ${k.k} ${k.duration || mmss(k.seconds)}${String(k.file).startsWith("@data/") ? " disposed" : k.review === "keep" ? " kept" : " review"}${k.verified ? " ✓" : ""}`).join(", ")}`);
  }
  const u = intake.find((r) => r.kind === "intake")?.data;
  for (const [name, z] of Object.entries(u?.zips || {})) out.push(`Read ${name}: ${z.songFiles} song files inside; ${z.filed} filed, ${z.duplicate} already on the Desktop, ${z.unsorted} waiting for a name${z.failed ? `, ${z.failed} couldn't be read` : ""}`);
  if (u?.unsorted?.length) out.push(`Waiting for a name (behind the scenes, not on the Desktop): ${u.unsorted.map((x) => `${x.file}${x.seconds ? ` ${mmss(x.seconds)}` : ""}`).join("; ")}`);
  return out.join("\n") || "Nothing reported yet.";
}

async function main(argv) {
  const cmd = argv[0];
  const opt = (k, d) => { const i = argv.indexOf(k); return i >= 0 ? argv[i + 1] : d; };
  if (cmd === "mint") {
    const o = await ownerToken({ name: opt("--name", "cloud session"), hours: Number(opt("--hours", 2)) });
    const rec = JSON.stringify(o.record).replace(/'/g, "''");
    console.log(JSON.stringify({ token: o.token, sql: `insert into relay_records (kind, id, data) values ('token', '${o.hash}', '${rec}'::jsonb);`, expiresAt: o.record.expiresAt }, null, 2));
    return;
  }
  const token = process.env.FLOWSMITH_OWNER_TOKEN;
  if (!token) throw new Error("Set FLOWSMITH_OWNER_TOKEN (node filer/owner.mjs mint makes one).");
  const c = client({ relay: process.env.FLOWSMITH_RELAY || DEFAULT_RELAY, token });
  if (cmd === "approve") { console.log(JSON.stringify(await c.approve(argv[1]), null, 2)); return; }
  if (cmd === "devices") { console.log(JSON.stringify(await c.devices(), null, 2)); return; }
  if (cmd === "deliveries") { console.log(JSON.stringify(await c.deliveries(), null, 2)); return; }
  if (cmd === "audit") { console.log(JSON.stringify(await c.audit(), null, 2)); return; }
  if (cmd === "revoke") { console.log(JSON.stringify(await c.revoke(argv[1]), null, 2)); return; }
  if (cmd === "send") {
    const file = argv[1];
    const r = await c.send({ bytes: fs.readFileSync(file), fileName: path.basename(file), album: albumRef(opt("--album")), track: { no: Number(opt("--track")), title: opt("--title", "") }, take: opt("--take") ? Number(opt("--take")) : null, flowTitle: opt("--flow-title", F.stem(path.basename(file))), from: opt("--from", "a Claude session"), deviceId: opt("--device", null) });
    console.log(`Queued for ${r.device.name} (${r.device.state}): ${r.meta.album.title} › track ${r.meta.track.no} (${r.id}). It is filed when the computer next checks in; "delivered" in \`deliveries\` means the computer wrote and checked it.`);
    return;
  }
  const dev = opt("--device", null);
  const said = (r) => console.log(`Queued for ${r.device.name} (${r.device.state}): ${r.id}. Carried out when the computer next checks in (about 30 s); \`messages\` shows done or failed.`);
  if (cmd === "routes") {
    const XM = JSON.parse(fs.readFileSync(path.join(ROOT, "data", "christmas-albums.json"), "utf8"));
    const routes = F.routesFromChristmasData(XM, { from: "FLOWSMITH data (cloud session)" });
    delete routes.nowMaking;
    if (opt("--album")) routes.albums = routes.albums.filter((a) => String(a.no) === String(opt("--album")));
    said(await c.message("routes", { routes }, dev)); return;
  }
  if (cmd === "now-making") { const a = albumRef(opt("--album")); said(await c.message("now-making", { nowMaking: { album: a.folder, albumNo: a.no, no: Number(opt("--track")), title: opt("--title", "") } }, dev)); return; }
  if (cmd === "assign") { const a = albumRef(opt("--album")); said(await c.message("assign", { assign: [{ file: argv[1], album: a.no ?? a.title, no: Number(opt("--track")), title: opt("--title", "") }] }, dev)); return; }
  if (cmd === "rule") { const a = albumRef(opt("--album")); const ruling = argv.find((x) => x === "keep" || x === "dispose"); said(await c.message("rule", { rulings: [{ album: a.no ?? a.title, no: Number(opt("--track")), k: Number(opt("--take")), ruling, by: "Ed" }] }, dev)); return; }
  if (cmd === "messages") { console.log(JSON.stringify(await c.messages(), null, 2)); return; }
  if (cmd === "records") { console.log(JSON.stringify(await c.records(argv[1] || ""), null, 2)); return; }
  if (cmd === "report") { console.log(report(await c.records("manifest"), await c.records("intake"))); return; }
  console.log("Commands: mint, approve CODE, devices, send FILE --album N --track N, routes, now-making, assign, rule, messages, records [kind], report, deliveries, audit, revoke DEVICE");
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main(process.argv.slice(2)).catch((e) => { console.error(`FLOWSMITH owner: ${e.message}`); process.exit(1); });
