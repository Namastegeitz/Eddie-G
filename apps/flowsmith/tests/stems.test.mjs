// Checks for assets/js/stems.js: unzip, stem detection, WAV and zip writers. (Playback and sync are
// checked in a real browser by tests/smoke.mjs.)
import { readFileSync } from "node:fs";
import { unzip, collectAudio, stemType, encodeWav, crc32, zipStore, peaks, isZip, fmtTime } from "../assets/js/stems.js";

let pass = 0, fail = 0;
const ok = (c, n) => { if (c) pass++; else { fail++; console.log("  FAIL", n); } };
const fx = (f) => readFileSync(new URL("./fixtures/" + f, import.meta.url));

// stem names, including Flow's and common variants
const names = { "vocals.m4a": "vocals", "The Ancient Hunt_stems/drums.m4a": "drums", "bass.m4a": "bass", "other.m4a": "other", "Lead Vox.wav": "vocals", "808.wav": "bass", "Instrumental.mp3": "other", "percussion.flac": "drums", "mystery.m4a": "other" };
for (const [n, want] of Object.entries(names)) ok(stemType(n) === want, `${n} -> ${want} (got ${stemType(n)})`);

// the Flow-style zip: deflated entries in a folder, plus a text file and Mac junk
const zipBytes = new Uint8Array(fx("test-song_stems.zip"));
ok(isZip(zipBytes), "recognizes a zip by its bytes");
const entries = await unzip(zipBytes);
ok(entries.length === 5 && !entries.some((e) => /__MACOSX|\/$/.test(e.name)), `unzip skips folders and Mac junk (${entries.map((e) => e.name).join(", ")})`);
const drums = entries.find((e) => e.name.endsWith("drums.m4a"));
ok(drums && Buffer.compare(Buffer.from(drums.data), fx("drums.m4a")) === 0, "unzipped drums.m4a is byte-identical to the original");

const asFile = (name, bytes) => ({ name, type: "", arrayBuffer: async () => bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) });
const { audio, skipped } = await collectAudio([asFile("Test Song_stems.zip", zipBytes)]);
ok(audio.map((a) => a.name).join() === "vocals.m4a,drums.m4a,bass.m4a,other.m4a", "audio pulled from the zip, in vocals/drums/bass/other order: " + audio.map((a) => a.name));
ok(skipped.length === 1 && skipped[0].name === "readme.txt", "non-audio files are reported, not loaded");
const loose = await collectAudio([asFile("other.m4a", new Uint8Array(fx("other.m4a"))), asFile("bass.m4a", new Uint8Array(fx("bass.m4a"))), asFile("notes.pdf", new Uint8Array([1, 2, 3]))]);
ok(loose.audio.map((a) => a.name).join() === "bass.m4a,other.m4a" && loose.skipped.length === 1, "loose files work too");

let msg = "";
try { await unzip(zipBytes.slice(0, 4000)); } catch (e) { msg = e.message; }
ok(/damaged|incomplete/.test(msg), "a cut-off zip gives a clear message: " + msg);

// writers
ok(crc32(new TextEncoder().encode("123456789")) === 0xcbf43926, "crc32 matches the standard check value");
const wav = new Uint8Array(encodeWav([new Float32Array([0, 1, -1, 0.5]), new Float32Array([0, -1, 1, -0.5])], 48000));
const dv = new DataView(wav.buffer);
ok(String.fromCharCode(...wav.slice(0, 4)) === "RIFF" && String.fromCharCode(...wav.slice(8, 12)) === "WAVE" && dv.getUint16(22, true) === 2 && dv.getUint32(24, true) === 48000 && dv.getUint32(40, true) === 16, "WAV header: stereo, 48 kHz, 16-bit, right data size");
ok(dv.getInt16(48, true) === 32767 && dv.getInt16(50, true) === -32768, "WAV samples full scale");
const zblob = zipStore([{ name: "mix.wav", data: wav }]);
const back = await unzip(new Uint8Array(await zblob.arrayBuffer()));
ok(back.length === 1 && back[0].name === "mix.wav" && Buffer.compare(Buffer.from(back[0].data), Buffer.from(wav)) === 0, "zip writer round-trips through the reader");
const pk = peaks([new Float32Array([0, 0.5, 0, -0.9, 0, 0.2, 0, 0])], 2);
ok(pk.length === 2 && pk[0] > 0.4 && pk[1] > 0, "peaks for the waveform");
ok(fmtTime(181.9) === "3:01" && fmtTime(5) === "0:05", "time format");

console.log(`stems: ${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
