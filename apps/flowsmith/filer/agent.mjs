#!/usr/bin/env node
// FLOWSMITH Filer: runs on Ed's computer (Windows first; macOS too). Node.js 18 or later, nothing else to install.
//
// It watches the browser's Downloads folder (and the Conductor's Downloads › Flow Music Albums) and files every
// finished Flow Music song into Desktop › Flow Music Albums › <Album> › <NN - Song> › Review, by evidence only (see
// assets/js/filer.js). It copies (the download stays where it was), checks the copy byte for byte, never overwrites,
// writes the album's manifest.json, and keeps two hash-chained logs in Flow Music Albums › _filer: ledger.jsonl
// (every file it wrote or moved) and events.jsonl (the operations log the dashboard reads). Ed's keep/dispose moves a
// take out of Review into the song folder (or Review › Disposed). Unknown Flow songs wait in Flow Music Albums ›
// Unsorted until Ed assigns them.
//
// Optional, once paired: the remote connector. The filer calls out to the relay (it never listens to the network),
// picks up songs cloud sessions sent, files them the same way and reports status. And the desktop dashboard: a page
// served only to this computer (127.0.0.1) that shows the operations log live.
//
//   node filer/agent.mjs              watch and file (and serve the dashboard), until stopped
//   node filer/agent.mjs once         one pass, then exit (files everything already finished)
//   node filer/agent.mjs setup        find Desktop and Downloads, write the settings, print them
//   node filer/agent.mjs pair         pair with the relay: prints a code for Ed to approve
//   node filer/agent.mjs unpair       revoke this computer at the relay and forget its keys
//   node filer/agent.mjs phone-link   a read-only link for Ed's phone dashboard
//   node filer/agent.mjs status       print the filer's status
// Options: --home DIR  --desktop DIR  --downloads DIR (repeatable)  --port N  --no-dashboard  --relay URL
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import http from "node:http";
import { createHash, randomBytes, timingSafeEqual } from "node:crypto";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import * as F from "../assets/js/filer.js";
import * as O from "../assets/js/ops.js";
import * as Seal from "./seal.mjs";

const fsp = fs.promises;
export const VERSION = "0.1.0";
export const DEFAULT_RELAY = "https://hrwjifsbywxhadwmnxpp.supabase.co/functions/v1/flowsmith-relay";
export const DEFAULT_PORT = 47321;
const HERE = path.dirname(fileURLToPath(import.meta.url));
const APP = path.resolve(HERE, "..");
const WIN = process.platform === "win32", MAC = process.platform === "darwin";
const sha = (b) => createHash("sha256").update(b).digest("hex");
const exists = (p) => { try { fs.accessSync(p); return true; } catch { return false; } };
const readJson = (p, d = null) => { try { return JSON.parse(fs.readFileSync(p, "utf8")); } catch { return d; } };
async function writeJsonAtomic(p, obj) {
  const tmp = `${p}.${process.pid}.tmp`;
  await fsp.writeFile(tmp, typeof obj === "string" ? obj : JSON.stringify(obj, null, 2));
  await fsp.rename(tmp, p);
}

// ---------- where things are on this computer ----------
export function defaultHome() {
  if (WIN) return path.join(process.env.LOCALAPPDATA || path.join(os.homedir(), "AppData", "Local"), "FLOWSMITH Filer");
  if (MAC) return path.join(os.homedir(), "Library", "Application Support", "FLOWSMITH Filer");
  return path.join(os.homedir(), ".flowsmith-filer");
}
const USF = "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\User Shell Folders";
function regValue(key, name) {
  try {
    const out = execFileSync("reg", ["query", key, "/v", name], { encoding: "utf8", windowsHide: true, stdio: ["ignore", "pipe", "ignore"] });
    const line = out.split(/\r?\n/).find((l) => l.trim().startsWith(name));
    const v = line ? line.trim().slice(name.length).trim().replace(/^REG_\w+\s+/, "") : "";
    return v.replace(/%([^%]+)%/g, (m, k) => process.env[k] || m);
  } catch { return ""; }
}
export function defaultDesktop() {
  if (WIN) { const v = regValue(USF, "Desktop"); if (v && exists(v)) return v; }
  for (const p of [path.join(os.homedir(), "Desktop"), path.join(os.homedir(), "OneDrive", "Desktop")]) if (exists(p)) return p;
  return path.join(os.homedir(), "Desktop");
}
function browserPrefs() {
  const L = process.env.LOCALAPPDATA || "", S = path.join(os.homedir(), "Library", "Application Support");
  return WIN ? [path.join(L, "Google", "Chrome", "User Data", "Default", "Preferences"), path.join(L, "Microsoft", "Edge", "User Data", "Default", "Preferences")]
    : MAC ? [path.join(S, "Google", "Chrome", "Default", "Preferences"), path.join(S, "Microsoft Edge", "Default", "Preferences")] : [];
}
export function defaultDownloads() {
  const out = new Set();
  if (WIN) { const v = regValue(USF, "{374DE290-123F-4565-9164-39C4925E467B}"); if (v) out.add(v); }
  out.add(path.join(os.homedir(), "Downloads"));
  for (const p of browserPrefs()) { const d = readJson(p)?.download?.default_directory; if (d) out.add(d); }
  return [...out].filter(exists);
}

/** Where a downloaded file came from: Windows' Zone.Identifier (also read as a "name:Zone.Identifier" side file
 * elsewhere, which is how tests and copies from Windows carry it), macOS's "where from". */
export function readOrigin(abs, hosts = {}) {
  const urls = [];
  try { urls.push(...F.zoneUrls(fs.readFileSync(`${abs}:Zone.Identifier`, "utf8"))); } catch { /* none */ }
  if (MAC) { try { const hexs = execFileSync("xattr", ["-px", "com.apple.metadata:kMDItemWhereFroms", abs], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] }); urls.push(...F.whereFromUrls(Buffer.from(hexs.replace(/\s+/g, ""), "hex"))); } catch { /* none */ } }
  return F.originOf(urls, hosts);
}

