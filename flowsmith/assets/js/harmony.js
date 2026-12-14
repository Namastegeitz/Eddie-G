// FLOWSMITH "Hear it": the song's chords as a soft pad over a round bass, tuned to the song's solfeggio
// A4, plus the optional sine tone at the exact solfeggio frequency. Web Audio only; audio starts from a click.
import { voiceProgression, hzOf } from "./theory.js";

const clampBpm = (bpm) => Math.max(56, Math.min(132, bpm || 84));

/** Seconds each chord lasts: one bar of 4 beats, or two chords to the bar when the tempo is slow. */
export const chordSeconds = (bpm) => (60 / clampBpm(bpm)) * 4 / (clampBpm(bpm) < 70 ? 2 : 1);

/** Level for the sine tone: quieter as it gets higher (the ear is more sensitive up there). */
export const toneLevel = (hz) => 0.05 * Math.min(1.2, (300 / Math.max(150, hz)) ** 0.35);

function padNote(ctx, out, f, t0, dur, gain) {
  const g = ctx.createGain();
  g.gain.setValueAtTime(0, t0);
  g.gain.linearRampToValueAtTime(gain, t0 + 0.18);
  g.gain.setTargetAtTime(gain * 0.72, t0 + 0.2, 0.5);
  g.gain.setTargetAtTime(0, t0 + dur - 0.05, 0.22);
  const lp = ctx.createBiquadFilter(); lp.type = "lowpass"; lp.frequency.value = Math.min(4200, f * 5); lp.Q.value = 0.5;
  lp.connect(g); g.connect(out);
  const oscs = [["triangle", 1, 1], ["sawtooth", 1.0035, 0.22], ["sine", 0.9975, 0.6]].map(([type, mul, lvl]) => {
    const o = ctx.createOscillator(); o.type = type; o.frequency.value = f * mul;
    const og = ctx.createGain(); og.gain.value = lvl; o.connect(og); og.connect(lp);
    o.start(t0); o.stop(t0 + dur + 1.4);
    return o;
  });
  return oscs;
}

function bassNote(ctx, out, f, t0, dur) {
  const g = ctx.createGain();
  g.gain.setValueAtTime(0, t0);
  g.gain.linearRampToValueAtTime(0.32, t0 + 0.015);
  g.gain.setTargetAtTime(0.2, t0 + 0.03, 0.35);
  g.gain.setTargetAtTime(0, t0 + dur - 0.06, 0.12);
  g.connect(out);
  const o = ctx.createOscillator(); o.type = "sine"; o.frequency.value = f; o.connect(g);
  const o2 = ctx.createOscillator(); o2.type = "triangle"; o2.frequency.value = f * 2;
  const g2 = ctx.createGain(); g2.gain.value = 0.12; o2.connect(g2); g2.connect(g);
  for (const x of [o, o2]) { x.start(t0); x.stop(t0 + dur + 1); }
}

/**
 * Schedule one pass of the progression into any AudioContext (live or offline).
 * plan: { chords, aRef, bpm }. Returns { end, times } (the start time of each chord).
 */
export function schedulePass(ctx, out, plan, t0) {
  const voiced = voiceProgression(plan.chords || []);
  const step = chordSeconds(plan.bpm);
  const times = [];
  voiced.forEach((v, i) => {
    const t = t0 + i * step;
    times.push(t);
    const per = 0.11 / Math.sqrt(v.notes.length);
    for (const m of v.notes) padNote(ctx, out, hzOf(m, plan.aRef || 440), t, step, per);
    bassNote(ctx, out, hzOf(v.bass, plan.aRef || 440), t, step);
  });
  return { end: t0 + voiced.length * step, times };
}

