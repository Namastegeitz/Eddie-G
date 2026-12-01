// Air Fryer Music Box: wires the board, the tabs and the sound together.
import { SCALES, FRYER, KEYBOARD, KEY_OF, midiFor, displayNote, keyNames, keyColumns, octaveRange, fitOctave, clampKeys } from './music.js';
import { SONGS, parseSong, timeline, keysOf, songById } from './songs.js';
import { displaySVG, litSegments, WORDS } from './segments.js';
import { cleanTune, cleanName, encodeTune, decodeTune, tuneTimeline, lengthMs, MAX_TUNES, MAX_EVENTS, MAX_MS } from './tunes.js';
import { createLesson, press, nextKey, starsFor } from './lesson.js';
import { load, store, cleanState, VOICES } from './save.js';
import { AudioEngine } from './audio.js';
import { Player } from './player.js';
import { setupPlatform, setupInstall, registerServiceWorker, isIOS, isStandalone, saveFile, canShareFile, shareFile, inClaude, claudeDownloads } from './native.js';
import { FORMATS, makeFile, availableFormats, mp4Support, zipBytes } from './encode.js';
import { connectCloud, withTimeout } from './cloud.js';

const VERSION = '1.3.1';
const $ = (id) => document.getElementById(id);
const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const plural = (n, one, many) => `${n} ${n === 1 ? one : many}`;
const mmss = (sec) => { const t = Math.round(sec); return `${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}`; };
const day = (ms) => (ms > 0 ? new Date(ms).toLocaleDateString(undefined, { month: 'short', day: 'numeric' }) : '');
const storage = (() => { try { const s = window.localStorage; s.getItem('x'); return s; } catch { return null; } })();
const memory = { d: null, getItem() { return this.d; }, setItem(k, v) { this.d = v; } };
const parsed = Object.fromEntries(SONGS.map((s) => [s.id, parseSong(s.s)]));

let S = null;            // everything that is saved (see save.js)
let lesson = null;       // Learn mode in progress
let lessonSong = null;
let rec = null;          // recording in progress: { t0, ev }
const audio = new AudioEngine();
const platform = setupPlatform();

// ------------------------------------------------------------------ saving
// On this device always; also to the viewer's Claude account when the page runs
// as a Claude artifact (js/cloud.js), so tunes follow them to any phone.
let saveT = 0;
let cloud = null;
const saveNow = () => { clearTimeout(saveT); store(storage || memory, S); if (cloud) cloud.push(S); };
const save = () => { clearTimeout(saveT); saveT = setTimeout(saveNow, 250); };
window.addEventListener('pagehide', () => { if (S) saveNow(); });

const CLOUD_ON = 'Your tunes, stars and settings are saved to your Claude account, so they’re there on any phone or computer where you open this music box.';
const CLOUD_OFF = 'Your tunes, stars and settings are saved on this device.';
function cloudError(e) {
  if (e && e.code === 'quota_exceeded') toast('There’s no room for more tunes in your account. Delete a few old ones.');
  if (cloud && cloud.dead) cloud = null;
  $('cloudmsg').textContent = cloud ? 'Couldn’t reach your Claude account just now. Tunes are kept on this device and will be saved there next time.' : CLOUD_OFF;
}
async function startCloud() {
  const c = await connectCloud(cloudError);
  if (!c) return;
  try { await withTimeout(c.fetch(), 10000); } catch (e) { $('cloudmsg').textContent = 'Couldn’t reach your Claude account. Tunes are saved on this device for now.'; return; }
  S = c.adopt(S);
  cloud = c;
  applyState();
  saveNow();
  $('cloudmsg').textContent = CLOUD_ON;
}

// ------------------------------------------------------------------ display
$('lcd').innerHTML = displaySVG();
const segs = [...$('lcd').querySelectorAll('.sg')].map((el) => [el.dataset.id, el]);
let idleT = 0;
function show(str) {
  const on = litSegments(str);
  for (const [id, el] of segs) el.classList.toggle('on', on.has(id));
}
function idleText() {
  if (lesson && !lesson.done && !player.playing) return displayNote(midiOf(nextKey(lesson)));
  return WORDS.idle;
}
function flash(str, ms = 1400) {
  show(str);
  clearTimeout(idleT);
  idleT = setTimeout(() => show(idleText()), ms);
}

