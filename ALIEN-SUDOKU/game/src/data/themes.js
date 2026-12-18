/* ============================================================
   Lineup themes. Every glyph lineup (symbol set) has its own
   colors, display font, board style and backdrop. The active
   theme is applied as CSS custom properties on <html> plus a
   data-theme attribute for a few style-specific rules
   (see styles/themes.css).

   rgb values are "r, g, b" strings so CSS can add alpha:
   rgba(var(--c1-rgb), 0.4).
   c1 = primary accent, c2 = secondary, c3 = highlight/info, c4 = selection.
   ============================================================ */

export const THEMES = {
  encounters: {
    name: 'Close Encounters',
    tagline: 'Neon signals from the night sky',
    style: 'neon',
    font: "'Orbitron', 'Space Grotesk', system-ui, sans-serif",
    rgb: { c1: '57, 255, 156', c2: '180, 107, 255', c3: '95, 240, 255', c4: '255, 92, 246', panel: '16, 6, 38', deep: '8, 2, 22' },
    bg: '#05010f',
    text: '#eafff4',
    textDim: '#b9b3d4',
    cellBg: '#170a33',
    cellFixed: '#0d0520',
    cellUser: '#24104a',
    line: 'rgba(180, 107, 255, 0.28)',
    lineStrong: 'rgba(57, 255, 156, 0.7)',
    radius: { board: '14px', btn: '12px' },
    glow: 1,
    backdrop: 'space/nebula-pink.webp',
    overlay: 'radial-gradient(ellipse at center, rgba(5,1,15,.15) 0%, rgba(5,1,15,.62) 90%)',
    stars: ['#ffffff', '#7cffc4', '#d9a7ff', '#5ff0ff'],
    hero: 2,
  },
  fleet: {
    name: 'Space Fleet',
    tagline: 'Mission control, all systems go',
    style: 'tech',
    font: "'Exo 2', 'Space Grotesk', system-ui, sans-serif",
    rgb: { c1: '255, 138, 61', c2: '110, 150, 215', c3: '170, 225, 255', c4: '255, 214, 90', panel: '12, 20, 36', deep: '6, 11, 22' },
    bg: '#050a14',
    text: '#eef4ff',
    textDim: '#a7b6cf',
    cellBg: '#0f1a2e',
    cellFixed: '#08111f',
    cellUser: '#16263f',
    line: 'rgba(110, 150, 215, 0.3)',
    lineStrong: 'rgba(255, 138, 61, 0.75)',
    radius: { board: '6px', btn: '6px' },
    glow: 0.45,
    backdrop: 'space/moon-planet.webp',
    overlay: 'linear-gradient(180deg, rgba(5,10,20,.35), rgba(5,10,20,.7))',
    stars: ['#ffffff', '#cfe3ff', '#ffd7a8'],
    hero: 1,
  },
  planets: {
    name: 'Planets',
    tagline: 'A grand tour of the solar system',
    style: 'soft',
    font: "'Orbitron', 'Space Grotesk', system-ui, sans-serif",
    rgb: { c1: '255, 176, 72', c2: '92, 140, 255', c3: '120, 220, 255', c4: '255, 110, 150', panel: '18, 10, 32', deep: '9, 5, 18' },
    bg: '#070512',
    text: '#fff6ea',
    textDim: '#c4b8cf',
    cellBg: '#1a1030',
    cellFixed: '#0e0820',
    cellUser: '#281a45',
    line: 'rgba(92, 140, 255, 0.28)',
    lineStrong: 'rgba(255, 176, 72, 0.7)',
    radius: { board: '20px', btn: '16px' },
    glow: 0.7,
    backdrop: 'space/ringed-planet.webp',
    overlay: 'radial-gradient(ellipse at 50% 30%, rgba(7,5,18,.1) 0%, rgba(7,5,18,.66) 85%)',
    stars: ['#ffffff', '#ffe2b0', '#a9c4ff'],
    hero: 6,
  },
  cosmos: {
    name: 'Deep Cosmos',
    tagline: 'Galaxies, black holes and starlight',
    style: 'dream',
    font: "'Audiowide', 'Orbitron', system-ui, sans-serif",
    rgb: { c1: '255, 92, 214', c2: '140, 90, 255', c3: '90, 220, 255', c4: '255, 210, 110', panel: '14, 6, 30', deep: '6, 2, 14' },
    bg: '#04020c',
    text: '#fbeaff',
    textDim: '#c0b0d8',
    cellBg: '#160a30',
    cellFixed: '#0b0420',
    cellUser: '#24104a',
    line: 'rgba(140, 90, 255, 0.3)',
    lineStrong: 'rgba(255, 92, 214, 0.7)',
    radius: { board: '18px', btn: '14px' },
    glow: 1.2,
    backdrop: 'space/galaxy-spiral.webp',
    overlay: 'radial-gradient(ellipse at center, rgba(4,2,12,.1) 0%, rgba(4,2,12,.6) 90%)',
    stars: ['#ffffff', '#ffb8ee', '#b9a4ff', '#9ce8ff'],
    hero: 4,
  },
  creatures: {
    name: 'Alien Creatures',
    tagline: 'Meet the locals',
    style: 'bubbly',
    font: "'Fredoka', 'Space Grotesk', system-ui, sans-serif",
    rgb: { c1: '168, 255, 62', c2: '190, 90, 255', c3: '60, 255, 210', c4: '255, 150, 50', panel: '8, 26, 18', deep: '3, 14, 9' },
    bg: '#03100a',
    text: '#f0ffe8',
    textDim: '#a9c9b4',
    cellBg: '#0b2618',
    cellFixed: '#06170e',
    cellUser: '#123522',
    line: 'rgba(60, 255, 210, 0.22)',
    lineStrong: 'rgba(168, 255, 62, 0.7)',
    radius: { board: '26px', btn: '20px' },
    glow: 0.9,
    backdrop: 'space/pillars-green.webp',
    overlay: 'radial-gradient(ellipse at center, rgba(3,16,10,.1) 0%, rgba(3,16,10,.62) 90%)',
    stars: ['#ffffff', '#c8ff9a', '#9affe6'],
    hero: 2,
  },
  ancient: {
    name: 'Ancient Mysteries',
    tagline: 'Who really built the pyramids?',
    style: 'stone',
    font: "'Cinzel', Georgia, 'Times New Roman', serif",
    rgb: { c1: '255, 196, 86', c2: '64, 110, 230', c3: '64, 214, 200', c4: '230, 110, 70', panel: '30, 20, 10', deep: '16, 10, 4' },
    bg: '#0d0804',
    text: '#fff3dc',
    textDim: '#cdb894',
    cellBg: '#2a1c0e',
    cellFixed: '#1a1108',
    cellUser: '#382614',
    line: 'rgba(255, 196, 86, 0.22)',
    lineStrong: 'rgba(255, 196, 86, 0.75)',
    radius: { board: '4px', btn: '4px' },
    glow: 0.35,
    backdrop: 'space/star-cluster.webp',
    overlay: 'linear-gradient(180deg, rgba(40,22,6,.45), rgba(13,8,4,.78))',
    stars: ['#fff4d6', '#ffd27a', '#ffffff'],
    hero: 1,
  },
  // ---- Difficulty lineups: from super soft (Easy) to gnarly (Alien) ----
  // Easy. Neutral by design; its colors come from EASY_PALETTES (Settings > Easy colors),
  // like the new Easy species (bloomlings, puffdrifters, moonmallows; see EASY_LOOKS).
  softies: null,
  hostile: {
    name: 'Hostile Visitors',
    tagline: 'They did not come in peace',
    style: 'hostile',
    font: "'Black Ops One', 'Orbitron', system-ui, sans-serif",
    rgb: { c1: '255, 62, 62', c2: '255, 140, 40', c3: '255, 205, 70', c4: '190, 255, 60', panel: '30, 10, 12', deep: '14, 4, 6' },
    bg: '#0d0506',
    text: '#ffecec',
    textDim: '#c9a3a3',
    cellBg: '#1d0a0d',
    cellFixed: '#120507',
    cellUser: '#2b0f14',
    line: 'rgba(255, 60, 60, 0.2)',
    lineStrong: 'rgba(255, 70, 50, 0.85)',
    radius: { board: '4px', btn: '3px' },
    glow: 0.85,
    backdrop: 'space/pillars-green.webp',
    overlay: 'linear-gradient(180deg, rgba(70, 0, 0, 0.55), rgba(13, 5, 6, 0.82))',
    stars: ['#ff9a9a', '#ffd27a', '#ffffff'],
    hero: 2,
  },
  gnarly: {
    name: 'Gnarly Horde',
    tagline: 'Fangs, eyes and slime. Good luck.',
    style: 'gnarly',
    font: "'Creepster', 'Black Ops One', system-ui, sans-serif",
    rgb: { c1: '232, 22, 52', c2: '140, 255, 40', c3: '255, 228, 60', c4: '175, 50, 255', panel: '20, 6, 8', deep: '8, 2, 3' },
    bg: '#050203',
    text: '#f3ffe8',
    textDim: '#a9b49c',
    cellBg: '#150708',
    cellFixed: '#0a0304',
    cellUser: '#200b0d',
    line: 'rgba(140, 255, 40, 0.14)',
    lineStrong: 'rgba(232, 22, 52, 0.85)',
    radius: { board: '2px', btn: '2px' },
    glow: 1.25,
    backdrop: 'space/star-cluster.webp',
    overlay: 'radial-gradient(ellipse at center, rgba(40, 0, 6, 0.45) 0%, rgba(5, 2, 3, 0.92) 85%)',
    stars: ['#ff3b3b', '#9cff3b', '#ffe23b', '#ff8a8a'],
    hero: 2,
  },
  // ULTRA, above Alien. Not in the Settings lineup picker.
  sovereigns: {
    name: 'Void Sovereigns',
    tagline: 'Crowned in starfire. They rule the dark.',
    style: 'sovereign',
    font: "'Cinzel', 'Black Ops One', Georgia, serif",
    rgb: { c1: '255, 196, 64', c2: '255, 106, 26', c3: '255, 236, 190', c4: '186, 120, 255', panel: '28, 14, 6', deep: '12, 6, 2' },
    bg: '#070402',
    text: '#fff6e2',
    textDim: '#c9b48e',
    cellBg: '#1c1008',
    cellFixed: '#100904',
    cellUser: '#2a170a',
    line: 'rgba(255, 196, 64, 0.16)',
    lineStrong: 'rgba(255, 186, 56, 0.85)',
    boxLine: 'rgba(255, 206, 90, 0.95)',
    radius: { board: '6px', btn: '6px' },
    glow: 1.1,
    backdrop: 'space/galaxy-spiral.webp',
    overlay: 'radial-gradient(ellipse at 50% 30%, rgba(90, 36, 0, 0.32) 0%, rgba(7, 4, 2, 0.9) 85%)',
    stars: ['#fff3c4', '#ffc54a', '#ff8a3a', '#ffffff'],
    hero: 2,
  },
  // Quantum Entanglements, the top difficulty. Not in the Settings lineup picker.
  entangled: {
    name: 'The Entangled',
    tagline: 'Two places at once. Never where you look.',
    style: 'quantum',
    font: "'Orbitron', 'Audiowide', system-ui, sans-serif",
    rgb: { c1: '180, 123, 255', c2: '72, 232, 255', c3: '255, 90, 214', c4: '255, 226, 110', panel: '14, 8, 34', deep: '6, 3, 18' },
    bg: '#05030f',
    text: '#f2ecff',
    textDim: '#ab9fd0',
    cellBg: '#120a2c',
    cellFixed: '#0a0520',
    cellUser: '#1c1040',
    line: 'rgba(72, 232, 255, 0.18)',
    lineStrong: 'rgba(180, 123, 255, 0.85)',
    radius: { board: '10px', btn: '10px' },
    glow: 1,
    backdrop: 'space/nebula-pink.webp',
    overlay: 'linear-gradient(160deg, rgba(72, 232, 255, 0.12) 0%, rgba(6, 3, 18, 0.72) 45%, rgba(255, 90, 214, 0.14) 100%)',
    stars: ['#ffffff', '#9ff6ff', '#d6b8ff', '#ff9ae6'],
    hero: 9,
  },
  // Medium in Campaign, Daily and Quick Play (see lineupFor). Not in the Settings lineup picker.
  cadets: {
    name: 'Star Cadets',
    tagline: "Academy recruits raised on Earth's '80s and '90s broadcasts",
    style: 'retro',
    font: "'Bungee', 'Audiowide', system-ui, sans-serif",
    rgb: { c1: '255, 63, 164', c2: '34, 225, 255', c3: '255, 229, 61', c4: '168, 107, 255', panel: '20, 10, 40', deep: '10, 4, 24' },
    bg: '#0a0418',
    text: '#fff4fb',
    textDim: '#c2b6dc',
    cellBg: '#1a0c36',
    cellFixed: '#100624',
    cellUser: '#26124c',
    line: 'rgba(34, 225, 255, 0.25)',
    lineStrong: 'rgba(255, 63, 164, 0.75)',
    radius: { board: '12px', btn: '10px' },
    glow: 0.8,
    backdrop: 'space/ringed-planet.webp',
    overlay: 'linear-gradient(180deg, rgba(255, 63, 164, 0.18) 0%, rgba(10, 4, 24, 0.55) 45%, rgba(10, 4, 24, 0.85) 100%)',
    stars: ['#ffffff', '#ff9ad0', '#9ff3ff', '#fff3a0'],
    hero: 1,
  },
  mixed: {
    name: 'Cosmic Mix',
    tagline: 'The best of every lineup',
    style: 'arcade',
    font: "'Audiowide', 'Orbitron', system-ui, sans-serif",
    rgb: { c1: '255, 72, 176', c2: '72, 120, 255', c3: '72, 255, 240', c4: '255, 230, 72', panel: '14, 8, 32', deep: '6, 3, 16' },
    bg: '#050318',
    text: '#fff0fb',
    textDim: '#bcb3dc',
    cellBg: '#140c33',
    cellFixed: '#0a0620',
    cellUser: '#22154d',
    line: 'rgba(72, 255, 240, 0.25)',
    lineStrong: 'rgba(255, 72, 176, 0.75)',
    radius: { board: '10px', btn: '10px' },
    glow: 1.1,
    backdrop: 'space/star-cluster.webp',
    overlay: 'linear-gradient(180deg, rgba(40,6,60,.25), rgba(5,3,24,.7))',
    stars: ['#ffffff', '#ff8fd6', '#8fb0ff', '#8ffff4'],
    hero: 1,
  },
};