// ---------- this computer's secrets (device token, private key) ----------
export const secrets = {
  file: (home) => path.join(home, "device.secret.json"),
  save(home, obj) {
    const p = this.file(home), text = JSON.stringify(obj);
    if (WIN) {
      try { // Windows DPAPI: only this Windows user on this computer can read it back
        const b64 = execFileSync("powershell", ["-NoProfile", "-NonInteractive", "-Command", "Add-Type -AssemblyName System.Security; [Convert]::ToBase64String([Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes($env:FS_SECRET), $null, 'CurrentUser'))"], { encoding: "utf8", env: { ...process.env, FS_SECRET: text }, windowsHide: true }).trim();
        fs.writeFileSync(p, JSON.stringify({ dpapi: b64 })); return "Windows DPAPI";
      } catch { /* fall back to a private file */ }
    }
    fs.writeFileSync(p, JSON.stringify({ plain: obj }), { mode: 0o600 });
    try { fs.chmodSync(p, 0o600); } catch { /* Windows */ }
    return "a private file";
  },
  load(home) {
    const raw = readJson(this.file(home));
    if (!raw) return null;
    if (raw.plain) return raw.plain;
    if (raw.dpapi && WIN) {
      try { return JSON.parse(execFileSync("powershell", ["-NoProfile", "-NonInteractive", "-Command", "Add-Type -AssemblyName System.Security; [Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect([Convert]::FromBase64String($env:FS_SECRET), $null, 'CurrentUser'))"], { encoding: "utf8", env: { ...process.env, FS_SECRET: raw.dpapi }, windowsHide: true })); } catch { return null; }
    }
    return null;
  },
  forget(home) { fs.rmSync(this.file(home), { force: true }); },
};

// ---------- the filer ----------
export class Filer {
  constructor(o = {}) {
    this.home = o.home || defaultHome();
    this.cfg = { desktop: defaultDesktop(), downloads: null, flowHosts: F.FLOW_HOSTS, flowsmithHosts: F.FLOWSMITH_HOSTS, pollMs: 3000, settleMs: 4000, relayEveryMs: 30000, port: DEFAULT_PORT, relay: null, ...readJson(path.join(this.home, "config.json"), {}), ...o.config };
    if (!this.cfg.downloads?.length) this.cfg.downloads = defaultDownloads();
    this.now = o.now || (() => new Date());
    this.log = o.log || ((...a) => console.log(new Date().toLocaleTimeString(), ...a));
    this.appDir = o.appDir || APP;
    this.fetch = o.fetch || globalThis.fetch;
    this.root = path.join(this.cfg.desktop, F.ROOT);
    this.notes = path.join(this.root, F.HOME);
    this.pending = new Map();
    this.listeners = new Set();
    this.stopped = false;
  }
  p(...a) { return path.join(this.notes, ...a); }

  async start() {
    await fsp.mkdir(this.notes, { recursive: true });
    for (const d of ["messages", "inbox"]) await fsp.mkdir(this.p(d), { recursive: true });
    this.state = readJson(this.p("state.json"), null) || { done: {}, hashes: {}, unsorted: {}, rulings: [], cursor: 0, retries: {} };
    this.state.maybe ||= {};
    this.state.installedAt ||= this.now().toISOString(); // downloads older than this with no origin are Ed's old files: left alone
    const shipped = F.routesFromChristmasData(readJson(path.join(this.appDir, "data", "christmas-albums.json"), { albums: [] }));
    this.routes = F.mergeRoutes(shipped, readJson(this.p("routes.json"), null));
    this.events = fs.existsSync(this.p("events.jsonl")) ? fs.readFileSync(this.p("events.jsonl"), "utf8").split("\n").filter(Boolean).map((l) => { try { return JSON.parse(l); } catch { return null; } }).filter(Boolean) : [];
    this.ledgerHead = (() => { try { const ls = fs.readFileSync(this.p("ledger.jsonl"), "utf8").trim().split("\n"); return JSON.parse(ls[ls.length - 1]); } catch { return { hash: "", n: 0 }; } })();
    this.status = { ...F.blankStatus(this.now()), version: VERSION, on: true, watching: this.cfg.downloads.map((d) => path.basename(d) || d), root: this.root, errors: [] };
    this.status.remote = { state: this.cfg.relay?.deviceId ? "starting" : "off" };
    // the takes already filed count as already here (no copy twice)
    for (const m of this.manifests()) for (const t of m.tracks) for (const k of t.takes) if (k.sha256) this.state.hashes[k.sha256] ||= `${m.album.folder}/${t.folder}/${k.file}`;
    await this.saveState();
    return this;
  }

  manifests() {
    const out = [];
    let dirs = []; try { dirs = fs.readdirSync(this.root, { withFileTypes: true }).filter((d) => d.isDirectory() && d.name !== F.HOME && d.name !== F.UNSORTED); } catch { return out; }
    for (const d of dirs) { const m = readJson(path.join(this.root, d.name, "manifest.json")); if (m?.format === F.MANIFEST_FORMAT) out.push({ ...m, _dir: d.name }); }
    return out;
  }
  inside(p) {
    const r = path.resolve(p), root = path.resolve(this.root);
    if (r !== root && !r.startsWith(root + path.sep)) throw new Error(`refused to write outside ${F.ROOT}: ${p}`);
    return r;
  }
  async saveState() { await writeJsonAtomic(this.p("state.json"), this.state); }
  async saveRoutes() { await writeJsonAtomic(this.p("routes.json"), this.routes); }

  async ledger(entry) {
    const e = { at: this.now().toISOString(), ...entry, n: this.ledgerHead.n + 1, prev: this.ledgerHead.hash };
    e.hash = sha(e.prev + JSON.stringify({ ...e, hash: undefined }));
    await fsp.appendFile(this.p("ledger.jsonl"), JSON.stringify(e) + "\n");
    this.ledgerHead = e;
  }
  async emit(type, fields) {
    const ev = await O.seal(this.events, O.makeEvent(type, { source: "filer", ...fields }, this.now()));
    this.events.push(ev);
    await fsp.appendFile(this.p("events.jsonl"), JSON.stringify(ev) + "\n");
    for (const fn of this.listeners) try { fn("event", ev); } catch { /* a closed page */ }
    return ev;
  }
  error(text) {
    this.status.errors = [{ at: this.now().toISOString(), text }, ...this.status.errors].slice(0, 8);
    this.log("problem:", text);
  }

