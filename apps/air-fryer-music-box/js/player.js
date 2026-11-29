// Plays a timeline ({ events: [{k, t, d, m?}], end } in seconds) on the audio
// clock, so notes land on time even when the page is busy. Notes are handed to
// the audio engine a little ahead; the keys light up when each note sounds.

const AHEAD = 0.15;   // seconds of notes queued ahead of the clock
const EVERY = 25;     // ms between checks

export class Player {
  // opts.sound(ev, when)  play a note at audio time `when`
  // opts.light(ev)        light its key (called at the moment it sounds)
  // opts.ended(id)        playback finished or was stopped
  constructor(audio, opts) {
    this.audio = audio;
    this.opts = opts;
    this.run = null;
  }

  get id() { return this.run ? this.run.id : null; }
  get playing() { return !!this.run; }

  // build() returns the timeline; it's called again for each loop so a new
  // speed takes effect on the next time round.
  play(id, build, loop = false) {
    this.stop(true);
    const ctx = this.audio.unlock();
    if (!ctx) return false;
    const tl = build();
    if (!tl.events.length) return false;
    this.run = { id, build, loop, tl, idx: 0, t0: ctx.currentTime + 0.08, timers: new Set() };
    this.run.iv = setInterval(() => this.tick(), EVERY);
    this.tick();
    return true;
  }

  setLoop(on) { if (this.run) this.run.loop = on; }

  tick() {
    const r = this.run;
    if (!r) return;
    const now = this.audio.now;
    while (r.idx < r.tl.events.length && r.t0 + r.tl.events[r.idx].t < now + AHEAD) {
      const ev = r.tl.events[r.idx++];
      const when = r.t0 + ev.t;
      this.opts.sound(ev, when);
      const tm = setTimeout(() => { r.timers.delete(tm); if (this.run === r) this.opts.light(ev); }, Math.max(0, (when - now) * 1000));
      r.timers.add(tm);
    }
    if (r.idx >= r.tl.events.length) {
      if (r.loop) {
        r.t0 += r.tl.end;
        r.tl = r.build();
        r.idx = 0;
      } else if (now > r.t0 + r.tl.end) {
        this.stop();
      }
    }
  }

  // 0..1 through the current pass.
  progress() {
    const r = this.run;
    if (!r || !r.tl.end) return 0;
    return Math.max(0, Math.min(1, (this.audio.now - r.t0) / r.tl.end));
  }

  stop(quiet = false) {
    const r = this.run;
    if (!r) return;
    clearInterval(r.iv);
    for (const tm of r.timers) clearTimeout(tm);
    this.run = null;
    if (!quiet) this.opts.ended(r.id);
    else this.opts.ended(r.id, true);
  }
}
