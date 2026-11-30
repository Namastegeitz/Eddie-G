// Notes, scales and key labels. Pure: no DOM, no audio, so tests run it in Node.
//
// The board has 4 to 24 touch keys (8 to start, like the real board; the
// Buttons slider changes it). A scale lists its notes inside one octave, in
// semitones up from C; keys walk up the scale and carry on into the octaves
// above. Octave 5 puts key 1 on C5 (523 Hz), so with 8 keys in Major the keys
// are C5 D5 E5 F5 G5 A5 B5 C6, the same as always.

export const MIN_KEYS = 4;
export const MAX_KEYS = 24;
export const DEFAULT_KEYS = 8;
export const KEY_COUNT = DEFAULT_KEYS; // the songs are written for these 8

export const SCALES = {
  major:      { name: 'Major',      degrees: [0, 2, 4, 5, 7, 9, 11] },
  minor:      { name: 'Minor',      degrees: [0, 2, 3, 5, 7, 8, 10] },
  pentatonic: { name: 'Pentatonic', degrees: [0, 2, 4, 7, 9] },
  blues:      { name: 'Blues',      degrees: [0, 3, 5, 6, 7, 10] },
  japanese:   { name: 'Japanese',   degrees: [0, 1, 5, 7, 8] }
};

export const OCTAVES = [2, 3, 4, 5, 6];
export const LOWEST = 36;   // C2
export const HIGHEST = 108; // C8, the top of a piano

// The buzzer on the real board: one tone, measured from the clip.
export const BOARD_BEEP = { hz: 4031, seconds: 0.15 };

// What the keys say. "Fryer" uses the panel's own button names, then the
// cooking presets air fryers have, for the extra keys.
export const FRYER = ['Power', 'Menu', 'Temp −', 'Temp +', 'Time −', 'Time +', 'Shake', 'Start',
  'Fries', 'Wings', 'Steak', 'Fish', 'Shrimp', 'Bake', 'Veg', 'Bacon',
  'Pizza', 'Toast', 'Reheat', 'Warm', 'Dry', 'Roast', 'Light', 'Timer'];
// Computer keyboard: the number row plays keys 1-12, the Q row (R is kept
// for Record) plays 13-24, and A S D F G H J K L ; ' also play keys 1-11.
export const KEYBOARD = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0', '-', '=',
  'Q', 'W', 'E', 'T', 'Y', 'U', 'I', 'O', 'P', '[', ']', '\\'];
export const KEY_OF = Object.fromEntries([
  ...KEYBOARD.map((c, i) => [c.toLowerCase(), i]),
  ...['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l', ';', "'"].map((c, i) => [c, i])
]);

const FLATS = ['C', 'D♭', 'D', 'E♭', 'E', 'F', 'G♭', 'G', 'A♭', 'A', 'B♭', 'B'];
// 7-segment spelling: B and D are lower case on a 7-segment display, ♭ is a small b.
const SEG = ['C', 'db', 'd', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'bb', 'b'];

export const clampKeys = (n) => Math.max(MIN_KEYS, Math.min(MAX_KEYS, Math.round(Number(n)) || DEFAULT_KEYS));

export function midiFor(scale, key, octave) {
  const d = (SCALES[scale] || SCALES.major).degrees;
  const k = Math.max(0, Math.min(MAX_KEYS - 1, key | 0));
  return 12 * (octave + 1) + d[k % d.length] + 12 * Math.floor(k / d.length);
}

// The octaves the board can start on with this many keys, so that every key's
// note stays between C2 and C8.
export function octaveRange(scale, keys) {
  return OCTAVES.filter((o) => midiFor(scale, 0, o) >= LOWEST && midiFor(scale, keys - 1, o) <= HIGHEST);
}

// The nearest octave that fits (keeps the one asked for when it fits).
export function fitOctave(scale, keys, octave) {
  const ok = octaveRange(scale, keys);
  if (ok.includes(octave)) return octave;
  return ok.reduce((best, o) => (Math.abs(o - octave) < Math.abs(best - octave) ? o : best), ok[0]);
}

export const hz = (midi) => 440 * 2 ** ((midi - 69) / 12);

export function noteName(midi) {
  return FLATS[((midi % 12) + 12) % 12] + (Math.floor(midi / 12) - 1);
}

// Three characters for the LED display: "C5 ", "Eb5", "b4 ".
export function displayNote(midi) {
  const s = SEG[((midi % 12) + 12) % 12] + (Math.floor(midi / 12) - 1);
  return s.padEnd(3, ' ').slice(0, 3);
}

export function keyNames(scale, octave, keys = DEFAULT_KEYS) {
  return Array.from({ length: keys }, (_, k) => noteName(midiFor(scale, k, octave)));
}

// Columns for the key grid: rows of 4 up to 8 keys, then up to 3 rows, never
// narrower than `minCell` px per key so every key stays easy to tap. `wide`
// (a phone on its side: little height) uses as many columns as fit instead.
export function keyColumns(keys, width, wide = false, minCell = 52) {
  const most = Math.max(4, Math.floor(width / minCell));
  if (keys <= 4) return keys;
  if (wide) return Math.min(keys, most);
  if (keys <= 6) return 3;
  if (keys <= 8) return 4;
  return Math.max(4, Math.min(most, Math.ceil(keys / 3)));
}
