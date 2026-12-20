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
  console.log("Commands: mint, approve CODE, devices, send FILE --album N --track N, deliveries, audit, revoke DEVICE");
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main(process.argv.slice(2)).catch((e) => { console.error(`FLOWSMITH owner: ${e.message}`); process.exit(1); });