  /** Files worth looking at: the top of each Downloads folder, and the Conductor's Flow Music Albums tree inside it. */
  candidates(dl) {
    const out = [];
    let top = []; try { top = fs.readdirSync(dl, { withFileTypes: true }); } catch { return out; }
    for (const d of top) {
      if (d.isFile()) out.push({ abs: path.join(dl, d.name), rel: d.name });
      else if (d.isDirectory() && d.name === F.ROOT && path.resolve(dl, d.name) !== path.resolve(this.root)) { // (Downloads = Desktop: never re-file our own folder)
        const walk = (dir, rel, depth) => {
          let es = []; try { es = fs.readdirSync(dir, { withFileTypes: true }); } catch { return; }
          for (const e of es) {
            if (e.isFile()) out.push({ abs: path.join(dir, e.name), rel: `${rel}/${e.name}` });
            else if (e.isDirectory() && depth < 2) walk(path.join(dir, e.name), `${rel}/${e.name}`, depth + 1);
          }
        };
        walk(path.join(dl, d.name), d.name, 0);
      }
    }
    return out;
  }

  /** Has this file finished downloading? Same size and time for settleMs, not empty, no partial file beside it, not locked. */
  async settled(abs) {
    let st; try { st = await fsp.stat(abs); } catch { this.pending.delete(abs); return null; }
    const key = `${st.size}:${st.mtimeMs}`, t = this.now().getTime();
    const p = this.pending.get(abs);
    if (!p || p.key !== key) { this.pending.set(abs, { key, since: t }); return null; }
    if (t - p.since < this.cfg.settleMs || st.size === 0) return null;
    for (const ext of [".crdownload", ".part", ".partial", ".download"]) if (exists(abs + ext)) return null;
    if (WIN) { try { const fd = fs.openSync(abs, "r+"); fs.closeSync(fd); } catch (e) { if (e.code === "EBUSY") return null; } }
    this.pending.delete(abs);
    return st;
  }

  async tick() {
    this.status.heartbeatAt = this.now().toISOString();
    let waitingDownload = 0;
    for (const dl of this.cfg.downloads) {
      for (const c of this.candidates(dl)) {
        if (F.PARTIAL.test(path.basename(c.abs))) { waitingDownload++; continue; }
        if (/:Zone\.Identifier$/i.test(c.abs)) continue;
        const prev = this.state.done[c.abs];
        if (prev) { try { const s = fs.statSync(c.abs); if (`${s.size}:${s.mtimeMs}` === prev.key) continue; } catch { continue; } }
        const st = await this.settled(c.abs);
        if (!st) { if (this.pending.has(c.abs)) waitingDownload++; continue; }
        const key = `${st.size}:${st.mtimeMs}`;
        try {
          const outcome = await this.handle(c, st);
          if (outcome !== "retry") this.state.done[c.abs] = { key, outcome, at: this.now().toISOString() };
          delete this.state.retries[c.abs];
        } catch (e) {
          const n = (this.state.retries[c.abs] || 0) + 1;
          this.state.retries[c.abs] = n;
          this.error(F.plainError(e, `Couldn't file ${path.basename(c.abs)}${n >= 3 ? " (gave up after 3 tries)" : " (trying again)"}`));
          if (n >= 3) this.state.done[c.abs] = { key, outcome: `failed: ${e.message}`, at: this.now().toISOString() };
        }
      }
    }
    await this.readInbox();
    this.status.counts.waitingDownload = waitingDownload;
    await this.saveState();
    await this.writeStatus();
  }

  async handle({ abs, rel }, st = null) {
    const origin = readOrigin(abs, { flowHosts: this.cfg.flowHosts, flowsmithHosts: this.cfg.flowsmithHosts });
    const d = F.classify({ rel, origin, routes: this.routes, now: this.now() });
    if (d.wait) return "retry";
    if (d.act === "skip" && !origin.known && F.MEDIA.test(abs) && st && st.mtimeMs >= new Date(this.state.installedAt).getTime() - 60e3) {
      // a new song file with no record of where it came from: Ed is asked (never a silent guess either way)
      const id = sha(abs).slice(0, 16);
      this.state.maybe[id] = { abs, name: path.basename(abs), size: st.size, at: this.now().toISOString() };
      this.log(`not sure it's from Flow Music: ${path.basename(abs)} (asking you on the dashboard)`);
      return "asked Ed";
    }
    if (d.act === "skip") { this.status.counts.skipped++; return `skipped: ${d.why}`; }
    if (d.act === "message") { await this.message(readJson(abs), abs); return "message"; }
    if (d.act === "text") return await this.copyText(abs, d);
    const bytes = await fsp.readFile(abs);
    const r = await this.fileBytes(bytes, d, { source: rel.startsWith(F.ROOT) ? "the Conductor" : "download", original: path.basename(abs) });
    return r.outcome;
  }

  albumDir(album) { return this.inside(path.join(this.root, F.safeSegment(album.folder || album.title, 50))); }
  songDir(albumDir, song) {
    let names = []; try { names = fs.readdirSync(albumDir, { withFileTypes: true }).filter((d) => d.isDirectory()).map((d) => d.name); } catch { /* new album */ }
    const same = names.find((n) => n.match(/^(\d{1,2})\s*-/) && Number(n.match(/^(\d{1,2})/)[1]) === song.no);
    return this.inside(path.join(albumDir, same || F.songFolder(song.no, song.title || `Track ${song.no}`)));
  }
  takesIn(songDir, track) {
    const ks = new Set((track?.takes || []).map((k) => k.k));
    for (const sub of ["", F.REVIEW, path.join(F.REVIEW, F.DISPOSED)]) {
      let fsn = []; try { fsn = fs.readdirSync(path.join(songDir, sub)); } catch { continue; }
      for (const n of fsn) { const m = n.match(/^take\s*(\d+)\s*-/i) || n.match(/\(take (\d+)\)\.[a-z0-9]+$/i); if (m) ks.add(Number(m[1])); }
    }
    return [...ks];
  }

