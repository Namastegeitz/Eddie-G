// FLOWSMITH Maestro: music theory, orchestration and solfeggio tuning. Pure functions, no DOM, no imports.
// Every song gets a musical blueprint: key and scale, a chord progression in real chord names, one colour
// move, who plays what in which register, an arrangement arc, mix space and (optionally) a solfeggio
// tuning, where the concert pitch is set so one note of the song rings at exactly 174, 285, 396, 417, 528,
// 639, 741, 852 or 963 Hz. The blueprint becomes a few precise sentences in the Flow Music prompt and the
// "Deep dive" panel explains it.

// ---------- pitch and spelling ----------
export const A440 = 440;
const LETTERS = "CDEFGAB";
const NAT = [0, 2, 4, 5, 7, 9, 11];
export const PC_NAMES = ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"];

/** Pitch class (0-11) of a note name like "C", "F#", "Bb", "E#" or "Cb". */
export function pcOf(name) {
  const m = /^([A-Ga-g])(##|bb|#|b|♯|♭)?$/.exec(String(name || "").trim());
  if (!m) return null;
  const acc = (m[2] || "").replace("♯", "#").replace("♭", "b");
  return (NAT[LETTERS.indexOf(m[1].toUpperCase())] + ({ "#": 1, "##": 2, b: -1, bb: -2 }[acc] || 0) + 12) % 12;
}
export const hzOf = (midi, aRef = A440) => aRef * 2 ** ((midi - 69) / 12);
export const midiOfHz = (hz, aRef = A440) => 69 + 12 * Math.log2(hz / aRef);
export const cents = (from, to) => 1200 * Math.log2(to / from);
/** Hz for display: at most one decimal, no trailing ".0". */
export const fmtHz = (x) => String(Math.round(x * 10) / 10).replace(/\.0$/, "");

/** Spell the note `steps` letters and `semis` semitones above `root` (so thirds stay thirds: Ab, not G#). */
export function spell(root, steps, semis) {
  const L = LETTERS.indexOf(String(root)[0].toUpperCase());
  const letter = LETTERS[(L + steps) % 7];
  const target = ((pcOf(root) + semis) % 12 + 12) % 12;
  let d = (target - NAT[LETTERS.indexOf(letter)] + 12) % 12;
  if (d > 6) d -= 12;
  const acc = { 0: "", 1: "#", 2: "##", "-1": "b", "-2": "bb" }[d];
  return acc === undefined ? PC_NAMES[target] : letter + acc;
}

// Key names as musicians write them: Db major and G# minor rather than C# major and Ab minor.
export const KEY_ROOTS = { major: ["C", "Db", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B"], minor: ["C", "C#", "D", "Eb", "E", "F", "F#", "G", "G#", "A", "Bb", "B"] };
export const keyName = (pc, minor) => `${KEY_ROOTS[minor ? "minor" : "major"][((pc % 12) + 12) % 12]} ${minor ? "minor" : "major"}`;
/** "F minor" → {root, minor, pc, name}. */
export function keyOf(k) {
  const m = /^([A-Ga-g](?:#|b)?)\s+(major|minor)$/i.exec(String(k || "").trim());
  if (!m) return null;
  const root = m[1][0].toUpperCase() + (m[1][1] || "");
  return { root, minor: /minor/i.test(m[2]), pc: pcOf(root), name: `${root} ${m[2].toLowerCase()}` };
}

// ---------- scales ----------
export const SCALES = {
  major: { label: "Major (Ionian)", semis: [0, 2, 4, 5, 7, 9, 11] },
  minor: { label: "Natural minor (Aeolian)", semis: [0, 2, 3, 5, 7, 8, 10] },
  dorian: { label: "Dorian", semis: [0, 2, 3, 5, 7, 9, 10] },
  phrygian: { label: "Phrygian", semis: [0, 1, 3, 5, 7, 8, 10] },
  phrygianDominant: { label: "Phrygian dominant", semis: [0, 1, 4, 5, 7, 8, 10] },
  lydian: { label: "Lydian", semis: [0, 2, 4, 6, 7, 9, 11] },
  mixolydian: { label: "Mixolydian", semis: [0, 2, 4, 5, 7, 9, 10] },
  harmonicMinor: { label: "Harmonic minor", semis: [0, 2, 3, 5, 7, 8, 11] },
  melodicMinor: { label: "Melodic minor", semis: [0, 2, 3, 5, 7, 9, 11] },
  locrian: { label: "Locrian", semis: [0, 1, 3, 5, 6, 8, 10] },
};
export const KEY_CHIPS = { "ke-c-major": "C major", "ke-a-minor": "A minor", "ke-g-major": "G major", "ke-e-minor": "E minor", "ke-d-major": "D major", "ke-b-minor": "B minor", "ke-f-major": "F major", "ke-d-minor": "D minor", "ke-bb-major": "Bb major", "ke-g-minor": "G minor", "ke-eb-major": "Eb major", "ke-c-minor": "C minor", "ke-e-major": "E major", "ke-cs-minor": "C# minor", "ke-a-major": "A major", "ke-fs-minor": "F# minor" };
const SCALE_CHIPS = { "ke-dorian": "dorian", "ke-phrygian": "phrygian", "ke-phrygian-dominant": "phrygianDominant", "ke-lydian": "lydian", "ke-mixolydian": "mixolydian", "ke-harmonic-minor": "harmonicMinor", "ke-melodic-minor": "melodicMinor", "ke-locrian": "locrian" };
export const scaleNotes = (root, scale) => SCALES[scale].semis.map((s, i) => spell(root, i, s));

// ---------- chords ----------
// Each chord tone is [letter steps above the root, semitones above the root], so spelling stays correct.
const Q = {
  "": [[0, 0], [2, 4], [4, 7]], m: [[0, 0], [2, 3], [4, 7]], dim: [[0, 0], [2, 3], [4, 6]], aug: [[0, 0], [2, 4], [4, 8]],
  sus2: [[0, 0], [1, 2], [4, 7]], sus4: [[0, 0], [3, 5], [4, 7]], 5: [[0, 0], [4, 7]],
  6: [[0, 0], [2, 4], [4, 7], [5, 9]], m6: [[0, 0], [2, 3], [4, 7], [5, 9]],
  7: [[0, 0], [2, 4], [4, 7], [6, 10]], maj7: [[0, 0], [2, 4], [4, 7], [6, 11]], m7: [[0, 0], [2, 3], [4, 7], [6, 10]],
  m7b5: [[0, 0], [2, 3], [4, 6], [6, 10]], dim7: [[0, 0], [2, 3], [4, 6], [6, 9]], mmaj7: [[0, 0], [2, 3], [4, 7], [6, 11]],
  add9: [[0, 0], [2, 4], [4, 7], [1, 14]], madd9: [[0, 0], [2, 3], [4, 7], [1, 14]], "6/9": [[0, 0], [2, 4], [4, 7], [5, 9], [1, 14]],
  maj9: [[0, 0], [2, 4], [4, 7], [6, 11], [1, 14]], m9: [[0, 0], [2, 3], [4, 7], [6, 10], [1, 14]], 9: [[0, 0], [2, 4], [4, 7], [6, 10], [1, 14]],
  "7b9": [[0, 0], [2, 4], [4, 7], [6, 10], [1, 13]], "7#9": [[0, 0], [2, 4], [4, 7], [6, 10], [1, 15]],
  m11: [[0, 0], [2, 3], [4, 7], [6, 10], [1, 14], [3, 17]], 13: [[0, 0], [2, 4], [6, 10], [1, 14], [5, 21]],
  "7sus4": [[0, 0], [3, 5], [4, 7], [6, 10]], "9sus4": [[0, 0], [3, 5], [4, 7], [6, 10], [1, 14]], "maj7#11": [[0, 0], [2, 4], [4, 7], [6, 11], [3, 18]],
};
const SUFFIX = { madd9: "m(add9)", mmaj7: "m(maj7)" };
const suffix = (q) => SUFFIX[q] ?? q;

/** Build a chord from a root name and quality. */
export function chord(root, q = "", bassTone = 0) {
  const tones = (Q[q] || Q[""]).map(([st, se]) => ({ name: spell(root, st, se), semis: se }));
  const bass = bassTone ? tones[Math.min(bassTone, tones.length - 1)].name : root;
  return { root, q, name: root + suffix(q) + (bassTone ? `/${bass}` : ""), notes: tones.map((t) => t.name), semis: tones.map((t) => t.semis), bass };
}

/** Read a chord symbol like "Dbmaj7", "F#m7b5", "Eb6/9" or "G/B" back into a chord. */
export function parseChord(sym) {
  const m = /^([A-G](?:#|b)?)(.*?)(?:\/([A-G](?:#|b)?))?$/.exec(String(sym || "").trim());
  if (!m) return null;
  const raw = m[2];
  const q = Object.keys(Q).find((k) => suffix(k) === raw) ?? (raw === "maj" ? "" : raw === "min" ? "m" : raw === "M7" ? "maj7" : null);
  if (q === null || q === undefined) return null;
  const c = chord(m[1], q);
  if (m[3]) { c.bass = m[3]; c.name += `/${m[3]}`; }
  return c;
}

// ---------- roman numerals ----------
const ROMAN = ["I", "II", "III", "IV", "V", "VI", "VII"];
function numeral(t) {
  const m = /^(b|#)?(VII|VI|V|IV|III|II|I|vii|vi|v|iv|iii|ii|i)$/.exec(t);
  if (!m) return null;
  const up = m[2] === m[2].toUpperCase();
  return { acc: m[1] === "b" ? -1 : m[1] === "#" ? 1 : 0, deg: ROMAN.indexOf(m[2].toUpperCase()), upper: up, text: (m[1] === "b" ? "♭" : m[1] === "#" ? "♯" : "") + m[2] };
}
/** Qualities by colour level, from a numeral's case and degree. */
function qualityFor(n, level, minorKey) {
  const dom = n.upper && n.acc === 0 && n.deg === 4; // V
  if (level === "power") return "5";
  if (level === "triad") return n.upper ? "" : "m";
  if (level === "add9") return n.upper ? "add9" : n.deg === 0 && minorKey ? "madd9" : "m7";
  if (level === "seventh") {
    if (!n.upper) return "m7";
    if (dom) return "7";
    if (n.acc === -1 && n.deg === 6) return "7"; // bVII7, the backdoor dominant
    return "maj7";
  }
  // lush
  if (!n.upper) return (n.deg === 2 && !minorKey) || (n.deg === 4 && minorKey) ? "m7" : "m9";
  if (dom) return minorKey ? "7b9" : "13";
  if (n.acc === -1 && n.deg === 6) return "9";
  return "maj9";
}
const DIM_Q = { power: "5", triad: "dim", add9: "m7b5", seventh: "m7b5", lush: "m7b5" };

/** One chord of a progression in a key. Token: numeral[:quality][/3|/5], e.g. "bVI", "V:7", "ii:dim", "V/3". */
export function chordAt(key, token, level = "triad") {
  const [head, inv] = token.split("/");
  const [num, qExplicit] = head.split(":");
  const n = numeral(num);
  if (!n) return null;
  let q = qExplicit === "dim" ? DIM_Q[level] : qExplicit ?? qualityFor(n, level, key.minor);
  const semis = NAT[n.deg] + n.acc;
  let root = spell(key.root, n.deg, semis);
  if (/^(Cb|Fb|E#|B#)$|##|bb/.test(root)) root = PC_NAMES[pcOf(root)]; // Cb reads better as B
  const c = chord(root, q, inv === "3" ? 1 : inv === "5" ? 2 : 0);
  const shown = n.upper ? suffix(q).replace(/^5$/, "5") : suffix(q).replace(/^m(?=[0-9(]|$)/, "").replace("m7b5", "ø7").replace(/^dim7$/, "°7").replace(/^dim$/, "°");
  const roman = n.text + (q === "dim" ? "°" : q === "m7b5" ? "ø7" : shown) + (inv ? (inv === "3" ? "⁶" : "⁶₄") : "");
  return { ...c, roman, interval: (semis + 12) % 12, fn: functionOf((semis + 12) % 12, key.minor, n.upper) };
}
function functionOf(iv, minor, upper) {
  return ({ 0: "home", 7: upper ? "tension that pulls home" : "soft tension", 5: "lift away from home", 2: "lift away from home", 9: minor ? "colour" : "home's shadow (relative minor)",
    8: "warm lift (flat VI)", 4: "soft colour", 3: minor ? "brightens (relative major)" : "colour", 10: "pushes back toward home (flat VII)", 1: "dark tension (flat II)", 11: "strong pull home", 6: "tritone colour" })[iv] || "colour";
}

// ---------- progressions ----------
const WHY = {
  "Four-chord axis": "Pop's favourite loop: home, tension, shadow, lift. It never fully resolves, so the hook can come round again and again.",
  "Axis from the minor": "The same four chords starting on the minor vi: bittersweet and anthemic.",
  "50s progression": "The doo-wop loop: warm, nostalgic and instantly singable.",
  "Royal road": "The 'royal road' loved in J-pop and anime: it lifts, peaks on V, then falls into tender minor chords.",
  "Canon progression": "Stepping down in fourths and up in seconds, a baroque pattern that sounds noble and nostalgic.",
  "Circle of fifths": "Each chord falls a fifth to the next: the strongest motion in tonal music.",
  "ii–V–I turnaround": "Jazz's strongest cadence: each chord's 7th falls a step into the next chord's 3rd, so the harmony glides home.",
  "I–vi–ii–V rhythm changes": "A circle of falling fifths that loops forever: the backbone of swing and bebop.",
  "iii–VI7–ii–V": "The VI7 is a secondary dominant (the V of ii), adding a bluesy push before the turnaround.",
  "Minor ii–V–i": "The half-diminished ii and the dominant V give minor jazz its dark, smoky pull back home.",
  "Minor turnaround": "i–iv–iiø–V cycles the minor key with a cool, noir tension.",
  "Neo-soul fall": "Four rich chords stepping down the scale: smooth, falling and deeply soulful.",
  "Silky turnaround": "The classic I–vi–ii–V dressed in 9ths cycles like a slow dance.",
  "Lift and sigh": "The major IV turning minor (a borrowed iv) gives the loop a bittersweet sigh.",
  "Minor ii–V into the relative major": "iv–♭VII–♭III is a ii–V–I in the relative major: melancholy that resolves somewhere warm.",
  "Gospel walk-down": "Steps down through IV–iii–vi–ii to a suspended V: a choir's slow, swelling return home.",
  "1–4 with a sigh": "Home turns into a dominant seventh to lift into IV, then the minor iv sighs back down.",
  "Minor gospel cadence": "A minor i–iv–iiø–V with a strong major V: deep church minor that keeps pulling home.",
  "Lazy ii–V–I": "A ii–V–I that lingers on home for two bars: relaxed and settled.",
  "Minor drift": "Falls to the warm flat-VI, brightens on the relative major, then the flat-VII leads home.",
  "Soul turnaround": "A smooth ii–V–I–vi loop, the kind of chords a crate-digger chops from an old soul record.",
  "Two-chord minor vamp": "A minor i–iv vamp: hypnotic and moody, leaving room for the drums and the voice.",
  "Minor to flat-VI": "Minor to the warm flat-VI and back: dark, wide and cinematic.",
  "Harmonic-minor bells": "Ends on a major V from the harmonic minor: the leading tone pulls hard back home, perfect for dark bell melodies.",
  "Phrygian menace": "A half-step lift to the flat-II and back: tense, menacing and cold.",
  "Minor epic loop": "Falls to the warm flat-VI, brightens on the relative major, then the flat-VII pushes back home: dramatic and anthemic.",
  "Aeolian pendulum": "A stepwise minor loop: the bass walks down and back like a pendulum.",
  "Heroic minor climb": "The flat-VI and flat-VII climb straight back to the minor home: brave and driving.",
  "Floating loop": "Home, lift and the minor vi, swirling without hurry: open and dreamy.",
  "Descending ballad line": "The bass steps down 1–7–6–4 under the chords: tender and singing.",
  "Piano-house uplift": "Bright chords rolling between home, lift and the minor vi: hands-in-the-air piano house.",
  "Dorian vamp": "The bright major IV of the Dorian mode lifts the minor groove: soulful and hopeful.",
  "Disco turnaround": "Smooth sevenths cycling ii–V–I–vi: glamorous and endlessly danceable.",
  "Two-chord lift": "Two chords trading over a steady pulse: hypnotic, open and bright.",
  "Pedal with a Phrygian rub": "One minor chord with a brief half-step lift: tension that hypnotises.",
  "Bright roller": "Home, lift, the minor vi and the dominant: bright energy that keeps rolling.",
  "Dominant-ninth vamp": "Funk lives on one or two dominant-ninth chords: the groove moves while the harmony simmers.",
  "Dorian funk vamp": "Minor seventh to the bright IV9 of Dorian: cool, greasy and endlessly danceable.",
  "Mixolydian rock": "The flat-VII borrowed from Mixolydian gives rock its swaggering, open-road lift.",
  "Dorian rock": "Minor home to the relative major, then the bright major IV: brooding but defiant.",
  "Three-chord blast": "I, IV and V, loud and fast: the oldest trick in rock.",
  "Phrygian riff": "The half-step to flat-II is metal's darkest move: heavy and menacing.",
  "12-bar blues (compressed)": "The blues runs on dominant sevenths: every chord is restless, so the music keeps rolling.",
  "Minor blues": "The minor blues swaps in minor i and iv but keeps a dominant V: dark, aching and soulful.",
  "Bossa float": "The bright II7 and a chromatic flat-II7 sliding home: floating, sunlit harmony.",
  "Minor cycle": "Minor home, the iv, then a ii–V into the relative major: moody verses that open up.",
  "Bright I–IV–V": "Three bright chords: simple, sunny and made for dancing.",
  "Minor cadence with a major V": "i–iv–V with the major V of the harmonic minor: passionate and longing.",
  "Skanking I–IV–V": "Three bright chords on the offbeats: simple, sunny and rolling.",
  "Roots cycle": "Home, lift, home, tension: steady and meditative.",
  "Minor roots vamp": "A two-chord minor vamp: meditative and heavy, built for the bass to sing.",
  "Afro-soul cycle": "Bright sevenths cycling I–vi–ii–V: warm, rolling and joyful.",
  "Sunny loop": "Home, lift, the minor vi and the dominant: open, warm and danceable.",
  "Country backbone": "Home, lift, home, tension: the backbone of country, folk and early rock'n'roll.",
  "Classic cadence": "A clear I–IV–V–I: every chord lands where the ear expects, like a well-told story.",
  "Andalusian descent": "A stepwise descent that ends on a major V: dramatic and storytelling.",
  "Chromatic mediants": "A major chord a third away shares one note yet feels like another world: pure film-score wonder.",
  "Harmonic-minor cadence": "Ends on a major V from the harmonic minor: the leading tone pulls hard back home.",
  "Minor cadence": "i–iv–V–i: the classical minor cadence, solemn and complete.",
  "Two-chord float": "Slow-shifting major chords over a held home note: calm, open and unhurried.",
  "Lydian float": "The major II from the Lydian mode floats instead of resolving: dreamy and weightless.",
  "Minor float": "Minor to the warm flat-VI and back, very slowly: deep and contemplative.",
  "Cradle cadence": "Home, a gentle lift and back: simple chords that feel safe and familiar.",
  "Minor cradle": "A gentle minor i–iv–V–i: tender, like an old folk lullaby.",
  "Adventure lift": "The flat-VII lifts like a hero setting off: bright and brave.",
  "Backdoor cadence": "The minor iv and the flat-VII7 slide into home through the back door: smoky and unexpected.",
  "Velvet minor loop": "Minor home, the relative major, the minor iv and the flat-VII: smooth, warm and endlessly loopable.",
  "Open sus loop": "Suspended chords never commit to major or minor, so the loop stays open and hypnotic.",
  "Mixolydian funk vamp": "Dominant ninths on I and the flat-VII: the bright, greasy swagger of funk.",
  "ii–V funk vamp": "A ii–V that never resolves: the tension keeps the groove pushing forward.",
  "Minor funk vamp": "A minor seventh and the flat-VII7 trading back and forth: dark, tight and danceable.",
  "Mixed-mode climb": "Borrowing the flat-VI and flat-VII from minor gives a triumphant, heavy climb back home.",
  "Mixed-mode pendulum": "Home swings down to the flat-VII and flat-VI and back: big, heavy and anthemic.",
  "Slow blues vamp": "A slow I7–IV7 swing that leaves space for every bent note.",
  "Jump blues": "Dominant ninths cycling I–IV–V: bright, swinging and ready to dance.",
  "Minor blues turnaround": "The flat-VI7 slides down to V7: the classic dark turnaround of the minor blues.",
  "Minor roots cycle": "A gentle minor i–iv–v cycle: earthy and meditative.",
  "Folk minor turn": "Minor home, the relative major and the flat-VII: an old folk-song shape.",
  "Minor rocking cadence": "Minor home and the iv, then a soft major V: a cradle that rocks back and forth.",
};

// Families: the harmonic language, groove, arrangement and mix of a style.
// p: [tokens, name]. level: triad | seventh | lush | add9 | power.
const F = (o) => o;
export const FAMILIES = {
  jazz: F({ label: "Jazz", level: "lush", arc: "jam", swing: 66, keys: ["F", "Bb", "Eb"], groove: "swung eighths (about 66%) over a ride-cymbal pulse and brushed snare", bass: "a walking upright bass outlining every chord", voicing: "in rootless jazz voicings", mix: "natural and live, a warm club room, every player in their own space on the stage", colors: ["tritone", "secondary", "quartal"],
    major: [["ii V I vi", "ii–V–I turnaround"], ["I vi ii V", "I–vi–ii–V rhythm changes"], ["iii VI:7 ii V", "iii–VI7–ii–V"], ["iv bVII:7 I I", "Backdoor cadence"]], minor: [["ii:dim V i i", "Minor ii–V–i"], ["i iv ii:dim V", "Minor turnaround"], ["i bIII iv bVII", "Velvet minor loop"]] }),
  soul: F({ label: "Soul and R&B", level: "lush", arc: "song", swing: 54, keys: ["Eb", "Ab", "Db"], groove: "a loose, behind-the-beat pocket with ghost notes on the snare", bass: "a melodic, round bass sliding between chord tones", voicing: "in rich extended voicings", mix: "warm and intimate, the voice close and silky, the bass deep and round", colors: ["tritone", "walkdown", "suspension", "borrowedIv"],
    major: [["IV iii ii I", "Neo-soul fall"], ["I vi ii V", "Silky turnaround"], ["I iii IV iv", "Lift and sigh"]], minor: [["i iv bVII bIII", "Minor ii–V into the relative major"], ["ii:dim V i i", "Minor ii–V–i"], ["i bIII iv bVII", "Velvet minor loop"]] }),
  gospel: F({ label: "Gospel", level: "lush", arc: "song", swing: 60, keys: ["Ab", "Db", "Eb"], groove: "a rolling 12/8 shuffle or a swung backbeat with handclaps", bass: "a moving bass line full of passing notes", voicing: "in rich gospel voicings", mix: "a big church room, the choir wide, the organ warm, the lead voice upfront", colors: ["gospelPassing", "lift", "walkdown"],
    major: [["IV iii vi ii V:9sus4", "Gospel walk-down"], ["I I:7 IV iv", "1–4 with a sigh"], ["I vi ii V", "Silky turnaround"]], minor: [["i iv ii:dim V", "Minor gospel cadence"], ["i bVI bIII bVII", "Minor epic loop"], ["i iv bVII bIII", "Minor ii–V into the relative major"]] }),
  motown: F({ label: "60s soul", level: "triad", arc: "song", swing: null, keys: ["C", "F", "Bb"], groove: "a steady backbeat on 2 and 4 with tambourine on every beat", bass: "a busy, melodic bass dancing around the roots", voicing: "in bright, punchy voicings", mix: "bright and punchy, tambourine and handclaps forward, the bass melodic and upfront", colors: ["secondary", "walkdown", "lift"],
    major: [["I vi IV V", "50s progression"], ["I IV I V", "Country backbone"], ["I IV V IV", "Three-chord blast"]], minor: [["i iv bVII bIII", "Minor ii–V into the relative major"], ["i bVI bIII bVII", "Minor drift"], ["i iv V i", "Minor cadence with a major V"]] }),
  lofi: F({ label: "Lo-fi", level: "lush", arc: "loop", swing: 58, keys: ["F", "Eb", "Bb", "D"], groove: "lazy swung 16ths around 58% swing, the drums sitting slightly behind the beat", bass: "a soft, round bass on the roots, sliding into each change", voicing: "in warm close-voiced 7ths and 9ths", mix: "tape-warm and soft, the drums gently rounded, keys wide, the bass round and centered", colors: ["tritone", "borrowedIv", "walkdown", "suspension"],
    major: [["IV iii ii I", "Neo-soul fall"], ["I vi ii V", "Silky turnaround"], ["ii V I I", "Lazy ii–V–I"]], minor: [["i iv bVII bIII", "Minor ii–V into the relative major"], ["i bVI bIII bVII", "Minor drift"], ["i iv i iv", "Two-chord minor vamp"], ["i bIII iv bVII", "Velvet minor loop"]] }),
  hiphop: F({ label: "Boom bap", level: "seventh", arc: "hiphop", swing: 55, keys: ["F", "C", "G", "A"], groove: "a head-nodding boom-bap pocket, swung 16ths around 55%, kick and snare hard on the grid", bass: "a heavy bass doubling the root of each chord", voicing: "as a warm, chopped soul loop", mix: "punchy and dusty, the drums upfront, the sample warm and slightly filtered, the bass heavy and centered", colors: ["borrowedIv", "walkdown", "dorian", "harmonicV"],
    major: [["ii V I vi", "Soul turnaround"], ["IV iii ii I", "Neo-soul fall"], ["I vi ii V", "Silky turnaround"]], minor: [["i iv i iv", "Two-chord minor vamp"], ["i bVI i bVI", "Minor to flat-VI"], ["i bVII bVI V", "Andalusian descent"]] }),
  trap: F({ label: "Trap and drill", level: "triad", arc: "hiphop", swing: null, keys: ["C#", "F", "G", "A"], groove: "a half-time backbeat with rolling triplet hi-hats and 808 glides", bass: "an 808 following the root of each chord with long glides", voicing: "as dark, sparse chords up high, leaving room for the 808", mix: "the 808 and kick loud and centered, the hats crisp and wide, the vocal upfront with short delay throws", colors: ["harmonicV", "phrygian", "pedal"],
    major: [["vi IV I V", "Axis from the minor"], ["I V vi IV", "Four-chord axis"], ["IV V iii vi", "Royal road"]], minor: [["i bVI i bVI", "Minor to flat-VI"], ["i iv bVI V", "Harmonic-minor bells"], ["i bII i bII", "Phrygian menace"]] }),
  pop: F({ label: "Pop", level: "triad", arc: "song", swing: null, keys: ["C", "G", "D", "A"], groove: "a tight, modern groove with a punchy kick and crisp claps", bass: "a punchy bass locked to the kick", voicing: "in clean, bright voicings", mix: "polished and bright, the vocal upfront and centered, wide synths, a tight low end", colors: ["lift", "borrowedIv", "suspension", "deceptive"],
    major: [["I V vi IV", "Four-chord axis"], ["vi IV I V", "Axis from the minor"], ["I vi IV V", "50s progression"]], minor: [["i bVI bIII bVII", "Minor epic loop"], ["i bVII bVI bVII", "Aeolian pendulum"], ["i iv bVII bIII", "Minor cycle"]] }),
  jpop: F({ label: "J-pop and K-pop", level: "seventh", arc: "song", swing: null, keys: ["Eb", "Ab", "F"], groove: "a bright, bouncing groove with a busy, melodic bass", bass: "a busy, melodic bass line", voicing: "in bright seventh-chord voicings", mix: "glossy and bright, the vocal sparkling on top, the band tight and full", colors: ["secondary", "lift", "deceptive"],
    major: [["IV V iii vi", "Royal road"], ["I V vi iii IV I IV V", "Canon progression"], ["vi IV I V", "Axis from the minor"]], minor: [["i bVI bVII i", "Heroic minor climb"], ["i bVI bIII bVII", "Minor epic loop"], ["i iv bVII bIII", "Minor cycle"]] }),
  future: F({ label: "Future bass", level: "lush", arc: "edm", swing: null, keys: ["F", "Ab", "C"], groove: "half-time drums with bouncy hats under big sidechained chord swells", bass: "a sub doubling each chord root", voicing: "as huge, detuned chords that pump with the kick", mix: "huge and wide, the chords pumping with sidechain, crisp drums, shimmering highs", colors: ["suspension", "lift"],
    major: [["IV V iii vi", "Royal road"], ["I V vi IV", "Four-chord axis"], ["vi IV I V", "Axis from the minor"]], minor: [["i bVI bIII bVII", "Minor epic loop"], ["i bVI bVII i", "Heroic minor climb"], ["i bVII bVI bVII", "Aeolian pendulum"]] }),
  dream: F({ label: "Dream pop and shoegaze", level: "add9", arc: "song", swing: null, keys: ["D", "E", "A"], groove: "a hazy, steady pulse with soft, roomy drums", bass: "a simple, sustained bass on the roots", voicing: "in shimmering, open add9 voicings", mix: "hazy and wide, guitars and synths washed in reverb, the vocal soft and blended in", colors: ["borrowedIv", "suspension", "pedal"],
    major: [["I IV vi IV", "Floating loop"], ["I iii IV iv", "Lift and sigh"], ["I V/3 vi IV", "Descending ballad line"]], minor: [["i bVI bIII bVII", "Minor drift"], ["i bVII bVI bVII", "Aeolian pendulum"], ["i iv i iv", "Two-chord minor vamp"]] }),
  ballad: F({ label: "Ballad", level: "triad", arc: "ballad", swing: null, keys: ["C", "Bb", "Eb", "D"], groove: "a slow, spacious pulse that grows into a big half-time backbeat", bass: "a bass line walking down by step under the chords", voicing: "in open, ringing voicings", mix: "spacious and emotional, the lead voice upfront with a long reverb, the band swelling behind it", colors: ["walkdown", "lift", "deceptive", "borrowedIv"],
    major: [["I V/3 vi IV", "Descending ballad line"], ["vi IV I V", "Axis from the minor"], ["I vi IV V", "50s progression"]], minor: [["i bVI bIII bVII", "Minor epic loop"], ["i bVII bVI V", "Andalusian descent"], ["i iv bVII bIII", "Minor cycle"]] }),
  club: F({ label: "House and garage", level: "lush", arc: "edm", swing: 54, keys: ["A", "F", "G", "D"], groove: "a four-on-the-floor kick, offbeat open hats and swinging 16th shakers", bass: "a syncopated bass bouncing between the kicks", voicing: "as short, warm ninth-chord stabs", mix: "a punchy kick with sidechained pads breathing around it, wide hats, a deep, warm bass", colors: ["dorian", "suspension", "pedal"],
    major: [["I IV vi V", "Piano-house uplift"], ["ii V I vi", "Soul turnaround"], ["IV iii ii I", "Neo-soul fall"]], minor: [["i iv i iv", "Two-chord minor vamp"], ["i bVII bVI bVII", "Aeolian pendulum"], ["i IV i IV", "Dorian vamp"]] }),
  disco: F({ label: "Disco", level: "seventh", arc: "groove", swing: null, keys: ["A", "E", "G"], groove: "four-on-the-floor with open hats on the offbeats and a busy octave bass", bass: "a bouncing octave bass", voicing: "in bright seventh chords with lush string swells", mix: "bright and lush, strings wide, the bass punchy and upfront, the hats sizzling", colors: ["dorian", "secondary", "walkdown"],
    major: [["ii V I vi", "Disco turnaround"], ["I vi ii V", "Silky turnaround"], ["IV V iii vi", "Royal road"]], minor: [["i iv bVII bIII", "Minor ii–V into the relative major"], ["i IV i IV", "Dorian vamp"], ["i bVII bVI bVII", "Aeolian pendulum"]] }),
  techno: F({ label: "Techno", level: "seventh", arc: "edm", swing: null, keys: ["A", "F", "D", "G"], groove: "relentless straight 16ths with a kick on every beat", bass: "a rolling, sustained bass pulse on the home note", voicing: "as a hypnotic chord whose filter slowly opens", mix: "deep and hypnotic, a dry, punchy kick, long reverb throws on the stabs", colors: ["pedal", "phrygian", "quartal"],
    major: [["I IV I IV", "Two-chord lift"], ["I:sus2 IV I:sus2 IV", "Open sus loop"], ["I bVII I bVII", "Mixolydian rock"]], minor: [["i i bII i", "Pedal with a Phrygian rub"], ["i iv i iv", "Two-chord minor vamp"], ["i bVI bVII i", "Heroic minor climb"]] }),
  trance: F({ label: "Trance and EDM", level: "triad", arc: "edm", swing: null, keys: ["A", "F", "D", "B"], groove: "a driving four-on-the-floor with a rolling 16th bass and offbeat hats", bass: "a rolling offbeat bass", voicing: "as wide supersaw chords", mix: "huge and wide, sidechained supersaws, crisp drums, long reverb tails", colors: ["suspension", "pedal", "lift"],
    major: [["vi IV I V", "Axis from the minor"], ["I V vi IV", "Four-chord axis"], ["IV V iii vi", "Royal road"]], minor: [["i bVI bIII bVII", "Minor epic loop"], ["i bVII bVI bVII", "Aeolian pendulum"], ["i bVI bVII i", "Heroic minor climb"]] }),
  bass: F({ label: "Drum and bass and dubstep", level: "triad", arc: "edm", swing: null, keys: ["F", "E", "G", "A"], groove: "breakbeats at double time with a half-time weight under them", bass: "a heavy sub rolling on the root", voicing: "as dark pads behind the breaks", mix: "a heavy sub and punchy breaks upfront, the pads wide and dark behind them", colors: ["phrygian", "pedal", "harmonicV"],
    major: [["I IV vi V", "Bright roller"], ["vi IV I V", "Axis from the minor"], ["I V vi IV", "Four-chord axis"]], minor: [["i bVI i bVI", "Minor to flat-VI"], ["i bII i bII", "Phrygian menace"], ["i bVI bIII bVII", "Minor epic loop"]] }),
  liquid: F({ label: "Liquid drum and bass", level: "lush", arc: "edm", swing: 54, keys: ["F", "Ab", "Eb"], groove: "rolling, swung breakbeats at double time", bass: "a smooth, rolling sub", voicing: "as lush, wide pads", mix: "smooth and wide, rolling breaks, lush pads and a warm, round sub", colors: ["suspension", "tritone", "borrowedIv"],
    major: [["IV iii ii I", "Neo-soul fall"], ["I vi ii V", "Silky turnaround"], ["I iii IV iv", "Lift and sigh"]], minor: [["i bVI bIII bVII", "Minor drift"], ["i iv bVII bIII", "Minor ii–V into the relative major"], ["i bVII bVI bVII", "Aeolian pendulum"]] }),
  synthwave: F({ label: "Synthwave", level: "triad", arc: "song", swing: null, keys: ["A", "F", "D", "E"], groove: "a steady, driving 80s beat with a gated snare", bass: "a pulsing eighth-note analog bass", voicing: "as glowing analog synth chords", mix: "wide and neon, gated reverb on the snare, analog synths shimmering in stereo", colors: ["mediant", "suspension", "pedal"],
    major: [["I V vi IV", "Four-chord axis"], ["vi IV I V", "Axis from the minor"], ["IV V iii vi", "Royal road"]], minor: [["i bVI bIII bVII", "Minor epic loop"], ["i bVII bVI bVII", "Aeolian pendulum"], ["i bVI bVII i", "Heroic minor climb"]] }),
  funk: F({ label: "Funk", level: "seventh", arc: "groove", swing: 52, keys: ["E", "A", "D", "G"], groove: "tight 16th-note syncopation with everything landing on the one", bass: "a syncopated slap bass locked to the kick", voicing: "as tight ninth-chord stabs", mix: "tight and dry, bass and drums locked together, the horns punchy, the guitar scratchy and bright", colors: ["dorian", "quartal", "tritone"],
    major: [["I:9 IV:9 I:9 IV:9", "Dominant-ninth vamp"], ["I:9 bVII:9 I:9 bVII:9", "Mixolydian funk vamp"], ["ii:m7 V:9 ii:m7 V:9", "ii–V funk vamp"]], minor: [["i:m7 IV:9 i:m7 IV:9", "Dorian funk vamp"], ["i:m7 bVII:7 i:m7 bVII:7", "Minor funk vamp"], ["i:m9 iv:m9 i:m9 iv:m9", "Two-chord minor vamp"]] }),
  rock: F({ label: "Rock", level: "triad", arc: "rock", swing: null, keys: ["E", "A", "D", "G"], groove: "driving straight eighths with a big backbeat", bass: "a driving eighth-note bass on the roots", voicing: "as ringing open chords and riffs", mix: "live-room drums, guitars doubled wide left and right, the bass locked to the kick", colors: ["mixolydian", "suspension", "lift"],
    major: [["I bVII IV I", "Mixolydian rock"], ["I V vi IV", "Four-chord axis"], ["I IV V IV", "Three-chord blast"]], minor: [["i bVII bVI bVII", "Aeolian pendulum"], ["i bIII bVII IV", "Dorian rock"], ["i bVI bIII bVII", "Minor epic loop"]] }),
  punk: F({ label: "Punk", level: "power", arc: "rock", swing: null, keys: ["E", "A", "D"], groove: "fast, straight eighths with a relentless backbeat", bass: "eighth-note bass pumping the roots", voicing: "as fast power chords", mix: "raw and loud, guitars thick and wide, drums slamming", colors: ["lift", "mixolydian"],
    major: [["I V vi IV", "Four-chord axis"], ["I IV V IV", "Three-chord blast"], ["I bVII IV I", "Mixolydian rock"]], minor: [["i bVI bIII bVII", "Minor epic loop"], ["i bVII bVI bVII", "Aeolian pendulum"], ["i bVI bVII i", "Heroic minor climb"]] }),
  metal: F({ label: "Metal", level: "power", arc: "rock", swing: null, keys: ["E", "D", "C", "B"], groove: "palm-muted chugs and double-kick bursts", bass: "a distorted bass locked to the guitars", voicing: "as crushing palm-muted power chords", mix: "tight and crushing, guitars doubled wide, the kick clicky and precise, the bass grinding underneath", colors: ["phrygian", "harmonicV", "pedal"],
    major: [["I bVII IV I", "Mixolydian rock"], ["I bVI bVII I", "Mixed-mode climb"], ["I bVII bVI bVII", "Mixed-mode pendulum"]], minor: [["i bVI bVII i", "Heroic minor climb"], ["i bII i bVII", "Phrygian riff"], ["i bVI bIII bVII", "Minor epic loop"]] }),
  blues: F({ label: "Blues", level: "seventh", arc: "jam", swing: 64, keys: ["E", "A", "G", "Bb"], groove: "a lazy shuffle with a swung backbeat", bass: "a walking shuffle bass", voicing: "as gritty dominant-seventh chords", mix: "warm and live, amp grit on the guitar, a natural room around the band", colors: ["tritone", "walkdown", "secondary"],
    major: [["I:7 IV:7 I:7 V:7 IV:7 I:7", "12-bar blues (compressed)"], ["I:7 IV:7 I:7 I:7", "Slow blues vamp"], ["I:9 IV:9 V:9 IV:9", "Jump blues"]], minor: [["i:m7 iv:m7 i:m7 V:7 iv:m7 i:m7", "Minor blues"], ["i:m7 iv:m7 bVI:7 V:7", "Minor blues turnaround"], ["i:m9 iv:m9 i:m9 iv:m9", "Two-chord minor vamp"]] }),
  bossa: F({ label: "Bossa nova", level: "lush", arc: "jam", swing: null, keys: ["F", "C", "D"], groove: "a gentle bossa clave with brushed snare and a soft, syncopated guitar", bass: "a gentle two-feel bass on roots and fifths", voicing: "in soft, extended bossa voicings", mix: "intimate and soft, nylon guitar and voice close, brushes gentle in the room", colors: ["tritone", "secondary", "walkdown"],
    major: [["I:maj7 II:7 ii:m7 bII:7", "Bossa float"], ["ii V I vi", "ii–V–I turnaround"], ["I vi ii V", "Silky turnaround"]], minor: [["i iv ii:dim V", "Minor turnaround"], ["ii:dim V i i", "Minor ii–V–i"], ["i iv bVII bIII", "Minor ii–V into the relative major"]] }),
  latin: F({ label: "Reggaeton and Latin urban", level: "triad", arc: "song", swing: null, keys: ["A", "C#", "F#", "B"], groove: "the dembow rhythm: boom, ch-boom, chick", bass: "a deep bass on the roots", voicing: "as moody, sustained chords", mix: "heavy and punchy, the kick and dembow snare upfront, the bass deep, the vocal dry and close", colors: ["harmonicV", "suspension"],
    major: [["I V vi IV", "Four-chord axis"], ["vi IV I V", "Axis from the minor"], ["IV V iii vi", "Royal road"]], minor: [["i bVI bIII bVII", "Minor epic loop"], ["i iv bVII bIII", "Minor cycle"], ["i bVII bVI V", "Andalusian descent"]] }),
  salsa: F({ label: "Salsa, bachata and cumbia", level: "triad", arc: "song", swing: null, keys: ["A", "D", "G", "C"], groove: "a syncopated clave pattern with congas and a piano montuno", bass: "an anticipated tumbao bass landing just before the beat", voicing: "as a syncopated piano montuno", mix: "bright and lively, the percussion wide, piano and horns punchy, the bass warm", colors: ["harmonicV", "secondary"],
    major: [["I IV V IV", "Bright I–IV–V"], ["ii V I I", "Lazy ii–V–I"], ["I IV I V", "Country backbone"]], minor: [["i iv V i", "Minor cadence with a major V"], ["i bVII bVI V", "Andalusian descent"], ["i iv bVII bIII", "Minor cycle"]] }),
  island: F({ label: "Reggae and dancehall", level: "triad", arc: "song", swing: null, keys: ["A", "G", "C", "E"], groove: "a one-drop beat with the guitar skank on the offbeats", bass: "a deep, melodic bass singing between the beats", voicing: "as offbeat skank chords", mix: "deep and roomy, the bass heavy and round, the skank crisp, echoes trailing off the snare", colors: ["dorian", "walkdown", "suspension"],
    major: [["I IV V IV", "Skanking I–IV–V"], ["I IV I V", "Roots cycle"], ["I vi IV V", "50s progression"]], minor: [["i bVII i bVII", "Minor roots vamp"], ["i iv i iv", "Two-chord minor vamp"], ["i iv v i", "Minor roots cycle"]] }),
  afro: F({ label: "Afrobeats and amapiano", level: "seventh", arc: "song", swing: 53, keys: ["A", "Bb", "F", "G"], groove: "a syncopated afro rhythm with a steady kick and interlocking percussion", bass: "a bouncy, syncopated bass", voicing: "as bright, interlocking guitar and key patterns", mix: "warm and bouncy, the percussion wide, the bass round and upfront, the vocal bright", colors: ["dorian", "suspension", "walkdown"],
    major: [["I vi ii V", "Afro-soul cycle"], ["I IV vi V", "Sunny loop"], ["IV V iii vi", "Royal road"]], minor: [["i iv bVII bIII", "Minor ii–V into the relative major"], ["i bVII bVI bVII", "Aeolian pendulum"], ["i bVI bIII bVII", "Minor drift"]] }),
  country: F({ label: "Country and Americana", level: "triad", arc: "song", swing: null, keys: ["G", "D", "A", "E"], groove: "a steady train-beat or a light backbeat with brushes", bass: "a two-step bass alternating roots and fifths", voicing: "as open, strummed chords", mix: "natural and close, acoustic guitars and pedal steel upfront, a warm room", colors: ["secondary", "walkdown", "lift"],
    major: [["I IV I V", "Country backbone"], ["I V vi IV", "Four-chord axis"], ["I IV V I", "Classic cadence"]], minor: [["i bVII bVI V", "Andalusian descent"], ["i bVI bIII bVII", "Minor epic loop"], ["i iv V i", "Minor cadence with a major V"]] }),
  folk: F({ label: "Folk", level: "triad", arc: "folk", swing: null, keys: ["G", "D", "C", "A"], groove: "a gentle fingerpicked or strummed pulse", bass: "the guitar's thumb picking the bass notes", voicing: "in open-string chords", mix: "natural and intimate, the guitar and voice close, a soft room around them", colors: ["walkdown", "suspension", "borrowedIv"],
    major: [["I V/3 vi IV", "Descending ballad line"], ["vi IV I V", "Axis from the minor"], ["I IV I V", "Country backbone"]], minor: [["i bVII bVI bVII", "Aeolian pendulum"], ["i bVII bVI V", "Andalusian descent"], ["i bIII bVII i", "Folk minor turn"]] }),
  cinematic: F({ label: "Film and trailer", level: "triad", arc: "cinematic", swing: null, keys: ["D", "C", "E", "A"], groove: "a pulsing string ostinato building under the melody", bass: "low strings and brass holding long, deep roots", voicing: "in wide, open orchestral voicings", mix: "concert-hall depth, strings wide, brass center, percussion big and far back", colors: ["mediant", "picardy", "pedal", "neapolitan", "harmonicV"],
    major: [["I bVI I bVI", "Chromatic mediants"], ["I V vi IV", "Four-chord axis"], ["I bVII IV I", "Adventure lift"]], minor: [["i bVI bIII bVII", "Minor epic loop"], ["i iv bVI V", "Harmonic-minor cadence"], ["i bVI bVII i", "Heroic minor climb"]] }),
  classical: F({ label: "Classical", level: "triad", arc: "cinematic", swing: null, keys: ["D", "G", "C", "F"], groove: "a flowing, rubato pulse", bass: "a bass line moving by step and by fifth", voicing: "with careful four-part voice leading", mix: "natural concert-hall acoustics, every instrument in its true place", colors: ["neapolitan", "picardy", "secondary", "walkdown", "deceptive"],
    major: [["I V vi iii IV I IV V", "Canon progression"], ["vi ii V I", "Circle of fifths"], ["I IV V I", "Classic cadence"]], minor: [["i iv V i", "Minor cadence"], ["i bVI bIII bVII", "Minor epic loop"], ["i bVII bVI V", "Andalusian descent"]] }),
  ambient: F({ label: "Ambient", level: "lush", arc: "ambient", swing: null, keys: ["C", "D", "F", "G"], groove: "beatless, a slow breathing pulse", bass: "a sustained pedal on the home note", voicing: "in spread, slowly overlapping voicings", mix: "wide, soft and deep, long reverbs, every sound given room to breathe", colors: ["pedal", "quartal", "suspension"],
    major: [["I IV I IV", "Two-chord float"], ["I:maj9 II:add9 I:maj9 II:add9", "Lydian float"], ["I IV vi IV", "Floating loop"]], minor: [["i bVI i bVI", "Minor float"], ["i iv i iv", "Two-chord minor vamp"], ["i bIII bVII i", "Folk minor turn"]] }),
  lullaby: F({ label: "Lullaby", level: "triad", arc: "lullaby", swing: null, keys: ["F", "C", "G", "Bb"], groove: "a gentle rocking sway in 3/4 or 6/8", bass: "soft root notes", voicing: "as soft, simple chords", mix: "soft and close, gentle highs, a warm, cozy room", colors: ["walkdown", "suspension"],
    major: [["I IV I V", "Cradle cadence"], ["I vi IV V", "50s progression"], ["I IV vi IV", "Floating loop"]], minor: [["i iv V i", "Minor cradle"], ["i bVI bIII bVII", "Minor drift"], ["i iv i V", "Minor rocking cadence"]] }),
  chiptune: F({ label: "Chiptune and game", level: "triad", arc: "game", swing: null, keys: ["C", "A", "D", "E"], groove: "fast, bouncing arpeggios over a punchy 8-bit drum loop", bass: "a bouncing triangle-wave bass", voicing: "as fast arpeggiated triads", mix: "bright and punchy 8-bit channels, crisp square waves, a little stereo echo", colors: ["mediant", "lift", "harmonicV"],
    major: [["I V vi IV", "Four-chord axis"], ["I bVII IV I", "Adventure lift"], ["IV V iii vi", "Royal road"]], minor: [["i bVI bVII i", "Heroic minor climb"], ["i bVI bIII bVII", "Minor epic loop"], ["i iv bVI V", "Harmonic-minor bells"]] }),
};

const FAMILY_OF = {
  "g-bebop": "jazz", "g-cool-jazz": "jazz", "g-jazz-fusion": "jazz", "g-smooth-jazz": "jazz",
  "g-neo-soul": "soul", "g-alt-rnb": "soul", "g-90s-rnb": "soul", "g-contemporary-rnb": "soul", "g-city-pop": "soul",
  "g-gospel": "gospel", "g-motown-soul": "motown",
  "g-lofi-hiphop": "lofi", "g-lofi-game": "lofi", "g-jazz-rap": "lofi", "g-chillwave": "lofi", "g-vaporwave": "lofi", "g-bedroom-pop": "lofi", "g-downtempo": "lofi", "g-trip-hop": "lofi", "g-cloud-rap": "lofi",
  "g-boom-bap": "hiphop", "g-soul-sample-rap": "hiphop", "g-g-funk": "hiphop",
  "g-trap": "trap", "g-drill-uk": "trap", "g-drill-ny": "trap", "g-phonk": "trap", "g-drift-phonk": "trap", "g-rage": "trap", "g-latin-trap": "trap", "g-grime": "trap", "g-memphis-rap": "trap",
  "g-synth-pop": "pop", "g-dance-pop": "pop", "g-electropop": "pop", "g-hyperpop": "pop", "g-indie-pop": "pop", "g-k-pop": "jpop", "g-j-pop": "jpop",
  "g-dream-pop": "dream", "g-shoegaze": "dream", "g-post-rock": "dream", "g-power-ballad": "ballad",
  "g-house": "club", "g-deep-house": "club", "g-tech-house": "club", "g-afro-house": "club", "g-acid-house": "club", "g-uk-garage": "club", "g-2-step": "club", "g-footwork": "club", "g-jersey-club": "club",
  "g-nu-disco": "disco", "g-disco": "disco", "g-boogie": "disco",
  "g-techno": "techno", "g-minimal-techno": "techno", "g-electro": "techno", "g-idm": "techno", "g-breakbeat": "techno",
  "g-trance": "trance", "g-progressive-house": "trance", "g-hardstyle": "trance", "g-future-bass": "future",
  "g-dnb": "bass", "g-jungle": "bass", "g-dubstep": "bass", "g-liquid-dnb": "liquid", "g-synthwave": "synthwave",
  "g-funk": "funk", "g-afrobeat-70s": "funk",
  "g-classic-rock": "rock", "g-alt-rock": "rock", "g-indie-rock": "rock", "g-grunge": "rock", "g-surf-rock": "rock", "g-prog-rock": "rock",
  "g-punk": "punk", "g-pop-punk": "punk", "g-heavy-metal": "metal", "g-metalcore": "metal",
  "g-delta-blues": "blues", "g-chicago-blues": "blues", "g-bossa-nova": "bossa",
  "g-reggaeton": "latin", "g-dembow": "latin", "g-baile-funk": "latin", "g-salsa": "salsa", "g-bachata": "salsa", "g-cumbia": "salsa",
  "g-reggae": "island", "g-roots-dub": "island", "g-dancehall": "island", "g-soca": "island",
  "g-afrobeats": "afro", "g-highlife": "afro", "g-amapiano": "afro",
  "g-country": "country", "g-outlaw-country": "country", "g-bluegrass": "country", "g-americana": "country", "g-indie-folk": "folk",
  "g-film-score": "cinematic", "g-epic-trailer": "cinematic", "g-romantic-orchestral": "cinematic",
  "g-baroque": "classical", "g-minimalist-classical": "classical", "g-neoclassical-piano": "classical",
  "g-ambient": "ambient", "g-lullaby": "lullaby", "g-chiptune": "chiptune",
  "g-new-age": "ambient", "g-sound-bath": "ambient", "g-dark-ambient": "ambient", "g-celtic-folk": "folk",
  "us-sleep": "ambient", "us-meditation": "ambient", "us-film-trailer": "cinematic", "us-game-loop": "chiptune", "us-boss-battle": "chiptune", "us-study": "lofi", "us-cafe": "bossa", "us-first-dance": "ballad", "us-yoga": "ambient",
  "mo-meditative": "ambient", "mo-sleepy": "lullaby", "mo-spiritual": "ambient", "mo-cinematic-awe": "cinematic", "mo-reverent": "ambient",
};
const FAMILY_WORDS = [
  [/\b(lo-?fi|chillhop)\b/, "lofi"], [/\b(trap|drill|phonk)\b/, "trap"], [/\bboom[- ]?bap|hip[- ]?hop|\brap\b/, "hiphop"],
  [/\b(liquid)\b/, "liquid"], [/drum (?:and|&|n) bass|\b(dnb|jungle|dubstep)\b/, "bass"], [/\b(deep house|house|garage)\b/, "club"],
  [/\b(techno)\b/, "techno"], [/\b(trance|edm|rave)\b/, "trance"], [/\b(synthwave|retrowave|outrun)\b/, "synthwave"], [/\bfuture bass\b/, "future"],
  [/\b(disco)\b/, "disco"], [/\b(funk|funky)\b/, "funk"], [/\b(gospel)\b/, "gospel"], [/\b(neo[- ]?soul|r&b|rnb|soul)\b/, "soul"],
  [/\b(jazz|bebop|swing)\b/, "jazz"], [/\b(blues)\b/, "blues"], [/\b(bossa)\b/, "bossa"], [/\b(reggaeton|dembow)\b/, "latin"],
  [/\b(salsa|bachata|cumbia|latin)\b/, "salsa"], [/\b(reggae|dancehall|dub|soca)\b/, "island"], [/\b(afro\w*|amapiano|highlife)\b/, "afro"],
  [/\b(metal|metalcore)\b/, "metal"], [/\b(punk)\b/, "punk"], [/\b(rock|grunge)\b/, "rock"], [/\b(country|bluegrass|americana)\b/, "country"],
  [/\b(folk|acoustic|singer-songwriter)\b/, "folk"], [/\b(lullaby)\b/, "lullaby"], [/\b(chiptune|8-bit|video game|boss battle)\b/, "chiptune"],
  [/\b(trailer|cinematic|film score|epic|orchestral)\b/, "cinematic"], [/\b(classical|baroque|sonata|nocturne)\b/, "classical"],
  [/\b(ambient|meditation|sleep|drone)\b/, "ambient"], [/\b(k-?pop|j-?pop|anime)\b/, "jpop"], [/\b(dream pop|shoegaze)\b/, "dream"],
  [/\b(ballad)\b/, "ballad"], [/\b(pop)\b/, "pop"],
];
/** The harmonic family of a song: its first genre, else a use case or mood that implies one, else words, else pop. */
export function familyOf(chipIds, text = "") {
  const ids = chipIds || [];
  const g = ids.find((id) => id.startsWith("g-") && FAMILY_OF[id]) || ids.find((id) => id.startsWith("us-") && FAMILY_OF[id]) || ids.find((id) => id.startsWith("mo-") && FAMILY_OF[id]);
  if (g) return FAMILY_OF[g];
  const t = String(text || "").toLowerCase();
  const w = FAMILY_WORDS.find(([re]) => re.test(t));
  return w ? w[1] : "pop";
}

// ---------- colour moves ----------
export const COLORS = {
  borrowedIv: { mode: "major", label: "Borrowed minor iv", prompt: "a borrowed minor iv chord adding a bittersweet sigh before the chorus", why: "Borrowing the minor iv from the parallel minor key puts a moment of longing inside a major song." },
  picardy: { mode: "minor", label: "Picardy third", prompt: "the final chord turning major for a ray of light at the very end", why: "Ending a minor piece on a major chord is a centuries-old trick: the last chord glows." },
  lift: { mode: "any", label: "Whole-step lift", prompt: "the last chorus lifting a whole step higher", why: "A key change up a whole step for the final chorus gives an instant rush of new energy." },
  pedal: { mode: "any", label: "Pedal point", prompt: "a pedal bass holding the home note under the intro while the chords move above it", why: "A held bass note under changing chords builds tension while the ear stays anchored at home." },
  suspension: { mode: "any", label: "Suspensions", prompt: "suspended chords resolving on the downbeat of each chorus", why: "A sus2 or sus4 holds back the third, so its resolution lands like a sigh of relief." },
  deceptive: { mode: "major", label: "Deceptive cadence", prompt: "a deceptive cadence landing on the minor vi just before the last chorus", why: "The ear expects home after V; landing on vi instead keeps the song open and emotional." },
  tritone: { mode: "any", label: "Tritone substitution", prompt: "a tritone-substitute dominant sliding chromatically into the home chord", why: "Swapping V7 for the dominant a tritone away makes the bass slide down a half step into home." },
  mediant: { mode: "any", label: "Chromatic mediant", prompt: "a chromatic-mediant shift to a major chord a third away for a cinematic swell", why: "Two major chords a third apart share one note but feel worlds apart: pure film-score wonder." },
  phrygian: { mode: "minor", label: "Phrygian flat-II", prompt: "a dark half-step rub up to the flat-II chord for menace", why: "The flat-II sits a half step above home: the darkest, most menacing chord in minor." },
  dorian: { mode: "minor", label: "Dorian IV", prompt: "the chorus swapping in the bright major IV of the Dorian mode", why: "Raising the 6th turns the minor iv into a major IV: still minor, but cool and hopeful." },
  secondary: { mode: "major", label: "Secondary dominant", prompt: "a secondary dominant (the V of V) pushing hard into the chorus", why: "Borrowing the dominant of V makes the V chord feel like a destination and adds drive." },
  walkdown: { mode: "any", label: "Walking bass line", prompt: "a stepwise bass line walking down beneath the chords", why: "When the bass moves by step, even simple chords sound connected and singable." },
  mixolydian: { mode: "major", label: "Flat-VII lift", prompt: "the bright flat-VII chord borrowed from Mixolydian for an anthemic lift", why: "The flat-VII borrowed from Mixolydian is rock's favourite swagger chord." },
  quartal: { mode: "any", label: "Quartal voicings", prompt: "airy quartal voicings stacked in fourths", why: "Chords built from stacked fourths sound open and modern, floating between major and minor." },
  gospelPassing: { mode: "major", label: "Gospel passing chords", prompt: "gospel passing chords sliding between the main chords", why: "Chromatic and diminished passing chords connect the main chords like a choir walking up the aisle." },
  neapolitan: { mode: "minor", label: "Neapolitan sixth", prompt: "a Neapolitan flat-II chord right before the final cadence", why: "The flat-II before V is the classical composer's darkest pre-cadence colour." },
  harmonicV: { mode: "minor", label: "Harmonic-minor V", prompt: "a major V chord from the harmonic minor pulling hard back home", why: "Raising the 7th makes the V major, so the leading tone pulls strongly back to the minor home." },
};

// ---------- solfeggio ----------
// Intentions are the traditional labels of the solfeggio set, used here as a creative choice of tuning,
// never as a health claim.
export const SOLFEGGIO = [
  { hz: 174, syllable: "", name: "Foundation", intent: "grounding and calm" },
  { hz: 285, syllable: "", name: "Renewal", intent: "renewal and freshness" },
  { hz: 396, syllable: "UT", name: "Release", intent: "letting go" },
  { hz: 417, syllable: "RE", name: "Change", intent: "change and new beginnings" },
  { hz: 528, syllable: "MI", name: "Love", intent: "love and transformation" },
  { hz: 639, syllable: "FA", name: "Connection", intent: "connection and harmony between people" },
  { hz: 741, syllable: "SOL", name: "Expression", intent: "expression and clarity" },
  { hz: 852, syllable: "LA", name: "Intuition", intent: "intuition and inner vision" },
  { hz: 963, syllable: "", name: "Unity", intent: "oneness and wonder" },
];
export const SOLFEGGIO_HZ = SOLFEGGIO.map((s) => s.hz);
export const solfeggio = (hz) => SOLFEGGIO.find((s) => s.hz === +hz) || null;

/** Tune so that frequency `hz` lands on pitch class `pc` (nearest octave): the A4 reference and the shift in cents. */
export function tuneAs(hz, pc) {
  const mf = midiOfHz(hz);
  let midi = Math.round(mf);
  const off = ((midi % 12) - pc + 12) % 12; // semitones above the wanted pitch class
  midi -= off > 6 ? off - 12 : off;
  if (Math.abs(mf - midi) > 0.5 && Math.abs(mf - (midi + 12)) < Math.abs(mf - midi)) midi += 12;
  if (Math.abs(mf - (midi - 12)) < Math.abs(mf - midi)) midi -= 12;
  const c = (mf - midi) * 100;
  return { midi, cents: c, aRef: A440 * 2 ** (c / 1200), octave: Math.floor(midi / 12) - 1, name: PC_NAMES[pc] };
}
/** The note a frequency is closest to (at A=440), and the tuning that makes it exact. */
export const tuneFor = (hz) => tuneAs(hz, ((Math.round(midiOfHz(hz)) % 12) + 12) % 12);

const TRIAD = (minor) => [[0, "home note", 0, 0], [7, "fifth", 6, 4], [minor ? 3 : 4, "third", 10, 2]];
/** Best solfeggio frequency for a key: it lands on the home note, fifth or third with the smallest retune. */
export function matchSolfeggio(keyName, only = null) {
  const k = keyOf(keyName); if (!k) return null;
  let best = null;
  for (const s of SOLFEGGIO) {
    if (only && s.hz !== only) continue;
    for (const [iv, degree, pen, steps] of TRIAD(k.minor)) {
      const t = tuneAs(s.hz, (k.pc + iv) % 12);
      const score = Math.abs(t.cents) + pen;
      if (!best || score < best.score) best = { ...t, name: spell(k.root, steps, iv), sol: s, degree, score };
    }
  }
  return best;
}

const MOOD_HZ = {
  174: ["mo-sleepy", "us-sleep", "g-lullaby", "mo-grounded"],
  285: ["mo-innocent", "mo-whimsical", "mo-carefree"],
  396: ["mo-melancholic", "mo-heartbroken", "mo-lonely", "mo-brooding", "mo-aggressive", "mo-defiant", "mo-anxious", "mo-menacing", "mo-ominous", "mo-chaotic"],
  417: ["mo-determined", "mo-urgent", "mo-hopeful", "mo-triumphant", "mo-majestic"],
  528: ["mo-romantic", "mo-tender", "mo-joyful", "mo-euphoric", "mo-sensual", "us-first-dance"],
  639: ["mo-nostalgic", "mo-wistful", "mo-bittersweet", "mo-cozy", "mo-yearning", "mo-chill", "mo-grateful"],
  741: ["mo-playful", "mo-swagger"],
  852: ["mo-mysterious", "mo-dreamy", "mo-eerie", "mo-haunting", "mo-psychedelic", "mo-otherworldly"],
  963: ["mo-spiritual", "mo-meditative", "mo-cinematic-awe", "us-meditation", "mo-peaceful", "mo-reverent"],
};
/** A frequency whose traditional intention fits the song's mood (528 Hz when nothing points elsewhere). */
export function hzForMood(chipIds) {
  const ids = chipIds || [];
  // a use case says the most (sleep, meditation, first dance), then a lullaby, then the first mood
  for (const pass of [/^us-/, /^g-/, /^mo-/]) for (const id of ids) if (pass.test(id)) for (const [hz, list] of Object.entries(MOOD_HZ)) if (list.includes(id)) return +hz;
  return 528;
}
/** Frequencies for an album: a ladder up the solfeggio scale, centred on 528 Hz, then back down for long albums. */
export function solfeggioLadder(n) {
  n = Math.max(1, Math.round(n || 1));
  if (n <= 9) { const start = Math.max(0, Math.min(9 - n, 4 - Math.floor((n - 1) / 2))); return SOLFEGGIO_HZ.slice(start, start + n); }
  const out = [];
  for (let i = 0; out.length < n; i++) { const p = i % 16; out.push(SOLFEGGIO_HZ[p < 9 ? p : 16 - p]); }
  return out;
}
export const CONCERT_PITCH = ["tu-a440", "tu-a432", "tu-a415", "ke-432hz"];

// ---------- major or minor ----------
const MINOR_MOODS = new Set(["mo-melancholic", "mo-brooding", "mo-menacing", "mo-haunting", "mo-lonely", "mo-ominous", "mo-aggressive", "mo-defiant", "mo-anxious", "mo-chaotic", "mo-heartbroken", "mo-mysterious", "mo-eerie", "mo-yearning", "mo-bittersweet", "mo-wistful", "mo-sensual", "mo-swagger", "mo-urgent", "mo-determined", "mo-cinematic-awe", "mo-otherworldly", "g-dark-ambient"]);
const MAJOR_MOODS = new Set(["mo-euphoric", "mo-triumphant", "mo-playful", "mo-hopeful", "mo-joyful", "mo-carefree", "mo-peaceful", "mo-meditative", "mo-cozy", "mo-sleepy", "mo-chill", "mo-spiritual", "mo-romantic", "mo-tender", "mo-nostalgic", "mo-innocent", "mo-dreamy", "mo-whimsical", "mo-psychedelic", "mo-grounded", "mo-reverent", "mo-grateful", "mo-majestic"]);
const MINOR_KEY_CHIPS = ["ke-a-minor", "ke-e-minor", "ke-b-minor", "ke-d-minor", "ke-g-minor", "ke-c-minor", "ke-cs-minor", "ke-fs-minor", "ke-natural-minor", "ke-harmonic-minor", "ke-melodic-minor", "ke-dorian", "ke-phrygian", "ke-phrygian-dominant", "ke-locrian", "ke-minor-penta"];
const MAJOR_KEY_CHIPS = ["ke-c-major", "ke-g-major", "ke-d-major", "ke-f-major", "ke-bb-major", "ke-eb-major", "ke-e-major", "ke-a-major", "ke-major-scale", "ke-lydian", "ke-mixolydian", "ke-major-penta"];
/** Minor or major when the key is Auto: key/scale buttons first, then the mood, then the style. */
export function autoMinor(chipIds, family) {
  const ids = chipIds || [];
  if (ids.some((id) => MINOR_KEY_CHIPS.includes(id))) return true;
  if (ids.some((id) => MAJOR_KEY_CHIPS.includes(id))) return false;
  for (const id of ids) { if (MINOR_MOODS.has(id)) return true; if (MAJOR_MOODS.has(id)) return false; }
  return (FAMILIES[family]?.defMode || (["trap", "hiphop", "club", "disco", "techno", "trance", "bass", "synthwave", "funk", "metal", "latin", "salsa", "cinematic", "chiptune"].includes(family) ? "minor" : "major")) === "minor";
}

// ---------- orchestration ----------
// role: low | rhythm | chords | lead | counter | air | drone | texture | fx. reg: where it sits.
const ROLE_RULES = [
  [/^(ba-|or-double-bass|or-tuba|wo-log-drum|or-contrabassoon)/, "low", "low (sub and bass)"],
  [/^(wo-didgeridoo|wo-tanpura|wo-shruti-box|sy-ambient-drone)/, "drone", "low to mid (a held drone)"],
  [/^(dr-reverse-cymbal|dr-crash-swell|sy-noise-riser|sy-orch-hit|or-trailer-braams|sy-shepard)/, "fx", "full range (transitions)"],
  [/^(dr-mark-tree|wo-(singing-bowls|crystal-bowls|gong|temple-bells|wind-chimes)|or-(choir|boys-choir|chant-choir|tremolo-strings|string-harmonics|sul-ponticello)|sy-(juno-pad|analog-pad|bell-pad|mellotron-choir|d50|granular)|gt-(shoegaze|ebow)|pr-)/, "air", "high (air and shimmer)"],
  [/^wo-(rainstick|ocean-drum)/, "texture", "high (texture)"],
  [/^(dr-|or-(timpani|staccato-strings)|wo-(tabla|darbuka|talking-drum|bodhran|dhol|mridangam|riq|udu|shekere|bombo|berimbau))/, "rhythm", "full range (rhythm)"],
  [/^(sy-(minimoog-lead|arp-odyssey|acid-lead|portamento-lead|hoover|chiptune|sync-lead|sine-lead|theremin|vocoder|talk-box|ms20|sh101|ondes-martenot|wavetable-growl)|kb-melodica|gt-tremolo-picking)/, "lead", "high (lead)"],
  [/^(sy-(pluck|arp|dx7-bells|modular-bleeps|trance-gate)|kb-(celesta|music-box|toy-piano|glass-harmonica|prepared-piano)|or-(pizzicato|glockenspiel|marimba|xylophone|crotales|vibraphone|harp|tubular-bells|col-legno|church-bells)|wo-(kalimba|mbira|kora|balafon|steel-pan|koto|guzheng|santoor|qanun|hang-drum|tongue-drum|cimbalom|kantele|valiha|celtic-harp|gamelan))/, "counter", "high (sparkle)"],
  [/^or-solo-cello/, "lead", "low-mid (warm tenor)"],
  [/^(or-(solo-violin|solo-viola|flute|oboe|clarinet|cor-anglais|alto-sax|tenor-sax|muted-trumpet|trumpet-fanfare|flugelhorn|alto-flute|euphonium|piccolo))/, "lead", "mid to high (melody)"],
  [/^(or-(bari-sax|bassoon|bass-clarinet|trombone))/, "counter", "low-mid (deep counter-line)"],
  [/^(or-(brass-section|french-horns)|sy-(prophet-brass|cs80|obxa|chord-stabs))/, "counter", "mid (stabs and swells)"],
  [/^(gt-(funk-scratch|wah|reggae-skank|highlife|math-tapping|palm-mute))/, "rhythm", "mid (rhythm guitar)"],
  [/^(gt-(slide|rock-solo|blues-licks|surf|fuzz|flamenco|resonator|pedal-steel)|wo-(sitar|bansuri|shehnai|shakuhachi|erhu|pipa|oud|bouzouki|ney|duduk|baglama|charango|pan-flute|bagpipes|tin-whistle|uilleann-pipes|hurdy-gurdy|balalaika|banjo|mandolin|fiddle|harmonica|bandoneon|dulcimer|sarangi|sarod|veena|guqin|dizi|hulusi|gayageum|morin-khuur|kamancheh|zurna|ngoni|krar|nyckelharpa|hardanger-fiddle|quena|native-flute|recorder|lute|zither|shamisen|lap-steel|throat))/, "lead", "mid (melody)"],
  [/^(or-|sy-|kb-|gt-|wo-)/, "chords", "mid (harmony)"],
];
const ROLE_ORDER = ["low", "chords", "lead", "counter", "drone", "air", "rhythm", "texture", "fx"];
const PROPER = /^(?:[A-Z0-9][A-Z0-9-]+\b|[A-Z][a-z]*-[A-Z0-9]|French|Celtic|Tibetan|Native|Indian|Hawaiian|Alpine|Chinese|Mongolian|Swedish|Norwegian|Finnish|Andean|Punjabi|Carnatic|Renaissance|Hardanger|Hammond|Rhodes|Wurlitzer|Juno|Jupiter|Prophet|Minimoog|Moog|Korg|Roland|Mellotron|Clavinet|Farfisa|Linn|LinnDrum|Simmons|Elektron|Oberheim|Akai|Alesis|Reese|Taurus|Amen|Think|Cuban|Spanish|Arabic|Irish|African|Appalachian|Uilleann|Bağlama|Gamelan|Korean|Japanese|Persian|Turkish|Balinese|Andalusian|Shepard|Saraswati)\b/;
/** A pad label as it reads mid-sentence ("Lush strings" → "lush strings", "Rhodes" stays). */
export const inSentence = (label) => (PROPER.test(label) ? label : label.charAt(0).toLowerCase() + label.slice(1));

/** Who plays what: each instrument pad gets a role and a register. */
export function orchestrate(chipIds, catalog, { vocals = "auto", family = "pop" } = {}) {
  const fam = FAMILIES[family] || FAMILIES.pop;
  const parts = [];
  for (const id of chipIds || []) {
    const c = catalog?.byId?.get(id);
    if (!c || !["drums", "bass", "synths", "keys", "guitars", "orchestral", "world"].includes(c.cat)) continue;
    const rule = ROLE_RULES.find(([re]) => re.test(id));
    parts.push({ id, label: c.label, name: inSentence(c.label), role: rule ? rule[1] : "chords", register: rule ? rule[2] : "mid (harmony)", group: c.group });
  }
  // one lead: the voice when there is singing; otherwise the first lead-capable instrument
  const leads = parts.filter((p) => p.role === "lead");
  if (vocals === "vocals") for (const p of leads) p.role = "counter";
  else if (leads.length > 1) for (const p of leads.slice(1)) p.role = "counter";
  if (vocals !== "vocals" && !parts.some((p) => p.role === "lead")) { const c = parts.find((p) => p.role === "chords" || p.role === "counter"); if (c && parts.filter((p) => p.role === "chords").length > 1) c.role = "lead"; }
  for (const p of parts) p.does = agree(DOES[p.role](p, fam), isPlural(p.label));
  return parts.sort((a, b) => ROLE_ORDER.indexOf(a.role) - ROLE_ORDER.indexOf(b.role));
}
/** "Lush strings" and "Congas" are plural; "Rhodes", "808 sub bass" and "CS-80 brass" are not. */
export const isPlural = (label) => { const w = String(label).trim().split(/\s+/).pop().toLowerCase(); return w === "timpani" || (/[^s]s$/.test(w) && !/^(rhodes|chorus|kirtans|anglais|tres)$/.test(w)); };
/** Make the first verb agree: "carries the chords" → "carry the chords" for a plural subject. */
function agree(phrase, plural) {
  if (!plural) return phrase;
  return phrase.replace(/^(\w+)/, (v) => (/ies$/.test(v) ? v.slice(0, -3) + "y" : /(sh|ch|x|ss)es$/.test(v) ? v.slice(0, -2) : v.replace(/s$/, "")));
}
const DOES = {
  low: () => "owns the low end",
  chords: (p, fam) => `carries the chords ${fam.voicing}`,
  lead: (p) => (/strings|cello|violin|viola|sax|trumpet|flute|oboe|clarinet|horn|anglais|fiddle|erhu|sarangi|kamancheh|duduk|ney\b|quena|dizi|bansuri|shakuhachi|whistle|pipes|euphonium|ondes|theremin/i.test(p.label) ? "sings the lead melody" : "plays the lead melody"),
  counter: (p) => (/bell|glock|celesta|music box|kalimba|harp|pizz|marimba|xylo|vibra|crotale|pluck|arp|cimbalom|kantele|tongue drum|koto|guzheng/i.test(p.label) ? "adds sparkling counter-lines up high" : "answers with counter-melodies"),
  drone: () => "holds a soft drone on the home note",
  air: () => "adds air and shimmer on top",
  rhythm: () => "drives the rhythm",
  texture: () => "weaves texture in the background",
  fx: () => "marks the big transitions",
};

// ---------- arrangement ----------
const PLANS = {
  clip: [["Intro", 2], ["Hook", 8], ["Ending", 2]],
  "1m": [["Intro", 4], ["Verse", 8], ["Chorus", 8], ["Outro", 4]],
  "2m": [["Intro", 4], ["Verse 1", 8], ["Chorus", 8], ["Verse 2", 8], ["Chorus", 8], ["Outro", 4]],
  full: [["Intro", 8], ["Verse 1", 16], ["Pre-Chorus", 4], ["Chorus", 8], ["Verse 2", 16], ["Pre-Chorus", 4], ["Chorus", 8], ["Bridge", 8], ["Final chorus", 8], ["Outro", 8]],
};
const EDM_PLANS = {
  clip: [["Build", 4], ["Drop", 8]], "1m": [["Intro", 8], ["Build", 8], ["Drop", 16]],
  "2m": [["Intro", 16], ["Build", 8], ["Drop", 16], ["Breakdown", 8], ["Build", 8], ["Drop", 16]],
  full: [["Intro", 16], ["Build", 16], ["Drop", 32], ["Breakdown", 16], ["Build", 16], ["Final drop", 32], ["Outro", 16]],
};
const ENERGY = { Intro: 2, Verse: 3, "Verse 1": 3, "Verse 2": 3.5, "Pre-Chorus": 4, Chorus: 5, Hook: 5, Bridge: 2.5, "Final chorus": 5, Outro: 1.5, Ending: 1.5, Build: 3.5, Drop: 5, "Final drop": 5, Breakdown: 2 };
const ARC = {
  song: (o) => `It opens intimate on ${o.bed} alone, the drums land with the first chorus, the bridge strips back, and the last chorus ${o.lift}`,
  ballad: (o) => `It opens on ${o.bed} alone, grows verse by verse, swells into a full final chorus that ${o.liftShort}, and ends on a long held chord`,
  edm: (o) => `It opens with ${o.bed} filtered low over light percussion, a riser builds into a full drop, a breakdown leaves the chords alone, then a second build lands a bigger final drop`,
  loop: (o) => `It drifts in on ${o.bed} alone, the drums enter after four bars, a short break lets the chords breathe, then the loop returns and fades on the last chord`,
  hiphop: (o) => o.vocals ? `A short intro on ${o.bed}, the beat drops for the first verse, the hook hits hard, a stripped-down bridge, then a final hook with ad-libs` : `A short intro on ${o.bed}, the beat drops in, the main theme hits hard, a stripped-down break, then a final theme with extra layers`,
  cinematic: (o) => `It begins on a quiet low pedal, layers in ${o.bed} through a long crescendo, peaks with the full ensemble, then resolves softly`,
  ambient: (o) => `It unfolds slowly from a single held tone into ${o.bed}, soft layers swelling and receding like breath, then dissolves back into the tone`,
  jam: () => "The band states the head, opens up for solos over the changes, then returns to the head and tags the ending",
  rock: () => "A riff-driven intro, tight verses, a big open chorus, a solo over the bridge, and a final double chorus",
  folk: (o) => `It starts with ${o.bed} alone, adds harmonies and light percussion as it goes, and closes on a gentle final chord`,
  groove: () => "It locks into the groove from the first bar, adds stabs and fills each section, drops to bass and drums for a breakdown, then rebuilds to the full band",
  lullaby: (o) => `It sways gently from the first note, a soft melody over ${o.bed}, quieter with each verse, ending on a hushed final chord`,
  game: () => "A bold intro fanfare, the main theme looping with rising energy, a bridge that shifts the colour, and the theme returning to loop seamlessly",
};
// Album tracks get an arc that fits their place on the record.
const ROLE_ARC = {
  opener: (o) => `It fades in slowly on ${o.bed}, introduces the album's sound piece by piece, and lands the full groove halfway through`,
  title: () => "It builds in two big waves, the second bigger than the first, with the motif ringing out over the peak",
  slow: (o) => `It stays sparse and close, ${o.bed} carrying the first verse almost alone, and swells gently only in the last chorus`,
  peak: () => "It hits hard from the first bar, climbs through a long riser into the biggest moment of the album, and ends on a cut-off hit",
  closer: () => "It begins full and slowly strips away layer by layer, ending on the home chord ringing out",
};
const cap = (s) => (s ? s.charAt(0).toUpperCase() + s.slice(1) : s);
const SLOW_WORDS = /\b(slow|slower|slow jam|laid-?back|downtempo|lazy|sleepy|half-?time|ballad)\b/i;
const FAST_WORDS = /\b(fast|faster|uptempo|up-tempo|high-energy|energetic|hype|frantic|double-?time|rave)\b/i;
const MIX_DEFAULT = "clean and balanced, every part in its own space";

// ---------- blueprint ----------
function hash(s) { let h = 2166136261; for (const ch of String(s)) { h ^= ch.codePointAt(0); h = Math.imul(h, 16777619); } return h >>> 0; }
const joinList = (xs) => (xs.length <= 1 ? xs.join("") : xs.slice(0, -1).join(", ") + " and " + xs[xs.length - 1]);

/**
 * The musical blueprint of a song.
 * state: a Studio state (chips, key, bpm, length, vocals, solfeggio, solTone, progPick, depth...).
 * opts: { hz } a fixed solfeggio frequency (album ladder), { blendMode } "single" | "fusion" | "journey".
 */
export function blueprint(state, catalog, opts = {}) {
  const ids = state.chips || [];
  // In a fusion each genre has a job: the lead sets the arc, the "chords" genre the harmony,
  // the "drums" genre the groove and the "textures" genre the mix.
  const R = opts.genreRoles || {};
  const famOf = (id) => (id && FAMILY_OF[id]) || null;
  const family = famOf(R.lead) || familyOf(ids, `${state.brief ?? ""} ${state.query ?? ""}`);
  const fam = FAMILIES[family];
  const hFamily = famOf(R.harmony) || family, hFam = FAMILIES[hFamily];
  const gFam = FAMILIES[famOf(R.rhythm) || family];
  const mFam = FAMILIES[famOf(R.texture) || family];
  const instrumental = state.vocals === "instrumental" || ids.includes("vo-instrumental");
  const vocals = instrumental ? "instrumental" : state.vocals === "vocals" || ids.some((id) => id.startsWith("vo-") && !id.startsWith("vo-lang-") && id !== "vo-instrumental") ? "vocals" : "auto";
  const seed = hash([ids.filter((id) => /^(g-|mo-|us-)/.test(id)).join(","), String(state.brief ?? state.query ?? "").trim().toLowerCase()].join("|"));
  const chipKey = ids.map((id) => KEY_CHIPS[id]).find(Boolean) || "";
  const userKey = keyOf(state.key) || keyOf(chipKey);

  // solfeggio: which frequency, and does it set the key?
  const solSetting = String(state.solfeggio ?? "auto");
  const concert = ids.find((id) => CONCERT_PITCH.includes(id));
  let sol = null;
  const wantHz = opts.hz || (/^\d+$/.test(solSetting) ? +solSetting : null);
  const solOn = solSetting !== "off" && !(concert && !wantHz);
  let minor = userKey ? userKey.minor : autoMinor(ids, hFamily);
  let key;
  if (userKey) {
    key = userKey;
    if (solOn) {
      const m = matchSolfeggio(key.name, wantHz);
      if (m && (!wantHz || Math.abs(m.cents) <= 60)) sol = { ...m, keySet: false };
      else if (wantHz) { const t = tuneFor(wantHz); sol = { ...t, sol: solfeggio(wantHz), degree: "", keySet: false }; }
    }
  } else if (solOn) {
    const hz = wantHz || hzForMood(ids);
    const t = tuneFor(hz);
    key = keyOf(keyName(pcOf(t.name), minor));
    sol = { ...t, name: key.root, sol: solfeggio(hz), degree: "home note", keySet: true };
  } else {
    const roots = hFam.keys || ["C"];
    key = keyOf(keyName(pcOf(roots[seed % roots.length]), minor));
  }
  minor = key.minor;

  // the scale: a mode button wins, else natural major or minor
  const MINORISH = ["dorian", "phrygian", "phrygianDominant", "harmonicMinor", "melodicMinor", "locrian"];
  const scaleId = ids.map((id) => SCALE_CHIPS[id]).find((sc) => sc && MINORISH.includes(sc) === minor) || (minor ? "minor" : "major");
  const scale = { id: scaleId, label: SCALES[scaleId].label, notes: scaleNotes(key.root, scaleId) };

  // progression and colour
  const list = hFam[minor ? "minor" : "major"]?.length ? hFam[minor ? "minor" : "major"] : FAMILIES.pop[minor ? "minor" : "major"];
  const pick = ((state.progPick ?? 0) + seed) % list.length;
  const [tokens, progName] = list[pick];
  const chords = tokens.split(/\s+/).map((t) => chordAt(key, t, hFam.level)).filter(Boolean);
  const has = (re) => tokens.split(/\s+/).some((t) => re.test(t));
  const already = { lift: ids.some((id) => /key-change/.test(id)), phrygian: has(/^bII/), dorian: has(/^IV/), harmonicV: has(/^V(:|$|\/)/), walkdown: has(/\//), mixolydian: has(/^bVII/), secondary: has(/^(VI|II|III):7/), borrowedIv: has(/^iv/) || ids.includes("ke-modal-mix"), mediant: has(/^bVI$/) && has(/^I$/) && tokens.split(/\s+/).length <= 4 && !has(/^(IV|V|vi)/) };
  const colorIds = (hFam.colors || []).filter((c) => (COLORS[c].mode === "any" || (COLORS[c].mode === "minor") === minor) && !already[c]);
  const colorId = colorIds.length ? colorIds[((seed >>> 3) + (state.progPick ?? 0)) % colorIds.length] : null;
  const color = colorId ? { id: colorId, ...COLORS[colorId] } : null;

  // tuning
  let tuning = { aRef: A440, label: "Standard tuning (A4 = 440 Hz)" };
  if (sol) {
    const drone = state.solTone !== false && !!sol.degree;
    tuning = { aRef: sol.aRef, label: `A4 = ${fmtHz(sol.aRef)} Hz`, hz: sol.sol.hz, sol: sol.sol, note: sol.name, octave: sol.octave, degree: sol.degree, cents: sol.cents, drone, keySet: sol.keySet };
  } else if (concert) {
    const ref = { "tu-a440": 440, "tu-a432": 432, "tu-a415": 415, "ke-432hz": 432 }[concert];
    tuning = { aRef: ref, label: `A4 = ${ref} Hz (from your tuning button)` };
  }

  // orchestration, groove, arrangement, mix
  const parts = orchestrate(ids, catalog, { vocals, family: hFamily });
  const bpm = state.bpm || null;
  // the tempo: yours, else the lead genre's typical tempo (lower for "slow", higher for "fast")
  const leadChip = [R.lead, ...ids].map((id) => id && catalog?.byId?.get(id)).find((c) => c && c.cat === "genre" && c.bpm);
  let tempoAuto = null;
  if (!bpm && leadChip) {
    const [lo, hi] = leadChip.bpm, words = `${state.brief ?? ""} ${state.query ?? ""}`;
    const at = SLOW_WORDS.test(words) || ids.includes("us-sleep") ? 0.2 : FAST_WORDS.test(words) ? 0.8 : 0.5;
    tempoAuto = Math.round((lo + (hi - lo) * at) / 2) * 2;
  }
  const tempo = bpm || tempoAuto;
  const plan = (fam.arc === "edm" ? EDM_PLANS : PLANS)[state.length] || PLANS["2m"];
  const secLen = (bars) => (tempo ? bars * 4 * 60 / tempo : null);
  let t = 0;
  const sections = plan.map(([name, bars]) => { const s = { name, bars, start: tempo ? t : null, end: tempo ? t + secLen(bars) : null, energy: ENERGY[name] ?? 3 }; if (tempo) t += secLen(bars); return s; });
  const bedPart = parts.find((p) => p.role === "chords") || parts.find((p) => p.role === "counter" || p.role === "lead");
  const bed = bedPart ? `the ${bedPart.name}` : "the chords";
  const lift = color?.id === "lift" ? "lifts a whole step higher" : vocals === "vocals" ? "opens up with stacked harmonies" : "returns bigger with every layer in";
  const arc = (ROLE_ARC[opts.albumRole] || ARC[fam.arc])({ bed, vocals: vocals === "vocals", lift, liftShort: color?.id === "lift" ? "lifts a whole step" : "brings every layer in" });
  const swing = gFam.swing && !ids.some((id) => id.startsWith("gr-")) ? gFam.swing : null;

  return {
    family, familyLabel: fam.label, key: key.name, keyRoot: key.root, minor, keySet: !!sol?.keySet, scale,
    progression: { name: progName, why: WHY[progName] || "", chords, level: hFam.level, family: hFamily, familyLabel: hFam.label },
    color, tuning, sol: sol ? { hz: sol.sol.hz, name: sol.sol.name, syllable: sol.sol.syllable, intent: sol.sol.intent, note: sol.name, octave: sol.octave, degree: sol.degree, aRef: sol.aRef, cents: sol.cents, drone: tuning.drone } : null,
    parts, groove: gFam.groove, swing, bassLine: gFam.bass, voicing: hFam.voicing, sections, arc, mix: mFam.mix || MIX_DEFAULT, vocals, bpm, tempo, tempoAuto,
    options: list.length,
  };
}

// ---------- prompt sentences ----------
/** The Maestro sentences for a prompt (each without a final period). */
export function maestroLines(bp, state, catalog, { harmony = true, roles = true, arc = true, mix = true } = {}) {
  const ids = state.chips || [];
  const has = (cat) => ids.some((id) => catalog?.byId?.get(id)?.cat === cat);
  const out = {};
  if (harmony) out.harmony = harmonySentence(bp);
  if (roles) {
    const pick = [];
    const by = (r) => bp.parts.find((p) => p.role === r && !pick.includes(p));
    for (const r of ["low", "chords", "lead"]) { const p = by(r); if (p) pick.push(p); }
    const extra = by("counter") || by("drone") || by("air") || by("rhythm");
    if (extra) pick.push(extra);
    if (pick.length >= 2) out.roles = cap(joinList(pick.map((p) => `the ${p.name} ${p.does}`)));
  }
  const structureSet = has("structure") || state.timestamps;
  if (arc && !structureSet && state.length !== "clip") out.arc = bp.arc;
  if (mix && !has("production")) out.mix = `Mix: ${bp.mix}`;
  if (bp.sol) out.tuning = tuningSentence(bp);
  return out;
}

/** Chord names for a sentence: repeats folded ("Fm9 – Bb13 – Ebmaj9"), two-chord loops as a vamp. */
export function chordLine(chords) {
  const names = chords.map((c) => c.name).filter((n, i, a) => i === 0 || n !== a[i - 1]);
  if (names.length === 2 || (names.length === 4 && names[0] === names[2] && names[1] === names[3])) return { vamp: true, names: names.slice(0, 2), text: `${names[0]} and ${names[1]}` };
  return { vamp: false, names, text: names.join(" – ") };
}
/** "The chords move Fm9 – Dbmaj7 – Abmaj7 – Eb6, with ..." (or "vamp between Cm9 and Fm9"). */
export function harmonySentence(bp, { color = true, swing = true } = {}) {
  const L = chordLine(bp.progression.chords);
  return `The chords ${L.vamp ? "vamp between" : "move"} ${L.text}${color && bp.color ? `, with ${bp.color.prompt}` : ""}${swing && bp.swing ? `, swung at about ${bp.swing}%` : ""}`;
}

/** The solfeggio sentence: the concert pitch, the exact note, and the soft tone if it fits the key. */
export function tuningSentence(bp) {
  const s = bp.sol; if (!s) return "";
  const where = s.degree === "home note" ? `the home note ${s.note}` : s.degree ? `${s.note}, the ${s.degree},` : s.note;
  return `Solfeggio tuning: A4 = ${fmtHz(s.aRef)} Hz, so ${where} rings at exactly ${s.hz} Hz${s.drone ? `, over a soft, sustained ${s.hz} Hz sine tone` : ""}`;
}

/** Plain lines for Claude: the blueprint as a brief. */
export function maestroBrief(bp) {
  const lines = [
    `Style family: ${bp.familyLabel}. Key: ${bp.key}${bp.keySet ? " (set by the solfeggio frequency)" : ""}. Scale: ${bp.scale.label} (${bp.scale.notes.join(" ")}).`,
    `Progression (${bp.progression.name}): ${bp.progression.chords.map((c) => `${c.name} (${c.roman})`).join(" – ")}.${bp.color ? ` Colour move: ${bp.color.prompt}.` : ""}`,
    `Groove: ${bp.groove}${bp.swing ? `, swing about ${bp.swing}%` : ""}. Bass: ${bp.bassLine}.`,
    bp.parts.length ? `Roles: ${bp.parts.map((p) => `${p.label} = ${p.role} (${p.register})`).join("; ")}.` : "",
    `Arc: ${bp.arc}.`,
    `Mix: ${bp.mix}.`,
    bp.sol ? `Solfeggio: ${bp.sol.hz} Hz (${bp.sol.name}${bp.sol.syllable ? `, ${bp.sol.syllable}` : ""}). Include this sentence word for word: "${tuningSentence(bp)}."` : "Solfeggio: off.",
  ];
  return lines.filter(Boolean).join("\n");
}

// ---------- voicing for playback ----------
/** MIDI notes for each chord: a bass note plus smoothly voice-led upper notes (closest to the previous chord). */
export function voiceProgression(chords, { low = 52, high = 76 } = {}) {
  let prev = null;
  return chords.map((c) => {
    const bassPc = pcOf(c.bass || c.root);
    const bass = 36 + ((bassPc - 0 + 12) % 12); // C2..B2
    const pcs = [...new Set(c.notes.map(pcOf))].slice(0, 5);
    let best = null;
    for (let rot = 0; rot < pcs.length; rot++) {
      for (let base = low; base < low + 12; base++) {
        const order = pcs.slice(rot).concat(pcs.slice(0, rot));
        const notes = []; let n = base;
        for (const pc of order) { while ((n % 12 + 12) % 12 !== pc) n++; notes.push(n); n++; }
        if (notes[0] !== base || notes[notes.length - 1] > high) continue;
        const centre = notes.reduce((a, b) => a + b, 0) / notes.length;
        const cost = prev ? notes.reduce((s, x) => s + Math.min(...prev.map((p) => Math.abs(p - x))), 0) : Math.abs(centre - 64);
        if (!best || cost < best.cost) best = { notes, cost };
      }
    }
    prev = best ? best.notes : prev;
    return { bass, notes: best ? best.notes : [60, 64, 67] };
  });
}

/** Chord symbols written in a prompt ("The chords move Fm9 – Dbmaj7 ..."), read back for the Deep dive. */
export function chordsInPrompt(prompt) {
  const t = String(prompt || "");
  const v = /chords vamp between ([A-G][^\s,.]*) and ([A-G][^\s,.]*)/i.exec(t);
  if (v) return [v[1], v[2], v[1], v[2]].map(parseChord).filter(Boolean);
  const m = /(?:chords|progression|harmony)(?: move| moves|:)\s+(?:through\s+)?([A-G][^.;]*?)(?:,\s*(?:with|swung|then|and)\b|[.;]|$)/i.exec(t);
  if (!m) return [];
  return m[1].split(/\s*(?:[–—]|-(?=\s)|→|->|,)\s*/).map((x) => parseChord(x.trim())).filter(Boolean);
}

/** Read the solfeggio sentence back out of a prompt: {hz, aRef, note, degree, tone} or null. */
export function solfeggioFromPrompt(prompt) {
  const m = /Solfeggio tuning:\s*A4 = ([\d.]+) Hz, so (?:the home note )?([A-G](?:#|b)?)(?:, the (third|fifth),)? rings at exactly (\d{3}) Hz(, over a soft)?/i.exec(String(prompt || ""));
  if (!m) return null;
  return { hz: +m[4], aRef: +m[1], note: m[2], degree: m[3] || (/the home note/i.test(m[0]) ? "home note" : ""), tone: !!m[5] };
}

const DEGREE = { 0: "I", 1: "bII", 2: "II", 3: "bIII", 4: "III", 5: "IV", 6: "#IV", 7: "V", 8: "bVI", 9: "VI", 10: "bVII", 11: "VII" };
const MINOR_Q = /^(m|m6|m7|m9|m11|madd9|mmaj7|m7b5|dim|dim7)$/;
/** Roman numeral and job of any chord in a key (for chords read out of a prompt). */
export function romanOf(c, key) {
  const k = typeof key === "string" ? keyOf(key) : key;
  if (!c || !k) return { roman: "", fn: "" };
  const iv = (pcOf(c.root) - k.pc + 12) % 12;
  let r = DEGREE[iv].replace("b", "♭").replace("#", "♯");
  if (MINOR_Q.test(c.q)) r = r.toLowerCase();
  const suf = c.q === "dim" ? "°" : c.q === "m7b5" ? "ø7" : c.q === "dim7" ? "°7" : suffix(c.q).replace(/^m(?=[0-9(]|$)/, "");
  return { roman: r + suf, fn: functionOf(iv, k.minor, !MINOR_Q.test(c.q)) };
}
