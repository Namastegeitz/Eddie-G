// FLOWSMITH drum machine: plays the Library's beat grids with drums synthesized in Web Audio.
// No samples, so it works offline and inside the Claude artifact. Voices follow classic analog
// drum-machine recipes (sine kick and 808, noise snare/clap, six-square metallic hats and ride,
// two-square cowbell). Timing uses a look-ahead scheduler on the audio clock.
// The pure helpers at the top are also used by Node tests; nothing here touches the DOM at import.

// ---------- timing (pure) ----------

/** Beats per bar: 4/4 -> 4, 3/4 -> 3, compound 6/8 -> 2, 12/8 -> 4 (dotted-quarter beats). */
export function beatsPerBar(timeSig) {
  const [num, den] = String(timeSig || "4/4").split("/").map((n) => parseInt(n, 10));
  if (!num || !den) return 4;
  return den === 8 && num % 3 === 0 ? num / 3 : num;
}
/** Seconds per step for a pattern at a BPM (BPM counts the beats above). */
export function stepDuration(pattern, bpm) {
  const perBeat = pattern.steps / beatsPerBar(pattern.timeSig);
  return 60 / Math.max(20, bpm) / perBeat;
}
/** Swing delays every second step of a pair (only when a beat splits into pairs). 50 = straight. */
export function swingOffset(pattern, step, stepDur) {
  const perBeat = pattern.steps / beatsPerBar(pattern.timeSig);
  if (step % 2 === 0 || perBeat % 2 !== 0) return 0;
  const s = Math.min(75, Math.max(50, pattern.swing || 50));
  return stepDur * (2 * s / 100 - 1);
}
export const velocity = (ch) => (ch === "X" ? 1 : ch === "x" ? 0.72 : ch === "o" ? 0.38 : 0);
export function defaultBpm(pattern) { return Math.round((pattern.bpm[0] + pattern.bpm[1]) / 2); }
export function bpmRange(pattern) { return [Math.max(40, pattern.bpm[0] - 20), Math.min(220, pattern.bpm[1] + 20)]; }

/** Which synth voice a lane name uses. */
export function voiceFor(inst) {
  const n = String(inst || "").toLowerCase();
  if (/808|sub/.test(n)) return "808";
  if (/kick|bass drum|\bbd\b/.test(n)) return "kick";
  if (/snare/.test(n)) return "snare";
  if (/clap/.test(n)) return "clap";
  if (/open.*hat|open hi|\boh\b/.test(n)) return "openhat";
  if (/hat|\bhh\b/.test(n)) return "hat";
  if (/ride/.test(n)) return "ride";
  if (/crash|cymbal/.test(n)) return "crash";
  if (/rim|stick|clave/.test(n)) return "rim";
  if (/cowbell|bell/.test(n)) return "cowbell";
  if (/shaker|maraca|cabasa/.test(n)) return "shaker";
  if (/tamb/.test(n)) return "tamb";
  if (/log/.test(n)) return "log";
  return "perc";
}
export const VOICES = ["kick", "808", "snare", "clap", "hat", "openhat", "ride", "crash", "rim", "cowbell", "shaker", "tamb", "log", "perc"];

// ---------- voices (Web Audio; work with AudioContext and OfflineAudioContext) ----------

const METAL = [205.3, 304.4, 369.6, 522.7, 540, 800]; // TR-808 hi-hat/cymbal oscillator set

function noiseBuffer(ac) {
  const len = Math.floor(ac.sampleRate * 2);
  const b = ac.createBuffer(1, len, ac.sampleRate);
  const d = b.getChannelData(0);
  let seed = 22222; // deterministic noise so renders are repeatable
  for (let i = 0; i < len; i++) { seed = (seed * 16807) % 2147483647; d[i] = (seed / 2147483647) * 2 - 1; }
  return b;
}
function env(ac, t, peak, attack, decay) {
  const g = ac.createGain();
  g.gain.setValueAtTime(0.0001, t);
  g.gain.linearRampToValueAtTime(peak, t + attack);
  g.gain.exponentialRampToValueAtTime(0.0001, t + attack + decay);
  return g;
}
function noise(ac, kit, t, dur) {
  const s = ac.createBufferSource(); s.buffer = kit.noise;
  s.start(t, Math.random() * 0.4); s.stop(t + dur + 0.05);
  return s;
}
function metal(ac, t, dur, gainNode) {
  for (const f of METAL) { const o = ac.createOscillator(); o.type = "square"; o.frequency.value = f; o.connect(gainNode); o.start(t); o.stop(t + dur + 0.05); }
}
function chain(...nodes) { for (let i = 0; i < nodes.length - 1; i++) nodes[i].connect(nodes[i + 1]); return nodes[0]; }
function filt(ac, type, f, q = 0.7) { const b = ac.createBiquadFilter(); b.type = type; b.frequency.value = f; b.Q.value = q; return b; }
function softClip(ac, amount = 2.5) {
  const w = ac.createWaveShaper(); const n = 1024; const c = new Float32Array(n);
  for (let i = 0; i < n; i++) { const x = (i / (n - 1)) * 2 - 1; c[i] = Math.tanh(amount * x) / Math.tanh(amount); }
  w.curve = c; return w;
}

