/* Jelly Reef (Medium, new species #2): the troublemakers of the space sea. Glossy,
   glowing sea creatures with sly eyes and cheeky grins. Light from the top left;
   every id is prefixed "jly-". */
const f = (v) => +v.toFixed(2);
const url = (n) => `url(#jly-${n})`;
/** Radial gradient lit from the top left: highlight, body, shade. */
const rg = (n, a, b, c) => `<radialGradient id="jly-${n}" cx=".36" cy=".3" r=".85"><stop offset="0" stop-color="${a}"/><stop offset=".5" stop-color="${b}"/><stop offset="1" stop-color="${c}"/></radialGradient>`;
/** Soft glow that fades to nothing. */
const glow = (n, c) => `<radialGradient id="jly-${n}"><stop offset="0" stop-color="${c}" stop-opacity=".95"/><stop offset=".4" stop-color="${c}" stop-opacity=".45"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></radialGradient>`;
const INK = '#14112E';

/** Glossy eye: white with a dark pupil looking (dx, dy), and a glint. */
const eye = (x, y, r, dx, dy, ink, ry = r * 1.12) =>
  `<ellipse cx="${x}" cy="${y}" rx="${r}" ry="${f(ry)}" fill="${url('sclera')}" stroke="${ink}" stroke-width="1.7"/>`
  + `<circle cx="${f(x + dx)}" cy="${f(y + dy)}" r="${f(r * 0.56)}" fill="${INK}"/>`
  + `<circle cx="${f(x + dx - r * 0.2)}" cy="${f(y + dy - r * 0.24)}" r="${f(r * 0.2)}" fill="#fff"/>`;
/** Sly half-lid over the top of an eye; t1/t2 tilt its edge (left, right). */
const lid = (x, y, r, t1, t2, fill, ink, ry = r * 1.12) =>
  `<path d="M${f(x - r - 0.4)} ${f(y + t1)}Q${x} ${f(y - ry * 2.1)} ${f(x + r + 0.4)} ${f(y + t2)}Z" fill="${fill}" stroke="${ink}" stroke-width="1.7" stroke-linejoin="round"/>`;
/** Open grin: dark mouth, a row of teeth, a tongue. */
const grin = (x, y, w, h, ink, tongue = '#FF7FA8') =>
  `<path d="M${f(x - w)} ${y}Q${x} ${f(y + 1.6)} ${f(x + w)} ${y}Q${f(x + w * 0.8)} ${f(y + h)} ${x} ${f(y + h)}Q${f(x - w * 0.8)} ${f(y + h)} ${f(x - w)} ${y}Z" fill="#3A0A2A" stroke="${ink}" stroke-width="1.6" stroke-linejoin="round"/>`
  + `<path d="M${f(x - w * 0.55)} ${f(y + h - 0.6)}Q${x} ${f(y + h * 0.35)} ${f(x + w * 0.55)} ${f(y + h - 0.6)}Q${x} ${f(y + h + 0.3)} ${f(x - w * 0.55)} ${f(y + h - 0.6)}Z" fill="${tongue}"/>`
  + `<path d="M${f(x - w * 0.82)} ${f(y + 0.4)}Q${x} ${f(y + 2.4)} ${f(x + w * 0.82)} ${f(y + 0.4)}L${f(x + w * 0.7)} ${f(y + 1.9)}Q${x} ${f(y + 3.4)} ${f(x - w * 0.7)} ${f(y + 1.9)}Z" fill="#fff"/>`;
/** Lopsided smirk, the right corner up. */
const smirk = (x, y, w, ink) => `<path d="M${f(x - w)} ${f(y + 0.6)}Q${f(x - w * 0.1)} ${f(y + 2.6)} ${f(x + w)} ${f(y - 1.8)}" fill="none" stroke="${ink}" stroke-width="1.9" stroke-linecap="round"/>`;
/** Tongue poking out below a mouth corner. */
const tongue = (x, y, ink) => `<path d="M${f(x - 2.4)} ${y}Q${f(x - 2.6)} ${f(y + 4.6)} ${x} ${f(y + 4.6)}Q${f(x + 2.6)} ${f(y + 4.6)} ${f(x + 2.4)} ${y}Z" fill="#FF7FA8" stroke="${ink}" stroke-width="1.3" stroke-linejoin="round"/>`
  + `<path d="M${x} ${f(y + 0.6)}V${f(y + 3)}" stroke="#D84A7A" stroke-width=".9" stroke-linecap="round"/>`;
