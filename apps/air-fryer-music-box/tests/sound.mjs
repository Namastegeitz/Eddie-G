// Measures the sound: every voice and some hard cases are rendered offline in
// Chromium with the app's own engine, saved as WAV and measured with ffmpeg.
//   node tests/sound.mjs          checks, prints a table
//   node tests/sound.mjs --table  prints the table only (no pass/fail)
// Needs Playwright (Chromium) and ffmpeg.
import { createRequire } from 'node:module';
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';
import { serve } from './serve.mjs';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const app = join(dirname(fileURLToPath(import.meta.url)), '..');
const out = join(app, 'tests/output/sound');
mkdirSync(out, { recursive: true });
const tableOnly = process.argv.includes('--table');

let pass = 0, fail = 0;
const check = (name, ok, detail = '') => { if (ok) pass++; else { fail++; console.log(`FAIL ${name}${detail !== '' ? ': ' + detail : ''}`); } };

// Each case: a list of notes [voice, midi, time, dur]; rendered at a sample rate.
const C5 = 72, C7 = 96, C8 = 108;
const major = [0, 2, 4, 5, 7, 9, 11];
const keys24 = (o) => Array.from({ length: 24 }, (_, k) => 12 * (o + 1) + major[k % 7] + 12 * Math.floor(k / 7));
const CASES = [];
for (const v of ['box', 'buzz', 'beep', 'bell', 'chip']) {
  CASES.push({ id: `${v}-C5`, notes: [[v, C5, 0.05, 0.3]] });
  CASES.push({ id: `${v}-C7`, notes: [[v, C7, 0.05, 0.3]] });
}
for (const v of ['box', 'bell']) CASES.push({ id: `${v}-C8`, notes: [[v, C8, 0.05, 0.3]] });
for (const v of ['box', 'bell', 'buzz', 'chip']) CASES.push({ id: `${v}-chord8`, notes: [0, 2, 4, 5, 7, 9, 11, 12].map((s) => [v, C5 + s, 0.05, 0.6]) });
for (const v of ['box', 'bell']) CASES.push({ id: `${v}-slide24`, notes: keys24(4).map((m, i) => [v, m, 0.05 + i * 0.04, 0.2]) });
CASES.push({ id: 'box-repeat', notes: Array.from({ length: 12 }, (_, i) => ['box', C5, 0.05 + i * 0.09, 0.2]) });
CASES.push({ id: 'box-fast-song', notes: Array.from({ length: 64 }, (_, i) => ['box', C5 + major[(i * 3) % 7], 0.05 + i * 0.11, 0.1]) });

const srv = await serve(app);
const browser = await chromium.launch();
const page = await browser.newPage();
await page.goto(srv.url + 'tests/serve.mjs');

