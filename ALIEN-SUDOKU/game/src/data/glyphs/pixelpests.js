/* Pixel Pests (Medium, new species #1): arcade aliens that escaped their cabinet.
   Real pixel art on a 16 x 16 grid (4 units a pixel): each sprite is drawn as text,
   gets a dark one-pixel outline around it automatically, and is centered. Light comes
   from the top left; every id is prefixed "pxp-".

   Sprite letters: '.' empty, K outline, M main, L light, D dark, W white, E ink (eyes,
   mouths), plus per-sprite accents. Lowercase letters are see-through glow (a beam)
   and get no outline. */

const PX = 4;
const f = (v) => +v.toFixed(2);

/** One sprite as SVG: outline under everything, the main color under its details. */
function sprite(rows, pal) {
  const h0 = rows.length;
  const w0 = rows[0].length;
  const w = w0 + 2;
  const h = h0 + 2;
  const at = (x, y) => (x >= 1 && y >= 1 && x <= w0 && y <= h0 ? rows[y - 1][x - 1] : '.');
  const solid = (c) => c !== '.' && c === c.toUpperCase();
  const grid = [];
  for (let y = 0; y < h; y++) {
    const row = [];
    for (let x = 0; x < w; x++) {
      const c = at(x, y);
      const edge = c === '.' && [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => solid(at(x + dx, y + dy)));
      row.push(edge ? 'K' : c);
    }
    grid.push(row);
  }
  const ox = ((16 - w) / 2) * PX;
  const oy = ((16 - h) / 2) * PX;
  const runs = (test) => {
    let d = '';
    grid.forEach((row, y) => {
      for (let x = 0; x < w; x++) {
        if (!test(row[x])) continue;
        let n = 1;
        while (x + n < w && test(row[x + n])) n++;
        d += `M${f(ox + x * PX)} ${f(oy + y * PX)}h${n * PX}v${PX}h-${n * PX}z`;
        x += n - 1;
      }
    });
    return d;
  };
  const used = [...new Set(grid.flat())].filter((c) => c !== '.' && c !== 'K' && c !== 'M');
  const soft = used.filter((c) => c !== c.toUpperCase());
  const hard = used.filter((c) => c === c.toUpperCase());
  const layer = (d, fill, extra = '') => (d ? `<path d="${d}" fill="${fill}"${extra}/>` : '');
  return soft.map((c) => layer(runs((v) => v === c), pal[c])).join('')
    + layer(runs((v) => v === 'K' || solid(v)), pal.K)
    + layer(runs((v) => solid(v) && v !== 'K'), pal.M)
    + hard.map((c) => layer(runs((v) => v === c), pal[c])).join('');
}

const WHITE = '#FFFFFF';

