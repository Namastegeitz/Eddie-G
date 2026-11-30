// Settings, saved tunes and Learn stars, kept in this device's browser storage.
// Anything odd in storage is dropped rather than trusted.
import { SCALES, OCTAVES, DEFAULT_KEYS, MIN_KEYS, MAX_KEYS, fitOctave } from './music.js';
import { SONGS } from './songs.js';
import { cleanTune, MAX_TUNES } from './tunes.js';

export const STORE_KEY = 'air-fryer-music-box';
export const VOICES = ['box', 'buzz', 'beep', 'bell', 'chip'];
export const LABELS = ['fryer', 'notes', 'keys'];
export const TABS = ['songs', 'learn', 'tunes', 'settings'];
export const FILE_FORMATS = ['mp4v', 'mp4a', 'mp3', 'wav'];

export function defaults() {
  return {
    v: 1, voice: 'box', scale: 'major', octave: 5, keys: DEFAULT_KEYS, speed: 100, volume: 80, labels: 'fryer',
    vibrate: true, bootTest: true, loop: false, tab: 'songs', learnSong: 'twinkle', format: 'mp3',
    tunes: [], stars: {}, count: 0
  };
}

const pick = (v, list, d) => (list.includes(v) ? v : d);
const num = (v, lo, hi, d) => (Number.isFinite(Number(v)) && Number(v) >= lo && Number(v) <= hi ? Number(v) : d);

export function cleanState(raw) {
  const d = defaults();
  if (!raw || typeof raw !== 'object') return d;
  const songIds = SONGS.map((s) => s.id);
  const stars = {};
  if (raw.stars && typeof raw.stars === 'object') {
    for (const id of songIds) { const n = Number(raw.stars[id]); if (n >= 1 && n <= 3) stars[id] = Math.round(n); }
  }
  const tunes = Array.isArray(raw.tunes) ? raw.tunes.slice(0, MAX_TUNES).map(cleanTune).filter(Boolean) : [];
  const seen = new Set();
  for (const t of tunes) { while (seen.has(t.id)) t.id += 'x'; seen.add(t.id); }
  const keys = Number.isInteger(Number(raw.keys)) && raw.keys >= MIN_KEYS && raw.keys <= MAX_KEYS ? Number(raw.keys) : d.keys;
  const scale = pick(raw.scale, Object.keys(SCALES), d.scale);
  return {
    v: 1,
    keys,
    voice: pick(raw.voice, VOICES, d.voice),
    scale,
    octave: fitOctave(scale, keys, pick(Number(raw.octave), OCTAVES, d.octave)),
    speed: num(raw.speed, 50, 150, d.speed),
    volume: num(raw.volume, 0, 100, d.volume),
    labels: pick(raw.labels, LABELS, d.labels),
    vibrate: typeof raw.vibrate === 'boolean' ? raw.vibrate : d.vibrate,
    bootTest: typeof raw.bootTest === 'boolean' ? raw.bootTest : d.bootTest,
    loop: typeof raw.loop === 'boolean' ? raw.loop : d.loop,
    tab: pick(raw.tab, TABS, d.tab),
    learnSong: pick(raw.learnSong, songIds, d.learnSong),
    format: pick(raw.format, FILE_FORMATS, d.format),
    tunes, stars,
    count: num(raw.count, 0, 1e6, tunes.length)
  };
}

export function load(storage) {
  try { return cleanState(JSON.parse(storage.getItem(STORE_KEY) || 'null')); } catch { return defaults(); }
}

export function store(storage, state) {
  try { storage.setItem(STORE_KEY, JSON.stringify(state)); return true; } catch { return false; }
}