const shine = (x, y, rx, ry, rot = 0, o = '.65') => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}"${rot ? ` transform="rotate(${rot} ${x} ${y})"` : ''} fill="#fff" opacity="${o}"/>`;
const blush = (x, y, rx = 2.8, ry = 1.7) => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="#FF6FA8" opacity=".5"/>`;
/** A glowing speck: halo plus a bright core. */
const spark = (x, y, r, halo, core = '#fff') => `<circle cx="${x}" cy="${y}" r="${f(r * 2.4)}" fill="${url(halo)}"/><circle cx="${x}" cy="${y}" r="${r}" fill="${core}"/>`;
/** Two-tone stroke (dark rim, colored core) for tentacles, stalks and branches. */
const limb = (d, dark, light, w) => `<path d="${d}" fill="none" stroke="${dark}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`
  + `<path d="${d}" fill="none" stroke="${light}" stroke-width="${f(w - 3.4)}" stroke-linecap="round" stroke-linejoin="round"/>`;

/** A five-armed star with rounded tips and soft inner corners. */
function star(cx, cy, R, r, rot) {
  const pt = (k) => {
    const a = ((rot - 90 + k * 36) * Math.PI) / 180;
    const rr = k % 2 ? r : R;
    return [cx + rr * Math.cos(a), cy + rr * Math.sin(a)];
  };
  const lerp = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t];
  const P = (p) => `${f(p[0])} ${f(p[1])}`;
  let d = '';
  for (let i = 0; i < 5; i++) {
    const tip = pt(2 * i), inn = pt(2 * i + 1), prevIn = pt(2 * i - 1 + (i ? 0 : 10)), nextTip = pt(2 * i + 2);
    const a = lerp(prevIn, tip, 0.76), b = lerp(tip, inn, 0.24), c = lerp(tip, inn, 0.84), e = lerp(inn, nextTip, 0.16);
    d += `${i ? 'L' : 'M'}${P(a)}Q${P(tip)} ${P(b)}L${P(c)}Q${P(inn)} ${P(e)}`;
  }
  return `${d}Z`;
}