export const DEFAULT_THEME = 'encounters';

/**
 * Alien holidays (data/holidays.js): each holiday crew's board look, worn during its event
 * (Daily, "Play the event") and whenever a kept crew is the player's lineup. Board extras
 * per style in styles/themes.css ('haunted', 'frost', 'party', 'sweet').
 */
export const HOLIDAY_THEMES = {
  haunted: {
    name: 'Spooklings',
    tagline: 'Friendly ghosts under a pumpkin moon',
    mood: 'Boos, bats and candy corn',
    style: 'haunted',
    font: "'Fredoka', 'Space Grotesk', system-ui, sans-serif",
    rgb: { c1: '255, 138, 31', c2: '155, 92, 255', c3: '124, 232, 90', c4: '255, 210, 63', panel: '26, 10, 40', deep: '12, 4, 22' },
    bg: '#0c0418',
    text: '#fff3e6',
    textDim: '#c9b6dc',
    cellBg: '#1d0b30',
    cellFixed: '#12061f',
    cellUser: '#2a1142',
    line: 'rgba(155, 92, 255, 0.26)',
    lineStrong: 'rgba(255, 138, 31, 0.8)',
    radius: { board: '16px', btn: '14px' },
    glow: 0.9,
    backdrop: 'space/holiday-haunted.webp',
    overlay: 'radial-gradient(ellipse at 50% 30%, rgba(120, 50, 10, 0.18) 0%, rgba(12, 4, 24, 0.78) 85%)',
    stars: ['#ffffff', '#ffc27a', '#c9a6ff', '#b6ff9a'],
    hero: 2,
  },
  frostlight: {
    name: 'Frostlings',
    tagline: 'Lantern light and falling star-snow',
    mood: 'Snowflakes, lanterns and mittens',
    style: 'frost',
    font: "'Quicksand', 'Fredoka', system-ui, sans-serif",
    rgb: { c1: '143, 219, 255', c2: '77, 240, 160', c3: '255, 200, 90', c4: '180, 140, 255', panel: '10, 22, 46', deep: '5, 12, 28' },
    bg: '#050c1c',
    text: '#f2f8ff',
    textDim: '#a9bdd6',
    cellBg: '#0f1f3d',
    cellFixed: '#0a152c',
    cellUser: '#16294e',
    line: 'rgba(143, 219, 255, 0.22)',
    lineStrong: 'rgba(143, 219, 255, 0.8)',
    radius: { board: '18px', btn: '16px' },
    glow: 0.85,
    backdrop: 'space/holiday-frostlight.webp',
    overlay: 'linear-gradient(180deg, rgba(77, 240, 160, 0.08) 0%, rgba(5, 12, 28, 0.55) 40%, rgba(5, 12, 28, 0.82) 100%)',
    stars: ['#ffffff', '#d6f1ff', '#b5ffd9', '#ffe7a8'],
    hero: 1,
  },
  newyear: {
    name: 'Countdown Crew',
    tagline: 'Firework comets count down to the new year',
    mood: 'Clocks, comets and confetti',
    style: 'party',
    font: "'Bungee', 'Audiowide', system-ui, sans-serif",
    rgb: { c1: '255, 201, 51', c2: '54, 226, 255', c3: '255, 79, 210', c4: '107, 232, 74', panel: '12, 12, 36', deep: '6, 6, 20' },
    bg: '#06061a',
    text: '#fffaea',
    textDim: '#b9b6d6',
    cellBg: '#13133a',
    cellFixed: '#0b0b26',
    cellUser: '#1d1d50',
    line: 'rgba(54, 226, 255, 0.22)',
    lineStrong: 'rgba(255, 201, 51, 0.8)',
    radius: { board: '12px', btn: '10px' },
    glow: 1,
    backdrop: 'space/holiday-newyear.webp',
    overlay: 'linear-gradient(180deg, rgba(255, 201, 51, 0.1) 0%, rgba(6, 6, 26, 0.6) 45%, rgba(6, 6, 26, 0.85) 100%)',
    stars: ['#ffffff', '#ffe38a', '#9ff3ff', '#ff9be8'],
    hero: 1,
  },
  hearts: {
    name: 'Sweetheart Pulsars',
    tagline: 'Heart-shaped pulsars in a pink nebula',
    mood: 'Hearts, letters and sweets',
    style: 'sweet',
    font: "'Fredoka', 'Quicksand', system-ui, sans-serif",
    rgb: { c1: '255, 92, 150', c2: '255, 51, 85', c3: '255, 201, 74', c4: '168, 107, 255', panel: '36, 8, 26', deep: '18, 3, 12' },
    bg: '#14030c',
    text: '#fff0f5',
    textDim: '#dcb3c6',
    cellBg: '#2a0b1e',
    cellFixed: '#1c0614',
    cellUser: '#3a1029',
    line: 'rgba(255, 92, 150, 0.22)',
    lineStrong: 'rgba(255, 92, 150, 0.8)',
    radius: { board: '22px', btn: '18px' },
    glow: 0.9,
    backdrop: 'space/holiday-hearts.webp',
    overlay: 'radial-gradient(ellipse at 50% 30%, rgba(255, 60, 120, 0.14) 0%, rgba(20, 3, 12, 0.8) 85%)',
    stars: ['#ffffff', '#ffb3cf', '#ff8aa8', '#ffe0a8'],
    hero: 1,
  },
};
Object.assign(THEMES, HOLIDAY_THEMES);