// ------------------------------------------------------------------ keys
// The board has S.keys keys (4-24, the Buttons slider). They are rebuilt when
// the count changes and laid out in a grid that keeps every key easy to tap.
const spring = Array.from({ length: 6 }, (_, i) => `<ellipse cx="50" cy="${38 + i * 6.2}" rx="${25 - i * 0.4}" ry="8.5" fill="none" stroke="url(#g-steel)" stroke-width="2.6"/>`).join('');
const keyHTML = (i) => `<button class="k" data-k="${i}"><svg viewBox="0 0 100 100" aria-hidden="true">
  <circle cx="50" cy="50" r="47" fill="url(#g-hole)"/><circle cx="50" cy="56" r="33" fill="url(#g-pad)"/>
  <circle class="glow" cx="50" cy="54" r="40" fill="url(#g-glow)"/><g class="spring">${spring}</g><circle class="ring" cx="50" cy="50" r="46"/></svg>
  <span class="fn"></span><span class="nt"></span></button>`;
let keyEls = [];
const offT = [];
const midiOf = (k) => midiFor(S.scale, k, S.octave);

function renderKeys() {
  if (keyEls.length !== S.keys) {
    $('keys').innerHTML = Array.from({ length: S.keys }, (_, i) => keyHTML(i)).join('');
    keyEls = [...$('keys').querySelectorAll('.k')];
    if (lesson && !lesson.done) updateLesson();
  }
  layoutKeys();
  labelKeys();
}
function layoutKeys() {
  const wide = innerHeight < 560 && innerWidth > innerHeight && S.keys > 8;
  const cols = keyColumns(S.keys, $('keys').clientWidth || 340, wide);
  $('keys').style.setProperty('--cols', cols);
  $('keys').style.setProperty('--rows', Math.ceil(S.keys / cols));
  $('keys').dataset.size = S.keys > 16 ? 'xs' : S.keys > 8 ? 's' : '';
}
const keysRO = new ResizeObserver(() => { if (S) layoutKeys(); });
keysRO.observe($('keys'));

function labelKeys() {
  const names = keyNames(S.scale, S.octave, S.keys);
  keyEls.forEach((el, i) => {
    const [a, b] = S.labels === 'notes' ? [names[i], KEYBOARD[i]] : S.labels === 'keys' ? [KEYBOARD[i], names[i]] : [FRYER[i], names[i]];
    el.querySelector('.fn').textContent = a;
    el.querySelector('.nt').textContent = b;
    el.setAttribute('aria-label', `${FRYER[i]} key, ${names[i]}`);
  });
  const range = octaveRange(S.scale, S.keys);
  $('octdown').disabled = S.octave <= range[0];
  $('octup').disabled = S.octave >= range[range.length - 1];
  $('keycount').value = S.keys;
  $('keycountout').textContent = String(S.keys);
}

// Buttons slider: how many keys are on the board.
function setKeys(n, quiet = false) {
  n = clampKeys(n);
  if (n === S.keys) return;
  S.keys = n;
  S.octave = fitOctave(S.scale, S.keys, S.octave);
  if (lesson && !lesson.done && Math.max(...lesson.keys) >= n) { endLesson(); toast('Lesson ended: that song needs more buttons.'); }
  renderKeys();
  if (!quiet) flash(String(n).padStart(3, ' '), 900);
  save();
}
$('keycount').addEventListener('input', (e) => setKeys(+e.target.value));

function light(k, dur = 0.2) {
  const el = keyEls[k];
  if (!el) return;
  el.classList.remove('on');
  void el.offsetWidth; // restart the press even when the same key repeats
  el.classList.add('on');
  clearTimeout(offT[k]);
  offT[k] = setTimeout(() => el.classList.remove('on'), Math.max(130, dur * 800));
}

function markBad(k) {
  const el = keyEls[k];
  if (!el) return;
  el.classList.add('bad');
  setTimeout(() => el.classList.remove('bad'), 450);
}

// A key pressed by you (finger, mouse or keyboard).
function tap(k) {
  if (!(k >= 0 && k < S.keys)) return;
  audio.unlock();
  let result = null;
  if (lesson && !lesson.done && !player.playing) {
    result = press(lesson, k);
    if (result === 'miss') {
      audio.errorBeep();
      markBad(k);
      if (S.vibrate) platform.vibrate('error');
      flash(WORDS.err, 600);
      updateLesson();
      return;
    }
  }
  const m = midiOf(k);
  audio.note(S.voice, m, audio.now + 0.005, 0.2);
  light(k);
  flash(displayNote(m), result ? 500 : 1400);
  if (S.vibrate) platform.vibrate();
  if (rec) { if (!rec.a0) rec.a0 = audio.now; recNote(k, m, audio.now + 0.005, 0.2, S.voice); }
  if (result) updateLesson();
}

