// Notes, scales and key labels. Pure: no DOM, no audio, so tests run it in Node.
//
// The board has 8 touch keys. A scale says which 8 notes they play, counted in
// semitones up from the octave's C. Octave 5 puts key 1 on C5 (523 Hz).

export const KEY_COUNT = 8;

export const SCALES = {
  major:      { name: 'Major',      steps: [0, 2, 4, 5, 7, 9, 11, 12] },
  minor:      { name: 'Minor',      steps: [0, 2, 3, 5, 7, 8, 10, 12] },
  pentatonic: { name: 'Pentatonic', steps: [0, 2, 4, 7, 9, 12, 14, 16] },
  blues:      { name: 'Blues',      steps: [0, 3, 5, 6, 7, 10, 12, 15] },
  japanese:   { name: 'Japanese',   steps: [0, 1, 5, 7, 8, 12, 13, 17] }
};

export const OCTAVES = [4, 5, 6];

// The buzzer on the real board: one tone, measured from the clip.
export const BOARD_BEEP = { hz: 4031, seconds: 0.15 };

// What the keys say. "Fryer" uses the panel's own button names.
export const FRYER = ['Power', 'Menu', 'Temp −', 'Temp +', 'Time −', 'Time +', 'Shake', 'Start'];
export const KEYBOARD = ['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K'];
export const KEY_OF = { 1: 0, 2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 7: 6, 8: 7, a: 0, s: 1, d: 2, f: 3, g: 4, h: 5, j: 6, k: 7 };

const FLATS = ['C', 'D♭', 'D', 'E♭', 'E', 'F', 'G♭', 'G', 'A♭', 'A', 'B♭', 'B'];
// 7-segment spelling: B and D are lower case on a 7-segment display, ♭ is a small b.
const SEG = ['C', 'db', 'd', 'Eb', 'E', 'F', 'Gb', 'G', 'Ab', 'A', 'bb', 'b'];

export function midiFor(scale, key, octave) {
  const s = SCALES[scale] || SCALES.major;
  const k = Math.max(0, Math.min(KEY_COUNT - 1, key | 0));
  return 12 * (octave + 1) + s.steps[k];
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

export function keyNames(scale, octave) {
  return Array.from({ length: KEY_COUNT }, (_, k) => noteName(midiFor(scale, k, octave)));
}
