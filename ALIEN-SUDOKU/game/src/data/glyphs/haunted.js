/* Spooklings (holiday lineup, Haunted Nebula, Oct 24 - Nov 1): friendly spooky aliens.
   Ghosts, pumpkin moons, witchy comets: never scary, never gory. Ink outline, glossy
   gradients lit from the top left. Every id is prefixed "hn-". */
import { holidayKit } from './holiday-kit.js';

const INK = '#2A1240';
const { url, rg, lg, glow, P, C, E, L, L2, eye, dotEye, smile, grin, oh, cheek, shine, sparkle, n } = holidayKit('hn', INK);

// Spider legs (left side; the right side mirrors them).
const LEGS = ['M21 31Q13 23 6 27', 'M19.5 36Q10 33 4 39', 'M20 41Q11 43 7 50', 'M23 45.5Q17 52 14 58'];
const mirror = (d) => d.replace(/(-?\d+(?:\.\d+)?) (-?\d+(?:\.\d+)?)/g, (_, x, y) => `${n(64 - Number(x))} ${y}`);

export default {
  key: 'haunted',
  names: ['Boo Blob', 'Pumpkin Moon', 'Witchy Comet', 'Bat Saucer', 'Candy Corn Cone', 'Cobweb Critter', 'Brew Bubble', 'Owlien', 'Cosmic Cat'],
  moods: [
    'Says boo, means hello', 'Carved with a big grin', 'Rides a comet with a pointy hat', 'Flaps its saucer wings',
    'Sweet from tip to toe', 'Spins webs between the stars', 'Bubbles up from the cauldron', 'Who-who goes there?', 'Nine lives, three eyes',
  ],
  colors: ['#EDE6FF', '#FF8A1F', '#9B5CFF', '#E8384F', '#FFD23F', '#7CE85A', '#2FD6C3', '#4F7DFF', '#FF5FB8'],
  defs: rg('ghost', '#FFFFFF', '#EDE6FF', '#A99BDB')
    + rg('pump', '#FFE2B8', '#FF8A1F', '#B44A06')
    + rg('pumpS', '#FFC98A', '#F27412', '#9A3C04')
    + glow('candle', '#FFE36B', 1)
    + rg('witch', '#EEDDFF', '#9B5CFF', '#45178F')
    + lg('tail', [[0, '#C7A4FF', 0.95], [1, '#7B3FE0', 0]], { x1: 1, y1: 0, x2: 0, y2: 1 })
    + rg('hat', '#8A6BC8', '#4A2D85', '#24124A')
    + rg('bat', '#FFC2CA', '#E8384F', '#7A0F24')
    + rg('wing', '#E0566A', '#A81E36', '#55081C')
    + rg('dome', '#FFF4F6', '#FFD0D8', '#E89AA8')
    + lg('corn', [[0, '#FFFBEF'], [0.3, '#FFF3D6'], [0.3, '#FF9A2E'], [0.56, '#FF8A1F'], [0.56, '#FFE46A'], [1, '#F5B51C']])
    + rg('lime', '#EEFFD8', '#7CE85A', '#2E8A1C')
    + rg('slime', '#D6FFF8', '#2FD6C3', '#0A7A70')
    + lg('pot', [[0, '#4A3A6E'], [1, '#1A1030']])
    + rg('owl', '#DCE6FF', '#4F7DFF', '#1A2F96')
    + rg('owlFace', '#FFFFFF', '#D6E2FF', '#9FB4F0')
    + rg('belly', '#F4F7FF', '#C9D6FF', '#8FA3E8')
    + rg('cat', '#FFE0F2', '#FF5FB8', '#A8186A')
    + lg('moonTail', [[0, '#FFF6C8'], [1, '#FFC93F']])
    + glow('aura', '#C9A0FF', 0.5),
  symbols: [
    // 1. Boo Blob: a sheet-ghost alien with an antenna, waving hello.
    `<circle cx="32" cy="32" r="28" fill="${url('aura')}"/>`
    + L('M32 11V5', 2.2) + C(32, 4.2, 2.6, '#FFE36B', 1.6)
    + P('M50.5 31Q58 26 58.5 18.5Q54 19.5 50 25', url('ghost'), 2)
    + P('M32 10C45 10 51.5 20 51.5 32V50.5Q51.5 57 46.5 55Q43.5 53.5 41.6 56.6Q38.8 60.6 35.9 56.8Q33 53.3 30.1 56.8Q27.2 60.6 24.4 56.6Q22.4 53.5 19.4 55.2Q12.5 58.4 12.5 50.5V32C12.5 20 19 10 32 10Z', url('ghost'))
    + P('M13.5 34Q6.5 34 5.5 28.5Q10 28 13.5 30.5', url('ghost'), 2)
    + shine(20.5, 19, 4.4, 2.3)
    + dotEye(25, 30, 3.6, 4.8) + dotEye(39, 30, 3.6, 4.8)
    + cheek(19.5, 37.5, 3, 1.8) + cheek(44.5, 37.5, 3, 1.8)
    + oh(32, 40, 2.6, '#5A2A6E'),

    // 2. Pumpkin Moon: a round, ribbed pumpkin-moon with a glowing friendly grin and a curly vine.
    P('M30.5 19Q29.5 12.5 33.5 8.5L37 10.5Q33.5 13.5 34.5 19Z', '#3E9A3A', 1.8)
    + L('M35.5 11.5Q40.5 6.5 45 9Q47.5 12.5 43.5 13.6Q41.4 13.8 41.6 12', 1.8, '#2E7A2A')
    + E(19.5, 37.5, 13, 17.5, url('pumpS')) + E(44.5, 37.5, 13, 17.5, url('pumpS'))
    + E(32, 37, 14.5, 19.5, url('pump'))
    + L('M25.5 21Q22 37 25.5 54M38.5 21Q42 37 38.5 54', 1.3, '#B44A06')
    + `<circle cx="13.5" cy="46" r="2.2" fill="#C75A0C" opacity=".55"/><circle cx="50.5" cy="27" r="1.7" fill="#C75A0C" opacity=".55"/>`
    + shine(22, 25.5, 3.6, 1.9)
    + `<circle cx="32" cy="38" r="17" fill="${url('candle')}" opacity=".55"/>`
    + P('M20.5 36.5L24.5 29L28.5 36.5Z', '#FFE36B', 1.6) + P('M35.5 36.5L39.5 29L43.5 36.5Z', '#FFE36B', 1.6)
    + P('M19.5 41.5Q32 54 44.5 41.5Q38.5 44.6 35.6 44.3L33.8 47.6L30.2 47.6L28.4 44.3Q25.5 44.6 19.5 41.5Z', '#FFE36B', 1.6),

    // 3. Witchy Comet: a purple comet-head in a pointy hat, streaking in on a starry tail.
    `<path d="M27 36Q13 45 1 62Q16 58 30 49Q21 54 10 56.5Q21 48.5 32 42Z" fill="${url('tail')}"/>`
    + L('M25.5 41.5Q14 50.5 5 60', 1.8, '#E8D8FF', ' opacity=".85"')
    + sparkle(8, 45, 3.4, '#FFE36B') + sparkle(19, 58, 2.6, '#FFFFFF') + sparkle(4, 53, 2, '#FFE36B')
    + C(38.5, 39, 17, url('witch'))
    + shine(30, 31.5, 4.2, 2.2)
    + eye(32.5, 40, 3.8) + eye(44.5, 38, 3.8)
    + smile(39, 47, 4, 1.7)
    + cheek(28.5, 46.5, 2.6, 1.6) + cheek(50, 44.5, 2.6, 1.6)
    + P('M22.5 26.5Q37.5 17.5 55.5 22.3Q58.5 24 55.5 26.3Q38 24 24 31Q19.5 30.5 22.5 26.5Z', url('hat'), 1.9)
    + P('M28 24.8L34.5 6Q40.5 1.5 52 1Q43.5 5.5 42.5 10.5L48.5 21.6Q38 19.5 28 24.8Z', url('hat'), 1.9)
    + L('M30.4 19.2Q39.5 15.6 46.4 16.8', 3.6, '#FF8A1F')
    + sparkle(39.5, 11, 2.4, '#FFE36B'),

    // 4. Bat Saucer: a little red saucer that flaps bat wings; pointy ears on its glass dome.
    P('M19 36Q12 19 1.5 21Q4.5 27.5 2.5 35Q8 32.5 9 38.5Q13 34 16.5 41Z', url('wing'), 2)
    + P('M45 36Q52 19 62.5 21Q59.5 27.5 61.5 35Q56 32.5 55 38.5Q51 34 47.5 41Z', url('wing'), 2)
    + L('M5 24.5Q11 26 15 33M59 24.5Q53 26 49 33', 1.2, '#FF8A9A', ' opacity=".7"')
    + P('M21.5 24.5L20.5 12.5L27.5 19.5Z', url('bat'), 1.7) + P('M42.5 24.5L43.5 12.5L36.5 19.5Z', url('bat'), 1.7)
    + P('M17.5 38Q17.5 17.5 32 17.5Q46.5 17.5 46.5 38Z', url('dome'), 2.1)
    + shine(24, 24.5, 3.4, 1.7)
    + eye(26.5, 29.5, 3.6) + eye(37.5, 29.5, 3.6)
    + P('M29.8 34L30.8 36.8L31.8 34M32.2 34L33.2 36.8L34.2 34', '#fff', 0.9)
    + E(32, 42, 23, 8.5, url('bat'))
    + shine(20.5, 39.5, 5.2, 1.5, -6, '.55')
    + `<circle cx="17.5" cy="43" r="2" fill="#FFE36B"/><circle cx="32" cy="45.8" r="2" fill="#FFE36B"/><circle cx="46.5" cy="43" r="2" fill="#FFE36B"/>`
    + L2('M25 50L22 57M39 50L42 57', 3, '#FF8A9A'),

    // 5. Candy Corn Cone: a sweet three-band cone with a sunny face in its yellow base.
    P('M32 4.5Q35 4.5 37 8.5L53.5 49Q55.5 57 48 57.5H16Q8.5 57 10.5 49L27 8.5Q29 4.5 32 4.5Z', url('corn'))
    + shine(28.5, 13, 1.6, 4, 22, '.7')
    + dotEye(25, 42.5, 2.3, 3) + dotEye(39, 42.5, 2.3, 3)
    + cheek(20.5, 48, 2.6, 1.6, '#FF8A1F', '.55') + cheek(43.5, 48, 2.6, 1.6, '#FF8A1F', '.55')
    + grin(32, 47, 4, 4.2),

    // 6. Cobweb Critter: a lime-green spider alien dangling from its thread, all smiles.
    L('M32 2V24', 1.3, '#E8E0FF')
    + LEGS.map((d) => L2(d, 3.6, '#7CE85A') + L2(mirror(d), 3.6, '#7CE85A')).join('')
    + C(32, 37, 13.5, url('lime'))
    + shine(26, 29.5, 3.4, 1.9)
    + eye(26.5, 36, 3.5) + eye(37.5, 36, 3.5)
    + `<circle cx="23.8" cy="29.6" r="1.7" fill="${INK}"/><circle cx="40.2" cy="29.6" r="1.7" fill="${INK}"/>`
    + `<circle cx="23.3" cy="29.1" r=".6" fill="#fff"/><circle cx="39.7" cy="29.1" r=".6" fill="#fff"/>`
    + smile(32, 42.5, 3.6, 1.6)
    + cheek(22.5, 42, 2.4, 1.5) + cheek(41.5, 42, 2.4, 1.5),

    // 7. Brew Bubble: a teal slime that bubbles up out of a little cauldron, waving.
    `<circle cx="11" cy="15" r="2.6" fill="#8FF5EA" stroke="${INK}" stroke-width="1.2"/><circle cx="53.5" cy="10.5" r="2" fill="#8FF5EA" stroke="${INK}" stroke-width="1.2"/><circle cx="49" cy="4.5" r="1.3" fill="#8FF5EA" stroke="${INK}" stroke-width="1"/>`
    + P('M16.5 42Q12.5 30 18.5 22Q22 9.5 32 9Q43 9 46 21Q51.5 30 47.5 42Z', url('slime'))
    + P('M46.5 27Q54 24 55.5 17Q51 17.5 47 22.5', url('slime'), 1.8)
    + shine(23, 18.5, 3.8, 2)
    + eye(26, 27, 3.6) + eye(38, 27, 3.6)
    + grin(32, 33, 4.4, 4.4)
    + P('M10.5 41H53.5Q55.5 57 41.5 58.5H22.5Q8.5 57 10.5 41Z', url('pot'))
    + E(32, 41, 22, 4.6, '#2A1C48')
    + P('M15 41.5Q14 46.5 17.5 47Q20.5 46.5 19.5 41.5M42 41.5Q41.5 48 44.5 48.2Q47.5 48 47 41.5', '#2FD6C3', 1.4)
    + L('M17 58.5L15 61.5M47 58.5L49 61.5', 2.4)
    + shine(17.5, 49.5, 1.6, 4.2, 12, '.25'),

    // 8. Owlien: a round blue owl-alien with ear tufts, moon-wide eyes and a tiny beak.
    L('M8 57.5H56', 3.6, '#6B4A2A') + L('M8 57.5H56', 1.4, '#9C7248')
    + P('M17.5 18L14.5 5L25 13.5Z', url('owl'), 1.8) + P('M46.5 18L49.5 5L39 13.5Z', url('owl'), 1.8)
    + P('M32 10.5C45 10.5 50.5 21 50.5 33C50.5 47 43 56.5 32 56.5C21 56.5 13.5 47 13.5 33C13.5 21 19 10.5 32 10.5Z', url('owl'))
    + E(32, 42, 10.5, 12, url('belly'), 1.4)
    + L('M27 39Q29 41 31 39M33 39Q35 41 37 39M28 45Q30 47 32 45M32 45Q34 47 36 45M29.5 50.5Q32 52.5 34.5 50.5', 1.1, '#6E84D6')
    + C(24, 26.5, 7.4, url('owlFace'), 1.6) + C(40, 26.5, 7.4, url('owlFace'), 1.6)
    + eye(24, 26.5, 4.4, 0.18, 0) + eye(40, 26.5, 4.4, -0.18, 0)
    + P('M29.5 32L34.5 32L32 36.5Z', '#FFB23F', 1.3)
    + P('M13.6 33Q8 39 10.5 47Q14 44 16 39', url('owl'), 1.8) + P('M50.4 33Q56 39 53.5 47Q50 44 48 39', url('owl'), 1.8)
    + L('M26 56.5V59M29 56.5V59M35 56.5V59M38 56.5V59', 1.8, '#FFB23F')
    + shine(19.5, 17.5, 3, 1.6),

    // 9. Cosmic Cat: a pink space cat with a third little eye and a crescent-moon tail.
    P('M45.5 52Q58 51 57.5 37.5Q57 27 49.5 25Q55.5 31 53.5 39.5Q51 47.5 43.5 46.5Z', url('moonTail'), 1.8)
    + sparkle(55, 22, 2.4, '#FFE36B')
    + P('M32 34C42.5 34 46.5 42 46.5 49C46.5 55 41 58 32 58C23 58 17.5 55 17.5 49C17.5 42 21.5 34 32 34Z', url('cat'))
    + P('M18.5 20.5L17 5.5L28 13.5Z', url('cat'), 1.8) + P('M45.5 20.5L47 5.5L36 13.5Z', url('cat'), 1.8)
    + P('M20 9.5L19.5 16L24 13.5ZM44 9.5L44.5 16L40 13.5Z', '#FFC2E2', 0)
    + E(32, 24.5, 15.5, 13.5, url('cat'))
    + shine(23, 17.5, 3.6, 1.8)
    + eye(26, 25.5, 3.6) + eye(38, 25.5, 3.6)
    + `<circle cx="32" cy="16.5" r="2.2" fill="#fff" stroke="${INK}" stroke-width="1"/><circle cx="32.3" cy="16.3" r="1.2" fill="${INK}"/>`
    + P('M30.5 30.2H33.5L32 32Z', '#FF8FB8', 1)
    + L('M32 32Q30 34.5 28 33M32 32Q34 34.5 36 33', 1.3)
    + L('M20 30L13 28.5M20 32.5L13.5 33.5M44 30L51 28.5M44 32.5L50.5 33.5', 1, '#fff', ' opacity=".85"')
    + cheek(21, 31, 2.4, 1.4) + cheek(43, 31, 2.4, 1.4)
    + P('M25 57.5V52.5M39 57.5V52.5', 'none', 1.4),
  ],
};