// Touch: each finger plays its own key; sliding across keys plays each one.
const fingers = new Map();
$('keys').addEventListener('pointerdown', (e) => {
  const el = e.target.closest('.k');
  if (!el) return;
  e.preventDefault();
  if (el.hasPointerCapture?.(e.pointerId)) el.releasePointerCapture(e.pointerId);
  fingers.set(e.pointerId, el);
  tap(+el.dataset.k);
});
$('keys').addEventListener('pointerover', (e) => {
  if (!fingers.has(e.pointerId)) return;
  const el = e.target.closest('.k');
  if (!el || fingers.get(e.pointerId) === el) return;
  fingers.set(e.pointerId, el);
  tap(+el.dataset.k);
});
for (const t of ['pointerup', 'pointercancel']) window.addEventListener(t, (e) => fingers.delete(e.pointerId));
$('keys').addEventListener('click', (e) => { const el = e.target.closest('.k'); if (el && e.detail === 0) tap(+el.dataset.k); });
$('keys').addEventListener('contextmenu', (e) => e.preventDefault());
// Some phones (older iPhones) only allow sound to start when a tap ends, not
// when it begins: wake the sound up on those too, and again after the phone
// suspends it (another app took the audio, the screen locked).
for (const t of ['touchend', 'click', 'keydown']) document.addEventListener(t, () => { if (!audio.ready || audio.ctx.state !== 'running') audio.unlock(); }, { capture: true, passive: true });

// ------------------------------------------------------------------ playback
const player = new Player(audio, {
  sound: (ev, when) => {
    const voice = (ev.v != null && VOICES[ev.v]) || S.voice;
    const m = ev.m ?? midiOf(ev.k);
    audio.note(voice, m, when, ev.d);
    recNote(ev.k, m, when, ev.d, voice);
  },
  light: (ev) => { light(ev.k, ev.d); flash(displayNote(ev.m ?? midiOf(ev.k)), Math.max(400, ev.d * 1000 + 250)); },
  ended: () => { syncPlaying(); show(idleText()); }
});

// If the phone left the sound stuck and it had to start afresh, a song that was
// playing is on the old clock: stop it (tap it again to restart).
audio.onreset = () => player.stop();

const songTimeline = (id) => timeline(parsed[id], songById(id).bpm, S.speed / 100);

function play(id, build) {
  if (player.id === id) { player.stop(); return; }
  if (player.play(id, build, S.loop)) syncPlaying();
}

function syncPlaying() {
  const id = player.id;
  for (const b of document.querySelectorAll('[data-song]')) b.setAttribute('aria-pressed', String(id === 'song:' + b.dataset.song));
  for (const li of document.querySelectorAll('.tune[data-id]')) {
    const b = li.querySelector('[data-act=play]');
    const on = id === 'tune:' + li.dataset.id;
    b.setAttribute('aria-pressed', String(on));
    b.textContent = on ? 'Stop' : 'Play';
  }
  const demo = id === 'demo:' + $('learnsong').value;
  $('learndemo').setAttribute('aria-pressed', String(demo));
  $('learndemo').textContent = demo ? 'Stop' : 'Hear it first';
  $('board').classList.toggle('busy', !!id);
  if (id) requestAnimationFrame(progress);
}

function progress() {
  if (!player.playing) return;
  const id = player.id;
  if (id.startsWith('song:')) document.querySelector(`[data-song="${id.slice(5)}"]`)?.style.setProperty('--p', player.progress().toFixed(3));
  requestAnimationFrame(progress);
}

document.addEventListener('visibilitychange', () => { if (document.hidden) player.stop(); });

// ------------------------------------------------------------------ songs
function renderSongs() {
  $('songs').innerHTML = SONGS.map((s) => {
    const st = S.stars[s.id] ? ` · ${'★'.repeat(S.stars[s.id])}` : '';
    return `<li><button class="b song" data-song="${s.id}" aria-pressed="false"><span>${esc(s.name)}</span><small>${esc(s.by)}${st}</small><span class="len">${mmss(songTimeline(s.id).end)}</span><i class="pg"></i></button></li>`;
  }).join('');
  syncPlaying();
}
$('songs').addEventListener('click', (e) => {
  const b = e.target.closest('[data-song]');
  if (b) play('song:' + b.dataset.song, () => songTimeline(b.dataset.song));
});
$('speed').addEventListener('input', (e) => {
  S.speed = +e.target.value;
  $('speedout').textContent = S.speed + '%';
  flash(String(S.speed), 900);
  for (const b of document.querySelectorAll('[data-song]')) b.querySelector('.len').textContent = mmss(songTimeline(b.dataset.song).end);
  save();
});
$('loop').addEventListener('change', (e) => { S.loop = e.target.checked; player.setLoop(S.loop); if (S.loop) flash(WORDS.loop, 700); save(); });