  /** Write bytes into dir under a free name (never over another file), then read them back. */
  async writeChecked(dir, name, bytes) {
    this.inside(dir);
    await fsp.mkdir(dir, { recursive: true });
    const taken = new Set((await fsp.readdir(dir)).map((n) => n.toLowerCase()));
    const final = F.freeName(name, taken), to = path.join(dir, final), tmp = path.join(dir, `.${final}.flowsmith-tmp`);
    await fsp.writeFile(tmp, bytes, { flag: "wx" });
    await this.place(tmp, to);
    const back = await fsp.readFile(to);
    return { name: final, abs: to, verified: back.length === bytes.length && sha(back) === sha(bytes) };
  }
  /** Move a file to a name that must not exist yet (a hard link can't replace a file, so nothing is overwritten). */
  async place(from, to) {
    try { await fsp.link(from, to); await fsp.unlink(from); }
    catch (e) {
      if (e.code === "EEXIST") throw Object.assign(new Error(`${path.basename(to)} already exists`), { code: "EEXIST" });
      if (exists(to)) throw Object.assign(new Error(`${path.basename(to)} already exists`), { code: "EEXIST" });
      await fsp.rename(from, to); // drives without hard links (FAT, exFAT)
    }
  }
  rel(abs) { return path.relative(this.cfg.desktop, abs).split(path.sep).join("/"); }

  /** File one take (from a download or the relay). d: a classify() decision ("file" or "unsorted"). */
  async fileBytes(bytes, d, { source = "download", original = "" } = {}) {
    const hash = sha(bytes);
    if (this.state.hashes[hash]) { this.status.counts.duplicates++; this.log(`already filed: ${original} (same as ${this.state.hashes[hash]})`); return { outcome: "duplicate", rel: `${F.ROOT}/${this.state.hashes[hash]}`, sha256: hash, duplicate: true }; }
    const seconds = F.mediaSeconds(bytes, original || `x${d.ext}`);
    if (d.act === "unsorted") {
      const w = await this.writeChecked(path.join(this.root, F.UNSORTED), F.safeSegment(original || `${d.flowTitle}${d.ext}`, 120), bytes);
      this.state.hashes[hash] = `${F.UNSORTED}/${w.name}`;
      this.state.unsorted[w.name] = { flowTitle: d.flowTitle, why: d.why, at: this.now().toISOString(), sha256: hash, seconds, source, original };
      await this.ledger({ action: "write", to: this.rel(w.abs), sha256: hash, bytes: bytes.length, source, original });
      await this.emit("note", { note: `Unsorted: ${w.name} (${d.why})`, file: w.name, take: { seconds } });
      this.log(`Unsorted: ${w.name} (${d.why})`);
      return { outcome: "unsorted", rel: this.rel(w.abs), sha256: hash, verified: w.verified };
    }
    const aDir = this.albumDir(d.album), sDir = this.songDir(aDir, d.song);
    const mPath = path.join(aDir, "manifest.json");
    let m = readJson(mPath);
    const track = m?.tracks?.find((t) => t.no === d.song.no);
    const used = this.takesIn(sDir, track);
    const k = d.k && !used.includes(d.k) ? d.k : F.nextTake(used);
    const w = await this.writeChecked(path.join(sDir, F.REVIEW), F.reviewName(k, d.flowTitle, d.ext), bytes);
    const albumRef = { no: d.album.no ?? null, title: d.album.title, folder: path.basename(aDir) };
    const songRef = { no: d.song.no, title: d.song.title || path.basename(sDir).replace(/^\d+\s*-\s*/, "") };
    const named = { no: d.song.no, title: d.song.title || "" }; // the log only carries a real title ("Track 3" is a folder name)
    m = F.noteTake(m, albumRef, songRef, { k, file: `${F.REVIEW}/${w.name}`, path: this.rel(w.abs), flowTitle: d.flowTitle, bytes: bytes.length, sha256: hash, seconds, source, how: d.how, original, verified: w.verified }, this.now());
    m.tracks.find((t) => t.no === d.song.no).folder = path.basename(sDir);
    await this.saveManifest(aDir, m);
    this.state.hashes[hash] = `${path.basename(aDir)}/${path.basename(sDir)}/${F.REVIEW}/${w.name}`;
    await this.ledger({ action: "write", to: this.rel(w.abs), sha256: hash, bytes: bytes.length, source, original });
    await this.emit(source === "remote" ? "delivered" : "filed", { album: albumRef, track: named, take: { k, flowTitle: d.flowTitle, seconds, file: w.name }, path: this.rel(w.abs), verified: w.verified, how: d.how, sha256: hash });
    this.status.counts.filed++;
    this.status.lastFiled = { album: albumRef.title, albumNo: albumRef.no, no: songRef.no, title: songRef.title, k, seconds, at: this.now().toISOString(), where: this.rel(w.abs), verified: w.verified };
    this.log(`filed: ${this.rel(w.abs)}${w.verified ? " ✓" : " (NOT verified)"} [${d.how}]`);
    // a ruling that arrived before the file (Ed decided in chat): apply it now
    for (const r of [...this.state.rulings]) if (r.no === d.song.no && r.k === k && this.sameAlbum(r.album, albumRef)) await this.rule(r);
    return { outcome: "filed", rel: this.rel(w.abs), sha256: hash, verified: w.verified, k };
  }
  sameAlbum(ref, a) {
    const s = String(ref ?? "");
    return s === String(a.no ?? "") || s === a.folder || s === a.title || F.safeSegment(s, 50) === a.folder;
  }
  async saveManifest(aDir, m) {
    await writeJsonAtomic(path.join(aDir, "manifest.json"), m);
    await writeJsonAtomic(path.join(aDir, "manifest.txt"), F.manifestText(m));
  }
  async copyText(abs, d) {
    const aDir = this.albumDir(d.album), sDir = this.songDir(aDir, d.song);
    const bytes = await fsp.readFile(abs);
    const there = path.join(sDir, d.name);
    if (exists(there) && sha(fs.readFileSync(there)) === sha(bytes)) return "text already there";
    const w = await this.writeChecked(sDir, d.name, bytes);
    await this.ledger({ action: "write", to: this.rel(w.abs), sha256: sha(bytes), bytes: bytes.length, source: "the Conductor", original: d.name });
    return "text copied";
  }

