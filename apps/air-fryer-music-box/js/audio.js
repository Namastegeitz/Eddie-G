// Sound, made live with Web Audio (no sound files). Five voices:
//   box   music-box comb: a pure tine with the metallic overtone real tines have
//   buzz  the board's piezo buzzer playing notes (square wave, 4 kHz resonance)
//   beep  exactly what the board does: 4,031 Hz for 0.15 s, whatever key you press
//   bell  a kitchen-timer bell (bell-like, out-of-tune overtones)
//   chip  an 8-bit game console pulse wave
//
// How it stays clean (measured by tests/sound.mjs):
//   - every voice has a trim so all five are about equally loud
//   - overtones above 12 kHz are left out (on a phone speaker they're only fizz,
//     and near the top of the keyboard they'd fold back as wrong notes)
//   - playing a note that's still ringing damps the old one, like re-plucking a
//     tine; with more than 16 notes ringing the oldest fades out
//   - the output goes through a limiter and a soft ceiling, so chords and fast
//     slides never clip (crackle)
import { hz, BOARD_BEEP } from './music.js';

export const SOUNDS = {
  box: { trim: 1, partials: [{ r: 1, a: 0.42, len: 1.9 }, { r: 2, a: 0.07, len: 0.7 }, { r: 6.27, a: 0.09, len: 0.3 }] },
  bell: { trim: 1.06, partials: [{ r: 1, a: 0.3, len: 2.6 }, { r: 2.756, a: 0.12, len: 1.2 }, { r: 5.404, a: 0.07, len: 0.6 }, { r: 8.933, a: 0.035, len: 0.3 }] },
  buzz: { trim: 3.0, wave: 'square', a: 0.05, hold: true },
  beep: { trim: 4.3, wave: 'square', a: 0.045, hold: true, fixed: BOARD_BEEP.hz, len: BOARD_BEEP.seconds },
  chip: { trim: 3.0, wave: 'pulse', a: 0.1, hold: true }
};
export const PARTIAL_TOP = 12000; // Hz
export const MAX_NOTES = 16;

// The overtones a pure-tone voice plays for a note of frequency f: the
// fundamental always, the others only below the top (fading out over the last 4 kHz).
export function partials(voice, f, sampleRate = 48000) {
  const top = Math.min(PARTIAL_TOP, sampleRate * 0.45);
  const s = SOUNDS[voice] || SOUNDS.box;
  return (s.partials || [])
    .map((p) => ({ ...p, f: f * p.r, a: p.a * (p.r === 1 ? 1 : Math.max(0, Math.min(1, (top - f * p.r) / 4000))) }))
    .filter((p) => p.r === 1 || p.a > 0);
}

// Soft ceiling: straight up to 0.6, then bends smoothly towards 0.95.
function softClipCurve(n = 2048) {
  const c = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const x = (i / (n - 1)) * 2 - 1, a = Math.abs(x);
    c[i] = Math.sign(x) * (a < 0.6 ? a : 0.6 + 0.35 * Math.tanh((a - 0.6) / 0.35));
  }
  return c;
}

// A second of silence as a WAV, for the iPhone silent-switch workaround below.
function silentWavURL() {
  const n = 8000, b = new DataView(new ArrayBuffer(44 + n * 2));
  const s = (o, t) => { for (let i = 0; i < t.length; i++) b.setUint8(o + i, t.charCodeAt(i)); };
  s(0, 'RIFF'); b.setUint32(4, 36 + n * 2, true); s(8, 'WAVE'); s(12, 'fmt '); b.setUint32(16, 16, true); b.setUint16(20, 1, true);
  b.setUint16(22, 1, true); b.setUint32(24, 8000, true); b.setUint32(28, 16000, true); b.setUint16(32, 2, true); b.setUint16(34, 16, true);
  s(36, 'data'); b.setUint32(40, n * 2, true);
  return URL.createObjectURL(new Blob([b.buffer], { type: 'audio/wav' }));
}
const isIOS = () => typeof navigator !== 'undefined' && (/iPad|iPhone|iPod/.test(navigator.userAgent || '') || (/Macintosh/.test(navigator.userAgent || '') && navigator.maxTouchPoints > 1));

export class AudioEngine {
  constructor() {
    this.ctx = null;
    this.out = null;
    this.level = 0.8;
    this.pulse = null;
    this.notes = [];
    this.tag = null;
    this.onreset = null; // called when the sound had to be restarted (main stops playback)
  }

