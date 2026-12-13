// FLOWSMITH stem player: opens the stems Flow Music downloads (a .zip of .m4a files, or the files
// themselves) and plays them together, sample-locked, with mute / solo / volume per stem and a mixdown
// to WAV. Pure helpers at the top run in Node tests too; nothing touches the DOM at import.

export const STEM_TYPES = [
  { id: "vocals", label: "Vocals", tone: "cream", re: /vocal|vox|voice|a ?cappella|acapella|sing/i },
  { id: "drums", label: "Drums", tone: "red", re: /drum|perc|beat|kick|snare|hat/i },
  { id: "bass", label: "Bass", tone: "orange", re: /bass|808|sub/i },
  { id: "other", label: "Other", tone: "yellow", re: /other|instr|music|melod|keys|synth|guitar|piano|accomp|chords|pad/i },
];
export const STEM_ORDER = ["vocals", "drums", "bass", "other"];
export const AUDIO_EXT = /\.(m4a|mp4|aac|mp3|wav|wave|flac|ogg|oga|opus|webm|aif|aiff|caf)$/i;

/** Which stem a file is, from its name ("The Ancient Hunt_stems/drums.m4a" -> drums). */
export function stemType(name) {
  const base = String(name || "").split(/[\\/]/).pop().replace(/\.[^.]+$/, "");
  for (const t of STEM_TYPES) if (t.re.test(base)) return t.id;
  return "other";
}
export const baseName = (name) => String(name || "").split(/[\\/]/).pop();

// ---------- zip reading (no library: central directory + DecompressionStream) ----------

const u16 = (d, o) => d[o] | (d[o + 1] << 8);
const u32 = (d, o) => (d[o] | (d[o + 1] << 8) | (d[o + 2] << 16) | (d[o + 3] << 24)) >>> 0;

async function inflateRaw(bytes) {
  const ds = new DecompressionStream("deflate-raw");
  const stream = new Blob([bytes]).stream().pipeThrough(ds);
  return new Uint8Array(await new Response(stream).arrayBuffer());
}

export function isZip(bytes) { return bytes.length >= 4 && bytes[0] === 0x50 && bytes[1] === 0x4b && (bytes[2] === 3 || bytes[2] === 5); }

/** Unzip an archive. Returns [{name, data: Uint8Array}] for files (folders and Mac junk skipped). */
export async function unzip(buffer) {
  const d = buffer instanceof Uint8Array ? buffer : new Uint8Array(buffer);
  let eocd = -1;
  for (let i = d.length - 22; i >= Math.max(0, d.length - 22 - 65535); i--) if (u32(d, i) === 0x06054b50) { eocd = i; break; }
  if (eocd < 0) throw new Error("This .zip looks damaged or incomplete. Download it again.");
  const count = u16(d, eocd + 10);
  let p = u32(d, eocd + 16);
  if (p === 0xffffffff || count === 0xffff) throw new Error("This .zip is too large to open here (ZIP64). Extract it first, then pick the files.");
  const out = [];
  for (let n = 0; n < count; n++) {
    if (u32(d, p) !== 0x02014b50) throw new Error("This .zip's file list is damaged. Download it again.");
    const flags = u16(d, p + 8), method = u16(d, p + 10), csize = u32(d, p + 20), usize = u32(d, p + 24);
    const nlen = u16(d, p + 28), xlen = u16(d, p + 30), clen = u16(d, p + 32), local = u32(d, p + 42);
    const name = new TextDecoder(flags & 0x800 ? "utf-8" : "utf-8").decode(d.subarray(p + 46, p + 46 + nlen));
    p += 46 + nlen + xlen + clen;
    if (name.endsWith("/") || /(^|\/)__MACOSX\/|(^|\/)\._|(^|\/)\.DS_Store$/.test(name)) continue;
    if (flags & 1) throw new Error(`"${baseName(name)}" is password-protected. Extract it first, then pick the files.`);
    const start = local + 30 + u16(d, local + 26) + u16(d, local + 28);
    const raw = d.subarray(start, start + csize);
    let data;
    if (method === 0) data = raw.slice();
    else if (method === 8) data = await inflateRaw(raw);
    else throw new Error(`"${baseName(name)}" uses a compression this app can't open (method ${method}). Extract the .zip first.`);
    if (usize && data.length !== usize) throw new Error(`"${baseName(name)}" didn't unzip cleanly. Download the .zip again.`);
    out.push({ name, data });
  }
  return out;
}