// ------------------------------------------------------------------ learn
function renderLearn() {
  $('learnsong').innerHTML = SONGS.map((s) => `<option value="${s.id}">${esc(s.name)}</option>`).join('');
  $('learnsong').value = S.learnSong;
  renderStars();
}
function renderStars() {
  $('starlist').innerHTML = SONGS.map((s) => {
    const n = S.stars[s.id] || 0;
    return `<li><span>${esc(s.name)}</span><span class="st${n ? '' : ' none'}" aria-label="${n} of 3 stars">${'★'.repeat(n)}${'☆'.repeat(3 - n)}</span></li>`;
  }).join('');
}
function startLesson() {
  player.stop();
  lessonSong = $('learnsong').value;
  S.learnSong = lessonSong;
  const needed = Math.max(...keysOf(parsed[lessonSong])) + 1;
  if (S.keys < needed) { setKeys(needed, true); toast(`Buttons set to ${needed} for this song.`); }
  save();
  audio.unlock();
  lesson = createLesson(keysOf(parsed[lessonSong]));
  updateLesson();
  flash(WORDS.learn, 700);
}
function endLesson() {
  lesson = null;
  for (const el of keyEls) el.classList.remove('next');
  $('lessonbox').hidden = true;
  $('learnstop').hidden = true;
  $('learnstart').textContent = 'Start lesson';
  show(idleText());
}
function updateLesson() {
  for (const el of keyEls) el.classList.remove('next');
  if (!lesson) return;
  const total = lesson.keys.length;
  $('lessonbox').hidden = false;
  $('lessonbar').style.width = (lesson.pos / total * 100).toFixed(1) + '%';
  if (lesson.done) {
    const st = starsFor(lesson.misses, total);
    const prev = S.stars[lessonSong] || 0;
    if (st > prev) { S.stars[lessonSong] = st; save(); renderStars(); renderSongs(); }
    $('lessonmsg').textContent = `Done: ${total} notes, ${plural(lesson.misses, 'miss', 'misses')}. ${'★'.repeat(st)}${'☆'.repeat(3 - st)}${st > prev && prev ? ' New best!' : ''}`;
    $('learnstart').textContent = 'Play it again';
    $('learnstop').hidden = true;
    if (S.vibrate) platform.vibrate();
    setTimeout(() => { if (lesson && lesson.done) flash(WORDS.end, 1800); }, 350);
    return;
  }
  keyEls[nextKey(lesson)]?.classList.add('next');
  $('lessonmsg').textContent = `Note ${lesson.pos + 1} of ${total} · ${plural(lesson.misses, 'miss', 'misses')}`;
  $('learnstart').textContent = 'Start over';
  $('learnstop').hidden = false;
}
$('learnstart').addEventListener('click', startLesson);
$('learnstop').addEventListener('click', endLesson);
$('learnsong').addEventListener('change', (e) => {
  S.learnSong = e.target.value;
  save();
  if (player.id && player.id.startsWith('demo:')) player.stop();
  if (lesson) endLesson();
  syncPlaying();
});
$('learndemo').addEventListener('click', () => { const id = $('learnsong').value; play('demo:' + id, () => songTimeline(id)); });

// ------------------------------------------------------------------ recorder + saved files
// Rec records everything you hear: your taps and any song or recording
// playing, each note with the sound that played it. Recordings are listed in
// Saved files and become MP4 / MP3 / WAV files on demand (js/encode.js).
function recNote(k, m, when, dur, voice) {
  if (!rec || when < rec.a0) return;
  rec.ev.push({ k, m, t: (when - rec.a0) * 1000, v: VOICES.indexOf(voice), d: Math.round(dur * 1000) });
  if (rec.ev.length >= MAX_EVENTS || (when - rec.a0) * 1000 > MAX_MS) setTimeout(() => { if (rec) toggleRec(); }, 0);
}
function toggleRec() {
  audio.unlock();
  if (rec) {
    const ev = rec.ev;
    clearInterval(rec.iv);
    rec = null;
    syncRec();
    if (!ev.length) { toast('Nothing was recorded. Tap Rec, then play some keys or a song.'); show(idleText()); return; }
    if (S.tunes.length >= MAX_TUNES) { toast(`You already have ${MAX_TUNES} recordings. Delete one to save more.`); return; }
    S.count++;
    const tune = cleanTune({ id: 't' + Date.now().toString(36), name: `Recording ${S.count}`, made: Date.now(), events: ev });
    S.tunes.unshift(tune);
    save();
    renderTunes();
    show(idleText());
    toast(`Saved “${tune.name}” in Saved files.`, S.tab === 'tunes' ? null : 'Show', () => setTab('tunes'));
  } else {
    rec = { a0: audio.ready ? audio.now : 0, ev: [], started: performance.now() };
    rec.iv = setInterval(syncRec, 250);
    syncRec();
    flash(WORDS.rec, 900);
  }
}
function syncRec() {
  const on = !!rec;
  $('rec').setAttribute('aria-pressed', String(on));
  $('rec').lastChild.textContent = on ? `Stop ${mmss((performance.now() - rec.started) / 1000)}` : 'Rec';
  $('rec').setAttribute('aria-label', on ? 'Stop recording' : 'Record');
  $('recled').classList.toggle('on', on);
  $('recmsg').textContent = on
    ? 'Recording everything you hear, songs included. Tap Stop to save it here.'
    : `Tap Rec and play: everything you hear is recorded, songs included. Each recording is saved here; ${formats.length ? 'download it as ' + formatList() : 'download it as a file'}.`;
}
$('rec').addEventListener('click', toggleRec);

