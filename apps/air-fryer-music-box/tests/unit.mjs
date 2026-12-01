// Logic checks that run in plain Node (no browser):  node tests/unit.mjs
import { readFileSync, existsSync, readdirSync, statSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';
import { SCALES, OCTAVES, KEY_COUNT, midiFor, hz, noteName, displayNote, keyNames, FRYER, KEY_OF, KEYBOARD, BOARD_BEEP, MIN_KEYS, MAX_KEYS, DEFAULT_KEYS, clampKeys, octaveRange, fitOctave, keyColumns, LOWEST, HIGHEST } from '../js/music.js';
import { SONGS, parseSong, beatsOf, timeline, keysOf, songById } from '../js/songs.js';
import { FONT, WORDS, cells, canShow, litSegments, displaySVG } from '../js/segments.js';
import { cleanEvents, cleanTune, cleanName, encodeTune, decodeTune, tuneTimeline, lengthMs, MAX_EVENTS } from '../js/tunes.js';
import { createLesson, press, nextKey, starsFor } from '../js/lesson.js';
import { defaults, cleanState, load, store, VOICES, STORE_KEY } from '../js/save.js';
import { Cloud, merge, tuneDoc, tuneFromDoc, connectCloud } from '../js/cloud.js';
import { partials, SOUNDS, PARTIAL_TOP, MAX_NOTES } from '../js/audio.js';
import { wavBytes, mp3Bytes, zipBytes, crc32, FORMATS } from '../js/encode.js';
import { boardAt, durationOf, LEAD, TAIL, keyLayout, keysShown } from '../js/render.js';
import { segmentPolygons } from '../js/segments.js';
import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { spawnSync } from 'node:child_process';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
let pass = 0, fail = 0;
function check(name, ok, detail = '') {
  if (ok) pass++;
  else { fail++; console.log(`FAIL ${name}${detail ? ': ' + detail : ''}`); }
}
function throws(fn) { try { fn(); return null; } catch (e) { return e; } }

// ---------------------------------------------------------------- music
check('C5 is MIDI 72', midiFor('major', 0, 5) === 72);
check('key 8 is the octave', midiFor('major', 7, 5) === 84);
check('minor third', midiFor('minor', 2, 5) === 75);
check('A4 is 440 Hz', Math.abs(hz(69) - 440) < 1e-9);
check('C5 is 523.25 Hz', Math.abs(hz(72) - 523.251) < 0.01);
check('note names use flats', noteName(75) === 'E♭5' && noteName(72) === 'C5' && noteName(83) === 'B5');
check('display spelling', displayNote(72) === 'C5 ' && displayNote(75) === 'Eb5' && displayNote(83) === 'b5 ' && displayNote(74) === 'd5 ');
// the first 8 keys sound exactly as they did when the board had 8 keys
const OLD = { major: [0, 2, 4, 5, 7, 9, 11, 12], minor: [0, 2, 3, 5, 7, 8, 10, 12], pentatonic: [0, 2, 4, 7, 9, 12, 14, 16], blues: [0, 3, 5, 6, 7, 10, 12, 15], japanese: [0, 1, 5, 7, 8, 12, 13, 17] };
for (const [id, s] of Object.entries(SCALES)) {
  check(`scale ${id}: notes rise inside one octave`, s.degrees[0] === 0 && s.degrees.every((v, i) => i === 0 || v > s.degrees[i - 1]) && s.degrees.at(-1) < 12);
  check(`scale ${id}: first 8 keys unchanged`, OLD[id].every((st, k) => midiFor(id, k, 5) === 72 + st));
  check(`scale ${id}: keys keep rising up to 24`, Array.from({ length: 23 }, (_, k) => midiFor(id, k + 1, 3) > midiFor(id, k, 3)).every(Boolean));
}
let allShow = true;
for (let m = 24; m <= 108; m++) if (!canShow(displayNote(m)) || displayNote(m).length !== 3) allShow = false;
check('every note fits the 3-digit display', allShow);
check('fryer labels for all 24 keys', FRYER.length === MAX_KEYS && new Set(FRYER).size === MAX_KEYS && FRYER.every((f) => f.length <= 7));
check('keyboard: number row, Q row and A row', KEY_OF['1'] === 0 && KEY_OF['8'] === 7 && KEY_OF['='] === 11 && KEY_OF.q === 12 && KEY_OF.t === 15 && KEY_OF['\\'] === 23 && KEY_OF.a === 0 && KEY_OF.k === 7 && KEY_OF["'"] === 10 && !('r' in KEY_OF) && !('z' in KEY_OF) && !('x' in KEY_OF));
check('keyboard reaches every key', new Set(Object.values(KEY_OF)).size === 24 && KEYBOARD.length === 24);
check('key names follow scale and octave', keyNames('major', 4).join() === 'C4,D4,E4,F4,G4,A4,B4,C5');
check('key names for 12 keys', keyNames('major', 5, 12).slice(8).join() === 'D6,E6,F6,G6');
check('octaves 2-6', OCTAVES.join() === '2,3,4,5,6');
check('buttons 4 to 24, 8 to start', MIN_KEYS === 4 && MAX_KEYS === 24 && DEFAULT_KEYS === 8 && clampKeys(99) === 24 && clampKeys(1) === 4 && clampKeys('x') === 8 && clampKeys(12.4) === 12);
let range = true, someRange = true;
for (const sc of Object.keys(SCALES)) for (let n = MIN_KEYS; n <= MAX_KEYS; n++) {
  const r = octaveRange(sc, n);
  if (!r.length) someRange = false;
  for (const o of r) for (let k = 0; k < n; k++) { const m = midiFor(sc, k, o); if (m < LOWEST || m > HIGHEST) range = false; }
}
check('every scale and button count has octaves to choose', someRange);
check('every key stays between C2 and C8', range);
check('octave range: 8 keys in Major start on octave 2-6', octaveRange('major', 8).join() === '2,3,4,5,6');
check('octave range: 24 keys in Major start on octave 2-4', octaveRange('major', 24).join() === '2,3,4');
check('fit octave keeps a good one, moves a bad one', fitOctave('major', 8, 5) === 5 && fitOctave('major', 24, 6) === 4);
check('grid: 8 keys in 4 columns', keyColumns(8, 340) === 4 && keyColumns(4, 340) === 4 && keyColumns(6, 340) === 3 && keyColumns(12, 340) === 4);
check('grid: 24 keys, 6 columns on a phone, 8 on a computer', keyColumns(24, 340) === 6 && keyColumns(24, 620) === 8 && keyColumns(16, 340) === 6);
check('grid: keys never narrower than 56px', [4, 9, 13, 17, 20, 24].every((n) => [300, 340, 400, 620].every((w) => w / keyColumns(n, w) >= 50)));

// ---------------------------------------------------------------- songs
check('10 songs', SONGS.length === 10);
check('song ids unique', new Set(SONGS.map((s) => s.id)).size === SONGS.length);
for (const s of SONGS) {
  const e = throws(() => parseSong(s.s));
  check(`${s.id} parses`, !e, e && e.message);
  if (e) continue;
  const n = parseSong(s.s);
  check(`${s.id} uses only the 8 keys`, n.every((x) => x.k >= -1 && x.k <= 7));
  check(`${s.id} has a tempo`, s.bpm >= 60 && s.bpm <= 200);
  check(`${s.id} has a name and credit`, s.name.length > 2 && s.by.length > 2);
  check(`${s.id} has at least 12 notes`, keysOf(n).length >= 12);
  const tl = timeline(n, s.bpm, 1);
  check(`${s.id} timeline length`, Math.abs(tl.end - beatsOf(n) * 60 / s.bpm) < 1e-9);
  check(`${s.id} timeline is in order`, tl.events.every((x, i) => i === 0 || x.t > tl.events[i - 1].t));
  check(`${s.id} plays faster at 150%`, Math.abs(timeline(n, s.bpm, 1.5).end * 1.5 - tl.end) < 1e-9);
}
// Bar counts checked by hand against the sheet music.
const BEATS = { twinkle: 48, mary: 32, buns: 16, ode: 32, london: 32, lune: 32, jingle: 64, row: 24, lullaby: 25 };
for (const [id, b] of Object.entries(BEATS)) check(`${id} is ${b} beats`, beatsOf(parseSong(songById(id).s)) === b, String(beatsOf(parseSong(songById(id).s))));
check('Twinkle has 42 notes', keysOf(parseSong(songById('twinkle').s)).length === 42);
check('bad notes are refused', !!throws(() => parseSong('c d x')) && !!throws(() => parseSong('c0')) && !!throws(() => parseSong('c99')));
check('rests are kept in time but not as notes', (() => { const t = timeline(parseSong('c r c'), 60); return t.events.length === 2 && t.events[1].t === 2 && t.end === 3; })());

// ---------------------------------------------------------------- display
check('8.8.8. lights all 24', litSegments('8.8.8.').size === 24);
check('cells pads to 3', cells('C').length === 3 && cells('').every((c) => c.ch === ' '));
check('extra characters are dropped', cells('12345').map((c) => c.ch).join('') === '123');
check('unknown characters show blank', cells('X1').map((c) => c.ch).join('') === ' 1 ');
check('C5 segments', [...litSegments('C5 ')].sort().join() === ['0a', '0d', '0e', '0f', '1a', '1c', '1d', '1f', '1g'].sort().join());
for (const [k, w] of Object.entries(WORDS)) check(`word ${k} can be shown`, canShow(w));
for (let n = 0; n <= 999; n += 37) check(`number ${n} can be shown`, canShow(String(n)));
check('display svg has 24 segments', (displaySVG().match(/class="sg"/g) || []).length === 24);
check('font segment letters are valid', Object.values(FONT).every((s) => /^[a-g]*$/.test(s)));

// ---------------------------------------------------------------- tunes
const ev = cleanEvents([{ k: 1, m: 74, t: 500 }, { k: 0, m: 72, t: 200 }, { k: 29, m: 72, t: 0 }, { k: 2, m: 300, t: 0 }, null, { k: 3, m: 77, t: -1 }, { k: 2.5, m: 76, t: 10 }]);
check('bad events dropped, sorted, start at 0', ev.length === 2 && ev[0].t === 0 && ev[1].t === 300 && ev[0].k === 0);
check('names are cleaned', cleanName('  hi\n\tthere  ') === 'hi there' && cleanName('') === 'My tune' && cleanName('x'.repeat(99)).length === 40);
check('empty tune refused', cleanTune({ name: 'x', events: [] }) === null && cleanTune(null) === null);
const tune = cleanTune({ id: 'a1', name: 'Mamá’s tune ♪', made: 1, events: [{ k: 0, m: 72, t: 0 }, { k: 4, m: 79, t: 250 }, { k: 7, m: 84, t: 900 }] });
const back = decodeTune(encodeTune(tune));
check('share code round trip', back.name === tune.name && JSON.stringify(back.events) === JSON.stringify(tune.events));
check('share code is URL safe', /^AFMB1-[A-Za-z0-9_-]+$/.test(encodeTune(tune)));
check('share code survives line breaks', decodeTune(encodeTune(tune).replace(/(.{10})/g, '$1\r\n')).events.length === 3);
check('share code inside a message', decodeTune('Try this: ' + encodeTune(tune) + ' bye!').events.length === 3);
check('not a code', /start with AFMB1/.test((throws(() => decodeTune('hello')) || {}).message || ''));
check('damaged code', /damaged/.test((throws(() => decodeTune('AFMB1-@@@')) || {}).message || ''));
check('code with no notes', /no notes/.test((throws(() => decodeTune('AFMB1-' + Buffer.from(JSON.stringify({ n: 'x', e: [] })).toString('base64url'))) || {}).message || ''));
const big = cleanTune({ name: 'big', events: Array.from({ length: 6000 }, (_, i) => ({ k: i % 8, m: 72 + (i % 8), t: i * 100, v: i % 5, d: 200 })) });
check('recordings cap at 5000 notes', big.events.length === MAX_EVENTS && MAX_EVENTS === 5000);
const bigBack = decodeTune(encodeTune(big));
check('long code round trip', bigBack.events.length === MAX_EVENTS && bigBack.events[4999].t === 499900 && bigBack.events[7].v === 2 && bigBack.events[7].d === 200);
check('long code is a sensible size', encodeTune(big).length < 150000, String(encodeTune(big).length));
const vd = cleanEvents([{ k: 0, m: 72, t: 0, v: 3, d: 450 }, { k: 1, m: 74, t: 10, v: 9, d: 20 }, { k: 2, m: 76, t: 20 }]);
check('each note keeps its sound and length', vd[0].v === 3 && vd[0].d === 450 && !('v' in vd[1]) && !('d' in vd[1]) && !('v' in vd[2]));
const oldCode = 'AFMB1-' + Buffer.from(JSON.stringify({ n: 'Old', e: [[0, 72, 0], [4, 79, 250]] })).toString('base64url');
check('codes from version 1.0 still open', decodeTune(oldCode).events.length === 2 && decodeTune(oldCode).events[1].v === undefined);
const mixed = cleanTune({ name: 'm', events: [{ k: 0, m: 72, t: 0, v: 1, d: 300 }, { k: 1, m: 74, t: 100 }] });
check('mixed code round trip', JSON.stringify(decodeTune(encodeTune(mixed)).events) === JSON.stringify(mixed.events));
check('timeline uses each note’s own length and sound',tuneTimeline(mixed).events[0].d === 0.3 && tuneTimeline(mixed).events[0].v === 1);
const tl2 = tuneTimeline(tune);
check('tune timeline in seconds', tl2.events[1].t === 0.25 && tl2.events[0].d === 0.25 && tl2.events[1].d === 0.65 && tl2.events[2].d === 0.5);
check('tune length', lengthMs(tune) === 900);

// ---------------------------------------------------------------- lesson
const L = createLesson([0, 1, 2]);
check('lesson starts on first key', nextKey(L) === 0);
check('wrong key is a miss', press(L, 5) === 'miss' && L.misses === 1 && nextKey(L) === 0);
check('right keys move on', press(L, 0) === 'ok' && press(L, 1) === 'ok' && press(L, 2) === 'done' && L.done);
check('finished lesson ignores keys', press(L, 0) === 'idle' && nextKey(L) === -1);
check('stars', starsFor(0, 42) === 3 && starsFor(2, 42) === 3 && starsFor(3, 42) === 2 && starsFor(7, 42) === 2 && starsFor(8, 42) === 1 && starsFor(0, 0) === 0);
check('empty lesson is done', createLesson([]).done);

// ---------------------------------------------------------------- save
check('defaults', cleanState(null).voice === 'box' && cleanState(undefined).octave === 5);
const junk = cleanState({ voice: 'kazoo', scale: 'x', octave: 9, speed: 999, volume: -3, labels: 1, vibrate: 'yes', tab: 'nope', learnSong: 'zzz', stars: { twinkle: 3, ode: 7, fake: 2 }, tunes: [{ name: 'ok', events: [{ k: 0, m: 72, t: 0 }] }, { name: 'bad', events: [] }, 5] });
const d = defaults();
check('junk settings replaced', junk.voice === d.voice && junk.scale === d.scale && junk.octave === d.octave && junk.speed === d.speed && junk.volume === d.volume && junk.labels === d.labels && junk.vibrate === d.vibrate && junk.tab === d.tab && junk.learnSong === d.learnSong);
check('only real stars kept', JSON.stringify(junk.stars) === '{"twinkle":3}');
check('only good tunes kept', junk.tunes.length === 1 && junk.tunes[0].name === 'ok');
check('good settings kept', (() => { const s = cleanState({ voice: 'bell', scale: 'blues', octave: 4, speed: 75, volume: 0, labels: 'keys', vibrate: false, loop: true }); return s.voice === 'bell' && s.scale === 'blues' && s.octave === 4 && s.speed === 75 && s.volume === 0 && s.labels === 'keys' && !s.vibrate && s.loop; })());
check('all voices listed', VOICES.join() === 'box,buzz,beep,bell,chip');
const dup = cleanState({ tunes: [{ id: 'x', events: [{ k: 0, m: 72, t: 0 }] }, { id: 'x', events: [{ k: 1, m: 74, t: 0 }] }] });
check('duplicate tune ids fixed', dup.tunes[0].id !== dup.tunes[1].id);
const mem = { data: {}, getItem(k) { return this.data[k] ?? null; }, setItem(k, v) { this.data[k] = v; } };
const st = defaults(); st.voice = 'chip';
check('store + load', store(mem, st) && load(mem).voice === 'chip' && STORE_KEY in mem.data);
const broken = { getItem() { throw new Error('no'); }, setItem() { throw new Error('full'); } };
check('broken storage is survived', load(broken).voice === 'box' && store(broken, st) === false);
check('corrupt storage is survived', load({ getItem: () => '{oops' }).voice === 'box');

// ---------------------------------------------------------------- account sync (artifact)
function fakeFolder(store = new Map(), failWith = null) {
  const writes = [];
  let fails = failWith ? 1 : 0;
  return {
    store, writes,
    async get() { return { docs: [...store].map(([id, body]) => ({ id, exists: true, data: () => body })) }; },
    doc(id) {
      return {
        async set(b) { if (fails) { fails--; throw { code: failWith }; } writes.push('set ' + id); store.set(id, JSON.parse(JSON.stringify(b))); },
        async delete() { writes.push('del ' + id); store.delete(id); }
      };
    }
  };
}
const tA = cleanTune({ id: 'ta', name: 'Phone A tune', made: 2000, events: [{ k: 0, m: 72, t: 0 }, { k: 4, m: 79, t: 300 }] });
const tB = cleanTune({ id: 'tb', name: 'Older tune', made: 1000, events: [{ k: 2, m: 76, t: 0 }] });
const folder = fakeFolder();
// phone A: has a tune, 3 stars on buns, bell sound
const phoneA = cleanState({ voice: 'bell', stars: { buns: 3 }, tunes: [tA, tB], tab: 'tunes', count: 2 });
const cA = new Cloud(folder, () => {});
await cA.fetch();
let sA = cA.adopt(phoneA);
check('first sync keeps the phone’s tunes', sA.tunes.length === 2 && sA.voice === 'bell');
cA.push(sA);
await cA.flush();
check('first sync uploads settings and each tune', folder.store.has('settings') && folder.store.has('tune-ta') && folder.store.has('tune-tb') && folder.writes.length === 3);
cA.push(sA);
await cA.flush();
check('nothing changed, nothing written', folder.writes.length === 3);
check('tune docs round trip', JSON.stringify(tuneFromDoc('ta', tuneDoc(tA))) === JSON.stringify(tA));
// phone B: fresh, opens the same account
const cB = new Cloud(folder, () => {});
await cB.fetch();
const sB = cB.adopt(cleanState({ tab: 'learn', stars: { ode: 2 } }));
check('another phone gets the tunes', sB.tunes.map((t) => t.id).join() === 'ta,tb');
check('another phone gets the settings', sB.voice === 'bell' && sB.count === 2);
check('stars combine (best of both)', sB.stars.buns === 3 && sB.stars.ode === 2);
check('each phone keeps its own open tab', sB.tab === 'learn');
// phone A deletes a tune; phone B still has an old copy on the device
sA = { ...sA, tunes: sA.tunes.filter((t) => t.id !== 'tb') };
cA.push(sA);
await cA.flush();
check('delete removes the document', !folder.store.has('tune-tb') && folder.store.get('settings').deleted.includes('tb'));
const cB2 = new Cloud(folder, () => {});
await cB2.fetch();
check('a tune deleted on one phone stays deleted on another', cB2.adopt(sB).tunes.map((t) => t.id).join() === 'ta');
// undo the delete on phone A
sA = { ...sA, tunes: [...sA.tunes, tB] };
cA.push(sA);
await cA.flush();
check('undo brings it back everywhere', folder.store.has('tune-tb') && !folder.store.get('settings').deleted.includes('tb'));
check('merge with an empty account changes nothing', JSON.stringify(merge(phoneA, new Map()).state) === JSON.stringify(cleanState(phoneA)));
check('junk in the account is ignored', merge(phoneA, new Map([['tune-x', { e: 'nope' }], ['settings', { voice: 'kazoo', stars: { buns: 'x' } }]])).state.voice === 'bell');
// errors
let errs = 0;
const flaky = new Cloud(fakeFolder(new Map(), 'unavailable'), () => errs++);
await flaky.fetch();
flaky.push(cleanState({ tunes: [tA] }));
await flaky.flush();
check('a brief outage is retried', errs === 0 && !flaky.dead);
const viewer = new Cloud(fakeFolder(new Map(), 'invalid_argument'), () => errs++);
await viewer.fetch();
viewer.push(cleanState({ tunes: [tA] }));
await viewer.flush();
check('no write access: stop and say so', errs === 1 && viewer.dead);
check('no Claude runtime: no account', (await connectCloud(() => {})) === null);

// ---------------------------------------------------------------- files: WAV, MP3, ZIP, board frames
{
  const tmp = mkdtempSync(join(tmpdir(), 'afmb-'));
  const sr = 48000;
  const sine = (f, sec) => Float32Array.from({ length: sr * sec }, (_, i) => 0.5 * Math.sin(2 * Math.PI * f * i / sr));
  const L = sine(523.25, 1.5), R = sine(659.25, 1.5);
  const wav = wavBytes([L, R], sr);
  const dv = new DataView(wav.buffer);
  check('WAV header', String.fromCharCode(...wav.slice(0, 4)) === 'RIFF' && String.fromCharCode(...wav.slice(8, 12)) === 'WAVE' && dv.getUint16(22, true) === 2 && dv.getUint32(24, true) === sr && dv.getUint16(34, true) === 16);
  check('WAV size', wav.length === 44 + L.length * 4 && dv.getUint32(40, true) === L.length * 4);
  check('WAV samples', dv.getInt16(44 + 4 * 24, true) === Math.round(L[24] * 0x7fff) || Math.abs(dv.getInt16(44 + 4 * 24, true) - L[24] * 0x7fff) < 1);
  const mp3 = await mp3Bytes([L, R], sr, 160);
  check('MP3 starts with a frame header', mp3[0] === 0xff && (mp3[1] & 0xe0) === 0xe0, mp3.slice(0, 4).join(','));
  writeFileSync(join(tmp, 'a.wav'), wav);
  writeFileSync(join(tmp, 'a.mp3'), mp3);
  const probe = (f) => { const r = spawnSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration:stream=codec_name,sample_rate,channels', '-of', 'json', f], { encoding: 'utf8' }); return r.status === 0 ? JSON.parse(r.stdout) : null; };
  const pw = probe(join(tmp, 'a.wav')), pm = probe(join(tmp, 'a.mp3'));
  if (pw) {
    check('ffprobe reads the WAV', pw.streams[0].codec_name === 'pcm_s16le' && Math.abs(+pw.format.duration - 1.5) < 0.01);
    check('ffprobe reads the MP3', pm && pm.streams[0].codec_name === 'mp3' && +pm.streams[0].sample_rate === sr && pm.streams[0].channels === 2 && Math.abs(+pm.format.duration - 1.5) < 0.1, JSON.stringify(pm));
  }
  check('CRC-32', crc32(new TextEncoder().encode('123456789')) === 0xcbf43926);
  const zip = zipBytes([{ name: 'Récord one.mp3', bytes: mp3 }, { name: 'two.wav', bytes: wav }]);
  writeFileSync(join(tmp, 'a.zip'), zip);
  const z = spawnSync('python3', ['-c', 'import zipfile,sys,json; z=zipfile.ZipFile(sys.argv[1]); print(json.dumps([z.testzip(), z.namelist(), [i.file_size for i in z.infolist()]]))', join(tmp, 'a.zip')], { encoding: 'utf8' });
  const zr = z.status === 0 ? JSON.parse(z.stdout) : null;
  check('ZIP opens and is intact', zr && zr[0] === null && zr[1].join('|') === 'Récord one.mp3|two.wav' && zr[2][0] === mp3.length && zr[2][1] === wav.length, z.stderr);
  const rec = cleanTune({ name: 'r', events: [{ k: 2, m: 76, t: 0, d: 200 }, { k: 5, m: 81, t: 1000, d: 200 }] });
  check('board: 8.8.8. before the first note', boardAt(rec, 0.1).text === '8.8.8.' && boardAt(rec, 0.1).lit.size === 0);
  check('board: a note lights its key and shows its name', boardAt(rec, LEAD + 0.05).lit.has(2) && boardAt(rec, LEAD + 0.05).text === 'E5 ');
  check('board: the key goes out, the note stays on the display a while', !boardAt(rec, LEAD + 0.5).lit.has(2) && boardAt(rec, LEAD + 0.5).text === 'E5 ');
  check('board: next note', boardAt(rec, LEAD + 1.05).lit.has(5) && boardAt(rec, LEAD + 1.05).text === 'A5 ');
  check('board: --- when quiet', boardAt(rec, LEAD + 3).text === '---');
  check('file length = lead + notes + ring-out', Math.abs(durationOf(rec) - (LEAD + 1 + TAIL)) < 1e-9);
  check('MP4 formats are listed', Object.keys(FORMATS).join() === 'mp4v,mp4a,mp3,wav');
  check('button count is saved and the octave fitted', cleanState({ keys: 16, octave: 6 }).keys === 16 && cleanState({ keys: 16, octave: 6 }).octave === 5 && cleanState({ keys: 30 }).keys === 8 && cleanState({ keys: '12' }).keys === 12);
  check('recordings keep keys up to 24', cleanEvents([{ k: 23, m: 90, t: 0 }, { k: 24, m: 90, t: 5 }]).length === 1);
  check('saved format setting', cleanState({ format: 'wav' }).format === 'wav' && cleanState({ format: 'exe' }).format === 'mp3');
  check('segment shapes for video', segmentPolygons().length === 24 && segmentPolygons().filter((s) => s.seg === 'p').length === 3);
  check('video: 8-key board as before', keyLayout(8).at[0].x === 120 && keyLayout(8).at[0].y === 372 && keyLayout(8).r === 62);
  for (const n of [9, 12, 16, 24]) {
    const L = keyLayout(n);
    const cw = L.at.length > 1 ? Math.min(...L.at.slice(1).map((p, i) => (p.y === L.at[i].y ? p.x - L.at[i].x : 999))) : 999;
    check(`video: ${n} keys fit under the display and inside the board`, L.at.length === n && L.at.every((p) => p.y - L.r > 280 && p.y + L.r + L.gap < 702 && p.x - L.r > 36 && p.x + L.r < 684) && 2 * L.r < cw && L.font >= 13, JSON.stringify({ r: L.r, first: L.at[0], last: L.at.at(-1) }));
  }
  check('video shows the keys a recording used', keysShown(rec) === 8 && keysShown(cleanTune({ name: 'x', events: [{ k: 19, m: 90, t: 0 }] })) === 20);
}

// ---------------------------------------------------------------- sound recipes
{
  let ok = true, worst = 0;
  for (const rate of [44100, 48000]) for (let m = 36; m <= 108; m++) for (const v of ['box', 'bell']) {
    for (const p of partials(v, hz(m), rate)) { if (p.r !== 1 && p.f > Math.min(PARTIAL_TOP, rate * 0.45)) ok = false; if (p.r !== 1) worst = Math.max(worst, p.f); }
  }
  check('no overtone above 12 kHz on any key (no fizz, no fold-back)', ok && worst <= PARTIAL_TOP, String(worst));
  check('the fundamental always plays, even at C8', partials('bell', hz(108), 44100).some((p) => p.r === 1));
  check('high notes keep fewer overtones than low ones', partials('bell', hz(108), 48000).length < partials('bell', hz(60), 48000).length);
  check('every sound has a loudness trim', ['box', 'buzz', 'beep', 'bell', 'chip'].every((v) => SOUNDS[v].trim > 0) && MAX_NOTES === 16);
}

// ---------------------------------------------------------------- offline list
const sw = readFileSync(join(root, 'sw.js'), 'utf8');
const listed = JSON.parse(/const PRECACHE = (\[[\s\S]*?\]);/.exec(sw)[1]);
const files = [];
(function walk(dir) {
  for (const n of readdirSync(dir)) {
    const p = join(dir, n);
    const rel = relative(root, p).split('\\').join('/');
    if (statSync(p).isDirectory()) { if (!/^(tests|scripts|docs|dist|mobile|node_modules)$/.test(rel)) walk(p); }
    else if (/\.(html|css|js|svg|png|woff2|webmanifest)$/.test(n) && n !== 'sw.js') files.push(rel);
  }
})(root);
check('offline list has every app file', files.every((f) => listed.includes(f)), files.filter((f) => !listed.includes(f)).join(', '));
check('offline list files all exist', listed.every((f) => f === './' || existsSync(join(root, f))), listed.filter((f) => f !== './' && !existsSync(join(root, f))).join(', '));

console.log(`${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