const PLAY = {
  kick(ac, kit, t, v) {
    const o = ac.createOscillator(); o.type = "sine";
    o.frequency.setValueAtTime(160, t); o.frequency.exponentialRampToValueAtTime(48, t + 0.11);
    const g = env(ac, t, 0.95 * v, 0.002, 0.42);
    chain(o, g, kit.out); o.start(t); o.stop(t + 0.5);
    const c = noise(ac, kit, t, 0.01); const cg = env(ac, t, 0.25 * v, 0.001, 0.008); chain(c, filt(ac, "highpass", 1500), cg, kit.out);
  },
  "808"(ac, kit, t, v) {
    const o = ac.createOscillator(); o.type = "sine";
    o.frequency.setValueAtTime(72, t); o.frequency.exponentialRampToValueAtTime(49, t + 0.06); // G1 tail
    const g = env(ac, t, 0.9 * v, 0.003, 1.1);
    chain(o, softClip(ac, 2.2), g, kit.out); o.start(t); o.stop(t + 1.2);
  },
  snare(ac, kit, t, v) {
    const n = noise(ac, kit, t, 0.22); const ng = env(ac, t, 0.6 * v, 0.001, 0.19);
    chain(n, filt(ac, "highpass", 1100), filt(ac, "peaking", 3500, 1), ng, kit.out);
    const o = ac.createOscillator(); o.type = "triangle"; o.frequency.setValueAtTime(220, t); o.frequency.exponentialRampToValueAtTime(170, t + 0.08);
    const og = env(ac, t, 0.5 * v, 0.001, 0.1); chain(o, og, kit.out); o.start(t); o.stop(t + 0.15);
  },
  clap(ac, kit, t, v) {
    const bp = filt(ac, "bandpass", 1150, 1.2); bp.connect(kit.out);
    for (const [dt, len, p] of [[0, 0.012, 0.7], [0.011, 0.012, 0.6], [0.022, 0.012, 0.55], [0.03, 0.17, 0.5]]) {
      const n = noise(ac, kit, t + dt, len); const g = env(ac, t + dt, p * v, 0.001, len); chain(n, g, bp);
    }
  },
  hat(ac, kit, t, v) {
    const g = env(ac, t, 0.32 * v, 0.001, 0.045); chain(g, filt(ac, "bandpass", 10000, 0.8), filt(ac, "highpass", 7000), kit.out);
    metal(ac, t, 0.06, g);
    const n = noise(ac, kit, t, 0.06); const ng = env(ac, t, 0.5 * v, 0.001, 0.04); chain(n, filt(ac, "highpass", 8000), ng, kit.out);
  },
  openhat(ac, kit, t, v) {
    const g = env(ac, t, 0.28 * v, 0.002, 0.32); chain(g, filt(ac, "bandpass", 10000, 0.8), filt(ac, "highpass", 7000), kit.out);
    metal(ac, t, 0.36, g);
    const n = noise(ac, kit, t, 0.36); const ng = env(ac, t, 0.4 * v, 0.002, 0.3); chain(n, filt(ac, "highpass", 7500), ng, kit.out);
  },
  ride(ac, kit, t, v) {
    const g = env(ac, t, 0.16 * v, 0.001, 0.75); chain(g, filt(ac, "bandpass", 6500, 0.6), filt(ac, "highpass", 4000), kit.out);
    metal(ac, t, 0.8, g);
    const p = ac.createOscillator(); p.type = "sine"; p.frequency.value = 2900; const pg = env(ac, t, 0.05 * v, 0.001, 0.3); chain(p, pg, kit.out); p.start(t); p.stop(t + 0.35);
  },
  crash(ac, kit, t, v) {
    const n = noise(ac, kit, t, 1.4); const ng = env(ac, t, 0.32 * v, 0.003, 1.3); chain(n, filt(ac, "highpass", 4500), ng, kit.out);
    const g = env(ac, t, 0.12 * v, 0.002, 1.1); chain(g, filt(ac, "highpass", 5000), kit.out); metal(ac, t, 1.2, g);
  },
  rim(ac, kit, t, v) {
    const o = ac.createOscillator(); o.type = "triangle"; o.frequency.value = 1700;
    const g = env(ac, t, 0.5 * v, 0.0005, 0.03); chain(o, filt(ac, "highpass", 800), g, kit.out); o.start(t); o.stop(t + 0.06);
  },
  cowbell(ac, kit, t, v) {
    const g = env(ac, t, 0.32 * v, 0.001, 0.28); chain(g, filt(ac, "bandpass", 800, 2.5), kit.out);
    for (const f of [540, 800]) { const o = ac.createOscillator(); o.type = "square"; o.frequency.value = f; o.connect(g); o.start(t); o.stop(t + 0.32); }
  },
  shaker(ac, kit, t, v) {
    const n = noise(ac, kit, t, 0.1); const g = env(ac, t, 0.5 * v, 0.014, 0.07); chain(n, filt(ac, "bandpass", 5500, 0.8), filt(ac, "highpass", 3000), g, kit.out);
  },
  tamb(ac, kit, t, v) {
    const bp = filt(ac, "bandpass", 9500, 2); bp.connect(kit.out);
    for (const dt of [0, 0.018, 0.036]) { const n = noise(ac, kit, t + dt, 0.05); const g = env(ac, t + dt, (dt ? 0.18 : 0.3) * v, 0.001, 0.06); chain(n, g, bp); }
  },
  log(ac, kit, t, v) {
    // Amapiano log drum: tuned, woody, slightly overdriven, with a quick pitch bend.
    const o = ac.createOscillator(); o.type = "triangle";
    o.frequency.setValueAtTime(150, t); o.frequency.exponentialRampToValueAtTime(98, t + 0.07);
    const g = env(ac, t, 0.75 * v, 0.003, 0.55);
    chain(o, softClip(ac, 3), filt(ac, "lowpass", 900), g, kit.out); o.start(t); o.stop(t + 0.65);
  },
  perc(ac, kit, t, v) {
    const o = ac.createOscillator(); o.type = "sine";
    o.frequency.setValueAtTime(330, t); o.frequency.exponentialRampToValueAtTime(240, t + 0.05);
    const g = env(ac, t, 0.5 * v, 0.001, 0.18); chain(o, g, kit.out); o.start(t); o.stop(t + 0.25);
  },
};