export default {
  key: 'jellyreef',
  names: ['Jelly Jester', 'Star Snatcher', 'Spiral Sneak', 'Lantern Lurker', 'Puff Bluff', 'Coral Crook', 'Manta Zoom', 'Snip Snap', 'Clam Scam'],
  colors: ['#FF6FD8', '#FF8C36', '#FFD34A', '#4F86FF', '#A6E84A', '#FF5258', '#2FE0C8', '#A56CFF', '#EEE6FF'],
  defs: rg('sclera', '#FFFFFF', '#F6F4FF', '#D6D0EE')
    + rg('jelly', '#FFE6F8', '#FF8EE0', '#D23CAE')
    + rg('jellyin', '#FFFFFF', '#FFC6F0', '#FF8EE0')
    + rg('star', '#FFE6C6', '#FF8E3C', '#D2561A')
    + rg('shell', '#FFF8D8', '#FFD658', '#D99A16')
    + rg('naut', '#FFE6D6', '#FF9A7A', '#C8503A')
    + rg('angler', '#DCE8FF', '#5C8CFF', '#2440B8')
    + rg('puff', '#F2FFD8', '#AEEA56', '#5EA41E')
    + rg('coral', '#FFD6D2', '#FF5E62', '#B81E30')
    + rg('manta', '#D6FFF6', '#36E2CA', '#0A8E88')
    + rg('crab', '#EFE2FF', '#AE78FF', '#5A2CC0')
    + rg('clam', '#FFFFFF', '#EEE6FF', '#B4A6E0')
    + rg('pearl', '#FFFFFF', '#FFE8F6', '#E0A8D0')
    + rg('rock', '#8A84B0', '#4E4878', '#262246')
    + glow('gy', '#FFF27A') + glow('gp', '#FFC2F0') + glow('gc', '#9FFFF0') + glow('gw', '#FFFFFF'),
  symbols: [
    // 1. Jelly Jester: a glowing pink bell, sly eyes, tongue out, strings trailing below
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + limb('M15 33C11 40 16 45 12 52C10 56 13 59 15.5 57.5', '#7A0E5C', '#FF9AE2', 5)
    + limb('M49 33C53 40 48 45 52 52C54 56 51 59 48.5 57.5', '#7A0E5C', '#FF9AE2', 5)
    + limb('M23.5 35C22 43 26.5 49 23.5 56C22.5 59 24 61 26 60.5', '#7A0E5C', '#FFB8EC', 5)
    + limb('M40.5 35C42 43 37.5 49 40.5 56C41.5 59 40 61 38 60.5', '#7A0E5C', '#FFB8EC', 5)
    + `<path d="M28.5 34C26 42 31 46 29 52C28 56 30.5 59.5 33 58C36 56 33 52.5 35 48C37 43.5 34.5 38 35.5 34Z" fill="${url('jellyin')}" stroke="#7A0E5C" stroke-width="2"/>`
    + `<path d="M7 31.5C7 15.5 18 5 32 5C46 5 57 15.5 57 31.5C57 35 54.5 36.6 52 34.4C50 37.6 46.4 37.8 44.6 35C42.6 38.2 38.4 38.2 36.6 35.4C34.8 38.4 29.2 38.4 27.4 35.4C25.6 38.2 21.4 38.2 19.4 35C17.6 37.8 14 37.6 12 34.4C9.5 36.6 7 35 7 31.5Z" fill="${url('jelly')}" stroke="#7A0E5C" stroke-width="2.4"/>`
    + `<path d="M12 29C12 19 20 11.5 32 11.5C44 11.5 52 19 52 29" fill="none" stroke="#FFD6F4" stroke-width="1.4" opacity=".7"/>`
    + shine(17, 16, 5, 2.6, -38)
    + spark(20.5, 26.5, 1, 'gp') + spark(46, 14, 1.1, 'gp') + spark(50, 25, .9, 'gp') + spark(31, 8.6, .8, 'gp')
    + eye(25, 22, 4.6, 1.4, 1, '#7A0E5C') + lid(25, 22, 4.6, -.4, -1.8, '#FF7AD8', '#7A0E5C')
    + eye(39, 22, 4.6, 1.4, 1, '#7A0E5C') + lid(39, 22, 4.6, -1.8, -.4, '#FF7AD8', '#7A0E5C')
    + smirk(32.5, 30.4, 5.4, '#7A0E5C') + tongue(35.2, 31, '#7A0E5C')
    + `</g>`,

    // 2. Star Snatcher: a chunky orange starfish with a sneaky grin, one arm waving
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + `<path d="${star(32, 34, 31, 14.5, -6)}" fill="${url('star')}" stroke="#7A2A04" stroke-width="2.4"/>`
    + `<path d="${star(32, 34, 23, 10.5, -6)}" fill="none" stroke="#FFD2A0" stroke-width="1.2" opacity=".55"/>`
    + `<g fill="#C8520E" opacity=".7"><circle cx="28.5" cy="12" r="1.4"/><circle cx="30" cy="17" r="1.2"/><circle cx="11.5" cy="27.5" r="1.3"/><circle cx="16.5" cy="29" r="1.1"/><circle cx="51.5" cy="25" r="1.3"/><circle cx="46.5" cy="27.5" r="1.1"/><circle cx="18" cy="52" r="1.3"/><circle cx="21.5" cy="47.5" r="1.1"/><circle cx="45" cy="54" r="1.3"/><circle cx="42" cy="49" r="1.1"/></g>`
    + shine(25.5, 13.5, 2, 4.4, 14)
    + eye(26.5, 32, 4.4, 1.6, .6, '#7A2A04') + lid(26.5, 32, 4.4, -1.4, -.2, '#FFAE5A', '#7A2A04')
    + eye(38.5, 31, 4.4, 1.6, .6, '#7A2A04')
    + `<path d="M34.2 25.2Q38.4 22.6 42.6 25" fill="none" stroke="#7A2A04" stroke-width="2" stroke-linecap="round"/>`
    + grin(32.5, 38.6, 6, 5.4, '#7A2A04')
    + blush(20.5, 38.5) + blush(44.5, 37.5)
    + `</g>`,

    // 3. Spiral Sneak: a striped nautilus shell, a big sly eye and curly arms peeking out
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + limb('M17 44C12 48 9 53 12 57C14 59.5 17 58 16 55.5', '#7A2A10', '#FFB49A', 5)
    + limb('M21 46C19 52 20 57 24 59C27 60 28.5 57 26.5 55.5', '#7A2A10', '#FFB49A', 5)
    + limb('M14 41C8.5 41 4.5 44.5 5 49C5.5 51.5 8.5 51.5 8.5 49', '#7A2A10', '#FFB49A', 5)
    + `<circle cx="36" cy="30" r="24" fill="${url('shell')}" stroke="#7A4A04" stroke-width="2.4"/>`
    + `<g fill="none" stroke="#C8701A" stroke-width="3.4" opacity=".75"><path d="M36 6.4C40 11 41 15 40 19"/><path d="M52 12.5C50 17.5 47.5 20 44 21.5"/><path d="M59.6 29C55 30 51.5 29.8 48 28.2"/><path d="M55 45C50.5 42 48.2 39 47 35.5"/><path d="M42 53.2C41 48.5 41.4 45 43 41.5"/></g>`
    + `<path d="M36 30C36 27 39.5 26 41.5 28C44 30.5 42.5 35.5 38 36C32.5 36.5 29.5 31 31.5 26C34 20 42.5 18.5 47 23C52.5 28.5 50 38.5 43 41.5" fill="none" stroke="#7A4A04" stroke-width="2.2"/>`
    + shine(26, 14, 6, 2.6, -36)
    + `<path d="M12.5 26C12.5 21 17 17.5 22 18C27.5 18.5 30.5 23 30.5 29C30.5 37 26 44 19.5 44.5C13.5 45 10 40 10.5 34.5Z" fill="${url('naut')}" stroke="#7A2A10" stroke-width="2.3"/>`
    + `<path d="M10.8 31.5C14 29 19 28.6 23 30" fill="none" stroke="#7A2A10" stroke-width="1.3" opacity=".6"/>`
    + eye(20.5, 34.5, 5.4, 1.8, .8, '#7A2A10') + lid(20.5, 34.5, 5.4, -2, .4, '#FF9A7A', '#7A2A10')
    + smirk(20, 42, 3.4, '#7A2A10')
    + `</g>`,

    // 4. Lantern Lurker: an anglerfish with a glowing lure, a huge underbite and a mean little eye
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + `<path d="M50 34L61 24.5C62.5 30 62.5 40 61 46L50 40Z" fill="${url('angler')}" stroke="#0C1C66" stroke-width="2.2"/>`
    + limb('M28 17C26 9 18 5 11.5 8.5', '#0C1C66', '#7FA6FF', 4.6)
    + `<circle cx="10" cy="10.5" r="9" fill="${url('gy')}"/>`
    + `<circle cx="10" cy="10.5" r="4.2" fill="#FFF6A8" stroke="#8A6A00" stroke-width="1.6"/><circle cx="8.8" cy="9.2" r="1.4" fill="#fff"/>`
    + `<path d="M4 34C4 22 15 15.5 28 15.5C42 15.5 52.5 24 52.5 36C52.5 48 43 56.5 30 56.5C16 56.5 4 48 4 34Z" fill="${url('angler')}" stroke="#0C1C66" stroke-width="2.4"/>`
    + `<path d="M33 16.4L35.5 11L38.5 17.4M40.5 19L44 14.5L45.5 21.4" fill="${url('angler')}" stroke="#0C1C66" stroke-width="1.8"/>`
    + `<path d="M5.5 33C10 36.5 18 38 27 37.5C31.5 41 32 47 28.5 51.5C21 54 10.5 50.5 6.6 43C5.6 40 5.2 36.5 5.5 33Z" fill="#14082E" stroke="#0C1C66" stroke-width="2.2"/>`
    + `<path d="M7.5 35.4L9 39.4L11 36M13 36.8L14.6 41L16.6 37.4M18.6 37.6L20.2 42L22.4 37.9M24.4 37.8L25.8 42.2L27.8 38.2" fill="#fff" stroke="#0C1C66" stroke-width="1"/>`
    + `<path d="M10.5 48.2L12.4 44.6L14.4 49M16.6 50.6L18.6 46.2L20.6 51.2M23 51.6L24.8 47L26.6 51.2" fill="#fff" stroke="#0C1C66" stroke-width="1"/>`
    + `<path d="M38 41C43 42 46.5 46 46 50.5C42 50 38.5 46.5 38 41Z" fill="#7FA6FF" stroke="#0C1C66" stroke-width="1.8"/>`
    + shine(36, 21, 6, 2.4, -14) + spark(44, 30, .9, 'gc') + spark(40, 35.5, .8, 'gc') + spark(47.5, 37, .8, 'gc')
    + eye(29, 27.5, 4.6, -1.6, .8, '#0C1C66')
    + `<path d="M23 21.6L34.5 25" fill="none" stroke="#0C1C66" stroke-width="2.6"/>`
    + `</g>`,

    // 5. Puff Bluff: a spiky pufferfish puffed up big, pretending to be scary
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + Array.from({ length: 16 }, (_, k) => {
      const a = ((k * 22.5 + 11) * Math.PI) / 180;
      const p = (r, da = 0) => `${f(32 + r * Math.cos(a + da))} ${f(34 + r * Math.sin(a + da))}`;
      return `<path d="M${p(19, -0.17)}L${p(29.5)}L${p(19, 0.17)}Z" fill="#E8FFB0" stroke="#2E5A0A" stroke-width="1.8"/>`;
    }).join('')
    + `<path d="M53 30L59.5 25C61 29 61 36 59.5 40L53 36Z" fill="${url('puff')}" stroke="#2E5A0A" stroke-width="2"/>`
    + `<circle cx="32" cy="34" r="21" fill="${url('puff')}" stroke="#2E5A0A" stroke-width="2.4"/>`
    + `<path d="M15 41C20 50 28 53.5 36 53C43 52.5 48 49 50.5 43C44 47 36 48.5 28 47.5C22 46.6 18 44.5 15 41Z" fill="#F4FFD8" opacity=".75"/>`
    + `<g fill="#5E9A1E" opacity=".55"><circle cx="22" cy="20" r="1.5"/><circle cx="28" cy="16.4" r="1.3"/><circle cx="40" cy="17" r="1.5"/><circle cx="46" cy="22" r="1.3"/></g>`
    + shine(22.5, 22.5, 5, 2.4, -36)
    + eye(24.5, 31.5, 5, 1.2, .9, '#2E5A0A') + eye(40, 31.5, 5, -1.2, .9, '#2E5A0A')
    + `<path d="M18.6 23.8L29 26.6M45.6 23.8L35.4 26.6" fill="none" stroke="#2E5A0A" stroke-width="2.6"/>`
    + blush(18.5, 39.5, 3.4, 2) + blush(46, 39.5, 3.4, 2)
    + `<ellipse cx="32.5" cy="42.5" rx="4.4" ry="3.6" fill="#FF7FA8" stroke="#2E5A0A" stroke-width="1.8"/><ellipse cx="32.5" cy="42.8" rx="2" ry="1.5" fill="#7A1A3C"/>`
    + `</g>`,

    // 6. Coral Crook: a branching red coral with polyp tips and a shifty grin on its trunk
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + `<path d="M14 61.5C14 56 21 53 32 53C43 53 50 56 50 61.5Z" fill="${url('rock')}" stroke="#1A1636" stroke-width="2"/>`
    + limb('M32 56V38M32 40C26 36 21 31 18 22M19.5 26C15 24 11 20 9.5 14M18 22C18.5 16 16.5 11 14 7.5M32 40C38 36 43 31 46 22M44.6 26C49 24 53 20 54.5 14M46 22C45.5 16 47.5 11 50 7.5M32 36C31.5 28 33 20 32 12', '#6A0A16', '#FF6A6E', 9)
    + [[9.5, 14], [14, 7.5], [32, 12], [50, 7.5], [54.5, 14]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="4.6" fill="${url('coral')}" stroke="#6A0A16" stroke-width="2"/><circle cx="${x}" cy="${y}" r="1.7" fill="#FFE0DA"/>`).join('')
    + `<path d="M22 42C22 35.5 26.5 32 32 32C37.5 32 42 35.5 42 42C42 49 37.5 54 32 54C26.5 54 22 49 22 42Z" fill="${url('coral')}" stroke="#6A0A16" stroke-width="2.3"/>`
    + shine(26.5, 36.5, 2.4, 1.4, -30) + shine(29.5, 13, 1.2, 2.4, 20, '.5')
    + eye(27.6, 41.5, 3.6, 1.6, .4, '#6A0A16') + lid(27.6, 41.5, 3.6, -1.2, .2, '#FF6A6E', '#6A0A16')
    + eye(36.6, 41.5, 3.6, 1.6, .4, '#6A0A16') + lid(36.6, 41.5, 3.6, .2, -1.2, '#FF6A6E', '#6A0A16')
    + grin(32.6, 47.4, 4.4, 4, '#6A0A16')
    + `</g>`,

    // 7. Manta Zoom: a teal manta ray gliding at you, wide grin, whip tail
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + limb('M32 42C33 50 38 54 36 61', '#064A46', '#5EF0DA', 4.4)
    + `<path d="M32 16C38 16 43 19.5 47 23.5C52 28 57 30 62 31.5C58 35 52 38.5 45 40.5C40 42 36 44.5 32 47C28 44.5 24 42 19 40.5C12 38.5 6 35 2 31.5C7 30 12 28 17 23.5C21 19.5 26 16 32 16Z" fill="${url('manta')}" stroke="#064A46" stroke-width="2.4"/>`
    + `<path d="M24.5 19.5C22.5 15 23 10.5 25.5 8.5C27.5 11 28.5 14.5 28.5 17.5ZM39.5 19.5C41.5 15 41 10.5 38.5 8.5C36.5 11 35.5 14.5 35.5 17.5Z" fill="${url('manta')}" stroke="#064A46" stroke-width="2"/>`
    + `<path d="M8 32C14 31 19 28.5 22.5 25M56 32C50 31 45 28.5 41.5 25" fill="none" stroke="#0A8E88" stroke-width="1.4" opacity=".7"/>`
    + `<g fill="#BFFFF2" opacity=".75"><circle cx="14" cy="31" r="1.3"/><circle cx="18.5" cy="34" r="1.1"/><circle cx="50" cy="31" r="1.3"/><circle cx="45.5" cy="34" r="1.1"/></g>`
    + shine(26, 22, 5, 1.8, -20)
    + eye(25.5, 25.5, 3.8, 1.2, .8, '#064A46') + eye(38.5, 25.5, 3.8, 1.2, .8, '#064A46')
    + `<path d="M22.5 33.5Q32 39.5 41.5 33.5Q38.5 41.5 32 41.5Q25.5 41.5 22.5 33.5Z" fill="#3A0A2A" stroke="#064A46" stroke-width="1.7"/>`
    + `<path d="M24.4 34.6Q32 38.6 39.6 34.6L38.8 36Q32 39.6 25.2 36Z" fill="#fff"/>`
    + `<path d="M28 39.8Q32 37.6 36 39.8Q32 41.2 28 39.8Z" fill="#FF7FA8"/>`
    + `</g>`,

    // 8. Snip Snap: a purple crab with both claws up and eyes on stalks
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + limb('M18 47L9 52L7 58M20 51L13 57L13 61.5M46 47L55 52L57 58M44 51L51 57L51 61.5', '#2A0E66', '#B88AFF', 4.4)
    + limb('M18 40C13 38 10 34 10 28M46 40C51 38 54 34 54 28', '#2A0E66', '#B88AFF', 5.4)
    + `<path d="M12.5 29.5C5 30 1.5 23 3 16C4 11.5 7.5 8 11 8.5L10.5 14.5C8.5 15.5 7.5 18.5 9 21C10 22.5 12 22.6 13.4 21.4L18.5 17C20 23.5 18.5 29 12.5 29.5Z" fill="${url('crab')}" stroke="#2A0E66" stroke-width="2.2"/>`
    + `<path d="M51.5 29.5C59 30 62.5 23 61 16C60 11.5 56.5 8 53 8.5L53.5 14.5C55.5 15.5 56.5 18.5 55 21C54 22.5 52 22.6 50.6 21.4L45.5 17C44 23.5 45.5 29 51.5 29.5Z" fill="${url('crab')}" stroke="#2A0E66" stroke-width="2.2"/>`
    + limb('M26 34L23.5 20M38 34L40.5 20', '#2A0E66', '#B88AFF', 4.4)
    + `<path d="M13 41C13 33 21 29.5 32 29.5C43 29.5 51 33 51 41C51 49.5 43 54.5 32 54.5C21 54.5 13 49.5 13 41Z" fill="${url('crab')}" stroke="#2A0E66" stroke-width="2.4"/>`
    + shine(22, 34, 5, 2, -16) + shine(5.6, 16, 1.4, 3, 16, '.55') + shine(57.6, 14, 1.4, 3, -16, '.55')
    + eye(23, 17, 4.6, 1.6, .2, '#2A0E66') + eye(41, 17, 4.6, -1.6, .2, '#2A0E66')
    + lid(23, 17, 4.6, -.6, -1.6, '#B88AFF', '#2A0E66') + lid(41, 17, 4.6, -1.6, -.6, '#B88AFF', '#2A0E66')
    + grin(32, 42, 7, 5.6, '#2A0E66')
    + blush(19.5, 44, 3, 1.8) + blush(44.5, 44, 3, 1.8)
    + `</g>`,

    // 9. Clam Scam: a pearly clam showing off a "pearl", two shifty eyes in the dark
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + `<path d="M8 27C8 15 18.5 5.5 32 5.5C45.5 5.5 56 15 56 27C52 30 44 31.5 32 31.5C20 31.5 12 30 8 27Z" fill="${url('clam')}" stroke="#3A2E6A" stroke-width="2.4"/>`
    + `<path d="M32 8V30M23 9L20.5 29.5M41 9L43.5 29.5M15.5 13.5L12.5 28M48.5 13.5L51.5 28" fill="none" stroke="#9A8ACC" stroke-width="1.5" opacity=".8"/>`
    + `<path d="M9 30C14 33 22 34.5 32 34.5C42 34.5 50 33 55 30C54 36 48 39 32 39C16 39 10 36 9 30Z" fill="#1A0A26" stroke="#3A2E6A" stroke-width="2"/>`
    + `<ellipse cx="23.5" cy="34.6" rx="2.6" ry="2" fill="#FFF27A"/><ellipse cx="40.5" cy="34.6" rx="2.6" ry="2" fill="#FFF27A"/>`
    + `<ellipse cx="24.3" cy="35" rx="1" ry="1.2" fill="#1A0A26"/><ellipse cx="41.3" cy="35" rx="1" ry="1.2" fill="#1A0A26"/>`
    + `<path d="M5 38C9 36.5 14 37.5 18 38.5C22 39.5 27 40 32 40C37 40 42 39.5 46 38.5C50 37.5 55 36.5 59 38C59.5 50 47.5 60 32 60C16.5 60 4.5 50 5 38Z" fill="${url('clam')}" stroke="#3A2E6A" stroke-width="2.4"/>`
    + `<path d="M32 42V58M23 41.5L21 57M41 41.5L43 57M14.5 40.5L12 53M49.5 40.5L52 53" fill="none" stroke="#9A8ACC" stroke-width="1.5" opacity=".8"/>`
    + `<circle cx="32" cy="38" r="9" fill="${url('gw')}"/>`
    + `<circle cx="32" cy="38.5" r="6" fill="${url('pearl')}" stroke="#7A4A80" stroke-width="1.8"/><circle cx="30" cy="36.4" r="1.8" fill="#fff"/>`
    + shine(19, 13, 5.6, 2.2, -24) + shine(14, 46, 1.6, 3.4, 30, '.5')
    + `</g>`,
  ],
};