const rows = [];
for (const rate of [48000, 44100]) {
  for (const c of CASES) {
    const res = await page.evaluate(async ({ c, rate }) => {
      const { AudioEngine } = await import('/js/audio.js');
      const { wavBytes } = await import('/js/encode.js');
      const end = Math.max(...c.notes.map((n) => n[2])) + 3;
      const ctx = new OfflineAudioContext(2, Math.ceil(end * rate), rate);
      const eng = new AudioEngine().attach(ctx, 0.8);
      for (const [v, m, t, d] of c.notes) eng.note(v, m, t, d);
      const buf = await ctx.startRendering();
      const L = buf.getChannelData(0);
      let peak = 0, clipped = 0, jump = 0;
      for (let i = 0; i < L.length; i++) {
        const a = Math.abs(L[i]);
        if (a > peak) peak = a;
        if (a >= 0.999) clipped++;
        if (i && Math.abs(L[i] - L[i - 1]) > jump) jump = Math.abs(L[i] - L[i - 1]);
      }
      const bytes = wavBytes([L, buf.getChannelData(1)], rate);
      let bin = '';
      for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
      return { peak, clipped, jump, wav: btoa(bin) };
    }, { c, rate });
    const f = join(out, `${c.id}-${rate}.wav`);
    writeFileSync(f, Buffer.from(res.wav, 'base64'));
    const lufs = (() => {
      const r = spawnSync('ffmpeg', ['-hide_banner', '-nostats', '-i', f, '-af', 'ebur128=peak=true', '-f', 'null', '-'], { encoding: 'utf8' });
      const sum = r.stderr.slice(r.stderr.lastIndexOf('Summary:'));
      const i = /I:\s+(-?[\d.]+) LUFS/.exec(sum), tp = /Peak:\s+(-?[\d.]+|-inf) dBFS/.exec(sum);
      // momentary max (400 ms): a fairer loudness for one short note than the integrated value
      const mom = [...r.stderr.matchAll(/ M:\s*(-?[\d.]+)/g)].map((x) => +x[1]);
      return i ? { i: +i[1], tp: tp ? (tp[1] === '-inf' ? -Infinity : +tp[1]) : null, m: Math.max(...mom) } : null;
    })();
    // energy above 16 kHz (aliasing / fizz), relative to the whole signal
    const vol = (args) => { const r = spawnSync('ffmpeg', ['-hide_banner', '-nostats', '-i', f, ...args, '-af', (args.length ? '' : '') + 'volumedetect', '-f', 'null', '-'], { encoding: 'utf8' }); return +(/mean_volume: (-?[\d.]+|-inf) dB/.exec(r.stderr) || [0, -200])[1]; };
    const hf = (() => { const r = spawnSync('ffmpeg', ['-hide_banner', '-nostats', '-i', f, '-af', 'highpass=f=16000:poles=2,highpass=f=16000:poles=2,volumedetect', '-f', 'null', '-'], { encoding: 'utf8' }); const m = /mean_volume: (-?[\d.]+|-inf) dB/.exec(r.stderr); return m ? (m[1] === '-inf' ? -200 : +m[1]) : -200; })();
    const all = vol([]);
    rows.push({ id: c.id, rate, peak: res.peak, clipped: res.clipped, jump: res.jump, lufs: lufs?.i, mom: lufs?.m, truePeak: lufs?.tp, hfRel: hf - all });
  }
}
await browser.close();
await srv.close();

const pad = (s, n) => String(s).padEnd(n);
console.log(pad('case', 16) + pad('rate', 7) + pad('peak', 7) + pad('clip', 6) + pad('LUFS', 8) + pad('M max', 8) + pad('truePk', 8) + 'HF>16k rel dB');
for (const r of rows) console.log(pad(r.id, 16) + pad(r.rate, 7) + pad(r.peak.toFixed(3), 7) + pad(r.clipped, 6) + pad(r.lufs?.toFixed(1), 8) + pad(r.mom?.toFixed(1), 8) + pad(r.truePeak?.toFixed(1), 8) + r.hfRel.toFixed(1));

if (!tableOnly) {
  const at = (id, rate = 48000) => rows.find((r) => r.id === id && r.rate === rate);
  for (const r of rows) {
    check(`${r.id} @${r.rate}: never clips`, r.clipped === 0 && r.peak < 0.99, r.peak.toFixed(3));
    check(`${r.id} @${r.rate}: true peak under -0.5 dBFS`, r.truePeak <= -0.5, String(r.truePeak));
  }
  // the pure-tone sounds (music box, bell) should have nothing up there but their own overtones
  for (const r of rows.filter((x) => /^(box|bell)-(C7|C8|slide24)/.test(x.id))) check(`${r.id} @${r.rate}: no fizz above 16 kHz`, r.hfRel < -45, r.hfRel.toFixed(1));
  const single = ['box', 'buzz', 'beep', 'bell', 'chip'].map((v) => at(`${v}-C5`).mom);
  check('the five sounds are about as loud as each other (within 4 LU)', Math.max(...single) - Math.min(...single) <= 4, single.map((x) => x.toFixed(1)).join(' / '));
  check('a single note is loud enough on a phone speaker (> -20 LUFS momentary)', Math.min(...single) > -20, Math.min(...single).toFixed(1));
  check('a chord is not much louder than a note (limiter works)', at('box-chord8').mom - at('box-C5').mom < 8, (at('box-chord8').mom - at('box-C5').mom).toFixed(1));
  console.log(`${pass} passed, ${fail} failed`);
  process.exit(fail ? 1 : 0);
}
