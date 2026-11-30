// Sound, made live with Web Audio (no sound files). Five voices:
//   box   music-box comb: a pure tine with the metallic overtone real tines have
//   buzz  the board's piezo buzzer playing notes (square wave, 4 kHz resonance)
//   beep  exactly what the board does: 4,031 Hz for 0.15 s, whatever key you press
//   bell  a kitchen-timer bell (bell-like, out-of-tune overtones)
//   chip  an 8-bit game console pulse wave
import { hz, BOARD_BEEP } from './music.js';

export class AudioEngine {
  constructor() {
    this.ctx = null;
    this.out = null;
    this.level = 0.8;
    this.pulse = null;
  }

  // Must first run inside a tap or key press (browsers block sound before that).
  unlock() {
    if (!this.ctx) {
      const C = window.AudioContext || window.webkitAudioContext;
      if (!C) return null;
      // iPhone: play even with the ring/silent switch on, like a music app.
      try { if (navigator.audioSession) navigator.audioSession.type = 'playback'; } catch { /* older Safari */ }
      let ctx;
      try { ctx = new C({ latencyHint: 'interactive' }); } catch { return null; }
      this.attach(ctx);
    }
    if (this.ctx.state !== 'running') {
      this.ctx.resume().catch(() => {});
      // Older iPhones only start sound after something actually plays inside a
      // tap: a silent one-sample blip does it.
      try {
        const b = this.ctx.createBufferSource();
        b.buffer = this.ctx.createBuffer(1, 1, 22050);
        b.connect(this.ctx.destination);
        b.start(0);
      } catch { /* not needed here */ }
    }
    return this.ctx;
  }

  // Builds the output chain (volume -> gentle limiter -> speakers) on a
  // context: the live one, or an OfflineAudioContext when making a file.
  attach(ctx, level = this.level) {
    this.ctx = ctx;
    this.level = level;
    this.pulse = null;
    const comp = ctx.createDynamicsCompressor();
    comp.threshold.value = -14;
    comp.ratio.value = 4;
    this.out = ctx.createGain();
    this.out.gain.value = this.gainFor(level);
    this.out.connect(comp);
    comp.connect(ctx.destination);
    return this;
  }

  get ready() { return !!this.ctx; }
  get now() { return this.ctx ? this.ctx.currentTime : 0; }

  gainFor(v) { return Math.pow(Math.max(0, Math.min(1, v)), 1.6); }

  setVolume(v) {
    this.level = v;
    if (this.out) this.out.gain.setTargetAtTime(this.gainFor(v), this.ctx.currentTime, 0.02);
  }

  // One envelope'd oscillator. shape: 'pluck' (falls away) or 'hold' (flat, then cut).
  osc(type, f, t, len, peak, shape = 'pluck', filter = null) {
    const c = this.ctx;
    const o = c.createOscillator();
    const g = c.createGain();
    if (type === 'pulse') o.setPeriodicWave(this.pulseWave()); else o.type = type;
    o.frequency.value = f;
    g.gain.setValueAtTime(0, t);
    g.gain.linearRampToValueAtTime(peak, t + 0.003);
    if (shape === 'pluck') g.gain.exponentialRampToValueAtTime(0.0001, t + len);
    else { g.gain.setValueAtTime(peak, t + Math.max(0.004, len - 0.012)); g.gain.linearRampToValueAtTime(0, t + len); }
    let node = o;
    for (const f2 of filter || []) { node.connect(f2); node = f2; }
    node.connect(g);
    g.connect(this.out);
    o.start(t);
    o.stop(t + len + 0.05);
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

  // Play one note. dur = how long the note is meant to last (songs), in seconds.
  note(voice, midi, when, dur = 0.2) {
    if (!this.ctx) return;
    const t = Math.max(when, this.ctx.currentTime);
    const f = hz(midi);
    switch (voice) {
      case 'buzz':
        this.osc('square', f, t, Math.max(0.08, Math.min(1.2, dur * 0.85)), 0.05, 'hold',
          [this.biquad('highpass', 260, 0.7), this.biquad('peaking', BOARD_BEEP.hz, 1.4, 9)]);
        break;
      case 'beep':
        this.boardBeep(t);
        break;
      case 'bell':
        this.osc('sine', f, t, 2.6, 0.3);
        this.osc('sine', f * 2.756, t, 1.2, 0.12);
        this.osc('sine', f * 5.404, t, 0.6, 0.07);
        this.osc('sine', f * 8.933, t, 0.3, 0.035);
        break;
      case 'chip':
        this.osc('pulse', f, t, Math.max(0.07, Math.min(0.9, dur * 0.9)), 0.1, 'hold');
        break;
      default: // music box
        this.osc('sine', f, t, 1.9, 0.42);
        this.osc('sine', f * 2, t, 0.7, 0.07);
        this.osc('sine', f * 6.27, t, 0.3, 0.09);
    }
  }

  boardBeep(t, len = BOARD_BEEP.seconds, level = 0.045) {
    this.osc('square', BOARD_BEEP.hz, t, len, level, 'hold', [this.biquad('lowpass', 9000, 0.7)]);
  }

  // The board's "wrong button" sound: two short beeps.
  errorBeep() {
    if (!this.ctx) return;
    const t = this.ctx.currentTime + 0.005;
    this.boardBeep(t, 0.07, 0.03);
    this.boardBeep(t + 0.12, 0.07, 0.03);
  }
}
