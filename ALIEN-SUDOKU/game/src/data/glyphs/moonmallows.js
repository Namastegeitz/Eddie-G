/* Moonmallows (Easy, new species #3): sweet candy and dessert aliens in the Soft
   Visitors style. Soft colored outlines, gentle gradients, light from the top
   left; every id is prefixed "mml-". */
import { softKit, INK } from './soft-kit.js';

const { url, rg, lg, eyeDefs, eye, happy, blush, smile, mouth, oh, shine, dot, sparkle } = softKit('mml');
const r2 = (v) => +v.toFixed(2);

/** An ellipse as a path, so it can cut a hole (fill-rule evenodd). */
const ellipsePath = (cx, cy, rx, ry) => `M${cx - rx} ${cy}A${rx} ${ry} 0 1 0 ${cx + rx} ${cy}A${rx} ${ry} 0 1 0 ${cx - rx} ${cy}Z`;

/** A sprinkle: a little rounded rod. */
const sprinkle = (x, y, rot, c) => `<rect x="${r2(x - 2.2)}" y="${r2(y - 0.85)}" width="4.4" height="1.7" rx=".85" transform="rotate(${rot} ${x} ${y})" fill="${c}"/>`;

/** Lollipop swirl: an Archimedean spiral around (cx, cy) from r0 to r1. */
function spiral(cx, cy, r0, r1, turns) {
  const steps = Math.round(turns * 28);
  let d = '';
  for (let k = 0; k <= steps; k++) {
    const t = k / steps;
    const a = t * turns * Math.PI * 2 - Math.PI / 2;
    const r = r0 + (r1 - r0) * t;
    d += `${k ? 'L' : 'M'}${r2(cx + r * Math.cos(a))} ${r2(cy + r * Math.sin(a))}`;
  }
  return d;
}

