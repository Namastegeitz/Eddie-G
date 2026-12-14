// Builds the Solfeggio tuner fixtures: a 12-second song (C F G C with drums, 96 BPM) played at A4 = 436 Hz,
// as an MP3, and a song folder .zip (MP3 + brief.json asking for 528 Hz on C) like the Conductor files it.
// Run: node scripts/make-tuner-fixture.mjs   (needs ffmpeg)
import { execFileSync } from "node:child_process";
import { writeFileSync, readFileSync, mkdtempSync } from "node:fs";
import { join } from "node:path";
import { tmpdir } from "node:os";
import { encodeWav, zipStore } from "../assets/js/stems.js";
import { hzOf } from "../assets/js/theory.js";

const SR = 44100, A4 = 436, BPM = 96, SECONDS = 12;
const L = new Float32Array(SR * SECONDS), R = new Float32Array(SR * SECONDS);
let seed = 7;
const rnd = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff - 0.5; };
function note(f, t0, dur, amp, pan) {
  const a = Math.floor(t0 * SR), n = Math.floor(dur * SR);
  for (let h = 1; h <= 7; h++) {
    const w = (2 * Math.PI * f * h) / SR, g = amp / h ** 1.2;
    for (let i = 0; i < n && a + i < L.length; i++) { const v = Math.sin(w * i) * g * Math.exp(-i / (SR * 1.8)) * Math.min(1, i / 300); L[a + i] += v * (1 - pan); R[a + i] += v * (1 + pan); }
  }
}
const bar = (60 / BPM) * 4;
const chords = [[48, 60, 64, 67, 72], [53, 60, 65, 69, 72], [55, 59, 62, 67, 74], [48, 60, 64, 67, 76]];
for (let t = 0, i = 0; t < SECONDS - 0.2; t += bar, i++) chords[i % 4].forEach((m, j) => note(hzOf(m, A4), t, bar, m < 52 ? 0.16 : 0.07, (j - 2) * 0.15));
for (let b = 0, t = 0.02; t < SECONDS; t += 60 / BPM, b++) {
  const a = Math.floor(t * SR);
  if (b % 2 === 0) for (let i = 0; i < 5000 && a + i < L.length; i++) { const v = Math.sin((2 * Math.PI * (50 + 70 * Math.exp(-i / 350)) * i) / SR) * 0.55 * Math.exp(-i / 1800); L[a + i] += v; R[a + i] += v; }
  else for (let i = 0; i < 3500 && a + i < L.length; i++) { const v = rnd() * 0.35 * Math.exp(-i / 800); L[a + i] += v; R[a + i] += v; }
  for (const off of [0, 30 / BPM]) { const s = Math.floor((t + off) * SR); let p = 0; for (let i = 0; i < 700 && s + i < L.length; i++) { const n = rnd(); const v = (n - p) * 0.06 * Math.exp(-i / 150); p = n; L[s + i] += v * 0.8; R[s + i] += v * 1.2; } }
}
const dir = mkdtempSync(join(tmpdir(), "tuner-fix-"));
writeFileSync(join(dir, "song.wav"), Buffer.from(encodeWav([L, R], SR)));
const mp3 = new URL("../tests/fixtures/tuner-436.mp3", import.meta.url).pathname;
execFileSync("ffmpeg", ["-y", "-loglevel", "error", "-i", join(dir, "song.wav"), "-codec:a", "libmp3lame", "-b:a", "128k", mp3]);
const brief = { schema: "resonara.song-brief", title: "Night Bus", bpm: BPM, key: "C major", x_flowsmith: { solfeggio: { hz: 528, aRef: 444, note: "C", degree: "home note", tone: true, name: "Love", a4_hz: 444 } } };
const zip = zipStore([{ name: "take 1 - Night Bus.mp3", data: new Uint8Array(readFileSync(mp3)) }, { name: "brief.json", data: new TextEncoder().encode(JSON.stringify(brief, null, 2)) }]);
writeFileSync(new URL("../tests/fixtures/01 - Night Bus.zip", import.meta.url), Buffer.from(await zip.arrayBuffer()));
console.log("wrote tests/fixtures/tuner-436.mp3 and tests/fixtures/01 - Night Bus.zip");