/** Expand picked/dropped files: zips are opened, audio kept, the rest reported. */
export async function collectAudio(files) {
  const audio = [], skipped = [];
  for (const f of files) {
    const bytes = new Uint8Array(await f.arrayBuffer());
    if (/\.zip$/i.test(f.name) || isZip(bytes)) {
      for (const e of await unzip(bytes)) (AUDIO_EXT.test(e.name) ? audio : skipped).push(AUDIO_EXT.test(e.name) ? { name: baseName(e.name), from: f.name, data: e.data } : { name: baseName(e.name), why: "not an audio file" });
    } else if (AUDIO_EXT.test(f.name) || /^audio\//.test(f.type || "")) audio.push({ name: f.name, data: bytes });
    else skipped.push({ name: f.name, why: "not an audio file" });
  }
  // vocals, drums, bass, other first; then anything else by name
  audio.sort((a, b) => (STEM_ORDER.indexOf(stemType(a.name)) - STEM_ORDER.indexOf(stemType(b.name))) || a.name.localeCompare(b.name));
  return { audio, skipped };
}

// ---------- audio helpers ----------

/** Peak envelope for drawing: n values 0..1 (max of all channels). */
export function peaks(channels, n) {
  const len = channels[0]?.length || 0;
  const out = new Float32Array(n);
  const step = Math.max(1, Math.floor(len / n));
  for (let i = 0; i < n; i++) {
    let m = 0;
    const a = i * step, b = Math.min(len, a + step);
    const stride = Math.max(1, Math.floor(step / 256)); // ~256 reads per bar keeps long stems fast
    for (const ch of channels) for (let j = a; j < b; j += stride) { const v = Math.abs(ch[j]); if (v > m) m = v; }
    out[i] = Math.min(1, m);
  }
  return out;
}

/** 16-bit PCM WAV from channel data. */
export function encodeWav(channels, sampleRate) {
  const nch = channels.length, len = channels[0].length;
  const buf = new ArrayBuffer(44 + len * nch * 2);
  const v = new DataView(buf);
  const str = (o, s) => { for (let i = 0; i < s.length; i++) v.setUint8(o + i, s.charCodeAt(i)); };
  str(0, "RIFF"); v.setUint32(4, 36 + len * nch * 2, true); str(8, "WAVE");
  str(12, "fmt "); v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, nch, true);
  v.setUint32(24, sampleRate, true); v.setUint32(28, sampleRate * nch * 2, true); v.setUint16(32, nch * 2, true); v.setUint16(34, 16, true);
  str(36, "data"); v.setUint32(40, len * nch * 2, true);
  let o = 44;
  for (let i = 0; i < len; i++) for (let c = 0; c < nch; c++) { const s = Math.max(-1, Math.min(1, channels[c][i])); v.setInt16(o, s < 0 ? s * 0x8000 : s * 0x7fff, true); o += 2; }
  return buf;
}

