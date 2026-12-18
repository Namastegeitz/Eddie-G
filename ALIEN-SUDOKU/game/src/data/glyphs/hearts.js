/* Sweetheart Pulsars (holiday lineup, Pulsar Hearts, Feb 9 - 15): aliens in love with the
   whole galaxy. Heart pulsars, love letters and cupid probes in pink and red, plus sweet
   party colors so all nine tell apart. Ink outline, glossy gradients lit from the top left.
   Every id is prefixed "ph-". */
import { holidayKit } from './holiday-kit.js';

const INK = '#4A0F2A';
const { url, rg, lg, glow, P, C, E, L, L2, eye, dotEye, happy, smile, grin, oh, cheek, shine, sparkle, heartD } = holidayKit('ph', INK);

const heart = (x, y, w, fill, sw = 1.2) => `<path d="${heartD(x, y, w)}" fill="${fill}" stroke="${INK}" stroke-width="${sw}" stroke-linejoin="round"/>`;

export default {
  key: 'hearts',
  names: ['Heart Pulsar', 'Love Letter', 'Cupid Probe', 'Lovebird', 'Sweetheart Ring', 'Choco Truffle', 'Heart Jelly', 'Candy Charm', 'Gift Box Bot'],
  moods: [
    'Beats twice a second', 'Sealed with a heart', 'Never misses its target', 'Sings duets only',
    'A whole planet of affection', 'Sweet in the middle', 'Drifts on a pink tide', 'Twist it open for a smile', 'Wrapped with love',
  ],
  colors: ['#FF3355', '#FFF0DC', '#5CC8FF', '#FF8AC8', '#FFC94A', '#9A5A3A', '#A86BFF', '#6FEFC0', '#FF9A3D'],
  defs: rg('red', '#FFD0D8', '#FF3355', '#A00A2A')
    + glow('pulse', '#FF5A7A', 0.6)
    + rg('paper', '#FFFFFF', '#FFF0DC', '#E6C9A6')
    + lg('flap', [[0, '#FFF8EE'], [1, '#F0D9BC']])
    + rg('probe', '#E6F7FF', '#5CC8FF', '#1A6FA8')
    + rg('wing', '#FFFFFF', '#F2F6FF', '#C2CCE6')
    + rg('bird', '#FFE6F4', '#FF8AC8', '#C83A86')
    + rg('gold', '#FFF6D0', '#FFC94A', '#B07A0A')
    + rg('choco', '#D29470', '#9A5A3A', '#4E2410')
    + lg('cup', [[0, '#E8B48A'], [1, '#B07440']])
    + rg('jelly', '#F0E2FF', '#A86BFF', '#5A22B0')
    + lg('tent', [[0, '#C9A2FF'], [1, '#C9A2FF', 0.2]])
    + rg('mint', '#EFFFF8', '#6FEFC0', '#1E9E72')
    + rg('box', '#FFE2C2', '#FF9A3D', '#B4520A'),
  symbols: [
    // 1. Heart Pulsar: a beating heart-star sending out pulses of love.
    `<circle cx="32" cy="32" r="30" fill="${url('pulse')}"/>`
    + L('M7 18Q3 31 9 44M57 18Q61 31 55 44', 2.2, '#FF9AB0', ' opacity=".85"') + L('M2.5 14Q-2 31 4.5 49M61.5 14Q66 31 59.5 49', 1.6, '#FF9AB0', ' opacity=".5"')
    + `<path d="${heartD(32, 33, 46)}" fill="${url('red')}" stroke="${INK}" stroke-width="2.4" stroke-linejoin="round"/>`
    + shine(20.5, 20.5, 4, 2.2, -40, '.7')
    + eye(25.5, 29.5, 3.6) + eye(38.5, 29.5, 3.6)
    + grin(32, 35.5, 3.8, 3.8)
    + cheek(20, 35, 2.6, 1.6, '#FFC0CC', '.6') + cheek(44, 35, 2.6, 1.6, '#FFC0CC', '.6')
    + L('M27 5H30L31.5 1.5L33.5 8.5L35 5H38', 1.6, '#FFFFFF', ' opacity=".9"'),

    // 2. Love Letter: a fluttering envelope alien, sealed with a red heart.
    P('M9.5 30Q2.5 25 3.5 17Q9.5 19.5 11.5 25', url('paper'), 1.8) + P('M54.5 30Q61.5 25 60.5 17Q54.5 19.5 52.5 25', url('paper'), 1.8)
    + P('M11 18.5H53Q57 18.5 57 22.5V48.5Q57 52.5 53 52.5H11Q7 52.5 7 48.5V22.5Q7 18.5 11 18.5Z', url('paper'))
    + L('M8 51L25 37M56 51L39 37', 1.4, '#C9A27A')
    + P('M8 20.5L32 38L56 20.5', url('flap'), 2)
    + heart(32, 35.5, 12, url('red'), 1.4)
    + eye(21, 42, 3) + eye(43, 42, 3)
    + smile(32, 46, 2.6, 1.5)
    + cheek(16.5, 46.5, 2.2, 1.4) + cheek(47.5, 46.5, 2.2, 1.4)
    + shine(13.5, 25.5, 2.6, 1.3, -20, '.8'),

    // 3. Cupid Probe: a little round probe on feathery wings, with a heart-tipped antenna.
    P('M17.5 30Q6 22 2.5 31Q5 33.5 3 37Q8 37.5 8 41.5Q13 39.5 18 40Z', url('wing'), 1.8)
    + P('M46.5 30Q58 22 61.5 31Q59 33.5 61 37Q56 37.5 56 41.5Q51 39.5 46 40Z', url('wing'), 1.8)
    + L('M6.5 32Q11 31.5 15 34M57.5 32Q53 31.5 49 34', 1.1, '#A9B4D0')
    + L('M38 18.5L45 6', 2.2) + heart(46.5, 4.5, 9, '#FF3355', 1.2)
    + C(32, 36, 17, url('probe'))
    + L('M15.5 38Q32 44 48.5 38', 1.3, '#1A6FA8', ' opacity=".6"')
    + shine(24, 27, 4, 2.2)
    + eye(26, 34.5, 3.6) + eye(38, 34.5, 3.6)
    + smile(32, 41, 3.2, 1.6)
    + cheek(21, 40.5, 2.4, 1.5) + cheek(43, 40.5, 2.4, 1.5)
    + `<circle cx="32" cy="52.5" r="1.6" fill="#FF3355" stroke="${INK}" stroke-width=".9"/>`,

    // 4. Lovebird: a round pink songbird with a heart crest and a happy beak.
    P('M14.5 38Q3 37 2.5 46Q8 44.5 9 49Q12.5 44.5 17 46Z', url('bird'), 1.8)
    + heart(30, 7.5, 10, '#FF3355', 1.2) + heart(37.5, 9.5, 7, '#FF6A88', 1.1)
    + P('M31 12C45 12 52 22 52 35C52 48 43 56.5 31 56.5C19 56.5 11.5 48 11.5 35C11.5 22 18 12 31 12Z', url('bird'))
    + P('M18 39Q21 51 33 48Q28 42 18 39Z', '#FF6AB4', 1.6)
    + shine(20.5, 20.5, 3.6, 1.9)
    + eye(28, 28.5, 3.6) + eye(40, 28.5, 3.6)
    + P('M49.5 32L59 34.5L49.5 38Z', '#FFB23F', 1.6) + L('M50 35.2L56 35', 1, INK)
    + cheek(25.5, 35, 2.4, 1.5, '#FF3F8A', '.45') + cheek(45, 35.5, 2.2, 1.4, '#FF3F8A', '.45')
    + L('M27 56.5L25.5 61M35 56.5L36.5 61', 1.8, '#FFB23F'),

    // 5. Sweetheart Ring: a golden planet wearing a ring of tiny hearts.
    L('M5 40Q2 34 13 28.5', 3.4, INK) + L('M5 40Q2 34 13 28.5', 1.8, '#FF8AC8')
    + C(32, 32, 19, url('gold'))
    + shine(23, 22, 4.2, 2.2)
    + eye(26, 31, 3.6) + eye(38, 31, 3.6)
    + grin(32, 37, 3.6, 3.6)
    + cheek(20.5, 37, 2.4, 1.5, '#FF9A6A', '.55') + cheek(43.5, 37, 2.4, 1.5, '#FF9A6A', '.55')
    + L('M5 40Q8 47 32 45Q56 43 59 34Q61 28.5 51 28.5', 3.4, INK) + L('M5 40Q8 47 32 45Q56 43 59 34Q61 28.5 51 28.5', 1.8, '#FF8AC8')
    + heart(13, 44, 6, '#FF3355', 1) + heart(32, 45.5, 6.5, '#FF3355', 1) + heart(51, 41.5, 6, '#FF3355', 1)
    + sparkle(56, 12, 2.6, '#FFF6D0') + sparkle(9, 17, 2, '#FFF6D0'),

    // 6. Choco Truffle: a round chocolate truffle alien in a fluted paper cup, drizzled on top.
    P('M13.5 41L17.5 57H46.5L50.5 41Z', url('cup'), 2)
    + L('M20 41L22 57M26.5 41L27.5 57M32 41V57M37.5 41L36.5 57M44 41L42 57', 1.2, '#4E2410', ' opacity=".55"')
    + C(32, 30, 21, url('choco'), 2.3)
    + L('M14.5 22Q20 27 25 20Q30 13.5 35 20.5Q40 27 46 20.5Q48.5 18 50 21', 2.6, '#FFE0C8')
    + shine(21, 17.5, 3.2, 1.6, -35, '.45')
    + eye(25.5, 32, 3.6) + eye(38.5, 32, 3.6)
    + smile(32, 39, 3.4, 1.7)
    + cheek(19.5, 38, 2.4, 1.5, '#FF8AA8', '.5') + cheek(44.5, 38, 2.4, 1.5, '#FF8AA8', '.5')
    + heart(47.5, 7.5, 8, '#FF3355', 1.1),

    // 7. Heart Jelly: a violet jellyfish with a heart on its bell, drifting on wavy tentacles.
    L2('M20 36Q17 43 21 49Q25 55 20 61M28 37Q26 45 29.5 51Q33 57 29 62M36 37Q38 45 34.5 51Q31 57 35 62M44 36Q47 43 43 49Q39 55 44 61', 3.4, '#C9A2FF')
    + P('M9.5 37Q9.5 9 32 9Q54.5 9 54.5 37Q50.5 34 46.5 37.5Q42.5 34 38.5 37.5Q35.5 34.5 32 37.5Q28.5 34.5 25.5 37.5Q21.5 34 17.5 37.5Q13.5 34 9.5 37Z', url('jelly'))
    + shine(20, 17.5, 4, 2)
    + heart(43, 18.5, 8, '#FF8AC8', 1.1)
    + eye(25.5, 25.5, 3.4) + eye(37.5, 25.5, 3.4)
    + smile(31.5, 31, 3, 1.5)
    + cheek(20, 30.5, 2.2, 1.4) + cheek(43, 30.5, 2.2, 1.4),

    // 8. Candy Charm: a wrapped mint candy with twisted ends and a sweet smile.
    P('M17 32L4 20Q2.5 24.5 5.5 28L2.5 32L5.5 36Q2.5 39.5 4 44Z', url('mint'), 1.8)
    + P('M47 32L60 20Q61.5 24.5 58.5 28L61.5 32L58.5 36Q61.5 39.5 60 44Z', url('mint'), 1.8)
    + E(32, 32, 17.5, 15, url('mint'))
    + L('M20 21Q24 32 20 43M44 21Q40 32 44 43', 1.4, '#FFFFFF', ' opacity=".65"')
    + shine(25, 22.5, 3.6, 1.8)
    + eye(26.5, 30.5, 3.4) + eye(37.5, 30.5, 3.4)
    + grin(32, 36, 3.2, 3.2)
    + cheek(22, 36, 2.2, 1.4, '#FF8AC8', '.6') + cheek(42, 36, 2.2, 1.4, '#FF8AC8', '.6')
    + heart(32, 51.5, 6, '#FF3355', 1) + sparkle(50, 11, 2.4, '#FFFFFF') + sparkle(13, 54, 2, '#FFFFFF'),

    // 9. Gift Box Bot: an orange present with a big bow, a face and a little antenna.
    P('M31.5 17Q22 5 15 9Q11 14 19 17.5Q24 19 31.5 17Z', '#FF3355', 1.8) + P('M32.5 17Q42 5 49 9Q53 14 45 17.5Q40 19 32.5 17Z', '#FF3355', 1.8)
    + P('M10 18.5H54V27H10Z', url('box'), 2.1)
    + P('M13 27H51V55.5Q51 57.5 49 57.5H15Q13 57.5 13 55.5Z', url('box'), 2.2)
    + `<rect x="28.5" y="18.5" width="7" height="8.5" fill="#FF3355" stroke="${INK}" stroke-width="1.6"/>`
    + `<rect x="13" y="48" width="38" height="5" fill="#FF3355" stroke="${INK}" stroke-width="1.6"/>`
    + C(32, 17.2, 3.6, '#FF5A75', 1.6)
    + eye(25.5, 36, 3.6) + eye(38.5, 36, 3.6)
    + grin(32, 41.5, 3.4, 3.4)
    + cheek(19.5, 41.5, 2.2, 1.4, '#FFE0B0', '.7') + cheek(44.5, 41.5, 2.2, 1.4, '#FFE0B0', '.7')
    + shine(16.5, 31, 1.4, 3, 0, '.5')
    + sparkle(56, 8, 2.4, '#FFF6D0') + sparkle(7, 40, 2, '#FFF6D0'),
  ],
};
