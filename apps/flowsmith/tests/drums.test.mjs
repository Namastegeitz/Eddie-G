// Timing and voice-mapping checks for assets/js/drums.js (the sound itself is checked in tests/smoke.mjs).
import { readFileSync } from "node:fs";
import { beatsPerBar, stepDuration, swingOffset, velocity, voiceFor, defaultBpm, bpmRange, VOICES } from "../assets/js/drums.js";

let pass = 0, fail = 0;
const ok = (c, n) => { if (c) pass++; else { fail++; console.log("  FAIL", n); } };
const near = (a, b, n) => ok(Math.abs(a - b) < 1e-9, `${n}: ${a} vs ${b}`);

ok(beatsPerBar("4/4") === 4 && beatsPerBar("3/4") === 3 && beatsPerBar("6/8") === 2 && beatsPerBar("12/8") === 4, "beats per bar");
near(stepDuration({ steps: 16, timeSig: "4/4" }, 90), 60 / 90 / 4, "16 steps = sixteenths");
near(stepDuration({ steps: 32, timeSig: "4/4" }, 140), 60 / 140 / 8, "32 steps = thirty-seconds (trap rolls)");
near(stepDuration({ steps: 12, timeSig: "12/8" }, 80), 60 / 80 / 3, "12/8 = triplet eighths");
near(stepDuration({ steps: 12, timeSig: "6/8" }, 56), 60 / 56 / 6, "6/8 in sixteenths, dotted-quarter beat");

const d = 0.1;
near(swingOffset({ steps: 16, timeSig: "4/4", swing: 66 }, 1, d), 0.032, "swing 66 delays the off-step by 32%");
near(swingOffset({ steps: 16, timeSig: "4/4", swing: 66 }, 2, d), 0, "on-steps never move");
near(swingOffset({ steps: 16, timeSig: "4/4", swing: 50 }, 3, d), 0, "swing 50 is straight");
near(swingOffset({ steps: 12, timeSig: "12/8", swing: 66 }, 1, d), 0, "triplet grids ignore swing");
ok(velocity("X") === 1 && velocity("x") < 1 && velocity("o") < velocity("x") && velocity(".") === 0, "accent > hit > ghost > rest");

const expect = { Kick: "kick", "808": "808", Snare: "snare", Clap: "clap", "Closed hat": "hat", "Open hat": "openhat", Ride: "ride", Crash: "crash", Rim: "rim", Cowbell: "cowbell", Shaker: "shaker", Tambourine: "tamb", "Log drum": "log", Perc: "perc" };
for (const [inst, v] of Object.entries(expect)) ok(voiceFor(inst) === v, `${inst} -> ${v} (got ${voiceFor(inst)})`);
ok(Object.values(expect).every((v) => VOICES.includes(v)), "every voice exists");

const beats = JSON.parse(readFileSync(new URL("../data/beats.json", import.meta.url))).patterns;
for (const p of beats) {
  const bar = stepDuration(p, defaultBpm(p)) * p.steps;
  ok(bar > 1 && bar < 6, `${p.id}: one bar lasts ${bar.toFixed(2)} s at ${defaultBpm(p)} BPM`);
  const [lo, hi] = bpmRange(p);
  ok(lo <= p.bpm[0] && hi >= p.bpm[1] && lo >= 40 && hi <= 220, `${p.id}: tempo slider covers the pattern's range`);
  for (const l of p.lanes) ok(VOICES.includes(voiceFor(l.inst)), `${p.id}: lane ${l.inst} has a voice`);
}
console.log(`drums: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
