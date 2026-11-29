// The songbook. Every tune is in the public domain and fits the 8 keys.
//
// A tune is written as keys and beats: c d e f g a b are keys 1-7, C is key 8
// (the octave above), r is a rest, and the number after a letter is its length
// in beats (no number = 1 beat; .5 = half a beat). Songs follow the keys, so
// they play in whatever scale the board is set to: Twinkle in Minor works.

const KEY = { c: 0, d: 1, e: 2, f: 3, g: 4, a: 5, b: 6, C: 7, r: -1 };

export const SONGS = [
  { id: 'twinkle', name: 'Twinkle, Twinkle, Little Star', by: 'Traditional', bpm: 112,
    s: 'c c g g a a g2 f f e e d d c2 g g f f e e d2 g g f f e e d2 c c g g a a g2 f f e e d d c2' },
  { id: 'mary', name: 'Mary Had a Little Lamb', by: 'Traditional', bpm: 120,
    s: 'e d c d e e e2 d d d2 e g g2 e d c d e e e e d d e d c4' },
  { id: 'buns', name: 'Hot Cross Buns', by: 'Traditional', bpm: 110,
    s: 'e d c2 e d c2 c.5 c.5 c.5 c.5 d.5 d.5 d.5 d.5 e d c2' },
  { id: 'ode', name: 'Ode to Joy', by: 'Beethoven, 1824', bpm: 120,
    s: 'e e f g g f e d c c d e e1.5 d.5 d2 e e f g g f e d c c d e d1.5 c.5 c2' },
  { id: 'london', name: 'London Bridge', by: 'Traditional', bpm: 120,
    s: 'g1.5 a.5 g f e f g2 d e f2 e f g2 g1.5 a.5 g f e f g2 d2 g2 e c3' },
  { id: 'lune', name: 'Au Clair de la Lune', by: 'Traditional, France', bpm: 110,
    s: 'c c c d e2 d2 c e d d c4 c c c d e2 d2 c e d d c4' },
  { id: 'jingle', name: 'Jingle Bells', by: 'James Lord Pierpont, 1857', bpm: 140,
    s: 'e e e2 e e e2 e g c1.5 d.5 e4 f f f1.5 f.5 f e e e.5 e.5 e d d e d2 g2 e e e2 e e e2 e g c1.5 d.5 e4 f f f1.5 f.5 f e e e.5 e.5 g g f d c4' },
  { id: 'row', name: 'Row, Row, Row Your Boat', by: 'Traditional', bpm: 110,
    s: 'c1.5 c1.5 c1 d.5 e1.5 e1 d.5 e1 f.5 g3 C.5 C.5 C.5 g.5 g.5 g.5 e.5 e.5 e.5 c.5 c.5 c.5 g1 f.5 e1 d.5 c3' },
  { id: 'saints', name: 'When the Saints Go Marching In', by: 'Traditional spiritual', bpm: 150,
    s: 'c e f g4 r c e f g4 r c e f g2 e2 c2 e2 d4 r e e d c3 c e g2 g f4 e f g2 e2 c2 d2 c4' },
  { id: 'lullaby', name: 'Lullaby (Wiegenlied)', by: 'Johannes Brahms, 1868', bpm: 96,
    s: 'e.5 e.5 g2 e.5 e.5 g2 e.5 g.5 C1 b1.5 a.5 a1 g1 d.5 e.5 f1 d1 d.5 e.5 f2 d.5 f.5 b.5 a.5 g1 b1 C3' }
];

// "e1.5" -> { k: 2, b: 1.5 }. Throws on anything it doesn't understand.
export function parseSong(s) {
  const out = [];
  for (const tok of s.trim().split(/\s+/)) {
    const m = /^([cdefgabCr])(\d*\.?\d*)$/.exec(tok);
    if (!m) throw new Error(`bad note "${tok}"`);
    const b = m[2] === '' ? 1 : parseFloat(m[2]);
    if (!(b > 0 && b <= 16)) throw new Error(`bad length in "${tok}"`);
    out.push({ k: KEY[m[1]], b });
  }
  return out;
}

export const songById = (id) => SONGS.find((s) => s.id === id) || null;
export const beatsOf = (notes) => notes.reduce((n, x) => n + x.b, 0);

// Notes with times in seconds. speed 1 = the song's own tempo.
export function timeline(notes, bpm, speed = 1) {
  const beat = 60 / (bpm * speed);
  let t = 0;
  const events = [];
  for (const n of notes) {
    const d = n.b * beat;
    if (n.k >= 0) events.push({ k: n.k, t, d });
    t += d;
  }
  return { events, end: t };
}

// The keys to press, in order (rests dropped): what Learn mode walks through.
export const keysOf = (notes) => notes.filter((n) => n.k >= 0).map((n) => n.k);
