// Makes downloadable files from a recording:
//   MP4 video   the board lighting up in time, with the sound (H.264 + AAC, or Opus where AAC isn't available)
//   MP4 sound   sound only (.m4a; .mp4 inside a Claude artifact)
//   MP3         LAME encoder, plain JavaScript (js/vendor/lamejs.js)
//   WAV         16-bit stereo, lossless
//   ZIP         several files in one download (stored, no compression: sound is already compressed)
// MP4s are encoded with WebCodecs faster than real time where the browser has
// it, and otherwise recorded in real time with MediaRecorder (it takes as
// long as the recording; on browsers with no MP4 recorder that gives WebM).
import { RATE, FPS, renderAudio, BoardPainter } from './render.js';

export const FORMATS = {
  mp4v: { label: 'MP4 video (board + sound)' },
  mp4a: { label: 'MP4 sound only' },
  mp3: { label: 'MP3' },
  wav: { label: 'WAV' }
};
const tick = (ms = 0) => new Promise((r) => setTimeout(r, ms));

// ---------------------------------------------------------------- WAV
export function wavBytes(channels, sampleRate) {
  const n = channels[0].length, nc = channels.length, size = 44 + n * nc * 2;
  const v = new DataView(new ArrayBuffer(size));
  const str = (o, s) => { for (let i = 0; i < s.length; i++) v.setUint8(o + i, s.charCodeAt(i)); };
  str(0, 'RIFF'); v.setUint32(4, size - 8, true); str(8, 'WAVE');
  str(12, 'fmt '); v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, nc, true);
  v.setUint32(24, sampleRate, true); v.setUint32(28, sampleRate * nc * 2, true); v.setUint16(32, nc * 2, true); v.setUint16(34, 16, true);
  str(36, 'data'); v.setUint32(40, n * nc * 2, true);
  let o = 44;
  for (let i = 0; i < n; i++) {
    for (let c = 0; c < nc; c++) {
      const s = Math.max(-1, Math.min(1, channels[c][i]));
      v.setInt16(o, s < 0 ? s * 0x8000 : s * 0x7fff, true);
      o += 2;
    }
  }
  return new Uint8Array(v.buffer);
}

// ---------------------------------------------------------------- MP3
export async function mp3Bytes(channels, sampleRate, kbps = 160, onProgress = () => {}) {
  const { Mp3Encoder } = await import('./vendor/lamejs.js');
  const enc = new Mp3Encoder(channels.length, sampleRate, kbps);
  const i16 = (f) => { const a = new Int16Array(f.length); for (let i = 0; i < f.length; i++) { const s = Math.max(-1, Math.min(1, f[i])); a[i] = s < 0 ? s * 0x8000 : s * 0x7fff; } return a; };
  const L = i16(channels[0]), R = channels[1] ? i16(channels[1]) : null;
  const parts = [];
  const step = 1152 * 16;
  for (let i = 0, n = 0; i < L.length; i += step, n++) {
    const out = R ? enc.encodeBuffer(L.subarray(i, i + step), R.subarray(i, i + step)) : enc.encodeBuffer(L.subarray(i, i + step));
    if (out.length) parts.push(new Uint8Array(out));
    if (n % 8 === 0) { onProgress(i / L.length); await tick(); }
  }
  const last = enc.flush();
  if (last.length) parts.push(new Uint8Array(last));
  return concat(parts);
}

function concat(parts) {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let o = 0;
  for (const p of parts) { out.set(p, o); o += p.length; }
  return out;
}