// ---- files
let formats = [];                 // what this browser can make (see availableFormats)
const files = new Map();          // made files, kept for this visit: key -> { blob, ext }
const VOICE_NAMES = { box: 'Music box', buzz: 'Buzzer notes', beep: 'Board beep', bell: 'Kitchen bell', chip: '8-bit' };
const formatLabel = (f) => (f === 'mp4v' && webmOnly.video ? 'WebM video (board + sound)' : f === 'mp4a' && webmOnly.audio ? 'WebM sound only' : FORMATS[f].label);
const formatList = () => formats.map((f) => formatLabel(f).replace(/ \(.*\)/, '')).join(', ').replace(/, ([^,]*)$/, ' or $1') + (inClaude() ? '. For MP3s, use Download all' : '');
const webmOnly = { video: false, audio: false };
const fileName = (name, ext) => (name.replace(/[\\/:*?"<>|\u0000-\u001f]+/g, '-').replace(/\s+/g, ' ').trim() || 'recording') + '.' + ext;
const kb = (n) => (n > 1048576 ? (n / 1048576).toFixed(1) + ' MB' : Math.max(1, Math.round(n / 1024)) + ' KB');
function soundsOf(t) {
  const used = [...new Set(t.events.map((e) => (e.v != null ? VOICES[e.v] : S.voice)))];
  return used.length === 1 ? VOICE_NAMES[used[0]] : 'mixed sounds';
}
async function loadFormats() {
  formats = await availableFormats({ artifact: inClaude() });
  const s = await mp4Support();
  webmOnly.video = !s.fastVideo && !!s.mrVideo && s.mrVideo.includes('webm');
  webmOnly.audio = !s.fastAudio && !!s.mrAudio && s.mrAudio.includes('webm');
  if (!formats.includes(S.format)) S.format = formats.includes('mp3') ? 'mp3' : formats[0] || 'mp3';
  renderTunes();
  syncRec();
}

function renderTunes() {
  const opts = formats.map((f) => `<option value="${f}">${esc(formatLabel(f))}</option>`).join('');
  $('tunelist').innerHTML = S.tunes.length
    ? S.tunes.map((t) => `<li class="tune" data-id="${esc(t.id)}">
        <div class="tmeta"><strong>${esc(t.name)}</strong><small>${plural(t.events.length, 'note', 'notes')} · ${mmss(lengthMs(t) / 1000)} · ${esc(soundsOf(t))}${t.made ? ' · ' + esc(day(t.made)) : ''}</small></div>
        <div class="row"><button class="b" data-act="play" aria-pressed="false">Play</button><button class="b" data-act="rename">Rename</button><button class="b" data-act="share">Copy code</button><button class="b" data-act="delete" aria-label="Delete ${esc(t.name)}">Delete</button></div>
        <div class="row save"><label class="lbl" for="fmt-${esc(t.id)}">Save as</label><select id="fmt-${esc(t.id)}" data-fmt ${formats.length ? '' : 'disabled'}>${opts}</select><button class="b primary" data-act="download" ${formats.length ? '' : 'disabled'}>Download</button><button class="b" data-act="sharefile" hidden>Share</button></div>
        <p class="msg filemsg" role="status" aria-live="polite"></p>
        <div class="codebox" hidden><label class="lbl" for="code-${esc(t.id)}">Select and copy this code</label><textarea id="code-${esc(t.id)}" readonly rows="3"></textarea></div>
      </li>`).join('')
    : '<li class="empty">No recordings yet.</li>';
  for (const sel of $('tunelist').querySelectorAll('[data-fmt]')) sel.value = S.format;
  $('allbox').hidden = !S.tunes.length;
  syncPlaying();
}

async function makeFor(t, fmt, onProgress) {
  const key = `${t.id}:${fmt}:${S.voice}:${t.events.length}`;
  if (files.has(key)) return files.get(key);
  const f = await makeFile(fmt, t, { voice: S.voice, volume: 0.85, subtitle: `${t.name} · ${soundsOf(t)}`, artifact: inClaude(), onProgress });
  files.set(key, f);
  while (files.size > 8) files.delete(files.keys().next().value);
  return f;
}
function saveError(e) {
  const code = e && e.code;
  if (code === 'declined') return 'Download cancelled.';
  if (code === 'host_unavailable') return 'This Claude app can’t save files. Open the music box in a web browser to download it.';
  if (code === 'rejected_extension' || code === 'extension_not_enabled') return 'Claude doesn’t allow that kind of file here. Try MP4.';
  if (code === 'rate_limited') return 'Another download is waiting for an answer. Try again in a moment.';
  if (code === 'unavailable' || code === 'not_granted' || code === 'capability_disabled' || code === 'capability_removed') return 'Downloads aren’t available here.';
  return (e && e.message) || 'Couldn’t save that file.';
}
async function downloadTune(li, t) {
  const fmt = li.querySelector('[data-fmt]').value;
  const btn = li.querySelector('[data-act=download]');
  const msg = li.querySelector('.filemsg');
  const label = formatLabel(fmt).replace(/ \(.*\)/, '');
  msg.className = 'msg filemsg';
  let f;
  btn.disabled = true;
  try {
    f = await makeFor(t, fmt, (p) => { msg.textContent = `Making ${label}… ${Math.round(p * 100)}%`; });
  } catch (e) {
    msg.className = 'msg filemsg bad';
    msg.textContent = (e && e.message) || 'Couldn’t make that file.';
    return;
  } finally { btn.disabled = false; }
  const name = fileName(t.name, f.ext);
  msg.textContent = `${name} is ready (${kb(f.blob.size)}).`;
  const share = li.querySelector('[data-act=sharefile]');
  share.hidden = !canShareFile(f.blob, name);
  try {
    const r = await saveFile(f.blob, name);
    msg.textContent = r === 'cancelled' ? `${name} is ready (${kb(f.blob.size)}).` : `Saved ${name} (${kb(f.blob.size)}).`;
  } catch (e) {
    msg.className = 'msg filemsg bad';
    msg.textContent = saveError(e);
  }
}
async function shareTuneFile(li, t) {
  const fmt = li.querySelector('[data-fmt]').value;
  const key = `${t.id}:${fmt}:${S.voice}:${t.events.length}`;
  const f = files.get(key);
  if (!f) return downloadTune(li, t);
  try { await shareFile(f.blob, fileName(t.name, f.ext)); } catch (e) { if (e && e.name !== 'AbortError') li.querySelector('.filemsg').textContent = 'Couldn’t open the share sheet. Use Download instead.'; }
}
$('tunelist').addEventListener('change', (e) => {
  if (!e.target.matches('[data-fmt]')) return;
  S.format = e.target.value;
  save();
  const li = e.target.closest('.tune');
  li.querySelector('[data-act=sharefile]').hidden = true;
  li.querySelector('.filemsg').textContent = '';
});
$('tunelist').addEventListener('click', async (e) => {
  const b = e.target.closest('[data-act]');
  const li = e.target.closest('.tune');
  if (!b || !li) return;
  const t = S.tunes.find((x) => x.id === li.dataset.id);
  if (!t) return;
  const act = b.dataset.act;
  if (act === 'play') play('tune:' + t.id, () => tuneTimeline(t));
  else if (act === 'rename') rename(li, t);
  else if (act === 'cancel') renderTunes();
  else if (act === 'delete') removeTune(t.id);
  else if (act === 'download') downloadTune(li, t);
  else if (act === 'sharefile') shareTuneFile(li, t);
  else if (act === 'share') {
    const code = encodeTune(t);
    try {
      await navigator.clipboard.writeText(code);
      toast('Code copied. On another phone: Saved files > Add a recording from a code.');
    } catch {
      const box = li.querySelector('.codebox');
      box.hidden = false;
      const ta = box.querySelector('textarea');
      ta.value = code;
      ta.focus();
      ta.select();
    }
  }
});
$('downloadall').addEventListener('click', async () => {
  const btn = $('downloadall');
  const msg = $('allmsg');
  msg.className = 'msg';
  btn.disabled = true;
  try {
    const list = S.tunes.slice();
    const used = new Map();
    const parts = [];
    for (let i = 0; i < list.length; i++) {
      const t = list[i];
      const f = await makeFor(t, 'mp3', (p) => { msg.textContent = `Making MP3 ${i + 1} of ${list.length}… ${Math.round(p * 100)}%`; });
      let name = fileName(t.name, 'mp3');
      const n = (used.get(name) || 0) + 1;
      used.set(name, n);
      if (n > 1) name = name.replace(/\.mp3$/, ` (${n}).mp3`);
      parts.push({ name, bytes: new Uint8Array(await f.blob.arrayBuffer()) });
    }
    const zip = new Blob([zipBytes(parts)], { type: 'application/zip' });
    const name = `Air Fryer Music Box - ${plural(list.length, 'recording', 'recordings')}.zip`;
    msg.textContent = `${name} is ready (${kb(zip.size)}).`;
    const r = await saveFile(zip, name);
    if (r !== 'cancelled') msg.textContent = `Saved ${name} (${kb(zip.size)}).`;
  } catch (e) {
    msg.className = 'msg bad';
    msg.textContent = e && e.code ? saveError(e) : (e && e.message) || 'Couldn’t make the ZIP.';
  } finally { btn.disabled = false; }
});
function rename(li, t) {
  const meta = li.querySelector('.tmeta');
  meta.innerHTML = `<form class="tname-edit"><label class="lbl" for="rn-${esc(t.id)}" style="flex-basis:100%">Name</label><input id="rn-${esc(t.id)}" maxlength="40" autocomplete="off" enterkeyhint="done"><button class="b" type="submit">Save</button><button class="b" type="button" data-act="cancel">Cancel</button></form>`;
  const input = meta.querySelector('input');
  input.value = t.name;
  input.focus();
  input.select();
  input.addEventListener('keydown', (e) => { if (e.key === 'Escape') { e.stopPropagation(); renderTunes(); } });
  meta.querySelector('form').addEventListener('submit', (e) => {
    e.preventDefault();
    t.name = cleanName(input.value, t.name);
    save();
    renderTunes();
  });
}
function removeTune(id) {
  const i = S.tunes.findIndex((x) => x.id === id);
  if (i < 0) return;
  if (player.id === 'tune:' + id) player.stop();
  const [t] = S.tunes.splice(i, 1);
  save();
  renderTunes();
  toast(`Deleted “${t.name}”.`, 'Undo', () => {
    if (S.tunes.some((x) => x.id === t.id)) return;
    S.tunes.splice(Math.min(i, S.tunes.length), 0, t);
    save();
    renderTunes();
  });
}
$('importbtn').addEventListener('click', () => {
  const msg = $('importmsg');
  try {
    const got = decodeTune($('code').value);
    if (S.tunes.length >= MAX_TUNES) throw new Error(`You already have ${MAX_TUNES} recordings. Delete one first.`);
    const tune = cleanTune({ id: 't' + Date.now().toString(36), name: got.name, made: Date.now(), events: got.events });
    S.tunes.unshift(tune);
    save();
    renderTunes();
    $('code').value = '';
    msg.className = 'msg';
    msg.textContent = `Added “${tune.name}” (${plural(tune.events.length, 'note', 'notes')}).`;
  } catch (err) {
    msg.className = 'msg bad';
    msg.textContent = err.message;
  }
});

// ------------------------------------------------------------------ sound bar
$('scale').innerHTML = Object.entries(SCALES).map(([id, s]) => `<option value="${id}">${s.name}</option>`).join('');
$('scale').addEventListener('change', (e) => { S.scale = e.target.value; S.octave = fitOctave(S.scale, S.keys, S.octave); labelKeys(); show(idleText()); save(); });
$('voice').addEventListener('change', (e) => {
  S.voice = e.target.value;
  save();
  if (audio.unlock()) { audio.note(S.voice, midiOf(0), audio.now + 0.02, 0.25); light(0, 0.25); }
});
function octave(step) {
  const range = octaveRange(S.scale, S.keys);
  const o = S.octave + step;
  if (!range.includes(o)) return;
  S.octave = o;
  labelKeys();
  flash('o ' + S.octave, 900);
  save();
}
$('octdown').addEventListener('click', () => octave(-1));
$('octup').addEventListener('click', () => octave(1));

// ------------------------------------------------------------------ settings
$('volume').addEventListener('input', (e) => {
  S.volume = +e.target.value;
  $('volout').textContent = S.volume + '%';
  audio.setVolume(S.volume / 100);
  save();
});
$('volume').addEventListener('change', () => { if (audio.unlock()) audio.note(S.voice, midiOf(4), audio.now + 0.02, 0.2); });
for (const r of document.querySelectorAll('input[name=labels]')) r.addEventListener('change', (e) => { S.labels = e.target.value; labelKeys(); save(); });
$('vibrate').addEventListener('change', (e) => { S.vibrate = e.target.checked; if (S.vibrate) platform.vibrate(); save(); });
$('boottest').addEventListener('change', (e) => { S.bootTest = e.target.checked; if (S.bootTest) flash(WORDS.test, 1200); save(); });
let armT = 0;
$('reset').addEventListener('click', () => {
  const b = $('reset');
  if (!b.classList.contains('armed')) {
    b.classList.add('armed');
    b.textContent = `Tap again to erase ${plural(S.tunes.length, 'tune', 'tunes')} and all stars`;
    armT = setTimeout(() => { b.classList.remove('armed'); b.textContent = 'Erase tunes and stars'; }, 4000);
    return;
  }
  clearTimeout(armT);
  b.classList.remove('armed');
  b.textContent = 'Erase tunes and stars';
  player.stop();
  if (lesson) endLesson();
  S.tunes = [];
  S.stars = {};
  S.count = 0;
  save();
  renderTunes();
  renderStars();
  renderSongs();
  $('resetmsg').textContent = 'Erased. Settings were kept.';
  flash(WORDS.clear, 900);
});

// ------------------------------------------------------------------ tabs
const tabs = [...document.querySelectorAll('[role=tab]')];
function setTab(name) {
  for (const t of tabs) {
    const on = t.dataset.tab === name;
    t.setAttribute('aria-selected', String(on));
    t.tabIndex = on ? 0 : -1;
    $(t.getAttribute('aria-controls')).hidden = !on;
  }
  S.tab = name;
  save();
}
for (const t of tabs) t.addEventListener('click', () => setTab(t.dataset.tab));
document.querySelector('[role=tablist]').addEventListener('keydown', (e) => {
  const i = tabs.indexOf(document.activeElement);
  if (i < 0) return;
  const j = { ArrowRight: i + 1, ArrowLeft: i - 1, Home: 0, End: tabs.length - 1 }[e.key];
  if (j === undefined) return;
  e.preventDefault();
  const t = tabs[(j + tabs.length) % tabs.length];
  t.focus();
  setTab(t.dataset.tab);
});

// ------------------------------------------------------------------ toast
let toastT = 0;
let toastFn = null;
function toast(msg, label = null, fn = null) {
  $('toastmsg').textContent = msg;
  $('toastbtn').hidden = !label;
  $('toastbtn').textContent = label || '';
  toastFn = fn;
  $('toast').hidden = false;
  clearTimeout(toastT);
  toastT = setTimeout(() => { $('toast').hidden = true; toastFn = null; }, label ? 6000 : 3500);
}
$('toastbtn').addEventListener('click', () => { const fn = toastFn; $('toast').hidden = true; toastFn = null; if (fn) fn(); });

// ------------------------------------------------------------------ keyboard
document.addEventListener('keydown', (e) => {
  if (e.metaKey || e.ctrlKey || e.altKey) return;
  const el = e.target;
  if (el && (el.tagName === 'TEXTAREA' || el.tagName === 'SELECT' || (el.tagName === 'INPUT' && !/^(range|checkbox|radio)$/.test(el.type)))) return;
  if (e.key === 'Escape') { player.stop(); return; }
  if (e.repeat) return;
  const key = e.key.length === 1 ? e.key.toLowerCase() : e.key;
  if (key in KEY_OF) { e.preventDefault(); tap(KEY_OF[key]); }
  else if (key === 'z') octave(-1);
  else if (key === 'x') octave(1);
  else if (key === 'r') toggleRec();
});

// ------------------------------------------------------------------ start
function boot(data) {
  S = data && typeof data === 'object' && data.v === 1 ? cleanState(data) : load(storage || memory);
  $('cloudmsg').textContent = CLOUD_OFF;
  applyState();
  if (S.bootTest) flash(WORDS.test, 1200); else show(idleText());
  startCloud();
  claudeDownloads();
  loadFormats();
}

// Puts S on screen: every control, list and label.
function applyState() {
  audio.setVolume(S.volume / 100);
  $('voice').value = S.voice;
  $('scale').value = S.scale;
  $('speed').value = S.speed;
  $('speedout').textContent = S.speed + '%';
  $('loop').checked = S.loop;
  $('volume').value = S.volume;
  $('volout').textContent = S.volume + '%';
  for (const r of document.querySelectorAll('input[name=labels]')) r.checked = r.value === S.labels;
  $('vibrate').checked = S.vibrate;
  $('vibrow').hidden = !platform.canVibrate;
  $('boottest').checked = S.bootTest;
  $('iosinstall').hidden = !(isIOS() && !isStandalone() && !platform.native && !window.AFMB_SINGLE_FILE);
  $('version').textContent = `Version ${VERSION}${platform.native ? ` · ${platform.platform === 'ios' ? 'iPhone' : 'Android'} app` : ''}`;
  renderKeys();
  renderSongs();
  renderLearn();
  renderTunes();
  syncRec();
  setTab(S.tab);
}

// A handle for the automated tests (tests/acceptance.mjs); harmless otherwise.
window.__afmb = { audio, player, files, get state() { return S; }, get lesson() { return lesson; }, get cloud() { return cloud; }, get formats() { return formats; } };

setupInstall($('install'));
if (!window.AFMB_SINGLE_FILE) registerServiceWorker();
window.claude?.hot?.snapshot?.(() => S);
const hot = window.claude?.hot;
if (hot?.ready) hot.ready(boot); else boot(hot?.data ?? null);
