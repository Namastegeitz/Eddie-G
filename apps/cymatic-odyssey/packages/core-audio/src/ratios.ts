/** Ratio Composer maths (spec 4.7), reference pitch (4.8) and the Tradition bank (4.9). */

export const JUST_RATIOS: ReadonlyArray<{ p: number; q: number; name: string }> = [
  { p: 1, q: 1, name: "unison" },
  { p: 9, q: 8, name: "major 2nd" },
  { p: 5, q: 4, name: "major 3rd" },
  { p: 4, q: 3, name: "perfect 4th" },
  { p: 3, q: 2, name: "perfect 5th" },
  { p: 5, q: 3, name: "major 6th" },
  { p: 15, q: 8, name: "major 7th" },
  { p: 2, q: 1, name: "octave" },
];

export const A4_DEFAULT = 440;
export const A4_CHOICES = [440, 432] as const;
export const clampA4 = (a4: number) => Math.min(480, Math.max(400, Number.isFinite(a4) ? a4 : A4_DEFAULT));

/** Equal temperament: f = A4 · 2^((n − 69)/12), n = MIDI note number. */
export const etFrequency = (midi: number, a4 = A4_DEFAULT) => a4 * Math.pow(2, (midi - 69) / 12);

const NAMES = ["C", "C♯", "D", "E♭", "E", "F", "F♯", "G", "A♭", "A", "B♭", "B"];
export function noteOf(hz: number, a4 = A4_DEFAULT): { name: string; midi: number; cents: number } {
  const exact = 69 + 12 * Math.log2(hz / a4);
  const midi = Math.round(exact);
  return { name: `${NAMES[((midi % 12) + 12) % 12]}${Math.floor(midi / 12) - 1}`, midi, cents: Math.round((exact - midi) * 100) };
}

export const harmonicSeries = (f0: number, count: number) => Array.from({ length: count }, (_, i) => (i + 1) * f0);

const CHORDS: Record<string, string> = {
  "0": "unison / octaves",
  "0,7": "perfect fifth (power chord)",
  "0,5": "perfect fourth",
  "0,4": "major third",
  "0,3": "minor third",
  "0,9": "major sixth",
  "0,2": "major second",
  "0,11": "major seventh",
  "0,4,7": "major triad",
  "0,3,7": "minor triad",
  "0,3,6": "diminished triad",
  "0,4,8": "augmented triad",
  "0,2,7": "sus2",
  "0,5,7": "sus4",
  "0,4,7,11": "major seventh chord",
  "0,4,7,10": "dominant seventh chord",
  "0,3,7,10": "minor seventh chord",
  "0,4,7,9": "major sixth chord",
  "0,2,4,7": "add9",
  "0,2,4,5,7,9,11": "major scale cluster",
};

/** Chord name from the frequencies (intervals rounded to the nearest semitone above the lowest tone). */
export function chordName(freqs: number[], a4 = A4_DEFAULT): string {
  const fs = freqs.filter((f) => f > 0).sort((a, b) => a - b);
  if (fs.length === 0) return "";
  const root = fs[0]!;
  const set = [...new Set(fs.map((f) => ((Math.round(12 * Math.log2(f / root)) % 12) + 12) % 12))].sort((a, b) => a - b);
  const name = CHORDS[set.join(",")];
  const r = noteOf(root, a4).name;
  return name ? `${r} ${name}` : `${r} + ${set.slice(1).map((s) => `${s} st`).join(", ")}`;
}

export interface BeatRate {
  i: number;
  j: number;
  /** harmonic numbers of the two partials that nearly coincide */
  n: number;
  m: number;
  hz: number;
}

/** Beat rates between near-unison partials of every pair of tones (harmonics 1..maxHarmonic, beats below maxBeatHz). */
export function beatRates(freqs: number[], maxHarmonic = 6, maxBeatHz = 30): BeatRate[] {
  const out: BeatRate[] = [];
  for (let i = 0; i < freqs.length; i++)
    for (let j = i + 1; j < freqs.length; j++)
      for (let n = 1; n <= maxHarmonic; n++)
        for (let m = 1; m <= maxHarmonic; m++) {
          const hz = Math.abs(n * freqs[i]! - m * freqs[j]!);
          if (hz > 0.005 && hz < maxBeatHz) out.push({ i, j, n, m, hz });
        }
  return out.sort((a, b) => a.n + a.m - (b.n + b.m) || a.hz - b.hz);
}

/** Popular tradition frequencies (spec 4.9). Offered as Tradition (not science); no benefit text, ever. */
export const TRADITION_BANK = [174, 285, 396, 417, 528, 639, 741, 852, 963] as const;
/** Schumann resonance: a natural electromagnetic resonance of the Earth; no established health link. */
export const SCHUMANN_HZ = 7.83;