  findAlbum(ref) {
    return this.manifests().find((m) => this.sameAlbum(ref, { no: m.album.no, title: m.album.title, folder: m._dir })) || null;
  }
  /** Ed's keep/dispose: move the take out of Review (keep: into the song folder with its final name). */
  async rule(r) {
    const m = this.findAlbum(r.album);
    const t = m?.tracks.find((x) => x.no === r.no), take = t?.takes.find((x) => x.k === r.k);
    if (!take) { // not filed yet: remember it
      if (!this.state.rulings.some((x) => JSON.stringify(x) === JSON.stringify(r))) this.state.rulings.push(r);
      return { waiting: true };
    }
    this.state.rulings = this.state.rulings.filter((x) => !(x.no === r.no && x.k === r.k && this.sameAlbum(x.album, { no: m.album.no, title: m.album.title, folder: m._dir })));
    if (take.review === r.ruling) return { already: true };
    const aDir = path.join(this.root, m._dir), sDir = path.join(aDir, t.folder);
    const from = this.inside(path.join(sDir, take.file));
    if (!exists(from)) { this.error(`${t.title} take ${r.k}: the file isn't where the manifest says (${take.file}); nothing moved.`); return { missing: true }; }
    const ext = F.extOf(from);
    const toDir = r.ruling === "keep" ? sDir : path.join(sDir, F.REVIEW, F.DISPOSED);
    await fsp.mkdir(toDir, { recursive: true });
    const taken = new Set((await fsp.readdir(toDir)).map((n) => n.toLowerCase()));
    const name = F.freeName(r.ruling === "keep" ? F.keptName(t.no, t.title, r.k, ext) : path.basename(from), taken);
    const to = this.inside(path.join(toDir, name));
    await this.place(from, to);
    const ok = take.sha256 ? sha(await fsp.readFile(to)) === take.sha256 : exists(to);
    const file = path.relative(sDir, to).split(path.sep).join("/");
    const { _dir, ...man } = m;
    F.ruleTake(man, t.no, r.k, r.ruling, { file, path: this.rel(to), by: r.by || "Ed", now: this.now() });
    man.tracks.find((x) => x.no === t.no).takes.find((x) => x.k === r.k).verified = ok;
    await this.saveManifest(aDir, man);
    for (const [h, p] of Object.entries(this.state.hashes)) if (p.endsWith(take.file) && p.startsWith(`${_dir}/${t.folder}/`)) this.state.hashes[h] = `${_dir}/${t.folder}/${file}`;
    await this.ledger({ action: "move", from: this.rel(from), to: this.rel(to), sha256: take.sha256 || "", reason: r.ruling === "keep" ? "Ed kept it" : "Ed disposed it" });
    await this.emit(r.ruling === "keep" ? "kept" : "disposed", { album: { no: man.album.no, title: man.album.title, folder: _dir }, track: { no: t.no, title: t.title }, take: { k: r.k, seconds: take.seconds, file: name }, path: this.rel(to), verified: ok, by: r.by || "Ed" });
    this.log(`${r.ruling === "keep" ? "kept" : "disposed"}: ${this.rel(to)}`);
    return { moved: true, to: this.rel(to), verified: ok };
  }
  /** Ed names an Unsorted file: it moves into the song's Review folder, and its Flow title is remembered. */
  async assign(a) {
    const from = this.inside(path.join(this.root, F.UNSORTED, path.basename(String(a.file))));
    if (!exists(from)) { this.error(`Unsorted file ${a.file} isn't there any more.`); return { missing: true }; }
    const info = this.state.unsorted[path.basename(from)] || {};
    const A = F.albumByFolder(this.routes, a.album) || this.routes.albums.find((x) => String(x.no) === String(a.album) || x.title === a.album) || { no: null, title: String(a.album), folder: F.safeSegment(a.album, 50), songs: [] };
    const title = a.title || A.songs?.find((s) => s.no === a.no)?.title || "";
    const flowTitle = info.flowTitle || F.stem(path.basename(from));
    const bytes = await fsp.readFile(from);
    const hash = sha(bytes);
    delete this.state.hashes[hash];
    const r = await this.fileBytes(bytes, { act: "file", album: { no: A.no, title: A.title, folder: A.folder }, song: { no: a.no, title }, k: null, flowTitle, ext: F.extOf(from), how: "you assigned it" }, { source: "unsorted", original: path.basename(from) });
    if (r.outcome !== "filed") this.state.hashes[hash] ||= `${F.UNSORTED}/${path.basename(from)}`;
    if (r.outcome === "filed" && r.verified) {
      // the copy in the song folder is checked: the Unsorted one moves to _filer/assigned (kept, out of the way)
      await fsp.mkdir(this.p("assigned"), { recursive: true });
      const taken = new Set((await fsp.readdir(this.p("assigned"))).map((n) => n.toLowerCase()));
      await this.place(from, this.p("assigned", F.freeName(path.basename(from), taken)));
      delete this.state.unsorted[path.basename(from)];
      await this.emit("assigned", { album: { no: A.no, title: A.title, folder: A.folder }, track: { no: a.no, title }, take: { k: r.k, flowTitle }, path: r.rel, verified: true });
    }
    this.routes = F.addAlias(this.routes, A.folder, a.no, flowTitle, title);
    await this.saveRoutes();
    return r;
  }
  /** Ed's answer about a download with no origin: "flow" files it like a Flow download, "ignore" forgets it. */
  async adopt(f) {
    const m = this.state.maybe[f.id];
    if (!m) return { missing: true };
    delete this.state.maybe[f.id];
    if (f.as !== "flow") { this.log(`left alone: ${m.name}`); return { ignored: true }; }
    let bytes; try { bytes = await fsp.readFile(m.abs); } catch { this.error(`${m.name} isn't in Downloads any more.`); return { missing: true }; }
    const d = F.classify({ rel: m.name, origin: F.originOf(["https://flowmusic.app/"]), routes: this.routes, now: this.now() });
    if (d.act !== "file" && d.act !== "unsorted") return { skipped: d.why };
    return this.fileBytes(bytes, { ...d, how: d.how ? `${d.how} (you said it came from Flow)` : d.how }, { source: "download", original: m.name });
  }
  async message(msg, abs = null) {
    const bad = F.checkMessage(msg);
    if (bad) { this.error(`A FLOWSMITH message was ignored: ${bad}.`); }
    else if (msg.kind === "routes") { this.routes = F.mergeRoutes(this.routes, msg.routes); await this.saveRoutes(); this.log(`song list updated (${this.routes.albums.length} albums)`); }
    else if (msg.kind === "now-making") { this.routes.nowMaking = msg.nowMaking ? { ...msg.nowMaking, until: msg.nowMaking.until || new Date(this.now().getTime() + F.NOW_MAKING_HOURS * 3600e3).toISOString() } : null; await this.saveRoutes(); }
    else if (msg.kind === "rule") for (const r of msg.rulings) await this.rule(r);
    else if (msg.kind === "assign") for (const a of msg.assign) await this.assign(a);
    else if (msg.kind === "adopt") for (const f of msg.files) await this.adopt(f);
    if (abs) { // the message file moves into _filer/messages (it was ours)
      const taken = new Set((await fsp.readdir(this.p("messages"))).map((n) => n.toLowerCase()));
      try { await this.place(abs, this.p("messages", F.freeName(path.basename(abs), taken))); } catch { await fsp.copyFile(abs, this.p("messages", F.freeName(path.basename(abs), taken))).catch(() => {}); }
    }
    return !bad;
  }
  /** Messages FLOWSMITH wrote straight into Flow Music Albums › _filer › inbox (when it has the folder open). */
  async readInbox() {
    let names = []; try { names = (await fsp.readdir(this.p("inbox"))).filter((n) => n.endsWith(".json")).sort(); } catch { return; }
    for (const n of names) await this.message(readJson(this.p("inbox", n)), this.p("inbox", n));
  }