/**
 * Each difficulty has its own alien lineup, from super soft to gnarly, and above them the
 * Void Sovereigns (ULTRA) and The Entangled (Quantum Entanglements).
 */
export const DIFFICULTY_LINEUP = { easy: 'softies', medium: 'creatures', hard: 'hostile', alien: 'gnarly', ultra: 'sovereigns', quantum: 'entangled' };
/** Campaign, Daily and Quick Play: Alien Creatures move down to Easy and the Star Cadets take Medium. */
export const STORY_LINEUP = { easy: 'creatures', medium: 'cadets', hard: 'hostile', alien: 'gnarly', ultra: 'sovereigns', quantum: 'entangled' };
export const STORY_MODES = ['campaign', 'daily', 'quick'];
export const isStoryMode = (mode) => STORY_MODES.includes(mode);
/**
 * The classic alien lineup for a game, by its mode and difficulty. Zen Mode and Alien Duel
 * (and anything else) keep the original map, with Soft Visitors on Easy. A new species the
 * player picked in Settings replaces it in every mode (ui/glyphs.js difficultyLineup).
 */
export function lineupFor(mode, difficulty) {
  return (isStoryMode(mode) ? STORY_LINEUP : DIFFICULTY_LINEUP)[difficulty];
}

// ------------------------------------------------------------
// Easy difficulty: neutral color schemes the player can switch
// between. None of them brings back the old pastel pink look.
// ------------------------------------------------------------
const neutralDark = (o) => ({
  light: false,
  text: '#e8ecf1',
  textDim: '#9aa4b2',
  onAccent: '#0b0e13',
  ...o,
  line: `rgba(${o.rgb.c2}, 0.2)`,
  lineStrong: `rgba(${o.rgb.c1}, 0.7)`,
  boxLine: `rgba(${o.rgb.c1}, 0.85)`,
  overlay: `linear-gradient(180deg, ${o.bg}cc, ${o.bg}ee)`,
});
const neutralLight = (o) => ({
  light: true,
  onAccent: '#ffffff',
  ...o,
  line: `rgba(${o.rgb.c2}, 0.28)`,
  lineStrong: `rgba(${o.rgb.c1}, 0.75)`,
  boxLine: `rgba(${o.rgb.c1}, 0.9)`,
  overlay: `linear-gradient(180deg, ${o.bg}e0, ${o.bg}f2)`,
});