  // Must first run inside a tap or key press (browsers block sound before that).
  unlock() {
    if (this.ctx && this.ctx.state === 'closed') this.ctx = null;
    if (!this.ctx) {
      const C = typeof window !== 'undefined' && (window.AudioContext || window.webkitAudioContext);
      if (!C) return null;
      // iPhone (iOS 17+): play even with the ring/silent switch on, like a music app.
      try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch { /* older Safari */ }
      let ctx;
      try { ctx = new C({ latencyHint: 'interactive' }); } catch { return null; }
      this.attach(ctx);
      if (!this.watching) { this.watching = true; document.addEventListener('visibilitychange', () => this.visibility()); }
    }
    this.unmuteIOS();
    if (this.ctx.state !== 'running') {
      this.ctx.resume().catch(() => {});
      // Older iPhones only start sound after something actually plays inside a tap.
      try {
        const b = this.ctx.createBufferSource();
        b.buffer = this.ctx.createBuffer(1, 1, 22050);
        b.connect(this.ctx.destination);
        b.start(0);
      } catch { /* not needed here */ }
      // Some phones leave the sound stuck after a call, Siri or the screen
      // locking: if it still isn't running shortly after a tap, start afresh.
      clearTimeout(this.healT);
      const stuck = this.ctx;
      this.healT = setTimeout(() => { if (this.ctx === stuck && stuck.state !== 'running' && !document.hidden) this.restart(); }, 600);
    }
    return this.ctx;
  }

  restart() {
    const old = this.ctx;
    this.ctx = null;
    try { old && old.close(); } catch { /* already closed */ }
    this.onreset?.();
    return this.unlock();
  }

  // iPhone web pages: Web Audio follows the ring/silent switch, but a playing
  // <audio> element switches the page to "playback", which sound then follows
  // too. A looping second of silence does that; it pauses while the page is hidden.
  unmuteIOS() {
    if (!isIOS() || window.Capacitor?.isNativePlatform?.()) return;
    if (!this.tag) {
      const a = document.createElement('audio');
      a.src = silentWavURL();
      a.loop = true;
      a.setAttribute('playsinline', '');
      a.setAttribute('x-webkit-airplay', 'deny');
      a.preload = 'auto';
      try { a.disableRemotePlayback = true; } catch { /* older Safari */ }
      this.tag = a;
    }
    if (this.tag.paused && !document.hidden) this.tag.play().catch(() => {});
  }

  visibility() {
    if (document.hidden) { if (this.tag && !this.tag.paused) this.tag.pause(); return; }
    if (this.tag) this.tag.play().catch(() => {});
    if (this.ctx && this.ctx.state !== 'running') this.ctx.resume().catch(() => {});
  }

  // Builds the output chain (volume -> limiter -> soft ceiling -> speakers) on
  // a context: the live one, or an OfflineAudioContext when making a file.
  attach(ctx, level = this.level) {
    this.ctx = ctx;
    this.level = level;
    this.pulse = null;
    this.notes = [];
    const lim = ctx.createDynamicsCompressor();
    lim.threshold.value = -9;
    lim.knee.value = 6;
    lim.ratio.value = 12;
    lim.attack.value = 0.002;
    lim.release.value = 0.2;
    const ceiling = ctx.createWaveShaper();
    ceiling.curve = softClipCurve();
    ceiling.oversample = '2x';
    this.out = ctx.createGain();
    this.out.gain.value = this.gainFor(level);
    this.out.connect(lim);
    lim.connect(ceiling);
    ceiling.connect(ctx.destination);
    return this;
  }

  get ready() { return !!this.ctx; }
  get now() { return this.ctx ? this.ctx.currentTime : 0; }

  gainFor(v) { return Math.pow(Math.max(0, Math.min(1, v)), 1.6); }

  setVolume(v) {
    this.level = v;
    if (this.out) this.out.gain.setTargetAtTime(this.gainFor(v), this.ctx.currentTime, 0.02);
  }

  biquad(type, freq, q = 1, gain = 0) {
    const b = this.ctx.createBiquadFilter();
    b.type = type; b.frequency.value = freq; b.Q.value = q; b.gain.value = gain;
    return b;
  }

  pulseWave() {
    if (this.pulse) return this.pulse;
    const N = 48, D = 0.25;
    const re = new Float32Array(N), im = new Float32Array(N);
    for (let n = 1; n < N; n++) {
      re[n] = Math.sin(2 * Math.PI * n * D) / (Math.PI * n);
      im[n] = (1 - Math.cos(2 * Math.PI * n * D)) / (Math.PI * n);
    }
    this.pulse = this.ctx.createPeriodicWave(re, im);
    return this.pulse;
  }