  summary() {
    const albums = this.manifests().map((m) => ({ folder: m._dir, title: m.album.title, no: m.album.no, songs: m.tracks.length, takes: m.tracks.reduce((n, t) => n + t.takes.length, 0), kept: m.tracks.filter((t) => t.status === "kept").length, waiting: m.tracks.reduce((n, t) => n + t.takes.filter((k) => k.review === "pending").length, 0) }));
    const waiting = this.manifests().flatMap((m) => m.tracks.flatMap((t) => t.takes.filter((k) => k.review === "pending").map((k) => ({ album: m.album.title, albumNo: m.album.no, folder: m._dir, no: t.no, title: t.title, k: k.k, flowTitle: k.flowTitle, seconds: k.seconds, file: `${m._dir}/${t.folder}/${k.file}` }))));
    const unsorted = Object.entries(this.state.unsorted).map(([file, u]) => ({ file, flowTitle: u.flowTitle, why: u.why, at: u.at, seconds: u.seconds }));
    const maybe = Object.entries(this.state.maybe).map(([id, m]) => ({ id, file: m.name, at: m.at, size: m.size }));
    return { ...this.status, albums, waiting, unsorted, maybe, nowMaking: F.nowMakingActive(this.routes, this.now()) };
  }
  async writeStatus() {
    const s = this.summary();
    await writeJsonAtomic(this.p("status.json"), s);
    for (const fn of this.listeners) try { fn("status", s); } catch { /* a closed page */ }
  }