// ---------------------------------------------------------------- ZIP (stored)
const CRC = (() => { const t = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
export function crc32(b) { let c = 0xffffffff; for (let i = 0; i < b.length; i++) c = CRC[(c ^ b[i]) & 0xff] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; }

export function zipBytes(files, when = new Date()) {
  const enc = new TextEncoder();
  const time = (when.getHours() << 11) | (when.getMinutes() << 5) | (when.getSeconds() >> 1);
  const date = ((when.getFullYear() - 1980) << 9) | ((when.getMonth() + 1) << 5) | when.getDate();
  const local = [], central = [];
  let offset = 0;
  for (const f of files) {
    const name = enc.encode(f.name), crc = crc32(f.bytes), size = f.bytes.length;
    const h = new DataView(new ArrayBuffer(30));
    h.setUint32(0, 0x04034b50, true); h.setUint16(4, 20, true); h.setUint16(6, 0x0800, true); h.setUint16(8, 0, true);
    h.setUint16(10, time, true); h.setUint16(12, date, true); h.setUint32(14, crc, true); h.setUint32(18, size, true); h.setUint32(22, size, true);
    h.setUint16(26, name.length, true); h.setUint16(28, 0, true);
    local.push(new Uint8Array(h.buffer), name, f.bytes);
    const c = new DataView(new ArrayBuffer(46));
    c.setUint32(0, 0x02014b50, true); c.setUint16(4, 20, true); c.setUint16(6, 20, true); c.setUint16(8, 0x0800, true); c.setUint16(10, 0, true);
    c.setUint16(12, time, true); c.setUint16(14, date, true); c.setUint32(16, crc, true); c.setUint32(20, size, true); c.setUint32(24, size, true);
    c.setUint16(28, name.length, true); c.setUint32(42, offset, true);
    central.push(new Uint8Array(c.buffer), name);
    offset += 30 + name.length + size;
  }
  const cd = concat(central);
  const e = new DataView(new ArrayBuffer(22));
  e.setUint32(0, 0x06054b50, true); e.setUint16(8, files.length, true); e.setUint16(10, files.length, true);
  e.setUint32(12, cd.length, true); e.setUint32(16, offset, true);
  return concat([...local, cd, new Uint8Array(e.buffer)]);
}

// ---------------------------------------------------------------- MP4
let support = null;
export function mp4Support() {
  if (support) return support;
  support = (async () => {
    const s = { avc: null, aac: false, opus: false, mrVideo: null, mrAudio: null };
    const safe = async (f) => { try { return await f(); } catch { return false; } };
    if (typeof VideoEncoder !== 'undefined' && typeof VideoFrame !== 'undefined') {
      for (const codec of ['avc1.42001f', 'avc1.4d401f', 'avc1.640028']) {
        if (await safe(async () => (await VideoEncoder.isConfigSupported({ codec, width: 720, height: 720, bitrate: 1500000, framerate: FPS })).supported)) { s.avc = codec; break; }
      }
    }
    if (typeof AudioEncoder !== 'undefined' && typeof AudioData !== 'undefined') {
      const cfg = (codec) => ({ codec, sampleRate: RATE, numberOfChannels: 2, bitrate: 128000 });
      s.aac = await safe(async () => (await AudioEncoder.isConfigSupported(cfg('mp4a.40.2'))).supported);
      s.opus = await safe(async () => (await AudioEncoder.isConfigSupported(cfg('opus'))).supported);
    }
    if (typeof MediaRecorder !== 'undefined') {
      const ok = (t) => { try { return MediaRecorder.isTypeSupported(t); } catch { return false; } };
      s.mrVideo = ['video/mp4;codecs=avc1.42E01E,mp4a.40.2', 'video/mp4', 'video/webm;codecs=vp9,opus', 'video/webm'].find(ok) || null;
      s.mrAudio = ['audio/mp4;codecs=mp4a.40.2', 'audio/mp4', 'audio/webm;codecs=opus', 'audio/webm'].find(ok) || null;
      if (typeof HTMLCanvasElement === 'undefined' || !HTMLCanvasElement.prototype.captureStream) s.mrVideo = null;
    }
    s.fastVideo = !!(s.avc && (s.aac || s.opus));
    s.fastAudio = !!(s.aac || s.opus);
    return s;
  })();
  return support;
}

async function webcodecsMp4(buffer, painter, s, onProgress) {
  const { Muxer, ArrayBufferTarget } = await import('./vendor/mp4-muxer.js');
  const aCodec = s.aac ? 'aac' : 'opus';
  const muxer = new Muxer({
    target: new ArrayBufferTarget(), fastStart: 'in-memory', firstTimestampBehavior: 'offset',
    audio: { codec: aCodec, numberOfChannels: 2, sampleRate: RATE },
    ...(painter ? { video: { codec: 'avc', width: painter.canvas.width, height: painter.canvas.height, frameRate: FPS } } : {})
  });
  let err = null;
  const ae = new AudioEncoder({ output: (c, m) => muxer.addAudioChunk(c, m), error: (e) => { err = e; } });
  ae.configure({ codec: aCodec === 'aac' ? 'mp4a.40.2' : 'opus', sampleRate: RATE, numberOfChannels: 2, bitrate: 128000 });
  const L = buffer.getChannelData(0), R = buffer.numberOfChannels > 1 ? buffer.getChannelData(1) : L;
  for (let i = 0, CH = 4096; i < L.length; i += CH) {
    const len = Math.min(CH, L.length - i);
    const data = new Float32Array(len * 2);
    data.set(L.subarray(i, i + len), 0);
    data.set(R.subarray(i, i + len), len);
    const ad = new AudioData({ format: 'f32-planar', sampleRate: RATE, numberOfFrames: len, numberOfChannels: 2, timestamp: Math.round(i / RATE * 1e6), data });
    ae.encode(ad);
    ad.close();
  }
  if (painter) {
    const ve = new VideoEncoder({ output: (c, m) => muxer.addVideoChunk(c, m), error: (e) => { err = e; } });
    ve.configure({ codec: s.avc, width: painter.canvas.width, height: painter.canvas.height, bitrate: 1500000, framerate: FPS, avc: { format: 'avc' } });
    const frames = Math.ceil(buffer.duration * FPS);
    for (let i = 0; i < frames; i++) {
      if (err) throw err;
      const vf = new VideoFrame(painter.draw(i / FPS), { timestamp: Math.round(i * 1e6 / FPS), duration: Math.round(1e6 / FPS) });
      ve.encode(vf, { keyFrame: i % (FPS * 2) === 0 });
      vf.close();
      while (ve.encodeQueueSize > 6) await tick(2);
      if (i % 10 === 0) { onProgress(i / frames); await tick(); }
    }
    await ve.flush();
    ve.close();
  }
  await ae.flush();
  ae.close();
  if (err) throw err;
  muxer.finalize();
  return new Blob([muxer.target.buffer], { type: painter ? 'video/mp4' : 'audio/mp4' });
}

async function realtimeRecord(buffer, painter, mime, onProgress) {
  const C = window.AudioContext || window.webkitAudioContext;
  const ac = new C();
  const dest = ac.createMediaStreamDestination();
  const src = ac.createBufferSource();
  src.buffer = buffer;
  src.connect(dest);
  const tracks = [...dest.stream.getAudioTracks()];
  if (painter) { painter.draw(0); tracks.unshift(...painter.canvas.captureStream(FPS).getVideoTracks()); }
  const rec = new MediaRecorder(new MediaStream(tracks), { mimeType: mime, audioBitsPerSecond: 128000, ...(painter ? { videoBitsPerSecond: 1500000 } : {}) });
  const parts = [];
  rec.ondataavailable = (e) => { if (e.data && e.data.size) parts.push(e.data); };
  const stopped = new Promise((r) => { rec.onstop = r; });
  await ac.resume();
  rec.start(500);
  const t0 = ac.currentTime + 0.05;
  src.start(t0);
  await new Promise((ok) => {
    const step = () => {
      const t = ac.currentTime - t0;
      if (painter) painter.draw(Math.max(0, t));
      onProgress(Math.max(0, t) / buffer.duration);
      if (t >= buffer.duration + 0.1) ok(); else setTimeout(step, 1000 / FPS);
    };
    step();
  });
  rec.stop();
  await stopped;
  ac.close().catch(() => {});
  return new Blob(parts, { type: mime.split(';')[0] });
}

// ---------------------------------------------------------------- one call for everything
// fmt: a key of FORMATS. Returns { blob, ext }. onProgress(0..1).
export async function makeFile(fmt, tune, { voice, volume, subtitle = '', artifact = false, onProgress = () => {} } = {}) {
  onProgress(0.02);
  const buffer = await renderAudio(tune, { voice, volume });
  onProgress(0.1);
  const p = (x) => onProgress(0.1 + 0.88 * Math.max(0, Math.min(1, x)));
  const chans = Array.from({ length: buffer.numberOfChannels }, (_, c) => buffer.getChannelData(c));
  if (fmt === 'wav') return { blob: new Blob([wavBytes(chans, buffer.sampleRate)], { type: 'audio/wav' }), ext: 'wav' };
  if (fmt === 'mp3') return { blob: new Blob([await mp3Bytes(chans, buffer.sampleRate, 160, p)], { type: 'audio/mpeg' }), ext: 'mp3' };
  const s = await mp4Support();
  const video = fmt === 'mp4v';
  const painter = video ? await BoardPainter.create(tune, subtitle) : null;
  if (video ? s.fastVideo : s.fastAudio) {
    return { blob: await webcodecsMp4(buffer, painter, s, p), ext: video || artifact ? 'mp4' : 'm4a' };
  }
  const mime = video ? s.mrVideo : s.mrAudio;
  if (!mime) throw new Error('This browser can’t make MP4 files. Try MP3 or WAV, or another browser.');
  const blob = await realtimeRecord(buffer, painter, mime, p);
  const webm = mime.includes('webm');
  return { blob, ext: webm ? 'webm' : video || artifact ? 'mp4' : 'm4a', slow: true };
}

// Which formats this browser can make. In a Claude artifact only MP4/WebM
// files can be downloaded one by one (MP3s come in the "all files" ZIP).
export async function availableFormats({ artifact = false } = {}) {
  const s = await mp4Support();
  const out = [];
  if (s.fastVideo || s.mrVideo) out.push('mp4v');
  if (s.fastAudio || s.mrAudio) out.push('mp4a');
  if (!artifact) out.push('mp3', 'wav');
  return out;
}