  // One oscillator with its envelope into `dest`. shape 'pluck' falls away,
  // 'hold' stays level and is cut at the end (with short ramps, so no clicks).
  osc(type, f, t, len, peak, shape, dest, filters = []) {
    const c = this.ctx;
    const o = c.createOscillator();
    const g = c.createGain();
    if (type === 'pulse') o.setPeriodicWave(this.pulseWave()); else o.type = type;
    o.frequency.value = f;
    const attack = Math.min(0.006, Math.max(0.003, 4 / f));
    g.gain.setValueAtTime(0, t);
    g.gain.linearRampToValueAtTime(peak, t + attack);
    if (shape === 'pluck') g.gain.exponentialRampToValueAtTime(0.0001, t + len);
    else { g.gain.setValueAtTime(peak, t + Math.max(attack + 0.002, len - 0.012)); g.gain.linearRampToValueAtTime(0, t + len); }
    let node = o;
    for (const fl of filters) { node.connect(fl); node = fl; }
    node.connect(g);
    g.connect(dest);
    o.start(t);
    o.stop(t + len + 0.05);
    return o;
  }

  // Quickly fades a note out at time t (re-plucked, or too many ringing).
  damp(n, t) {
    if (n.end <= t) return;
    n.env.gain.setValueAtTime(n.trim, t);
    n.env.gain.setTargetAtTime(0, t, 0.012);
    for (const o of n.oscs) { try { o.stop(t + 0.1); } catch { /* already stopping */ } }
    n.end = t + 0.1;
  }

  // Play one note. dur = how long the note is meant to last (songs), in seconds.
  note(voice, midi, when, dur = 0.2) {
    if (!this.ctx) return;
    const s = SOUNDS[voice] || SOUNDS.box;
    const t = Math.max(when, this.ctx.currentTime);
    const f = s.fixed || hz(midi);
    this.notes = this.notes.filter((n) => n.end > t);
    for (const n of this.notes) if (n.f === f && n.start <= t) this.damp(n, t);
    let ringing = this.notes.filter((n) => n.start <= t && n.end > t + 0.1);
    while (ringing.length >= MAX_NOTES) { this.damp(ringing[0], t); ringing = ringing.slice(1); }

    const env = this.ctx.createGain();
    env.gain.value = s.trim;
    env.connect(this.out);
    const oscs = [];
    let len;
    if (s.partials) {
      const ps = partials(voice, f, this.ctx.sampleRate);
      for (const p of ps) oscs.push(this.osc('sine', p.f, t, p.len, p.a, 'pluck', env));
      len = Math.max(...ps.map((p) => p.len));
    } else {
      len = s.len || Math.max(voice === 'chip' ? 0.07 : 0.08, Math.min(voice === 'chip' ? 0.9 : 1.2, dur * (voice === 'chip' ? 0.9 : 0.85)));
      const filters = voice === 'buzz' ? [this.biquad('highpass', 260, 0.7), this.biquad('peaking', BOARD_BEEP.hz, 1.4, 9), this.biquad('lowpass', PARTIAL_TOP, 0.7)]
        : [this.biquad('lowpass', voice === 'beep' ? 9000 : PARTIAL_TOP, 0.7)];
      oscs.push(this.osc(s.wave, f, t, len, s.a, 'hold', env, filters));
    }
    // the per-note gain carries the trim; damping ramps it down from there
    const n = { f, start: t, end: t + len + 0.05, env, oscs, trim: s.trim };
    n.env.gain.setValueAtTime(s.trim, t);
    this.notes.push(n);
  }

  boardBeep(t, len = BOARD_BEEP.seconds, level = 0.045) {
    const env = this.ctx.createGain();
    env.gain.value = SOUNDS.beep.trim;
    env.connect(this.out);
    this.osc('square', BOARD_BEEP.hz, t, len, level, 'hold', env, [this.biquad('lowpass', 9000, 0.7)]);
  }

  // The board's "wrong button" sound: two short beeps.
  errorBeep() {
    if (!this.ctx) return;
    const t = this.ctx.currentTime + 0.005;
    this.boardBeep(t, 0.07, 0.03);
    this.boardBeep(t + 0.12, 0.07, 0.03);
  }
}