export const EASY_PALETTES = {
  moonstone: neutralDark({
    name: 'Moonstone', blurb: 'Cool grey with a soft teal',
    rgb: { c1: '125, 211, 196', c2: '148, 163, 184', c3: '147, 197, 253', c4: '232, 190, 120', panel: '24, 29, 37', deep: '15, 18, 24' },
    bg: '#0f1218', cellBg: '#1b212b', cellFixed: '#141922', cellUser: '#222b37',
    stars: ['#ffffff', '#cfe9e4', '#c9d3e0', '#bcd7f5'],
  }),
  graphite: neutralDark({
    name: 'Graphite', blurb: 'Charcoal and soft white',
    rgb: { c1: '226, 232, 240', c2: '120, 128, 140', c3: '160, 200, 230', c4: '240, 200, 120', panel: '30, 31, 34', deep: '18, 19, 21' },
    bg: '#121315', cellBg: '#1f2023', cellFixed: '#18191b', cellUser: '#2a2c30',
    stars: ['#ffffff', '#e5e7eb', '#cbd5e1', '#d6d3d1'],
  }),
  sage: neutralDark({
    name: 'Sage', blurb: 'Muted green-grey',
    rgb: { c1: '163, 201, 168', c2: '132, 150, 136', c3: '170, 205, 220', c4: '222, 196, 130', panel: '25, 31, 27', deep: '15, 19, 16' },
    bg: '#101411', cellBg: '#1b221d', cellFixed: '#151b17', cellUser: '#233026',
    stars: ['#ffffff', '#dce8dd', '#c9d6cc', '#e6e2cf'],
  }),
  ocean: neutralDark({
    name: 'Ocean', blurb: 'Deep blue-grey',
    rgb: { c1: '125, 182, 255', c2: '120, 140, 170', c3: '140, 220, 230', c4: '235, 195, 125', panel: '20, 28, 42', deep: '11, 16, 26' },
    bg: '#0b111c', cellBg: '#16202f', cellFixed: '#111926', cellUser: '#1d2a3d',
    stars: ['#ffffff', '#cfe0f7', '#b8c7dd', '#c7eef2'],
  }),
  sand: neutralLight({
    name: 'Sand', blurb: 'Light warm grey',
    rgb: { c1: '150, 112, 62', c2: '150, 140, 125', c3: '70, 125, 150', c4: '200, 120, 60', panel: '252, 250, 246', deep: '238, 234, 226' },
    bg: '#efebe4', text: '#2f2a24', textDim: '#6e665b', cellBg: '#fbf9f5', cellFixed: '#efe9df', cellUser: '#f6efe2',
    stars: ['#ffffff', '#e8dfd0', '#d9d2c5', '#d6e2e8'],
  }),
  paper: neutralLight({
    name: 'Paper', blurb: 'Light cool grey',
    rgb: { c1: '61, 82, 112', c2: '130, 142, 158', c3: '40, 130, 150', c4: '200, 140, 60', panel: '250, 251, 252', deep: '232, 236, 241' },
    bg: '#eceff3', text: '#1f2933', textDim: '#5f6b7a', cellBg: '#fbfcfd', cellFixed: '#e9edf2', cellUser: '#eef3f8',
    stars: ['#ffffff', '#dfe5ec', '#cdd5df', '#d3e6ea'],
  }),
};
export const EASY_PALETTE_ORDER = ['moonstone', 'graphite', 'sage', 'ocean', 'sand', 'paper'];
export const DEFAULT_EASY_PALETTE = 'moonstone';