// Per-voice level so a single accented hit lands near its target peak
// (kick/808 ~0.85, snare ~0.6, hats ~0.3); calibrated by rendering each voice alone.
export const LEVEL = { kick: 0.95, "808": 0.94, snare: 0.62, clap: 3.0, hat: 0.6, openhat: 0.6, ride: 1.0, crash: 0.75, rim: 0.85, cowbell: 0.8, shaker: 0.7, tamb: 1.85, log: 0.95, perc: 0.95 };

/** Transparent below 0.6, then a soft knee that tops out at 0.95, so the output never clips. */
function limiterCurve() {
  const n = 4096; const c = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const x = (i / (n - 1)) * 4 - 2; const a = Math.abs(x);
    c[i] = Math.sign(x) * (a < 0.6 ? a : 0.6 + 0.35 * Math.tanh((a - 0.6) / 0.35)); // ceiling 0.95 leaves room for oversampling
  }
  return c;
}
function makeKit(ac, dest) {
  // The shaper reads input -1..1 as -2..2 on the curve, so halving first gives unity gain
  // below the knee and a hard ceiling of 1.0 for anything up to +6 dB over.
  const pre = ac.createGain(); pre.gain.value = 0.5;
  const lim = ac.createWaveShaper(); lim.curve = limiterCurve(); lim.oversample = "none"; // no oversampling: the 0.95 ceiling is exact
  pre.connect(lim); lim.connect(dest);
  return { out: pre, noise: noiseBuffer(ac) };
}