export default {
  key: 'moonmallows',
  names: ['Moonmallow', 'Gumdrop', 'Jiggle Jelly', 'Cupcake Saucer', 'Sprinkle Ring', 'Swirlypop', 'Lemon Scoop', 'Butterscotch', 'Macaroo'],
  colors: ['#FFD3E2', '#7EE8A0', '#FF7A85', '#FF9CC9', '#8EC8FF', '#6FDCE0', '#FFE27A', '#FFB04D', '#C7B2FF'],
  defs: eyeDefs
    + rg('mallow', '#FFFFFF', '#FFEAF2', '#F4C3D6')
    + rg('mallowtop', '#FFFFFF', '#FFF4F8', '#F9DCE7')
    + rg('gum', '#F2FFF5', '#8EEDB0', '#45C578')
    + rg('jelly', '#FFEFF0', '#FF8F98', '#E5505E')
    + rg('plate', '#FFFFFF', '#EEF3FA', '#C9D5E6')
    + rg('cherry', '#FFD0D6', '#F0475E', '#B21F3A')
    + rg('frost', '#FFF2F8', '#FFAED2', '#F07CB0')
    + rg('biscuit', '#FFF8EA', '#F6DDB2', '#DDB680')
    + lg('wrap', '#FFF0F6', '#F7C2DA')
    + rg('dough', '#FFF1DA', '#EEC48A', '#CF9A5C')
    + rg('icing', '#F4F9FF', '#A2CCFF', '#6C9EEC')
    + rg('pop', '#F0FFFF', '#86E4E8', '#3FC2C9')
    + rg('lemon', '#FFFEF0', '#FFE987', '#F5C842')
    + lg('cone', '#F2CF94', '#D9A35E')
    + `<clipPath id="mml-conecut"><path d="M15.5 33L32 61.5L48.5 33Z"/></clipPath>`
    + rg('scotch', '#FFF3E0', '#FFBE62', '#F0922A')
    + rg('cello', '#FFFBF2', '#FFE2B8', '#F7C27E')
    + rg('mac', '#FBF8FF', '#D2C2FF', '#A88EF0')
    + rg('cream', '#FFFFFF', '#FFF6F0', '#F4DCCB'),
  symbols: [
    // 1. Moonmallow: a puffy marshmallow with a toasted crescent moon on its top
    `<path d="M11.5 23C10.5 32 10.5 42 12 48.5C13.5 55 22 58.5 32 58.5C42 58.5 50.5 55 52 48.5C53.5 42 53.5 32 52.5 23Z" fill="${url('mallow')}" stroke="#D0809F" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<ellipse cx="32" cy="22.5" rx="20.5" ry="8.5" fill="${url('mallowtop')}" stroke="#D0809F" stroke-width="2.2"/>`
    + `<path d="M36.5 16.8A6 6 0 1 0 39.2 26.4A4.6 4.6 0 0 1 36.5 16.8Z" fill="#F1C27A" stroke="#C98E3E" stroke-width="1.2" stroke-linejoin="round" transform="translate(-3 -1) rotate(-12 36 21)"/>`
    + shine(16.5, 34, 2, 5.2, 8, '.85')
    + dot(46, 33, 1.2, '#fff', '.9') + dot(44, 49, 1, '#fff', '.8') + dot(18.5, 50.5, 1, '#fff', '.8')
    + eye(25, 39.5, 3.8, 4.6) + eye(39, 39.5, 3.8, 4.6)
    + blush(18.5, 46, 3.2, 1.9) + blush(45.5, 46, 3.2, 1.9)
    + smile(32, 46, 2.4),

    // 2. Gumdrop: a sugar-dusted gumdrop, sparkling
    `<path d="M9.5 53.5C9.5 49 11 43 13.5 36C17 24.5 23 12.5 32 12.5C41 12.5 47 24.5 50.5 36C53 43 54.5 49 54.5 53.5C54.5 57 50.5 58.5 32 58.5C13.5 58.5 9.5 57 9.5 53.5Z" fill="${url('gum')}" stroke="#2C9A58" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M26 17.5C22 22 19.5 28 18 34" fill="none" stroke="#fff" stroke-width="2.8" stroke-linecap="round" opacity=".85"/>`
    + `<path d="M36 21.5l1.4 1.4-1.4 1.4-1.4-1.4ZM44 31l1.2 1.2-1.2 1.2-1.2-1.2ZM16 45l1.2 1.2-1.2 1.2-1.2-1.2ZM47.5 48l1.3 1.3-1.3 1.3-1.3-1.3ZM29 27.5l1 1-1 1-1-1ZM22.5 53l1.1 1.1-1.1 1.1-1.1-1.1ZM40 54l1 1-1 1-1-1Z" fill="#fff" opacity=".9"/>`
    + sparkle(53.5, 14, 4, '#fff', '#2C9A58')
    + eye(25.5, 40.5, 3.8, 4.6) + eye(38.5, 40.5, 3.8, 4.6)
    + blush(19, 47, 3.1, 1.8) + blush(45, 47, 3.1, 1.8)
    + mouth(32, 46.5, 2.8, 3.3),

    // 3. Jiggle Jelly: a two-tier jelly on a plate, wobbling, cherry on top
    `<ellipse cx="32" cy="55.5" rx="27" ry="5.5" fill="${url('plate')}" stroke="#8C9CC0" stroke-width="2"/>`
    + `<path d="M10.5 53C10 46.5 11.5 41 14.5 37.5H49.5C52.5 41 54 46.5 53.5 53C46 56.5 18 56.5 10.5 53Z" fill="${url('jelly')}" stroke="#B83A4A" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M17.5 38C17 31 18.5 24.5 22 21C26 18.5 38 18.5 42 21C45.5 24.5 47 31 46.5 38C40 40.5 24 40.5 17.5 38Z" fill="${url('jelly')}" stroke="#B83A4A" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M26 22.5C25 27 25 32 26 37.5M38 22.5C39 27 39 32 38 37.5" fill="none" stroke="#FFC4C9" stroke-width="1.6" stroke-linecap="round" opacity=".8"/>`
    + `<path d="M14.5 41.5C13 45 13 48.5 14 51.5" fill="none" stroke="#fff" stroke-width="2.4" stroke-linecap="round" opacity=".8"/><path d="M21.5 25C20.5 28 20.5 31 21 34" fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" opacity=".8"/>`
    + `<path d="M5 41Q3 45 5 49M59 41Q61 45 59 49" fill="none" stroke="#F0A0A8" stroke-width="1.6" stroke-linecap="round"/>`
    + `<path d="M32 13C32.5 9 34.5 6 38 4.5" fill="none" stroke="#5E8A3A" stroke-width="1.8" stroke-linecap="round"/>`
    + `<circle cx="32" cy="15" r="5" fill="${url('cherry')}" stroke="#8E1830" stroke-width="1.5"/>` + dot(30.3, 13.3, 1.3, '#fff', '.9')
    + eye(25.5, 46, 3.4, 4.2) + eye(38.5, 46, 3.4, 4.2)
    + blush(19.5, 51, 2.8, 1.6) + blush(44.5, 51, 2.8, 1.6)
    + smile(32, 51, 2.2),

    // 4. Cupcake Saucer: a cupcake that flies, its frosting the dome, a candy star for an antenna
    `<path d="M15.5 36H48.5L44.5 55.5C44 57.8 42.4 59 40.2 59H23.8C21.6 59 20 57.8 19.5 55.5Z" fill="url(#mml-wrap)" stroke="#C2457F" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M21 38L23.5 57.5M43 38L40.5 57.5" stroke="#F09CC2" stroke-width="1.5" stroke-linecap="round"/>`
    + `<path d="M14 29C13 22 18.5 17.5 23.5 17.5C23.5 12.5 27.5 9.5 32 9.5C36.5 9.5 40.5 12.5 40.5 17.5C45.5 17.5 51 22 50 29Z" fill="${url('frost')}" stroke="#C2457F" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M19.5 24C23 21.5 28 21.5 32 23.5C36 21.5 41 21.5 44.5 24M26 15.5C29 14 34 14 37.5 16.5" fill="none" stroke="#E66FA6" stroke-width="1.5" stroke-linecap="round" opacity=".85"/>`
    + sprinkle(20.5, 26.5, -30, '#FFE27A') + sprinkle(28.5, 19, 20, '#7FE3E8') + sprinkle(37, 25.5, -15, '#B9EC7A') + sprinkle(44, 22, 40, '#FFFFFF') + sprinkle(33.5, 13.5, -50, '#C7B2FF')
    + `<path d="M32 10.5V6.5" stroke="#C2457F" stroke-width="1.8" stroke-linecap="round"/>`
    + `<path d="M32 0.8L33.6 4.1L37.2 4.6L34.6 7.1L35.2 10.7L32 9L28.8 10.7L29.4 7.1L26.8 4.6L30.4 4.1Z" fill="#FFE27A" stroke="#C49420" stroke-width="1.3" stroke-linejoin="round"/>`
    + `<ellipse cx="32" cy="32" rx="28.5" ry="6" fill="${url('biscuit')}" stroke="#B7864A" stroke-width="2.2"/>`
    + `<circle cx="12" cy="32" r="2" fill="#FFE27A" stroke="#B7864A" stroke-width="1.1"/><circle cx="22" cy="34.5" r="2" fill="#7FE3E8" stroke="#B7864A" stroke-width="1.1"/><circle cx="32" cy="35.2" r="2" fill="#FF9CC9" stroke="#B7864A" stroke-width="1.1"/><circle cx="42" cy="34.5" r="2" fill="#B9EC7A" stroke="#B7864A" stroke-width="1.1"/><circle cx="52" cy="32" r="2" fill="#C7B2FF" stroke="#B7864A" stroke-width="1.1"/>`
    + eye(26.8, 45.5, 3.2, 4) + eye(37.2, 45.5, 3.2, 4)
    + blush(23, 51, 2.4, 1.4) + blush(41, 51, 2.4, 1.4)
    + smile(32, 50.8, 2.1),

    // 5. Sprinkle Ring: a donut with blueberry icing and a smile under its hole
    `<path d="${ellipsePath(32, 35, 27, 22.5)}${ellipsePath(32, 29.5, 8, 5.2)}" fill="${url('dough')}" fill-rule="evenodd" stroke="#A86E36" stroke-width="2.2"/>`
    + `<path d="M7.5 33C7.5 20.5 18.5 12.5 32 12.5C45.5 12.5 56.5 20.5 56.5 33C56.5 38.5 55 41.5 52.5 42.5C50.5 43 50 45.5 48.5 47.5C47 49.5 44.5 49 44 47C42.5 49.5 38.5 51.5 34.5 51C32 50.5 31 52.5 28.5 53C26 53.5 24.5 51.5 24.5 49.5C22.5 50.5 19.5 50 18.5 47.5C17 45.5 14.5 46 12.5 44.5C9.5 42.5 7.5 38.5 7.5 33Z${ellipsePath(32, 29.5, 9.6, 6.6)}" fill="${url('icing')}" fill-rule="evenodd" stroke="#4570C0" stroke-width="2.2" stroke-linejoin="round"/>`
    + sprinkle(16, 26, -35, '#FF9CC9') + sprinkle(22, 18.5, 25, '#FFE27A') + sprinkle(33, 17, -10, '#FFFFFF') + sprinkle(44, 19.5, 40, '#B9EC7A') + sprinkle(49.5, 28, -60, '#FF9CC9') + sprinkle(13.5, 35.5, 70, '#FFFFFF') + sprinkle(51, 37, 15, '#FFE27A')
    + shine(17, 21.5, 3.6, 1.7, -35, '.85')
    + eye(26, 41.5, 3.3, 4) + eye(38, 41.5, 3.3, 4)
    + blush(20.5, 46.5, 2.6, 1.5) + blush(43.5, 46.5, 2.6, 1.5)
    + smile(32, 46.5, 2.2),

    // 6. Swirlypop: a lollipop swirl with a bow on its stick
    `<rect x="29.8" y="40" width="4.4" height="21" rx="2.2" fill="#FFFFFF" stroke="#8AA2B8" stroke-width="1.6"/>`
    + `<circle cx="32" cy="25" r="21" fill="${url('pop')}" stroke="#23969E" stroke-width="2.2"/>`
    + `<path d="${spiral(32, 25, 2, 18.8, 2.6)}" fill="none" stroke="#FFFFFF" stroke-width="3.6" stroke-linecap="round" opacity=".9"/>`
    + `<path d="${spiral(32, 25, 5.2, 19.4, 2.35)}" fill="none" stroke="#FF9CC9" stroke-width="1.6" stroke-linecap="round" opacity=".75"/>`
    + `<ellipse cx="32" cy="26" rx="11" ry="8.5" fill="#E6FBFC" opacity=".8"/>`
    + shine(19.5, 13.5, 4, 1.8, -40, '.9')
    + eye(27.2, 24, 3.4, 4.1) + eye(36.8, 24, 3.4, 4.1)
    + blush(22.5, 30, 2.6, 1.5) + blush(41.5, 30, 2.6, 1.5)
    + smile(32, 30, 2.2)
    + `<path d="M32 50C28 46 22 45.5 21.5 49.5C21 53 27.5 53 32 50ZM32 50C36 46 42 45.5 42.5 49.5C43 53 36.5 53 32 50Z" fill="#FF9CC9" stroke="#C2457F" stroke-width="1.5" stroke-linejoin="round"/>`
    + `<path d="M31 51L28 57M33 51L36 57" stroke="#C2457F" stroke-width="2.6" stroke-linecap="round"/><path d="M31 51L28 57M33 51L36 57" stroke="#FF9CC9" stroke-width="1.2" stroke-linecap="round"/>`
    + `<circle cx="32" cy="50" r="2" fill="#FF9CC9" stroke="#C2457F" stroke-width="1.3"/>`,

    // 7. Lemon Scoop: a scoop of lemon ice cream on a waffle cone
    `<path d="M15.5 33L32 61.5L48.5 33Z" fill="url(#mml-cone)" stroke="#A86E36" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<g clip-path="url(#mml-conecut)" stroke="#B9834A" stroke-width="1.2" opacity=".75"><path d="M14 40L40 66M14 48L34 68M22 33L50 61M30 33L54 57M38 33L56 51M50 40L24 66M50 48L30 68M42 33L14 61M34 33L10 57M26 33L8 51"/></g>`
    + `<path d="M14 34C11 33 9.5 30.5 10.5 27.5C10 17 20 8.5 32 8.5C44 8.5 54 17 53.5 27.5C54.5 30.5 53 33 50 34C48 37 45 36.5 43.5 35C41.5 38 37 38 35 35.5C33 38.5 29 38.5 27.5 35.5C25.5 38 21 37.5 19.5 35C18 37 15 36.5 14 34Z" fill="${url('lemon')}" stroke="#C49420" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M40.5 9.5A7 7 0 0 1 53.5 13.5Z" fill="#FFF6B8" stroke="#C49420" stroke-width="1.5" stroke-linejoin="round"/><path d="M47 11.5L44 10.2M47 11.5L46.8 8.6M47 11.5L49.8 10.4" stroke="#E5B830" stroke-width="1" stroke-linecap="round"/>`
    + shine(19, 16.5, 4.2, 2, -38, '.9')
    + eye(25.5, 23.5, 3.6, 4.4) + eye(38.5, 23.5, 3.6, 4.4)
    + blush(19, 29.5, 3, 1.7) + blush(45, 29.5, 3, 1.7)
    + mouth(32, 29, 2.6, 3.1),

    // 8. Butterscotch: a round butterscotch drop in its twisted wrapper
    `<path d="M19 27.5L7.5 19C5.5 18.5 4.5 19.8 5 21.8C6 25.3 6 28.3 5 32C6 35.7 6 38.7 5 42.2C4.5 44.2 5.5 45.5 7.5 45L19 36.5Z" fill="${url('cello')}" stroke="#C77A26" stroke-width="2" stroke-linejoin="round"/>`
    + `<path d="M45 27.5L56.5 19C58.5 18.5 59.5 19.8 59 21.8C58 25.3 58 28.3 59 32C58 35.7 58 38.7 59 42.2C59.5 44.2 58.5 45.5 56.5 45L45 36.5Z" fill="${url('cello')}" stroke="#C77A26" stroke-width="2" stroke-linejoin="round"/>`
    + `<path d="M9 24L17 30M8.5 32H17M9 40L17 34M55 24L47 30M55.5 32H47M55 40L47 34" stroke="#E7A453" stroke-width="1.2" stroke-linecap="round" opacity=".85"/>`
    + `<circle cx="32" cy="32" r="16" fill="${url('scotch')}" stroke="#BF6A1C" stroke-width="2.2"/>`
    + `<path d="M21.5 24.5C24 20 29 17.5 33.5 18" fill="none" stroke="#fff" stroke-width="2.6" stroke-linecap="round" opacity=".85"/>`
    + eye(26.5, 31, 3.4, 4.2) + eye(37.5, 31, 3.4, 4.2)
    + blush(21.5, 37, 2.6, 1.6) + blush(42.5, 37, 2.6, 1.6)
    + smile(32, 37, 2.2),

    // 9. Macaroo: a lavender macaron with a creamy filling
    `<path d="M10 39.5H54C55.5 39.5 56.5 40.5 56 42C55 50.5 45 56.5 32 56.5C19 56.5 9 50.5 8 42C7.5 40.5 8.5 39.5 10 39.5Z" fill="${url('mac')}" stroke="#6A48B8" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M9.5 40.5q2-2 4 0q2-2 4 0q2-2 4 0q2-2 4 0q2-2 4 0q2-2 4 0q2-2 4 0q2-2 4 0q2-2 4 0q2-2 4 0q2-2 4 0" fill="none" stroke="#9B7EE6" stroke-width="1.4" stroke-linecap="round"/>`
    + `<rect x="8.5" y="31" width="47" height="9" rx="4.5" fill="${url('cream')}" stroke="#C9A58E" stroke-width="1.8"/>`
    + `<path d="M8 27C8 17 19 10.5 32 10.5C45 10.5 56 17 56 27C56 29.5 54 31 51 31H13C10 31 8 29.5 8 27Z" fill="${url('mac')}" stroke="#6A48B8" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M9.5 30q2 2 4 0q2 2 4 0q2 2 4 0q2 2 4 0q2 2 4 0q2 2 4 0q2 2 4 0q2 2 4 0q2 2 4 0q2 2 4 0q2 2 4 0" fill="none" stroke="#9B7EE6" stroke-width="1.4" stroke-linecap="round"/>`
    + shine(19, 16.5, 4.4, 2, -20, '.9')
    + eye(25.5, 21.5, 3.4, 4.2) + eye(38.5, 21.5, 3.4, 4.2)
    + blush(19.5, 26.5, 2.7, 1.5) + blush(44.5, 26.5, 2.7, 1.5)
    + `<path d="M28.5 35.2Q32 38.8 35.5 35.2" fill="none" stroke="${INK}" stroke-width="1.6" stroke-linecap="round"/>`,
  ],
};