const CRC = (() => { const t = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
export function crc32(bytes) { let c = 0xffffffff; for (let i = 0; i < bytes.length; i++) c = CRC[(c ^ bytes[i]) & 0xff] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; }

/** A store-only .zip holding the given files (used where a page may save .zip but not .wav). */
export function zipStore(files) {
  const enc = new TextEncoder();
  const parts = [], central = [];
  let offset = 0;
  for (const f of files) {
    const name = enc.encode(f.name), data = f.data instanceof Uint8Array ? f.data : new Uint8Array(f.data), crc = crc32(data);
    const loc = new DataView(new ArrayBuffer(30));
    loc.setUint32(0, 0x04034b50, true); loc.setUint16(4, 20, true); loc.setUint16(6, 0x800, true); loc.setUint16(8, 0, true);
    loc.setUint32(14, crc, true); loc.setUint32(18, data.length, true); loc.setUint32(22, data.length, true); loc.setUint16(26, name.length, true);
    parts.push(new Uint8Array(loc.buffer), name, data);
    const cen = new DataView(new ArrayBuffer(46));
    cen.setUint32(0, 0x02014b50, true); cen.setUint16(4, 20, true); cen.setUint16(6, 20, true); cen.setUint16(8, 0x800, true);
    cen.setUint32(16, crc, true); cen.setUint32(20, data.length, true); cen.setUint32(24, data.length, true); cen.setUint16(28, name.length, true); cen.setUint32(42, offset, true);
    central.push(new Uint8Array(cen.buffer), name);
    offset += 30 + name.length + data.length;
  }
  const csize = central.reduce((s, p) => s + p.length, 0);
  const end = new DataView(new ArrayBuffer(22));
  end.setUint32(0, 0x06054b50, true); end.setUint16(8, files.length, true); end.setUint16(10, files.length, true); end.setUint32(12, csize, true); end.setUint32(16, offset, true);
  return new Blob([...parts, ...central, new Uint8Array(end.buffer)], { type: "application/zip" });
}

export const fmtTime = (s) => { const t = Math.max(0, Math.floor(s)); return `${Math.floor(t / 60)}:${String(t % 60).padStart(2, "0")}`; };

// ---------- the player ----------

export class StemPlayer {
  constructor() { this.ctx = null; this.tracks = []; this.sources = []; this.playing = false; this.offset = 0; this.startedAt = 0; this.loop = false; this.duration = 0; this.master = null; this.onEnd = null; }

  /** Call from a click: browsers only start audio after a gesture. */
  unlock() {
    try { if (navigator.audioSession) navigator.audioSession.type = "playback"; } catch { /* older Safari */ }
    if (!this.ctx) {
      const AC = globalThis.AudioContext || globalThis.webkitAudioContext;
      if (!AC) throw new Error("This browser can't play audio.");
      this.ctx = new AC({ latencyHint: "playback" });
      this.master = this.ctx.createGain(); this.master.connect(this.ctx.destination);
    }
    if (this.ctx.state !== "running") this.ctx.resume().catch(() => {});
  }

  /** Decode audio files. onProgress(i, total, name). Returns {loaded, failed:[{name, why}]}. */
  async load(items, onProgress) {
    this.stop();
    this.unlock();
    const tracks = [], failed = [];
    for (const [i, it] of items.entries()) {
      onProgress?.(i, items.length, it.name);
      try {
        const buf = await this.ctx.decodeAudioData(it.data.buffer.slice(it.data.byteOffset, it.data.byteOffset + it.data.byteLength));
        tracks.push({ name: it.name, type: stemType(it.name), buffer: buf, volume: 1, muted: false, solo: false, gain: null, peaks: null });
      } catch (e) {
        failed.push({ name: it.name, aac: /\.(m4a|mp4|aac)$/i.test(it.name) });
      }
    }
    // Say why honestly: blame the browser only if it really can't decode AAC.
    const aacWorked = tracks.some((t) => /\.(m4a|mp4|aac)$/i.test(t.name));
    let canAac = true;
    try { canAac = !!document.createElement("audio").canPlayType('audio/mp4; codecs="mp4a.40.2"'); } catch { /* not in a page */ }
    for (const f of failed) {
      f.why = f.aac && !aacWorked && !canAac
        ? "this browser can't decode .m4a (AAC). Open the app in Chrome, Edge or Safari, or download WAV from Flow."
        : "the file is damaged or incomplete, or isn't really audio. Download it again from Flow.";
      delete f.aac;
    }
    // Pad every stem to the longest so they stay locked together, even when looping.
    const len = Math.max(0, ...tracks.map((t) => t.buffer.length));
    this.lengthSpread = tracks.length ? (len - Math.min(...tracks.map((t) => t.buffer.length))) / this.ctx.sampleRate : 0;
    for (const t of tracks) {
      if (t.buffer.length < len) {
        const nb = this.ctx.createBuffer(t.buffer.numberOfChannels, len, t.buffer.sampleRate);
        for (let c = 0; c < t.buffer.numberOfChannels; c++) nb.copyToChannel(t.buffer.getChannelData(c), c);
        t.buffer = nb;
      }
      const chans = Array.from({ length: t.buffer.numberOfChannels }, (_, c) => t.buffer.getChannelData(c));
      t.peaks = peaks(chans, 600);
      t.gain = this.ctx.createGain(); t.gain.connect(this.master);
    }
    this.tracks = tracks;
    this.duration = len / this.ctx.sampleRate;
    this.offset = 0;
    this.applyGains(true);
    return { loaded: tracks.length, failed };
  }

  gainOf(t) { const anySolo = this.tracks.some((x) => x.solo); return t.muted || (anySolo && !t.solo) ? 0 : t.volume; }
  applyGains(now = false) {
    if (!this.ctx) return;
    for (const t of this.tracks) {
      if (!t.gain) continue;
      if (now) t.gain.gain.value = this.gainOf(t);
      else t.gain.gain.setTargetAtTime(this.gainOf(t), this.ctx.currentTime, 0.015); // click-free
    }
  }

  position() {
    if (!this.playing) return this.offset;
    const p = this.offset + (this.ctx.currentTime - this.startedAt);
    return this.loop && this.duration ? p % this.duration : Math.min(p, this.duration);
  }

  play() {
    if (!this.tracks.length || this.playing) return;
    this.unlock();
    if (this.offset >= this.duration - 0.01) this.offset = 0;
    const at = this.ctx.currentTime + 0.06; // one shared start time: sample-locked
    this.sources = this.tracks.map((t) => {
      const s = this.ctx.createBufferSource();
      s.buffer = t.buffer; s.loop = this.loop; s.loopStart = 0; s.loopEnd = this.duration;
      s.connect(t.gain); s.start(at, this.offset);
      return s;
    });
    const first = this.sources[0];
    first.onended = () => { if (this.playing && !this.loop && this.sources[0] === first) { this.playing = false; this.offset = 0; this.sources = []; this.onEnd?.(); } };
    this.startedAt = at; this.playing = true;
  }

  pause() {
    if (!this.playing) return;
    const pos = this.position();
    this.halt();
    this.offset = pos;
  }
  stop() { this.halt(); this.offset = 0; }
  halt() {
    const srcs = this.sources; this.sources = []; this.playing = false;
    for (const s of srcs) { try { s.onended = null; s.stop(); } catch { /* already stopped */ } try { s.disconnect(); } catch { /* fine */ } }
  }
  seek(sec) {
    const was = this.playing;
    this.halt();
    this.offset = Math.max(0, Math.min(this.duration, sec));
    if (was) this.play();
  }
  setLoop(on) { this.loop = !!on; for (const s of this.sources) s.loop = this.loop; }
  setMaster(v) { if (this.master) this.master.gain.setTargetAtTime(v, this.ctx.currentTime, 0.015); }

  /** Render the current mix (volumes, mutes, solos) to a WAV ArrayBuffer. */
  async mixdown() {
    if (!this.tracks.length) throw new Error("Load some stems first.");
    const sr = this.ctx.sampleRate, len = Math.ceil(this.duration * sr);
    const OAC = globalThis.OfflineAudioContext || globalThis.webkitOfflineAudioContext;
    const off = new OAC(2, len, sr);
    for (const t of this.tracks) {
      const g = off.createGain(); g.gain.value = this.gainOf(t) * (this.master ? this.master.gain.value : 1); g.connect(off.destination);
      const s = off.createBufferSource(); s.buffer = t.buffer; s.connect(g); s.start(0);
    }
    const out = await off.startRendering();
    // keep it from clipping: scale down only if the summed mix goes over full scale
    const L = out.getChannelData(0), R = out.getChannelData(1);
    let peak = 0; for (let i = 0; i < L.length; i++) peak = Math.max(peak, Math.abs(L[i]), Math.abs(R[i]));
    if (peak > 0.99) { const k = 0.99 / peak; for (let i = 0; i < L.length; i++) { L[i] *= k; R[i] *= k; } }
    return { wav: encodeWav([L, R], sr), peak };
  }
}