/**
 * Easy lineups: the Soft Visitors and the new Easy species (data/species.js). They all
 * take their colors from the Easy color scheme; each has its own name and tagline,
 * and the new species a mood line for the difficulty picker.
 */
export const EASY_LOOKS = {
  softies: { name: 'Soft Visitors', tagline: 'Friendly visitors' },
  bloomlings: { name: 'Bloomlings', tagline: 'A garden that waves back', mood: 'Petals, sprouts and caps' },
  puffdrifters: { name: 'Puff Drifters', tagline: 'Fluff on the solar breeze', mood: 'Clouds, seeds and spores' },
  moonmallows: { name: 'Moonmallows', tagline: 'Sweets from the sugar moon', mood: 'Gumdrops, jelly and sprinkles' },
};
export const EASY_LINEUPS = Object.keys(EASY_LOOKS);

/** The full Easy theme for one color scheme (and one Easy lineup, Soft Visitors by default). */
export function easyTheme(paletteKey, lineup = 'softies') {
  const p = EASY_PALETTES[paletteKey] || EASY_PALETTES[DEFAULT_EASY_PALETTE];
  const { name: paletteName, blurb, ...colors } = p;
  const look = EASY_LOOKS[lineup] || EASY_LOOKS.softies;
  return {
    name: look.name,
    tagline: `${look.tagline} · ${paletteName}`,
    ...(look.mood ? { mood: look.mood } : {}),
    style: 'neutral',
    font: "'Exo 2', 'Space Grotesk', system-ui, sans-serif",
    radius: { board: '18px', btn: '14px' },
    glow: 0.3,
    backdrop: 'space/moon-planet.webp',
    hero: 1,
    palette: paletteKey in EASY_PALETTES ? paletteKey : DEFAULT_EASY_PALETTE,
    ...colors,
  };
}
for (const k of EASY_LINEUPS) THEMES[k] = easyTheme(DEFAULT_EASY_PALETTE, k);