export default {
  key: 'pixelpests',
  names: ['Scuttle Bug', 'Glitch Ghost', 'Chomp Chip', 'Cartridge Critter', 'Joystick Jumper', 'Saucer Snatcher', 'Bit Bat', 'Snake Byte', 'Cheat Heart'],
  colors: ['#7CFF4F', '#E6E9FF', '#3DF0A8', '#A774FF', '#FF4A4A', '#FF9A2E', '#4D74FF', '#33E0FF', '#FF5FC8'],
  // Flat pixel colors; the only gradient is the saucer's tractor beam.
  defs: '<linearGradient id="pxp-beam" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFF6B0" stop-opacity=".95"/><stop offset="1" stop-color="#FFF6B0" stop-opacity=".12"/></linearGradient>',
  symbols: [
    // 1. Scuttle Bug: a beetle seen from above, shell split down the middle, six legs, grinning
    sprite([
      '.A.........A.',
      '..G.......G..',
      '...G.MMM.G...',
      '....MLLMM....',
      '...MWWMWWM...',
      '...MWEMWEM...',
      '...MMEEEMM...',
      'G..DDDDDDD..G',
      '.GLLLMDMMMMG.',
      '..LLMMDMMMM..',
      'GGLMAMDMAMMGG',
      '..MMMMDMMMD..',
      '.GMMMMDMMMDG.',
      'G..MMMDMMD..G',
    ], { K: '#0F3006', M: '#7CFF4F', L: '#CCFFAA', D: '#3AAE1C', W: WHITE, E: '#0F2A08', A: '#FFF36A', G: '#2E8A14' }),

    // 2. Glitch Ghost: a wisp of a ghost torn into sliding scanlines, its colors split cyan and
    //    magenta, its grin broken across the tear and loose pixels falling off its tail
    sprite([
      '....MLLMMM....',
      '...MLMMMMMM...',
      '..MLMMMMMMMM..',
      '.CMMWEMMWEMMP.',
      '.CMMEEMMEEMMP.',
      '.CMMEEMMEEMMP.',
      '..CCMMMMMMMMMP',
      '..CCMMMMEEMMMP',
      '..MMMMEEMMMM..',
      '.CMMMMMMMMMP..',
      '.....MMMMMMM..',
      '...P...MMMMM..',
      '.........MMMM.',
      '..M...C.....MM',
    ], { K: '#1C1A44', M: '#E6E9FF', L: WHITE, W: WHITE, E: '#1C1A44', C: '#2FE8FF', P: '#FF3FD0' }),

    // 3. Chomp Chip: a microchip on pin legs, a notch on top and a zig-zag toothy grin
    sprite([
      '..MMMM..MMMM..',
      '..MLLMMMMMMD..',
      'SSMLWWMMWWMDSS',
      '..MLWEMMWEMD..',
      'SSMMMMMMMMMDSS',
      '..MWEWEWEWED..',
      'SSMEEEEEEEEDSS',
      '..MEWEWEWEWD..',
      'SSMMMMMMMMMDSS',
      '..DDDDDDDDDD..',
      '...SS....SS...',
      '..SSS....SSS..',
    ], { K: '#06301E', M: '#3DF0A8', L: '#B8FFE0', D: '#14A86C', W: WHITE, E: '#06301E', S: '#C9CEDC' }),

    // 4. Cartridge Critter: a game cartridge on little legs, grinning under its label
    sprite([
      '.MMMMMMMMMM...',
      '.MDMDMDMDMDMM.',
      '.MLLLLLLLLLLD.',
      '.MLAAAAAAAALD.',
      '.MLLLLLLLLLLD.',
      '.MMMMMMMMMMMD.',
      '.MMWWMMMMWWMD.',
      '.MMWEMMMMWEMD.',
      '.MMMMMMMMMMMD.',
      '.MMEMMMMMMEMD.',
      '.MMMEEEEEEMMD.',
      '.DADADADADADD.',
      '..MM......MM..',
      '.MMM......MMM.',
    ], { K: '#1C0C44', M: '#A774FF', L: '#DCC8FF', D: '#6A3CCB', W: WHITE, E: '#1C0C44', A: '#FFD23F' }),

    // 5. Joystick Jumper: a red ball-top stick with a big grin, on a button base
    sprite([
      '....MMMM....',
      '...MLLMMM...',
      '..MLWWMWWM..',
      '..MLWEMWEM..',
      '..MEMMMMEM..',
      '..MMEEEEMD..',
      '...MMMMMD...',
      '....DDDD....',
      '.....SS.....',
      '.....SS.....',
      '.MMMMMMMMMM.',
      'MMAAMMMMCCMM',
      'MMMMMMMMMMMM',
      'DDDDDDDDDDDD',
    ], { K: '#3A0608', M: '#FF4A4A', L: '#FFB0A8', D: '#B81E26', W: WHITE, E: '#3A0608', S: '#C9CEDC', A: '#FFE03D', C: '#3FE6FF' }),

    // 6. Saucer Snatcher: a little saucer beaming up somebody's coin
    sprite([
      '.....CCCC.....',
      '....CHCCCC....',
      '...CHGGGGCC...',
      '...CCEGGECC...',
      '...CCGGGGCC...',
      '.LLLMMMMMMMMM.',
      'MMWMMAMMAMMWMM',
      'MMMMMMMMMMMMMM',
      '.DDDDDDDDDDDD.',
      '...DDDDDDDD...',
      '....yyyyyy....',
      '...yyyyyyyy...',
      '..yyyyAAyyyy..',
      '.yyyyyAAyyyyy.',
    ], { K: '#3A1800', M: '#FF9A2E', L: '#FFD29A', D: '#C25E0A', W: WHITE, E: '#0E2A08', A: '#FFE03D', C: '#9FF3FF', H: WHITE, G: '#7CFF4F', y: 'url(#pxp-beam)' }),

    // 7. Bit Bat: wings out, glowing eyes, two little fangs
    sprite([
      '....M....M....',
      'M...MM..MM...M',
      'MM..MMMMMM..MM',
      'MLM.MAMMAM.MDM',
      'MLMMMAMMAMMMDM',
      'MMMMMMEEMMMMMM',
      'MMDMMMWWMMMDMM',
      'MDDMMMMMMMMDDM',
      'MD.D.MMMM.D.DM',
      'D....DMMD....D',
      '......DD......',
    ], { K: '#0A1240', M: '#4D74FF', L: '#A8BCFF', D: '#2A40B8', W: WHITE, E: '#0A1240', A: '#FFE03D' }),

    // 8. Snake Byte: a blocky snake in an S, tongue out
    sprite([
      '.MMMM.........',
      'RMWEMDMMDMMDM.',
      '.MMMMDMMDMMDM.',
      '.MMMM......MM.',
      '...........DD.',
      '..MDMMDMMDMMM.',
      '..MDMMDMMDMMM.',
      '..MM..........',
      '..DD..........',
      '..MMDMMDMMDMM.',
      '..MMDMMDMMDMML',
    ], { K: '#06303A', M: '#33E0FF', L: '#B8F6FF', D: '#0E98B8', W: WHITE, E: '#06303A', R: '#FF4A6A' }),

    // 9. Cheat Heart: an extra life that winks and sticks its tongue out
    sprite([
      '..MMM....MMM..',
      '.MLLMM..MMMMM.',
      'MLLMMMMMMMMMMM',
      'MLMMEMMMMWWMMM',
      'MMMEMEMMMWEMMD',
      'MMMMMMMMMMMMMD',
      '.MMEMMMMMMEMD.',
      '..MMEEEEEEMD..',
      '...MMMMRRMD...',
      '....MMMRRD....',
      '.....MMDD.....',
      '......DD......',
    ], { K: '#40062A', M: '#FF5FC8', L: '#FFC2EA', D: '#C2208C', W: WHITE, E: '#40062A', R: '#FF3A5C' }),
  ],
};
