/* Frostlings (holiday lineup, Frostlight Festival, Dec 15 - 30): cozy winter aliens.
   Ice crystals, lantern light and star-snow; nothing religious, just the season. Ink
   outline, glossy gradients lit from the top left. Every id is prefixed "fr-". */
import { holidayKit } from './holiday-kit.js';

const INK = '#15305A';
const { url, rg, lg, glow, P, C, E, L, L2, eye, dotEye, happy, smile, grin, oh, cheek, shine, sparkle, softStarD, ring } = holidayKit('fr', INK);

// Snowflake arm: a spoke with two pairs of side branches, drawn at angle a around (32, 32).
const arm = (a) => `<g transform="rotate(${a} 32 32)">${L2('M32 32V5.5M32 13L26 8M32 13L38 8M32 21L27.5 17M32 21L36.5 17', 4.4, '#BFEFFF')}</g>`;

export default {
  key: 'frostlight',
  names: ['Snowflake Sprite', 'Lantern Glow', 'Mitten Mite', 'Aurora Wisp', 'Igloo Pod', 'Crystal Imp', 'Penguin Probe', 'Cocoa Cup', 'Starsnow'],
  moods: [
    'No two are alike', 'Keeps the long night cozy', 'Always comes in pairs', 'Dances across the polar sky',
    'Warm inside, frosty outside', 'Grows a new facet every winter', 'Slides in on its belly', 'Topped with a marshmallow', 'Falls softly, glows all night',
  ],
  colors: ['#8FDBFF', '#FF9433', '#FF4D6D', '#4DF0A0', '#F2F7FF', '#B48CFF', '#3B6CFF', '#A86A3D', '#FFE14D'],
  defs: rg('ice', '#FFFFFF', '#BFEFFF', '#5DB8E8')
    + glow('iceGlow', '#8FDBFF', 0.6)
    + rg('lantern', '#FFF2C2', '#FFAE4A', '#E2620E', { cx: '.45', cy: '.4', r: '.75' })
    + glow('warm', '#FFC36B', 0.75)
    + lg('cap', [[0, '#3A5A90'], [1, '#1A2E58']])
    + rg('mitten', '#FFD0D8', '#FF4D6D', '#A8102E')
    + rg('fluff', '#FFFFFF', '#F2F4FA', '#C4CCDD')
    + lg('aurora', [[0, '#3FE0FF'], [0.55, '#4DF0A0'], [1, '#C6FF7A']], { x1: 0, y1: 1, x2: 1, y2: 0 })
    + rg('auroraHead', '#E8FFF2', '#4DF0A0', '#13945C')
    + rg('snow', '#FFFFFF', '#F2F7FF', '#B9C8E2')
    + lg('door', [[0, '#1B2D5A'], [1, '#0B1430']])
    + lg('crystal', [[0, '#F0E6FF'], [0.5, '#B48CFF'], [1, '#6236C4']], { x1: 0, y1: 0, x2: 1, y2: 1 })
    + rg('penguin', '#9BB8FF', '#3B6CFF', '#142F96')
    + rg('belly', '#FFFFFF', '#EEF3FF', '#B8C6E6')
    + rg('mug', '#E9B98A', '#A86A3D', '#5E3416')
    + rg('cocoa', '#8A5030', '#5A2E14', '#3A1A08')
    + rg('star', '#FFFBD8', '#FFE14D', '#D99A0A'),
  symbols: [
    // 1. Snowflake Sprite: six crystal arms around a round icy face.
    `<circle cx="32" cy="32" r="29" fill="${url('iceGlow')}"/>`
    + [0, 60, 120, 180, 240, 300].map(arm).join('')
    + ring(32, 32, 26.5, 6).map(([x, y]) => `<circle cx="${x}" cy="${y}" r="2.6" fill="#E8FAFF" stroke="${INK}" stroke-width="1.3"/>`).join('')
    + C(32, 32, 12.5, url('ice'))
    + shine(27, 26.5, 3, 1.6)
    + dotEye(27.8, 31, 2, 2.6) + dotEye(36.2, 31, 2, 2.6)
    + smile(32, 35.6, 2.8, 1.5)
    + cheek(24.6, 35.4, 2, 1.3) + cheek(39.4, 35.4, 2, 1.3),

    // 2. Lantern Glow: a paper lantern alien, glowing warm from the inside.
    `<circle cx="32" cy="35" r="29" fill="${url('warm')}"/>`
    + L('M25 15.5Q25 4.5 32 4.5Q39 4.5 39 15.5', 2.4)
    + E(32, 35, 19, 17.5, url('lantern'))
    + L('M22.5 20Q17 35 22.5 50M32 17.5V52.5M41.5 20Q47 35 41.5 50', 1.2, '#D2640E', ' opacity=".7"')
    + P('M22 14.5H42Q44 14.5 44 16.5V19.5H20V16.5Q20 14.5 22 14.5Z', url('cap'), 1.9)
    + P('M23 50.5H41V53.5Q41 55.5 39 55.5H25Q23 55.5 23 53.5Z', url('cap'), 1.9)
    + L2('M32 55.5V61M29.5 61L32 58.5L34.5 61', 2.6, '#FF4D6D')
    + shine(22.5, 28, 2.6, 5, 18)
    + happy(26, 34, 2.8, 1.9) + happy(38, 34, 2.8, 1.9)
    + smile(32, 39.5, 3.2, 1.7)
    + cheek(22, 39, 2.6, 1.6, '#FF5A3C', '.5') + cheek(42, 39, 2.6, 1.6, '#FF5A3C', '.5'),

    // 3. Mitten Mite: a knitted red mitten with a fluffy cuff and a cheerful face.
    P('M23 36Q10.5 37.5 9.5 27.5Q9.5 18.5 16.5 18.5Q21.5 18.5 23 25Z', url('mitten'))
    + P('M20 48V24Q20 7 34 7Q48 7 48 22V48Z', url('mitten'))
    + `<path d="M21.2 26.5Q20.6 31 22 34.8" fill="none" stroke="#FF4D6D" stroke-width="3"/>`
    + L('M23 16Q27 13 31 16Q35 13 39 16Q43 13 46 16M22 22Q26.5 19 31 22Q35.5 19 40 22Q44 19 47 22', 1.5, '#FFD0D8', ' opacity=".8"')
    + shine(25, 12.5, 3.2, 1.6, -25)
    + eye(29, 30, 3.5) + eye(40, 30, 3.5)
    + grin(34.5, 36.5, 4, 3.8)
    + cheek(25, 37, 2.6, 1.6, '#FFE0E6', '.55') + cheek(44, 37, 2.6, 1.6, '#FFE0E6', '.55')
    + P('M15.5 47Q15 44 18.5 44Q20 41.5 23 43Q25.5 41 28 43Q30.5 41 33 43Q35.5 41 38 43Q40.5 41 43 43Q46 41.5 47.5 44Q51 44 50.5 47.5V53Q51 57.5 46.5 57.5H19.5Q15 57.5 15.5 53Z', url('fluff'), 2),

    // 4. Aurora Wisp: a ribbon of polar light curling across the sky, with a happy head.
    L('M6 57C21 58 15 38 30 37C44 36 39 19 48 15', 13, INK)
    + L('M6 57C21 58 15 38 30 37C44 36 39 19 48 15', 9, `url(#fr-aurora)`)
    + L('M8 54.5C19 55 15 39.5 28.5 34.5', 2, '#E8FFF4', ' opacity=".75"')
    + sparkle(7, 41, 2.6) + sparkle(18, 27, 2) + sparkle(41, 52, 2.4) + sparkle(56, 34, 2)
    + C(48.5, 15.5, 10, url('auroraHead'))
    + shine(44.5, 11.2, 2.6, 1.4)
    + eye(45, 15.5, 2.8) + eye(52.5, 15.5, 2.8)
    + smile(48.8, 20.5, 2.6, 1.5)
    + L('M43.5 6.5L41 2.5M53 6.5L55.5 2.5', 1.6) + `<circle cx="41" cy="2.5" r="1.6" fill="#C6FF7A" stroke="${INK}" stroke-width="1"/><circle cx="55.5" cy="2.5" r="1.6" fill="#C6FF7A" stroke="${INK}" stroke-width="1"/>`,

    // 5. Igloo Pod: a snow-brick dome with a little antenna and a face peeking from the door.
    L('M32 13V6', 2) + `<path d="${softStarD(32, 5, 4, 2, 5)}" fill="#FFE14D" stroke="${INK}" stroke-width="1.2"/>`
    + P('M5.5 52Q5.5 13 32 13Q58.5 13 58.5 52Z', url('snow'))
    + L('M9 41H55M14 29.5H50M22.5 41V52M42 41V52M18 29.5V41M32 29.5V41M46 29.5V41M26 19V29.5M38 19V29.5', 1.3, '#8FA6CC')
    + shine(18, 22, 4.6, 2.2, -30, '.8')
    + P('M22.5 52V42.5Q22.5 32.5 32 32.5Q41.5 32.5 41.5 42.5V52Z', url('door'), 2)
    + eye(27.8, 41.5, 3, 0.1, 0.1) + eye(36.2, 41.5, 3, -0.1, 0.1)
    + L('M29.6 47Q32 49 34.4 47', 1.4, '#BFEFFF')
    + `<path d="M2.5 55Q2.5 51 7 51H57Q61.5 51 61.5 55Q61.5 58.5 57 58.5H7Q2.5 58.5 2.5 55Z" fill="#E6EEFA" stroke="${INK}" stroke-width="2"/>`,

    // 6. Crystal Imp: a tall violet ice crystal, with two little crystals for company.
    P('M10 40L14 31L18 40L14 49Z', url('crystal'), 1.7) + P('M50 42L54.5 34L59 42L54.5 51Z', url('crystal'), 1.7)
    + P('M32 3.5L45.5 18V44L32 60.5L18.5 44V18Z', url('crystal'), 2.2)
    + `<path d="M32 3.5L32 60.5L18.5 44V18Z" fill="#fff" opacity=".18"/><path d="M45.5 18V44L32 60.5V36Z" fill="#3A1A8A" opacity=".25"/>`
    + L('M18.5 18L32 25L45.5 18M32 25V60.5', 1.1, '#EADFFF', ' opacity=".7"')
    + shine(24, 15.5, 1.6, 4.2, 30, '.8')
    + eye(27, 32, 3.2) + eye(37.5, 32, 3.2)
    + oh(32.2, 39.5, 1.9, '#4A1E8A')
    + cheek(23, 37.5, 2.2, 1.4) + cheek(41.5, 37.5, 2.2, 1.4)
    + sparkle(50, 12, 2.6) + sparkle(12, 24, 2),

    // 7. Penguin Probe: a blue penguin-alien with a red scarf and a tiny antenna.
    L('M32 11V4.5', 1.8) + `<circle cx="32" cy="4" r="2.2" fill="#FF4D6D" stroke="${INK}" stroke-width="1.2"/>`
    + P('M15.5 32Q7.5 38 8.5 47Q13.5 44.5 17 38.5', url('penguin'), 1.9) + P('M48.5 32Q56.5 38 55.5 47Q50.5 44.5 47 38.5', url('penguin'), 1.9)
    + P('M32 10.5C44 10.5 49.5 22 49.5 35C49.5 49 42.5 57.5 32 57.5C21.5 57.5 14.5 49 14.5 35C14.5 22 20 10.5 32 10.5Z', url('penguin'))
    + P('M32 21.5C40 21.5 42.5 30 42.5 38C42.5 48 38 54.5 32 54.5C26 54.5 21.5 48 21.5 38C21.5 30 24 21.5 32 21.5Z', url('belly'), 1.3)
    + shine(22.5, 18.5, 3, 1.6)
    + eye(27.5, 26, 3.2) + eye(36.5, 26, 3.2)
    + P('M29 30.5H35L32 34.5Z', '#FFA53A', 1.3)
    + cheek(23.5, 31.5, 2.2, 1.4) + cheek(40.5, 31.5, 2.2, 1.4)
    + P('M17 37.5Q32 43.5 47 37.5L46.5 42Q32 47.5 17.5 42Z', '#FF4D6D', 1.6)
    + P('M38.5 44L42 54.5L46 52.5L43.5 42.5Z', '#FF4D6D', 1.5)
    + P('M22 56.5Q24.5 54.5 29 56.5Q26 60 22 56.5ZM42 56.5Q39.5 54.5 35 56.5Q38 60 42 56.5Z', '#FFA53A', 1.3),

    // 8. Cocoa Cup: a mug of cocoa with a marshmallow hat, curls of steam and a sleepy smile.
    L('M23 13Q20 9.5 23 6.5Q26 3.5 23 1.5M32 12Q29 8.5 32 5.5Q35 2.5 32 1M41 13Q38 9.5 41 6.5Q44 3.5 41 1.5', 1.8, '#E8EEFA', ' opacity=".85"')
    + P('M48 27Q58.5 26 58.5 36Q58.5 46.5 47 45.5', 'none', 7) + L('M48 27Q58.5 26 58.5 36Q58.5 46.5 47 45.5', 3.2, '#C98A55')
    + P('M11 20.5H51V47Q51 57.5 40.5 57.5H21.5Q11 57.5 11 47Z', url('mug'))
    + E(31, 20.5, 20, 4.6, url('cocoa'), 2)
    + P('M24 13.5H33.5Q35 13.5 35 15V21.5H22.5V15Q22.5 13.5 24 13.5Z', '#FFFFFF', 1.6) + P('M33 16.5H40Q41.5 16.5 41.5 18V22H31.5V18Q31.5 16.5 33 16.5Z', '#FFE0EA', 1.5)
    + shine(16, 30, 1.8, 6, 0, '.45')
    + happy(24.5, 35, 2.6, 1.8) + happy(37.5, 35, 2.6, 1.8)
    + smile(31, 40.5, 3.2, 1.7)
    + cheek(20, 40, 2.4, 1.5, '#FF8F8F', '.55') + cheek(42, 40, 2.4, 1.5, '#FF8F8F', '.55')
    + L('M15 50H47', 1.4, '#E9B98A', ' opacity=".6"'),

    // 9. Starsnow: a plump golden star that fell with the snow, trailing tiny flakes.
    `<path d="${softStarD(33, 34, 28, 14, 5, -8)}" fill="${url('star')}" stroke="${INK}" stroke-width="2.3" stroke-linejoin="round"/>`
    + shine(25, 22, 3.4, 1.8)
    + eye(27.5, 33.5, 3.4) + eye(38.5, 32.5, 3.4)
    + grin(33.5, 39, 3.6, 3.6)
    + cheek(23.5, 39.5, 2.4, 1.5, '#FF9F4D', '.55') + cheek(43.5, 38, 2.4, 1.5, '#FF9F4D', '.55')
    + sparkle(7, 9, 2.8) + sparkle(56, 6, 2.2) + sparkle(5, 52, 2) + sparkle(59, 56, 2.4),
  ],
};
