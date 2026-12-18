/* Countdown Crew (holiday lineup, Comet New Year, Dec 31 - Jan 3): party aliens for the
   turn of the year. Firework comets, confetti and a countdown clock-creature, in gold and
   cyan with bright party colors. Ink outline, glossy gradients lit from the top left.
   Every id is prefixed "ny-". */
import { holidayKit } from './holiday-kit.js';

const INK = '#1A1636';
const { url, rg, lg, glow, P, C, E, L, L2, eye, dotEye, happy, smile, grin, oh, cheek, shine, sparkle, starD, ring } = holidayKit('ny', INK);

const CONFETTI = ['#FFC933', '#36E2FF', '#FF4FD2', '#6BE84A', '#FF8A2B'];
const bit = (x, y, w, h, rot, c) => `<rect x="${x - w / 2}" y="${y - h / 2}" width="${w}" height="${h}" rx=".6" transform="rotate(${rot} ${x} ${y})" fill="${c}" stroke="${INK}" stroke-width=".8"/>`;

export default {
  key: 'newyear',
  names: ['Countdown Clock', 'Firework Comet', 'Confetti Popper', 'Sparkler Sprite', 'Balloon Buddy', 'Top Hat Saucer', 'Hourglass Hopper', 'Ribbon Rocket', 'Party Blower'],
  moods: [
    'Ten, nine, eight...', 'Bursts at midnight', 'Pop! Confetti everywhere', 'Fizzes with bright ideas',
    'Floats up at the countdown', 'Dressed up for the party', 'Turns the year over', 'Launches with a whoosh', 'Toot toot, happy new year!',
  ],
  colors: ['#FFC933', '#FF4FD2', '#36E2FF', '#FF8A2B', '#FF4757', '#9D6BFF', '#E6ECF5', '#3D7BFF', '#6BE84A'],
  defs: rg('gold', '#FFF6CC', '#FFC933', '#B07A0A')
    + rg('dial', '#FFFFFF', '#FFFBEE', '#E8DDC0')
    + glow('burstGlow', '#FF4FD2', 0.55)
    + rg('magenta', '#FFE0F8', '#FF4FD2', '#A0107E')
    + lg('cone', [[0, '#B8F6FF'], [0.5, '#36E2FF'], [1, '#0A8AB0']], { x1: 0, y1: 0, x2: 1, y2: 1 })
    + rg('spark', '#FFF2D8', '#FF8A2B', '#B84A06')
    + glow('sparkGlow', '#FFD27A', 0.8)
    + rg('balloon', '#FFD0D4', '#FF4757', '#A8102A')
    + rg('saucer', '#E0D0FF', '#9D6BFF', '#4A22A8')
    + rg('glass', '#FFFFFF', '#E6ECF5', '#A9B6CC')
    + lg('sand', [[0, '#FFE58A'], [1, '#E0A21A']])
    + rg('rocket', '#C2D6FF', '#3D7BFF', '#14378F')
    + lg('flame', [[0, '#FFF6C8'], [0.5, '#FFC933'], [1, '#FF6A2B', 0]])
    + rg('lime', '#EAFFDC', '#6BE84A', '#22861A'),
  symbols: [
    // 1. Countdown Clock: an alarm-clock creature, both hands at midnight, bells ready to ring.
    L('M14.5 23L9.5 16M49.5 23L54.5 16', 2.6)
    + P('M7.5 21.5Q5 11 14 8.5Q19.5 7.5 23 12Z', url('gold'), 2) + P('M56.5 21.5Q59 11 50 8.5Q44.5 7.5 41 12Z', url('gold'), 2)
    + L('M27 12.5Q32 8 37 12.5', 2.4) + C(32, 8.6, 2, url('gold'), 1.4)
    + L2('M19 53L14.5 60M45 53L49.5 60', 3.4, '#FFC933')
    + C(32, 35, 21, url('gold'), 2.4)
    + C(32, 35, 16, url('dial'), 1.8)
    + L('M32 20.5V23M46.5 35H45M32 49.5V47M17.5 35H19', 2, INK)
    + L('M32 31V23.5M32 31V26', 2.4, '#FF4FD2')
    + C(32, 31, 1.9, '#FF4FD2', 1)
    + eye(25, 34.5, 3.6) + eye(39, 34.5, 3.6)
    + smile(32, 41, 3.8, 1.7)
    + cheek(21.5, 40.5, 2.4, 1.5) + cheek(42.5, 40.5, 2.4, 1.5)
    + shine(19.5, 24, 3.2, 1.7),

    // 2. Firework Comet: a magenta burst of light with a smiling core and a short comet tail.
    `<circle cx="32" cy="30" r="29" fill="${url('burstGlow')}"/>`
    + L('M24 46Q15 55 8 61', 3.2, '#FFC933', ' opacity=".9"') + L('M27 48Q21 56 17 62', 1.8, '#36E2FF', ' opacity=".85"')
    + ring(32, 30, 25, 12).map(([x, y, a], i) => `<path d="M0 -6.5Q3.4 0 0 6.5Q-3.4 0 0 -6.5Z" transform="translate(${x} ${y}) rotate(${a})" fill="${['#FFC933', '#36E2FF', '#FF9AE8'][i % 3]}" stroke="${INK}" stroke-width="1.2"/>`).join('')
    + ring(32, 30, 16.5, 12, 15).map(([x, y]) => `<circle cx="${x}" cy="${y}" r="1.3" fill="#FFF6CC"/>`).join('')
    + C(32, 30, 13, url('magenta'))
    + shine(27, 24.5, 3, 1.6)
    + eye(27.5, 29, 3) + eye(36.5, 29, 3)
    + grin(32, 34, 3.4, 3.4)
    + cheek(23.5, 34, 2, 1.3, '#FFD0F2', '.6') + cheek(40.5, 34, 2, 1.3, '#FFD0F2', '.6'),

    // 3. Confetti Popper: a striped cyan party cone, popping confetti and streamers.
    L('M38 26Q45 14 41 6M42 30Q52 25 56 14', 2.6, '#FF4FD2') + L('M40 28Q50 18 57 23', 2.6, '#FFC933')
    + bit(30, 9, 4, 2.6, 30, CONFETTI[1]) + bit(50, 7, 4, 2.6, -20, CONFETTI[2]) + bit(58, 32, 4, 2.6, 60, CONFETTI[3])
    + bit(47, 39, 3.6, 2.4, 15, CONFETTI[0]) + bit(36, 15, 3.6, 2.4, -40, CONFETTI[4]) + bit(55, 44, 3.4, 2.2, -30, CONFETTI[1])
    + sparkle(25, 17, 2.4, '#FFF6CC') + sparkle(59, 4, 2, '#FFF6CC')
    + P('M5.5 60.5L23 20.5L43.5 41Z', url('cone'), 2.3)
    + L('M10.5 49L28.5 26M15.5 54L35 33', 2.8, '#FFFFFF', ' opacity=".55"')
    + E(33.2, 30.8, 14.5, 5.6, '#0A6E90', 2.2, 45)
    + eye(19, 43, 3) + eye(26.5, 47.5, 3)
    + smile(18, 51, 2.6, 1.5),

    // 4. Sparkler Sprite: a fizzing orange spark-star on a sparkler stick.
    `<circle cx="32" cy="24" r="24" fill="${url('sparkGlow')}"/>`
    + L2('M32 42L29 62', 3.6, '#B9C2D4')
    + ring(32, 24, 22, 10).map(([x, y], i) => L(`M${32 + (x - 32) * 0.62} ${24 + (y - 24) * 0.62}L${x} ${y}`, 1.8, i % 2 ? '#FFE58A' : '#FFFFFF')).join('')
    + ring(32, 24, 23.5, 10, 18).map(([x, y]) => `<circle cx="${x}" cy="${y}" r="1.2" fill="#FFE58A"/>`).join('')
    + `<path d="${starD(32, 24, 19, 11.5, 8, 0)}" fill="${url('spark')}" stroke="${INK}" stroke-width="2.1" stroke-linejoin="round"/>`
    + shine(26, 18, 2.6, 1.5)
    + eye(27.8, 24, 2.9) + eye(36.2, 24, 2.9)
    + grin(32, 28.5, 3, 3)
    + cheek(24, 29, 1.9, 1.2, '#FFD27A', '.7') + cheek(40, 29, 1.9, 1.2, '#FFD27A', '.7'),

    // 5. Balloon Buddy: a shiny red balloon alien on a curly string.
    L('M32 48.5Q28 52 33 55Q38 58 31 62', 1.6, '#E8EEFA')
    + P('M32 5C44.5 5 51.5 15 51.5 26C51.5 37.5 42 47 32 47C22 47 12.5 37.5 12.5 26C12.5 15 19.5 5 32 5Z', url('balloon'))
    + P('M28.5 50L32 46.5L35.5 50Z', url('balloon'), 1.8)
    + shine(21.5, 16, 4.2, 2.4, -40, '.75') + shine(18.5, 24, 1.4, 2.4, -20, '.5')
    + eye(26, 25.5, 3.6) + eye(38, 25.5, 3.6)
    + smile(32, 32.5, 4, 1.7)
    + cheek(20.5, 32, 2.6, 1.6, '#FFC0C8', '.6') + cheek(43.5, 32, 2.6, 1.6, '#FFC0C8', '.6')
    + sparkle(55, 10, 2.4, '#FFC933') + sparkle(8, 40, 2, '#36E2FF'),

    // 6. Top Hat Saucer: a purple saucer dressed up for the party in a gold-banded top hat.
    P('M23.5 16.5L25 2.5Q32 0.5 39 2.5L40.5 16.5Z', '#2A2450', 2)
    + L('M24.6 12Q32 13.8 39.6 12', 3, '#FFC933')
    + E(32, 17, 13.5, 3.2, '#2A2450', 2)
    + shine(28.5, 7, 1.1, 3, 4, '.35')
    + P('M13.5 41Q13.5 19 32 19Q50.5 19 50.5 41Z', url('saucer'), 2.1)
    + shine(21.5, 25.5, 3.2, 1.6)
    + eye(26, 28.5, 3.6) + eye(38, 28.5, 3.6)
    + smile(32, 34, 3.2, 1.6)
    + cheek(20.5, 33.5, 2.2, 1.4) + cheek(43.5, 33.5, 2.2, 1.4)
    + E(32, 43, 29, 8.5, url('saucer'), 2.2)
    + shine(16, 40.5, 5, 1.4, -6, '.5')
    + [11, 21.5, 32, 42.5, 53].map((x, i) => `<circle cx="${x}" cy="${i === 2 ? 46.8 : i % 4 ? 45.8 : 44.2}" r="2" fill="${CONFETTI[i]}" stroke="${INK}" stroke-width=".9"/>`).join('')
    + L('M24 51.5L19.5 59M40 51.5L44.5 59', 2.6, '#FFC933', ' opacity=".8"'),

    // 7. Hourglass Hopper: a glass hourglass on little feet, turning the old year into the new.
    P('M13 7H51V12H13Z', url('gold'), 2) + P('M13 52H51V57H13Z', url('gold'), 2)
    + P('M17 12H47Q47 24 35 31.5Q47 39 47 52H17Q17 39 29 31.5Q17 24 17 12Z', url('glass'), 2.2)
    + P('M23.5 46Q32 41 40.5 46L44 51.5H20Z', url('sand'), 1.2) + L('M32 33V44', 1.6, '#E0A21A')
    + shine(21.5, 18, 1.4, 3.6, -20, '.8')
    + eye(27.5, 20.5, 3) + eye(36.5, 20.5, 3)
    + smile(32, 25.5, 2.6, 1.5)
    + L2('M22 57L19.5 61.5M42 57L44.5 61.5', 3, '#FFC933')
    + sparkle(7, 30, 2.4, '#36E2FF') + sparkle(57, 26, 2.4, '#FFC933'),

    // 8. Ribbon Rocket: a blue party rocket with a porthole face and a gold flame.
    `<path d="M24 47Q32 70 40 47Z" fill="${url('flame')}"/>`
    + P('M21.5 37L11.5 47.5L13 52.5L22.5 46Z', '#FF4FD2', 1.9) + P('M42.5 37L52.5 47.5L51 52.5L41.5 46Z', '#FF4FD2', 1.9)
    + P('M32 3.5Q44 14 43 34Q42.5 43 40 48.5H24Q21.5 43 21 34Q20 14 32 3.5Z', url('rocket'), 2.2)
    + P('M26 12.5Q32 5.5 38 12.5Z', '#FFC933', 1.6)
    + shine(26.5, 22, 1.6, 6, 6, '.45')
    + C(32, 28, 7.6, '#E8F2FF', 1.9)
    + eye(29.3, 27.6, 2.3) + eye(34.7, 27.6, 2.3)
    + smile(32, 31.2, 2, 1.3)
    + L('M24.5 42.5H39.5', 2.4, '#FFC933')
    + L('M44.5 20Q54 16 56 8M19.5 20Q10 16 8 8', 2, '#36E2FF', ' opacity=".85"')
    + P('M29.5 48.5H34.5V51.5H29.5Z', '#2A2450', 1.4),

    // 9. Party Blower: a round green alien tooting a striped party blower.
    P('M26 33H46Q49 33 49.5 30Q52 25 58 26.5Q62.5 28.5 60.5 33.5Q58.5 38 53 36.5Q50 39.5 46 39.5H26Z', url('lime'), 2)
    + L('M31 33V39.5M36 33V39.5M41 33V39.5', 2.2, '#FFC933')
    + L('M53.5 29.5Q57.5 29 57.5 32Q57 34.5 54.5 34', 1.4)
    + P('M61 30.5L63.5 29M61.5 33.5L64 34', 'none', 1.4)
    + C(19, 34, 15, url('lime'))
    + shine(12.5, 26, 3, 1.6)
    + happy(14.5, 31, 2.6, 1.8) + happy(23, 31, 2.6, 1.8)
    + E(26.5, 36.5, 3, 3.6, '#2A6A1A', 1.4)
    + cheek(13, 38.5, 2.4, 1.5, '#FFB0C8', '.6')
    + L('M12 19.5L9 13M21 19L23 12.5', 1.8) + `<circle cx="9" cy="12.5" r="2" fill="#FFC933" stroke="${INK}" stroke-width="1.1"/><circle cx="23" cy="12" r="2" fill="#36E2FF" stroke="${INK}" stroke-width="1.1"/>`
    + bit(46, 16, 3.6, 2.4, 25, CONFETTI[2]) + bit(54, 47, 3.6, 2.4, -25, CONFETTI[1]) + bit(36, 52, 3.4, 2.2, 40, CONFETTI[0])
    + sparkle(39, 22, 2, '#FFF6CC'),
  ],
};