/** A held sine tone at exactly `hz`; returns a stop(at) function. */
export function startTone(ctx, out, hz, t0, level = toneLevel(hz)) {
  const g = ctx.createGain();
  g.gain.setValueAtTime(0, t0);
  g.gain.linearRampToValueAtTime(level, t0 + 1.2);
  g.connect(out);
  const o = ctx.createOscillator(); o.type = "sine"; o.frequency.value = hz; o.connect(g); o.start(t0);
  return (at = ctx.currentTime) => { g.gain.cancelScheduledValues(at); g.gain.setValueAtTime(g.gain.value, at); g.gain.linearRampToValueAtTime(0, at + 0.6); o.stop(at + 0.7); };
}

function master(ctx) {
  const comp = ctx.createDynamicsCompressor();
  comp.threshold.value = -14; comp.ratio.value = 3; comp.attack.value = 0.01; comp.release.value = 0.25;
  const g = ctx.createGain(); g.gain.value = 0.9;
  g.connect(comp); comp.connect(ctx.destination);
  return g;
}

/** Render offline (tests): the chords and/or the tone into an AudioBuffer. */
export async function renderHarmony(plan, { seconds = null, sampleRate = 44100, chords = true, tone = true } = {}) {
  const len = seconds || (chords ? (plan.chords?.length || 4) * chordSeconds(plan.bpm) + 1.5 : 4);
  const ctx = new OfflineAudioContext(2, Math.ceil(len * sampleRate), sampleRate);
  const out = master(ctx);
  if (chords && plan.chords?.length) schedulePass(ctx, out, plan, 0.02);
  if (tone && plan.toneHz) startTone(ctx, out, plan.toneHz, 0.02);
  return ctx.startRendering();
}

/** The live player: one at a time, loops until stopped. */
export class HarmonyPlayer {
  constructor() { this.ctx = null; this.out = null; this.owner = null; this.kind = null; this.timers = []; this.stopTone = null; this.listeners = new Set(); }
  get playing() { return !!this.owner; }
  onChange(fn) { this.listeners.add(fn); return () => this.listeners.delete(fn); }
  emit(i = -1) { for (const fn of this.listeners) fn({ owner: this.owner, kind: this.kind, chord: i }); }
  ensure() {
    const AC = globalThis.AudioContext || globalThis.webkitAudioContext;
    if (!AC) throw new Error("This browser can't play audio");
    if (!this.ctx || this.ctx.state === "closed") { this.ctx = new AC(); this.out = master(this.ctx); }
    if (this.ctx.state === "suspended") this.ctx.resume();
    return this.ctx;
  }
  /** kind "chords": the progression (with the tone if plan.toneHz); kind "tone": the tone alone. */
  play(owner, kind, plan) {
    this.stop();
    const ctx = this.ensure();
    this.owner = owner; this.kind = kind;
    const t0 = ctx.currentTime + 0.06;
    if (plan.toneHz) this.stopTone = startTone(ctx, this.out, plan.toneHz, t0);
    if (kind === "chords" && plan.chords?.length) {
      const loop = (start) => {
        if (this.owner !== owner) return;
        const pass = schedulePass(ctx, this.out, plan, start);
        pass.times.forEach((t, i) => this.timers.push(setTimeout(() => { if (this.owner === owner) this.emit(i); }, Math.max(0, (t - ctx.currentTime) * 1000))));
        this.timers.push(setTimeout(() => loop(pass.end), Math.max(0, (pass.end - ctx.currentTime - 0.25) * 1000)));
      };
      loop(t0);
    }
    this.emit(-1);
  }
  stop() {
    for (const t of this.timers) clearTimeout(t);
    this.timers = [];
    if (this.stopTone) { try { this.stopTone(); } catch {} this.stopTone = null; }
    if (this.ctx && this.owner) {
      // fade everything out quickly by swapping in a fresh output bus
      const old = this.out, at = this.ctx.currentTime;
      try { old.gain.cancelScheduledValues(at); old.gain.setValueAtTime(old.gain.value, at); old.gain.linearRampToValueAtTime(0, at + 0.25); } catch {}
      setTimeout(() => { try { old.disconnect(); } catch {} }, 400);
      this.out = master(this.ctx);
    }
    const was = this.owner;
    this.owner = null; this.kind = null;
    if (was) this.emit(-1);
  }
}