/** Schedule one step of a pattern. */
function playStep(ac, kit, pattern, step, t, muted) {
  for (const lane of pattern.lanes) {
    if (muted && muted.has(lane.inst)) continue;
    const v = velocity(lane.hits[step]);
    if (v > 0) { const voice = voiceFor(lane.inst); PLAY[voice](ac, kit, t, v * LEVEL[voice]); }
  }
}

/** Render bars of a pattern offline (used by tests to prove every voice makes sound). */
export async function renderPattern(pattern, bpm = defaultBpm(pattern), { bars = 1, only = null, sampleRate = 22050 } = {}) {
  const OAC = globalThis.OfflineAudioContext || globalThis.webkitOfflineAudioContext;
  const dur = stepDuration(pattern, bpm);
  const len = Math.ceil((pattern.steps * dur * bars + 1.6) * sampleRate);
  const ac = new OAC(1, len, sampleRate);
  const kit = makeKit(ac, ac.destination);
  const muted = only ? new Set(pattern.lanes.map((l) => l.inst).filter((i) => i !== only)) : null;
  for (let b = 0; b < bars; b++) for (let s = 0; s < pattern.steps; s++) playStep(ac, kit, pattern, s, 0.01 + (b * pattern.steps + s) * dur + swingOffset(pattern, s, dur), muted);
  return ac.startRendering();
}

// ---------- live player ----------

const LOOKAHEAD = 0.12; // seconds of audio scheduled ahead
const TICK_MS = 25;

export class BeatPlayer {
  constructor() { this.ctx = null; this.kit = null; this.timer = null; this.raf = 0; this.pattern = null; this.queue = []; this.muted = new Set(); this.onStep = null; this.onState = null; this.lastShown = -1; }

  /** Must be called from a click (browsers only start audio after a gesture). */
  unlock() {
    try { if (navigator.audioSession) navigator.audioSession.type = "playback"; } catch { /* older Safari */ } // plays with the iPhone silent switch on
    if (!this.ctx) {
      const AC = globalThis.AudioContext || globalThis.webkitAudioContext;
      if (!AC) throw new Error("This browser can't play audio.");
      this.ctx = new AC({ latencyHint: "interactive" });
      this.kit = makeKit(this.ctx, this.ctx.destination);
    }
    if (this.ctx.state !== "running") this.ctx.resume().catch(() => {});
  }

  get playingId() { return this.pattern ? this.pattern.id : null; }

  play(pattern, bpm, { onStep, onState } = {}) {
    this.stop();
    this.unlock();
    this.pattern = pattern; this.bpm = bpm; this.onStep = onStep || null; this.onState = onState || null;
    this.step = 0; this.queue = []; this.lastShown = -1;
    this.nextGrid = this.ctx.currentTime + 0.06;
    this.timer = setInterval(() => this.tick(), TICK_MS);
    this.tick();
    const frame = () => { this.draw(); this.raf = requestAnimationFrame(frame); };
    this.raf = requestAnimationFrame(frame);
    this.onState?.(true);
  }

  setBpm(bpm) { this.bpm = bpm; }
  toggleMute(inst) { if (this.muted.has(inst)) this.muted.delete(inst); else this.muted.add(inst); return this.muted.has(inst); }

  tick() {
    if (!this.pattern || !this.ctx) return;
    const until = this.ctx.currentTime + LOOKAHEAD;
    while (this.nextGrid < until) {
      const dur = stepDuration(this.pattern, this.bpm);
      const t = this.nextGrid + swingOffset(this.pattern, this.step, dur);
      playStep(this.ctx, this.kit, this.pattern, this.step, Math.max(t, this.ctx.currentTime), this.muted);
      this.queue.push({ step: this.step, time: t });
      this.step = (this.step + 1) % this.pattern.steps;
      this.nextGrid += dur;
    }
  }

  draw() {
    if (!this.ctx) return;
    let shown = this.lastShown;
    while (this.queue.length && this.queue[0].time <= this.ctx.currentTime) shown = this.queue.shift().step;
    if (shown !== this.lastShown) { this.lastShown = shown; this.onStep?.(shown); }
  }

  stop() {
    if (this.timer) clearInterval(this.timer);
    if (this.raf) cancelAnimationFrame(this.raf);
    const had = !!this.pattern;
    this.timer = null; this.raf = 0; this.queue = []; this.pattern = null;
    if (had) { this.onStep?.(-1); this.onState?.(false); }
  }
}