  // ----- the remote connector (outbound only) -----
  async api(method, p, body) {
    const sec = this.secret || (this.secret = secrets.load(this.home));
    if (!this.cfg.relay?.url || !sec?.deviceToken) throw new Error("not paired");
    const r = await this.fetch(this.cfg.relay.url.replace(/\/+$/, "") + p, { method, headers: { authorization: `Bearer ${sec.deviceToken}`, "content-type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) throw Object.assign(new Error(j.error || `relay answered ${r.status}`), { status: r.status });
    return j;
  }
  async relaySync() {
    if (!this.cfg.relay?.deviceId) return;
    try {
      const pull = await this.api("GET", "/v1/agent/pull");
      for (const d of pull.deliveries || []) await this.receive(d);
      const batch = this.events.slice(this.state.cursor || 0, (this.state.cursor || 0) + 200);
      if (batch.length) { await this.api("POST", "/v1/agent/events", { events: batch }); this.state.cursor = (this.state.cursor || 0) + batch.length; }
      const s = this.summary();
      const summary = { version: VERSION, on: true, heartbeatAt: s.heartbeatAt, lastFiled: s.lastFiled, albums: s.albums, waiting: s.waiting.length, unsorted: s.unsorted.length, maybe: s.maybe.length, errors: s.errors.slice(0, 3), counts: s.counts };
      // status only when it changed or every 5 minutes (keeps the free relay well inside its monthly calls)
      const sig = JSON.stringify({ ...summary, heartbeatAt: undefined });
      if (sig !== this.lastStatusSig || Date.now() - (this.lastStatusAt || 0) > 300e3) { await this.api("POST", "/v1/agent/status", { summary }); this.lastStatusSig = sig; this.lastStatusAt = Date.now(); }
      this.status.remote = { state: "connected", lastSync: this.now().toISOString(), deviceId: this.cfg.relay.deviceId };
    } catch (e) {
      const st = e.status === 401 || e.status === 403 ? "revoked" : "offline";
      this.status.remote = { ...this.status.remote, state: st, problem: st === "revoked" ? "This computer was disconnected from the relay. Pair again to reconnect." : `Can't reach the relay (${e.message}); songs wait there and arrive when it answers.` };
    }
    await this.saveState();
  }
  async receive(d) {
    const sec = this.secret || secrets.load(this.home);
    let result;
    try {
      const url = new URL(d.download.url, this.cfg.relay.url).toString();
      const r = await this.fetch(url);
      if (!r.ok) throw new Error(`download answered ${r.status}`);
      const plain = Seal.open(Buffer.from(await r.arrayBuffer()), d.enc, d.meta, sec.privateKey, sec.publicKey);
      const meta = d.meta;
      const decision = { act: "file", album: { no: Number.isInteger(meta.album.no) ? meta.album.no : null, title: meta.album.title, folder: F.safeSegment(meta.album.folder || meta.album.title, 50) }, song: { no: meta.track.no, title: meta.track.title || "" }, k: Number.isInteger(meta.take) ? meta.take : null, flowTitle: meta.flowTitle || F.stem(meta.fileName), ext: F.extOf(meta.fileName), how: `sent from ${meta.from || "a cloud session"}` };
      if (!F.MEDIA.test(meta.fileName)) throw new Error("only audio and video files are accepted");
      result = await this.fileBytes(plain, decision, { source: "remote", original: F.safeSegment(meta.fileName, 120) });
      await this.api("POST", "/v1/agent/ack", { id: d.id, ok: true, sha256: result.sha256, bytes: plain.length, path: result.rel, note: result.duplicate ? "already on the Desktop" : "" });
    } catch (e) {
      this.error(F.plainError(e, `A song sent from the cloud (${d.meta?.fileName || d.id}) couldn't be filed`));
      await this.api("POST", "/v1/agent/ack", { id: d.id, ok: false, note: String(e.message).slice(0, 200) }).catch(() => {});
    }
    return result;
  }

  async run({ dashboard = true } = {}) {
    await this.start();
    if (dashboard) await this.serveDashboard().catch((e) => this.error(`The dashboard couldn't start: ${e.message}`));
    this.log(`FLOWSMITH Filer ${VERSION}: watching ${this.cfg.downloads.join(", ")} → ${this.root}`);
    let lastRelay = 0;
    const stop = async () => { this.stopped = true; this.status.on = false; await this.writeStatus().catch(() => {}); this.server?.close(); process.exit(0); };
    process.on("SIGINT", stop); process.on("SIGTERM", stop);
    while (!this.stopped) {
      await this.tick().catch((e) => this.error(F.plainError(e)));
      if (this.cfg.relay?.deviceId && Date.now() - lastRelay >= this.cfg.relayEveryMs) { lastRelay = Date.now(); await this.relaySync(); }
      await new Promise((r) => setTimeout(r, this.cfg.pollMs));
    }
  }

  // ----- the desktop dashboard: only this computer can open it (127.0.0.1, a key in a cookie) -----
  dashKey() {
    const p = path.join(this.home, "dashboard.key");
    if (!exists(p)) { fs.mkdirSync(this.home, { recursive: true }); fs.writeFileSync(p, randomBytes(24).toString("base64url"), { mode: 0o600 }); }
    return fs.readFileSync(p, "utf8").trim();
  }
  async serveDashboard(port = this.cfg.port) {
    const key = this.dashKey();
    const files = { "/": "filer/dashboard.html", "/assets/js/ops.js": "assets/js/ops.js", "/assets/js/ops-ui.js": "assets/js/ops-ui.js", "/assets/js/filer.js": "assets/js/filer.js", "/data/christmas-albums.json": "data/christmas-albums.json", "/data/ops-seed.json": "data/ops-seed.json", "/icon.svg": "assets/icons/icon.svg" };
    const types = { ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".json": "application/json", ".svg": "image/svg+xml" };
    const okKey = (v) => { const a = Buffer.from(String(v || "")), b = Buffer.from(key); return a.length === b.length && timingSafeEqual(a, b); };
    const cookieKey = (req) => (String(req.headers.cookie || "").match(/(?:^|;\s*)fs_key=([^;]+)/) || [])[1];
    this.server = http.createServer(async (req, res) => {
      const host = String(req.headers.host || "");
      if (host !== `127.0.0.1:${this.port}` && host !== `localhost:${this.port}`) { res.writeHead(421).end("Open the dashboard from its shortcut."); return; }
      const u = new URL(req.url, `http://${host}`);
      if (u.searchParams.has("key")) {
        if (!okKey(u.searchParams.get("key"))) { res.writeHead(403).end("Wrong key."); return; }
        res.writeHead(302, { "set-cookie": `fs_key=${key}; Path=/; HttpOnly; SameSite=Strict; Max-Age=31536000`, location: "/" }).end(); return;
      }
      if (!okKey(cookieKey(req))) { res.writeHead(401, { "content-type": "text/html; charset=utf-8" }).end("<p style='font:20px system-ui;padding:24px'>Open FLOWSMITH Dashboard from its shortcut on your Desktop.</p>"); return; }
      if (req.method === "POST") {
        const origin = String(req.headers.origin || "");
        if (origin !== `http://127.0.0.1:${this.port}` && origin !== `http://localhost:${this.port}`) { res.writeHead(403).end(); return; }
        let raw = ""; for await (const c of req) { raw += c; if (raw.length > 65536) break; }
        try {
          const b = JSON.parse(raw);
          if (u.pathname === "/api/act") {
            const ok = await this.message(F.makeMessage(b.kind, b.body || {}, this.now()));
            await this.writeStatus();
            res.writeHead(ok ? 200 : 400, { "content-type": "application/json" }).end(JSON.stringify({ ok }));
            return;
          }
        } catch (e) { res.writeHead(400).end(JSON.stringify({ error: e.message })); return; }
        res.writeHead(404).end(); return;
      }
      if (u.pathname === "/api/state") { res.writeHead(200, { "content-type": "application/json", "cache-control": "no-store" }).end(JSON.stringify({ status: this.summary(), events: this.events, routes: this.routes })); return; }
      if (u.pathname === "/api/stream") {
        res.writeHead(200, { "content-type": "text/event-stream", "cache-control": "no-store", connection: "keep-alive" });
        res.write(": hello\n\n");
        const fn = (type, data) => res.write(`event: ${type}\ndata: ${JSON.stringify(data)}\n\n`);
        this.listeners.add(fn); req.on("close", () => this.listeners.delete(fn));
        return;
      }
      if (u.pathname === "/api/media") {
        try {
          const maybe = this.state.maybe[String(u.searchParams.get("maybe") || "")];
          const p = maybe ? maybe.abs : this.inside(path.join(this.root, ...String(u.searchParams.get("path") || "").split("/")));
          if (!F.MEDIA.test(p)) throw new Error("not a song");
          const st = await fsp.stat(p);
          res.writeHead(200, { "content-type": F.VIDEO.test(p) ? "video/mp4" : "audio/mpeg", "content-length": st.size });
          fs.createReadStream(p).pipe(res);
        } catch { res.writeHead(404).end(); }
        return;
      }
      const f = files[u.pathname];
      if (!f) { res.writeHead(404).end(); return; }
      try { res.writeHead(200, { "content-type": types[path.extname(f)] || "application/octet-stream", "cache-control": "no-store" }).end(await fsp.readFile(path.join(this.appDir, f))); }
      catch { res.writeHead(404).end(); }
    });
    await new Promise((ok, no) => { this.server.once("error", no); this.server.listen(port, "127.0.0.1", ok); });
    this.port = this.server.address().port;
    this.dashUrl = `http://127.0.0.1:${this.port}/?key=${key}`;
    return this.dashUrl;
  }
}

// ---------- pairing (Ed approves the code; nothing is connected before that) ----------
export async function pair({ home, relay = DEFAULT_RELAY, name = os.hostname(), fetch = globalThis.fetch, wait = true, log = console.log, pollMs = 3000, timeoutMs = 10 * 60e3 } = {}) {
  if (!/^https:\/\//.test(relay) && !/^http:\/\/(127\.0\.0\.1|localhost)[:/]/.test(relay)) throw new Error("The relay must be an https:// address.");
  const keys = Seal.newDeviceKeys();
  const r = await fetch(relay.replace(/\/+$/, "") + "/v1/pair/start", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ name, publicKey: keys.publicKey }) });
  const j = await r.json();
  if (!r.ok) throw new Error(j.error || `relay answered ${r.status}`);
  fs.mkdirSync(home, { recursive: true });
  const where = secrets.save(home, { deviceToken: j.deviceToken, privateKey: keys.privateKey, publicKey: keys.publicKey, deviceId: j.deviceId });
  const cfgPath = path.join(home, "config.json");
  fs.writeFileSync(cfgPath, JSON.stringify({ ...readJson(cfgPath, {}), relay: { url: relay, deviceId: j.deviceId, name } }, null, 2));
  log(`\n  Pairing code:  ${j.pairCode}\n\n  Tell Claude: "approve FLOWSMITH pairing code ${j.pairCode}" (it expires in 10 minutes).\n  This computer's keys are saved with ${where}.\n`);
  if (!wait) return { ...j, keys };
  const t0 = Date.now();
  while (Date.now() - t0 < timeoutMs) {
    await new Promise((ok) => setTimeout(ok, pollMs));
    const h = await fetch(relay.replace(/\/+$/, "") + "/v1/agent/hello", { headers: { authorization: `Bearer ${j.deviceToken}` } }).then((x) => x.json()).catch(() => ({}));
    if (h.status === "active") { log("  Paired. Songs sent from the cloud will land in Desktop › Flow Music Albums."); return { ...j, status: "active" }; }
    if (h.status === "revoked") throw new Error("This pairing was revoked.");
  }
  throw new Error("The code wasn't approved within 10 minutes. Run pair again for a new code.");
}

// ---------- command line ----------
async function main(argv) {
  const cmd = argv[0] && !argv[0].startsWith("--") ? argv[0] : "run";
  const opt = (k) => { const i = argv.indexOf(k); return i >= 0 ? argv[i + 1] : undefined; };
  const many = (k) => argv.flatMap((a, i) => (a === k ? [argv[i + 1]] : []));
  const home = opt("--home") || defaultHome();
  const config = {};
  if (opt("--desktop")) config.desktop = opt("--desktop");
  if (many("--downloads").length) config.downloads = many("--downloads");
  if (opt("--port")) config.port = Number(opt("--port"));
  if (cmd === "setup") {
    fs.mkdirSync(home, { recursive: true });
    const cfgPath = path.join(home, "config.json");
    const cfg = { ...readJson(cfgPath, {}), desktop: config.desktop || defaultDesktop(), downloads: config.downloads || defaultDownloads(), port: config.port || DEFAULT_PORT };
    fs.writeFileSync(cfgPath, JSON.stringify(cfg, null, 2));
    fs.mkdirSync(path.join(cfg.desktop, F.ROOT, F.HOME), { recursive: true });
    const f = new Filer({ home }); const key = f.dashKey();
    console.log(JSON.stringify({ home, desktop: cfg.desktop, downloads: cfg.downloads, folder: path.join(cfg.desktop, F.ROOT), dashboard: `http://127.0.0.1:${cfg.port}/?key=${key}` }, null, 2));
    return;
  }
  if (cmd === "pair") { await pair({ home, relay: opt("--relay") || readJson(path.join(home, "config.json"), {})?.relay?.url || DEFAULT_RELAY, name: opt("--name") || os.hostname() }); return; }
  if (cmd === "unpair" || cmd === "phone-link") {
    const f = new Filer({ home, config });
    if (cmd === "unpair") { await f.api("POST", "/v1/agent/revoke").catch((e) => console.log(`The relay couldn't be told (${e.message}); forgetting the keys here anyway.`)); secrets.forget(home); const cfgPath = path.join(home, "config.json"); const c = readJson(cfgPath, {}); delete c.relay; fs.writeFileSync(cfgPath, JSON.stringify(c, null, 2)); console.log("This computer is disconnected from the relay. Nothing else changed."); return; }
    const j = await f.api("POST", "/v1/agent/viewer");
    console.log(`Open this on your phone (it is your read-only login; anyone with it can see your album status):\nhttps://namastegeitz.github.io/Eddie-G/flowsmith/#dashboard&relay=${encodeURIComponent(f.cfg.relay.url)}&view=${j.viewerToken}`);
    return;
  }
  const f = new Filer({ home, config });
  if (cmd === "status") { await f.start(); console.log(JSON.stringify(f.summary(), null, 2)); return; }
  if (cmd === "once") { await f.start(); f.cfg.settleMs = 0; for (let i = 0; i < 2; i++) await f.tick(); if (f.cfg.relay?.deviceId) await f.relaySync(); console.log(JSON.stringify({ filed: f.status.counts, lastFiled: f.status.lastFiled, errors: f.status.errors }, null, 2)); return; }
  await f.run({ dashboard: !argv.includes("--no-dashboard") });
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.title = "FLOWSMITH Filer";
  main(process.argv.slice(2)).catch((e) => { console.error(`FLOWSMITH Filer: ${e.message}`); process.exit(1); });
}
