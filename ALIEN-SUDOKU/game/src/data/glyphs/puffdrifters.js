/* Puff Drifters (Easy, new species #2): fluffy floating cloud, seed and spore
   aliens in the Soft Visitors style. Soft colored outlines, gentle gradients,
   light from the top left; every id is prefixed "pfd-". */
import { softKit, INK } from './soft-kit.js';

const { url, rg, lg, eyeDefs, eye, happy, blush, smile, mouth, oh, shine, dot, sparkle } = softKit('pfd');
const r2 = (v) => +v.toFixed(2);
const polar = (cx, cy, r, deg) => [r2(cx + r * Math.cos((deg * Math.PI) / 180)), r2(cy + r * Math.sin((deg * Math.PI) / 180))];

/** A circle with a soft scalloped (fuzzy) edge: n little bumps. */
function fuzz(cx, cy, r, n, bump) {
  let d = '';
  for (let k = 0; k <= n; k++) {
    const [x, y] = polar(cx, cy, r, (360 / n) * k - 90);
    if (k === 0) { d += `M${x} ${y}`; continue; }
    const [qx, qy] = polar(cx, cy, r + bump, (360 / n) * (k - 0.5) - 90);
    d += `Q${qx} ${qy} ${x} ${y}`;
  }
  return `${d}Z`;
}

/** A raindrop centered at (x, y). */
const drop = (x, y, s = 1) => `<path d="M${x} ${r2(y - 6.5 * s)}C${r2(x + 3.2 * s)} ${r2(y - 2 * s)} ${r2(x + 4.2 * s)} ${r2(y + 0.5 * s)} ${r2(x + 4.2 * s)} ${r2(y + 2.2 * s)}C${r2(x + 4.2 * s)} ${r2(y + 4.8 * s)} ${r2(x + 2.2 * s)} ${r2(y + 6.4 * s)} ${x} ${r2(y + 6.4 * s)}C${r2(x - 2.2 * s)} ${r2(y + 6.4 * s)} ${r2(x - 4.2 * s)} ${r2(y + 4.8 * s)} ${r2(x - 4.2 * s)} ${r2(y + 2.2 * s)}C${r2(x - 4.2 * s)} ${r2(y + 0.5 * s)} ${r2(x - 3.2 * s)} ${r2(y - 2 * s)} ${x} ${r2(y - 6.5 * s)}Z" fill="${url('drop')}" stroke="#2F6FBF" stroke-width="1.5" stroke-linejoin="round"/>`
  + `<ellipse cx="${r2(x - 1.5 * s)}" cy="${r2(y + 1 * s)}" rx="${r2(0.9 * s)}" ry="${r2(1.8 * s)}" fill="#fff" opacity=".8"/>`;

// Dandelion clock: sixteen seed spokes with fluffy tips.
const dandySpokes = Array.from({ length: 16 }, (_, k) => {
  const a = k * 22.5 - 90;
  const [x1, y1] = polar(32, 25, 13.5, a);
  const [x2, y2] = polar(32, 25, 20.2, a);
  return `<path d="M${x1} ${y1}L${x2} ${y2}" stroke="#C3BDE2" stroke-width="1.2" stroke-linecap="round"/>`
    + `<circle cx="${x2}" cy="${y2}" r="2.3" fill="#FFFFFF" stroke="#B7B0DA" stroke-width=".9"/>`;
}).join('');

// Seed parachute: fine filaments from the hub to the canopy rim.
const filaments = [[9.5, 23], [12.5, 15], [19.5, 9], [27, 6], [37, 6], [44.5, 9], [51.5, 15], [54.5, 23]]
  .map(([x, y]) => `<path d="M32 29L${x} ${y}" stroke="#BFD9A8" stroke-width="1.1" stroke-linecap="round"/>`).join('');

const HEART = 'M0 3.4C-1.2 2.4-4.4 .2-4.4-2.1C-4.4-3.8-3.1-4.8-1.8-4.8C-.9-4.8-.3-4.3 0-3.6C.3-4.3 .9-4.8 1.8-4.8C3.1-4.8 4.4-3.8 4.4-2.1C4.4 .2 1.2 2.4 0 3.4Z';

export default {
  key: 'puffdrifters',
  names: ['Dandy Puff', 'Drizzle', 'Skywhale', 'Mistling', 'Balloon Puff', 'Pollen Puff', 'Floaty Seed', 'Whirlybird', 'Spore Puff'],
  colors: ['#F2EEDC', '#8EC8FF', '#B9B2FF', '#7FE3E8', '#FF9CC9', '#FFD45C', '#B4EC86', '#FF9E7A', '#DFA2F5'],
  defs: eyeDefs
    + rg('fluff', '#FFFFFF', '#F6F4FC', '#DEDAF0')
    + rg('yolk', '#FFFDEE', '#FFEFA6', '#F3D166')
    + rg('leaf', '#F0FFF2', '#8FE3A3', '#4DBD6F')
    + rg('rain', '#F6FAFF', '#BCD9FA', '#86AEEA')
    + rg('drop', '#EAF7FF', '#82C6FF', '#3F93E8')
    + rg('whale', '#FBFAFF', '#CDC7FF', '#9C93EE')
    + rg('mist', '#F2FFFF', '#A4EEF1', '#5DCBD3')
    + rg('balloon', '#FFF2F8', '#FFA9CF', '#EE78AD')
    + lg('basket', '#EDCB9B', '#B78653')
    + rg('pollen', '#FFFCE4', '#FFD85A', '#F0AA1C')
    + `<linearGradient id="pfd-wing" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#D3E8FF"/></linearGradient>`
    + rg('seed', '#F8FFEE', '#C2EE92', '#88C954')
    + rg('maple', '#FFF1EA', '#FFAE8C', '#EE7A58')
    + `<linearGradient id="pfd-samara" x1="0" y1="1" x2="1" y2="0"><stop offset="0" stop-color="#FFC6AE"/><stop offset=".6" stop-color="#FFE2D3"/><stop offset="1" stop-color="#FFF4EC"/></linearGradient>`
    + rg('spore', '#FDF4FF', '#E3AEF7', '#BF7BE3')
    + rg('heart', '#FFE3EF', '#FF8DBA', '#EE5C98'),
  symbols: [
    // 1. Dandy Puff: a dandelion clock, all fluff, holding on to its stem
    `<path d="M32.5 45C31 50.5 33.5 55.5 32.5 61" fill="none" stroke="#2F8A4E" stroke-width="4" stroke-linecap="round"/><path d="M32.5 45C31 50.5 33.5 55.5 32.5 61" fill="none" stroke="#8FE3A3" stroke-width="1.9" stroke-linecap="round"/>`
    + `<path d="M32.5 56C28 51.5 22 51 18 53.5C21.5 58.5 28 59 32.5 56Z" fill="${url('leaf')}" stroke="#2F8A4E" stroke-width="1.6" stroke-linejoin="round"/>`
    + `<circle cx="32" cy="25" r="22.4" fill="${url('fluff')}" stroke="#B7B0DA" stroke-width="1.5"/>`
    + dandySpokes
    + `<circle cx="32" cy="25" r="13" fill="${url('yolk')}" stroke="#C9A33A" stroke-width="1.8"/>`
    + shine(26.8, 18.5, 3.6, 1.8, -30)
    + eye(27.4, 24.5, 3.2, 3.9) + eye(36.6, 24.5, 3.2, 3.9)
    + blush(23.4, 30, 2.6, 1.5) + blush(40.6, 30, 2.6, 1.5)
    + smile(32, 29.8, 2.2)
    + `<path d="M55 55.5V51M55 51L51.5 47.5M55 51L53.6 46.4M55 51L56.4 46.4M55 51L58.5 47.5" stroke="#B7B0DA" stroke-width="1.1" stroke-linecap="round"/>`
    + `<circle cx="51.5" cy="47.5" r="1.3" fill="#fff" stroke="#B7B0DA" stroke-width=".8"/><circle cx="53.6" cy="46.2" r="1.3" fill="#fff" stroke="#B7B0DA" stroke-width=".8"/><circle cx="56.4" cy="46.2" r="1.3" fill="#fff" stroke="#B7B0DA" stroke-width=".8"/><circle cx="58.5" cy="47.5" r="1.3" fill="#fff" stroke="#B7B0DA" stroke-width=".8"/>`
    + `<ellipse cx="55" cy="56.5" rx="1.3" ry="2" fill="#C9A33A"/>`,

    // 2. Drizzle: a small rain cloud with a happy little shower
    `<path d="M15 42C9 42 5 38 5.5 33C6 28 10 25.5 14 26C13.5 18.5 19.5 13 26.5 14C29.5 9.5 35 8 40 10C45 12 47.5 16 47.5 20C53 20 58.5 24.5 58.5 31C58.5 37.5 53.5 42 47 42Z" fill="${url('rain')}" stroke="#4F7FC0" stroke-width="2.2" stroke-linejoin="round"/>`
    + shine(22.5, 18.5, 4.2, 2, -20, '.9') + dot(12.5, 30.5, 1.5, '#fff', '.85')
    + eye(25.5, 29.5, 3.6, 4.3) + eye(38.5, 29.5, 3.6, 4.3)
    + blush(19.5, 35.5, 3, 1.7) + blush(44.5, 35.5, 3, 1.7)
    + smile(32, 35.5, 2.4)
    + drop(18.5, 51.5) + drop(32, 55.5) + drop(45.5, 51.5),

    // 3. Skywhale: a cloud whale cruising along, puffing a heart
    `<path d="M6.5 35.5C6.5 24 16 17 28.5 17C37 17 43 20.5 47 25.5C49 28 51 27 51.5 23C47.5 21 44.5 17.5 44 13.5C48 13.5 51.5 15.5 54 18C56 15 59.5 13 63 13.5C62.5 17.5 59.5 21.5 56 23C56.5 28 56 32 54.5 35C52 42.5 44 47.5 32.5 47.5C29.5 50 25.5 50 24 47.5C21.5 49.5 17.5 49 16.5 46C13.5 47 10 45 10 42.5C7.5 41.5 6.5 38.5 6.5 35.5Z" fill="${url('whale')}" stroke="#6D63C4" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M12 41C20 44 33 44.5 42 41.5" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round" opacity=".7"/>`
    + `<ellipse cx="36" cy="44.5" rx="3.2" ry="5.2" transform="rotate(-38 36 44.5)" fill="${url('whale')}" stroke="#6D63C4" stroke-width="1.8"/>`
    + shine(17.5, 22.5, 4.8, 2, -18, '.9')
    + eye(16.5, 31.5, 3.3, 4.1) + eye(27.5, 31.5, 3.3, 4.1)
    + blush(11.5, 37, 2.6, 1.6) + blush(32.5, 37, 2.6, 1.6)
    + smile(22, 37, 2.4)
    + `<path d="M22 16.5C21.5 13.5 20 12 18 11M22 16.5C23 13.5 25 12.5 27 12.5" fill="none" stroke="#8FC7F5" stroke-width="1.8" stroke-linecap="round"/>`
    + `<path d="${HEART}" transform="translate(21.5 7) scale(1.15)" fill="${url('heart')}" stroke="#C4507F" stroke-width="1.3" stroke-linejoin="round"/>`,

    // 4. Mistling: a wisp of morning mist that waves hello
    `<ellipse cx="9.5" cy="30" rx="3.4" ry="6" transform="rotate(-38 9.5 30)" fill="${url('mist')}" stroke="#2A939B" stroke-width="2"/>`
    + `<ellipse cx="54.5" cy="37" rx="3.2" ry="5.4" transform="rotate(28 54.5 37)" fill="${url('mist')}" stroke="#2A939B" stroke-width="2"/>`
    + `<path d="M14 50C12.5 43 11.5 35 12 27C12 18.5 16.5 12.5 21.5 11.5C23.5 7.5 28 5.5 32 6.5C36.5 5.5 40.5 7.5 42.5 11.5C48 12.5 52 18.5 52 27C52.5 35 51.5 43 50 50C48.5 54.5 44.5 54.5 42.5 51.5C40.5 55.5 35.5 56.5 32 52.5C28.5 56.5 23.5 55.5 21.5 51.5C19.5 54.5 15.5 54.5 14 50Z" fill="${url('mist')}" stroke="#2A939B" stroke-width="2.2" stroke-linejoin="round"/>`
    + shine(19.5, 19.5, 4.4, 2, -40, '.85') + dot(28, 11.5, 1.5, '#fff', '.85')
    + eye(25.8, 28.5, 3.8, 4.6) + eye(38.2, 28.5, 3.8, 4.6)
    + blush(19.5, 35.5, 3.1, 1.8) + blush(44.5, 35.5, 3.1, 1.8)
    + mouth(32, 35, 2.8, 3.4)
    + `<circle cx="56.5" cy="54" r="3.4" fill="${url('mist')}" stroke="#2A939B" stroke-width="1.5" opacity=".9"/><circle cx="60" cy="47.5" r="1.9" fill="${url('mist')}" stroke="#2A939B" stroke-width="1.2" opacity=".85"/><circle cx="7.5" cy="55.5" r="2.4" fill="${url('mist')}" stroke="#2A939B" stroke-width="1.2" opacity=".85"/>`,

    // 5. Balloon Puff: a puffy balloon floating its basket over the clouds
    `<path d="M27 38.5L27.5 50M37 38.5L36.5 50" stroke="#9A6E8C" stroke-width="1.5" stroke-linecap="round"/>`
    + `<rect x="23.5" y="49" width="17" height="10.5" rx="3" fill="${url('basket')}" stroke="#87582F" stroke-width="1.9"/>`
    + `<path d="M24 53.5H40M29 49.5V59M35 49.5V59" stroke="#9C6A3C" stroke-width="1" opacity=".7"/>`
    + `<path d="M32 42C24 39.5 12.5 31.5 12.5 20.5C12.5 10.5 21 4 32 4C43 4 51.5 10.5 51.5 20.5C51.5 31.5 40 39.5 32 42Z" fill="${url('balloon')}" stroke="#C2457F" stroke-width="2.2" stroke-linejoin="round"/>`
    + `<path d="M23.5 6.5C17.5 12 15.5 21.5 19 31M40.5 6.5C46.5 12 48.5 21.5 45 31" fill="none" stroke="#E86DA2" stroke-width="1.4" stroke-linecap="round" opacity=".7"/>`
    + shine(21, 12, 4.4, 2, -38, '.85')
    + eye(25.8, 21.5, 3.6, 4.4) + eye(38.2, 21.5, 3.6, 4.4)
    + blush(20, 28, 3, 1.8) + blush(44, 28, 3, 1.8)
    + smile(32, 28, 2.4)
    + `<path d="M47 60.5C43.5 60.5 42 57.5 43.2 55.3C42.6 52.3 45.6 50.3 48.3 51.4C49.8 48.8 54 48.4 56 51C59 50.6 61.4 53.2 60.4 56.1C61.8 58.6 59.8 60.8 57.2 60.5Z" fill="${url('fluff')}" stroke="#B7B0DA" stroke-width="1.5" stroke-linejoin="round"/>`,

    // 6. Pollen Puff: a fuzzy ball of pollen with tiny wings, buzzing along
    `<ellipse cx="17.5" cy="16.5" rx="9.2" ry="6" transform="rotate(-38 17.5 16.5)" fill="url(#pfd-wing)" stroke="#86ACD8" stroke-width="1.6" opacity=".95"/>`
    + `<ellipse cx="46.5" cy="16.5" rx="9.2" ry="6" transform="rotate(38 46.5 16.5)" fill="url(#pfd-wing)" stroke="#86ACD8" stroke-width="1.6" opacity=".95"/>`
    + `<path d="M27.5 22C27 16.5 24.5 12.5 21.5 11M36.5 22C37 16.5 39.5 12.5 42.5 11" fill="none" stroke="#8C5E12" stroke-width="1.8" stroke-linecap="round"/>`
    + `<circle cx="21" cy="10.8" r="2.6" fill="${url('pollen')}" stroke="#8C5E12" stroke-width="1.3"/><circle cx="43" cy="10.8" r="2.6" fill="${url('pollen')}" stroke="#8C5E12" stroke-width="1.3"/>`
    + `<path d="${fuzz(32, 39, 18.5, 26, 2.6)}" fill="${url('pollen')}" stroke="#B87E12" stroke-width="2" stroke-linejoin="round"/>`
    + shine(23.5, 28, 4.2, 2, -32, '.85')
    + dot(44, 30, 1.3, '#E39A12', '.7') + dot(47.5, 41, 1.1, '#E39A12', '.7') + dot(16, 43.5, 1.1, '#E39A12', '.7') + dot(41, 52, 1.2, '#E39A12', '.7')
    + eye(25.5, 38.5, 3.8, 4.6) + eye(38.5, 38.5, 3.8, 4.6)
    + blush(19, 45, 3.1, 1.8) + blush(45, 45, 3.1, 1.8)
    + smile(32, 45.5, 2.4)
    + sparkle(7.5, 50, 3, '#FFE27A', '#C9961E') + sparkle(57, 53.5, 2.4, '#FFE27A', '#C9961E'),

    // 7. Floaty Seed: a seed riding its own fluffy parachute
    `<path d="M8 25C9 12.5 19 4.5 32 4.5C45 4.5 55 12.5 56 25C53.5 22.5 50 22.5 47.5 25C45 22.5 41 22.5 38.5 25C36 22.5 28 22.5 25.5 25C23 22.5 19 22.5 16.5 25C14 22.5 10.5 22.5 8 25Z" fill="${url('fluff')}" stroke="#B9CFA6" stroke-width="1.6" stroke-linejoin="round" opacity=".95"/>`
    + filaments
    + `<path d="M32 29V36" stroke="#6E9A45" stroke-width="2.2" stroke-linecap="round"/>`
    + shine(20, 11.5, 4.2, 1.8, -24, '.9')
    + `<path d="M22.5 40C23.5 36 26.5 33.5 29.8 32.8M41.5 40C40.5 36 37.5 33.5 34.2 32.8" fill="none" stroke="#5E9A2E" stroke-width="4" stroke-linecap="round"/><path d="M22.5 40C23.5 36 26.5 33.5 29.8 32.8M41.5 40C40.5 36 37.5 33.5 34.2 32.8" fill="none" stroke="#C2EE92" stroke-width="1.9" stroke-linecap="round"/>`
    + `<path d="M32 35C40.5 35 45.5 41 45.5 48C45.5 55 39.5 60 32 60C24.5 60 18.5 55 18.5 48C18.5 41 23.5 35 32 35Z" fill="${url('seed')}" stroke="#5E9A2E" stroke-width="2.2"/>`
    + shine(24.5, 41, 3.4, 1.7, -30)
    + eye(27.2, 47.5, 3.1, 3.8) + eye(36.8, 47.5, 3.1, 3.8)
    + blush(22.5, 52.5, 2.5, 1.5) + blush(41.5, 52.5, 2.5, 1.5)
    + smile(32, 52.5, 2.1),

    // 8. Whirlybird: a maple seed spinning down on its one big wing
    `<path d="M8 32C6.5 26 9 20.5 14 18M3.5 42C2 37 3 32.5 5.5 29.5" fill="none" stroke="#F2A58A" stroke-width="1.8" stroke-linecap="round" stroke-dasharray="3 2.6"/>`
    + `<path d="M26.5 37C27 26.5 32.5 15.5 42.5 9C48.5 5 56.5 4.5 58.2 9.5C60 15 53.5 22.5 44.5 29C39 33 33.5 36.5 30 39Z" fill="url(#pfd-samara)" stroke="#C9583A" stroke-width="2" stroke-linejoin="round"/>`
    + `<path d="M29.5 36.5C36.5 28.5 45 19.5 55.5 10.5M36.5 30L42 31.5M41 25.5L47 25.5M45.5 20.5L51.5 19M34.5 25L35.5 20M39.5 19.5L40 14.5M44.5 14.5L44.5 10.5" fill="none" stroke="#EE8A6A" stroke-width="1.2" stroke-linecap="round" opacity=".85"/>`
    + `<circle cx="24" cy="44" r="14.5" fill="${url('maple')}" stroke="#C9583A" stroke-width="2.2"/>`
    + shine(17.5, 36.5, 3.8, 1.9, -35)
    + eye(19, 43.5, 3.4, 4.2) + eye(29, 43.5, 3.4, 4.2)
    + blush(14, 49.5, 2.6, 1.6) + blush(34, 49.5, 2.6, 1.6)
    + oh(24, 50, 1.9),

    // 9. Spore Puff: a squishy puffball sending up little spore clouds
    `<circle cx="28.5" cy="12.5" r="3.7" fill="${url('spore')}" stroke="#9A55C4" stroke-width="1.4" opacity=".9"/><circle cx="35.5" cy="5.6" r="2.6" fill="${url('spore')}" stroke="#9A55C4" stroke-width="1.2" opacity=".85"/>`
    + `<circle cx="34" cy="21" r="4.8" fill="${url('spore')}" stroke="#9A55C4" stroke-width="1.5"/>`
    + sparkle(22, 6.5, 2.6, '#fff', '#B77FDB') + sparkle(43.5, 13.5, 2.2, '#fff', '#B77FDB')
    + `<path d="M9 47C9 35 19 27 32 27C45 27 55 35 55 47C55 55 45 59.5 32 59.5C19 59.5 9 55 9 47Z" fill="${url('spore')}" stroke="#8E48B8" stroke-width="2.2"/>`
    + `<ellipse cx="32" cy="28.8" rx="3.6" ry="1.5" fill="#B06AD6" stroke="#8E48B8" stroke-width="1"/>`
    + shine(19.5, 35, 4.2, 2, -28, '.8')
    + dot(44.5, 34.5, 1.5, '#fff', '.6') + dot(49.5, 42, 1.2, '#fff', '.6') + dot(14.5, 45, 1.1, '#fff', '.6') + dot(39.5, 31.5, 1, '#fff', '.6')
    + eye(24.5, 43.5, 3.8, 4.6) + eye(39.5, 43.5, 3.8, 4.6)
    + blush(18, 50, 3.1, 1.8) + blush(46, 50, 3.1, 1.8)
    + mouth(32, 49.5, 2.8, 3.3),
  ],
};
