/* Tinker Bots (Medium, new species #3): clockwork contraptions from an alien tinkerer's
   bench, each painted in its own enamel and up to something. Lens eyes in steel bezels,
   rivets, gears, springs and keys. Light from the top left; every id is prefixed "tnk-". */
const f = (v) => +v.toFixed(2);
const url = (n) => `url(#tnk-${n})`;
const rg = (n, a, b, c) => `<radialGradient id="tnk-${n}" cx=".36" cy=".3" r=".85"><stop offset="0" stop-color="${a}"/><stop offset=".5" stop-color="${b}"/><stop offset="1" stop-color="${c}"/></radialGradient>`;
const lg = (n, a, b, c, horizontal = false) => `<linearGradient id="tnk-${n}" x1="0" y1="0" x2="${horizontal ? 1 : 0}" y2="${horizontal ? 0 : 1}"><stop offset="0" stop-color="${a}"/><stop offset=".5" stop-color="${b}"/><stop offset="1" stop-color="${c}"/></linearGradient>`;
const glow = (n, c) => `<radialGradient id="tnk-${n}"><stop offset="0" stop-color="${c}" stop-opacity=".9"/><stop offset=".45" stop-color="${c}" stop-opacity=".4"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></radialGradient>`;
const INK = '#141226';
const STEEL = '#283046';

/** Robot eye: a steel bezel, a glass lens, a pupil looking (dx, dy) and a glint. */
const lens = (x, y, r, dx, dy, ink) =>
  `<circle cx="${x}" cy="${y}" r="${f(r + 1.7)}" fill="${url('steel')}" stroke="${ink}" stroke-width="1.7"/>`
  + `<circle cx="${x}" cy="${y}" r="${r}" fill="${url('glass')}" stroke="${ink}" stroke-width="1.1"/>`
  + `<circle cx="${f(x + dx)}" cy="${f(y + dy)}" r="${f(r * 0.55)}" fill="${INK}"/>`
  + `<circle cx="${f(x + dx - r * 0.22)}" cy="${f(y + dy - r * 0.26)}" r="${f(r * 0.21)}" fill="#fff"/>`;
/** A slanted brow plate. */
const brow = (x1, y1, x2, y2, ink) => `<path d="M${x1} ${y1}L${x2} ${y2}" stroke="${ink}" stroke-width="2.8" stroke-linecap="round"/>`;
/** Open grin with a row of teeth and a tongue. */
const grin = (x, y, w, h, ink) =>
  `<path d="M${f(x - w)} ${y}Q${x} ${f(y + 1.6)} ${f(x + w)} ${y}Q${f(x + w * 0.8)} ${f(y + h)} ${x} ${f(y + h)}Q${f(x - w * 0.8)} ${f(y + h)} ${f(x - w)} ${y}Z" fill="#2A0A22" stroke="${ink}" stroke-width="1.6" stroke-linejoin="round"/>`
  + `<path d="M${f(x - w * 0.55)} ${f(y + h - 0.6)}Q${x} ${f(y + h * 0.35)} ${f(x + w * 0.55)} ${f(y + h - 0.6)}Q${x} ${f(y + h + 0.3)} ${f(x - w * 0.55)} ${f(y + h - 0.6)}Z" fill="#FF7FA8"/>`
  + `<path d="M${f(x - w * 0.82)} ${f(y + 0.4)}Q${x} ${f(y + 2.4)} ${f(x + w * 0.82)} ${f(y + 0.4)}L${f(x + w * 0.7)} ${f(y + 1.9)}Q${x} ${f(y + 3.4)} ${f(x - w * 0.7)} ${f(y + 1.9)}Z" fill="#fff"/>`;
/** A speaker-grille mouth. */
const grille = (x, y, w, h, ink) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${f(h / 2)}" fill="#1A1430" stroke="${ink}" stroke-width="1.5"/>`
  + `<path d="${Array.from({ length: Math.round(w / 3) - 1 }, (_, i) => `M${f(x + 3 * (i + 1))} ${f(y + 1)}V${f(y + h - 1)}`).join('')}" stroke="#8C96B0" stroke-width="1"/>`;
const rivet = (x, y, ink, r = 1.4) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${url('steel')}" stroke="${ink}" stroke-width=".9"/><circle cx="${f(x - r * 0.3)}" cy="${f(y - r * 0.3)}" r="${f(r * 0.35)}" fill="#fff"/>`;
const shine = (x, y, rx, ry, rot = 0, o = '.6') => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}"${rot ? ` transform="rotate(${rot} ${x} ${y})"` : ''} fill="#fff" opacity="${o}"/>`;
/** Two-tone stroke for legs, arms and pipes. */
const limb = (d, dark, light, w) => `<path d="${d}" fill="none" stroke="${dark}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`
  + `<path d="${d}" fill="none" stroke="${light}" stroke-width="${f(w - 3.2)}" stroke-linecap="round" stroke-linejoin="round"/>`;

/** A cog wheel: n teeth between the root radius r and the tip radius R. */
function cog(cx, cy, R, r, n, rot = 0) {
  const step = (2 * Math.PI) / n;
  const p = (rr, a) => `${f(cx + rr * Math.cos(a))} ${f(cy + rr * Math.sin(a))}`;
  let d = '';
  for (let k = 0; k < n; k++) {
    const a = (rot * Math.PI) / 180 + k * step;
    d += `${k ? 'L' : 'M'}${p(r, a - step * 0.25)}L${p(R, a - step * 0.15)}L${p(R, a + step * 0.15)}L${p(r, a + step * 0.25)}A${r} ${r} 0 0 1 ${p(r, a + step * 0.75)}`;
  }
  return `${d}Z`;
}
/** A brass wind-up key, its shaft starting at (x, y), pointing at angle rot. */
const key = (x, y, rot, s = 1) => `<g transform="translate(${x} ${y}) rotate(${rot}) scale(${s})">`
  + `<rect x="-1" y="-1.9" width="9" height="3.8" rx="1" fill="${url('brass')}" stroke="#5A3A04" stroke-width="1.4"/>`
  + `<path d="M7.5 0C7.5 -7 10 -10.5 13.5 -10.5C17 -10.5 18 -7 16.5 -4.5C15 -2 12 -1 10.5 0C12 1 15 2 16.5 4.5C18 7 17 10.5 13.5 10.5C10 10.5 7.5 7 7.5 0Z" fill="${url('brass')}" stroke="#5A3A04" stroke-width="1.6" stroke-linejoin="round"/>`
  + `<circle cx="13.2" cy="-5.6" r="1.8" fill="#5A3A04" opacity=".55"/><circle cx="13.2" cy="5.6" r="1.8" fill="#5A3A04" opacity=".55"/>`
  + `</g>`;

export default {
  key: 'tinkerbots',
  names: ['Cog Cackler', 'Wind-Up Waddler', 'Toaster Drone', 'Boing Bot', 'Kettle Whistler', 'Tick Trickster', 'Bright Spark', 'Can Crawler', 'Magnet Mite'],
  colors: ['#FF8A3A', '#FF4D5A', '#DCE4F2', '#6EE05A', '#2ED8C3', '#4F86FF', '#FFE44A', '#A877FF', '#FF5FC0'],
  defs: rg('steel', '#F4F7FC', '#AEB8CC', '#5A6480')
    + rg('glass', '#FFFFFF', '#EAF6FF', '#A8C8E8')
    + lg('brass', '#FFF3C0', '#FFC94A', '#A86A0A')
    + rg('copper', '#FFD8B8', '#FF8A3A', '#B0420C')
    + rg('face', '#FFF6EA', '#FFD6AE', '#E8965C')
    + rg('red', '#FFC8C8', '#FF4D5A', '#AA1228')
    + `<linearGradient id="tnk-chrome" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset=".42" stop-color="#DCE4F2"/><stop offset=".5" stop-color="#9AA4BE"/><stop offset=".62" stop-color="#C8D0E2"/><stop offset="1" stop-color="#F2F5FC"/></linearGradient>`
    + rg('toast', '#FFF2D6', '#F2C27A', '#C47E36')
    + rg('green', '#E8FFDC', '#6EE05A', '#268A1A')
    + rg('teal', '#D8FFF8', '#2ED8C3', '#08766C')
    + rg('blue', '#DCE8FF', '#4F86FF', '#1C3CB8')
    + rg('dial', '#FFFFFF', '#FFF6E2', '#E0CEA8')
    + rg('bulb', '#FFFFF2', '#FFEA5A', '#E0A400')
    + `<linearGradient id="tnk-can" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#4A1EA0"/><stop offset=".28" stop-color="#C9A6FF"/><stop offset=".55" stop-color="#A877FF"/><stop offset="1" stop-color="#4A1EA0"/></linearGradient>`
    + rg('pink', '#FFD8F0', '#FF5FC0', '#AE1476')
    + glow('gy', '#FFF27A') + glow('gw', '#FFFFFF'),
  symbols: [
    // 1. Cog Cackler: a whole copper cog with a face, cackling, on two little boots
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + limb('M24 52V57M40 52V57', STEEL, '#C8D0E0', 5)
    + `<ellipse cx="22.5" cy="58.6" rx="6.4" ry="3.4" fill="${url('copper')}" stroke="#5A2204" stroke-width="2"/><ellipse cx="41.5" cy="58.6" rx="6.4" ry="3.4" fill="${url('copper')}" stroke="#5A2204" stroke-width="2"/>`
    + `<path d="${cog(32, 30, 28, 23, 12, -15)}" fill="${url('copper')}" stroke="#5A2204" stroke-width="2.4"/>`
    + `<circle cx="32" cy="30" r="19.6" fill="none" stroke="#B8460E" stroke-width="1.3" opacity=".7"/>`
    + [45, 135, 225, 315].map((a) => rivet(f(32 + 20.6 * Math.cos((a * Math.PI) / 180)), f(30 + 20.6 * Math.sin((a * Math.PI) / 180)), '#5A2204')).join('')
    + `<circle cx="32" cy="30" r="16.4" fill="${url('face')}" stroke="#5A2204" stroke-width="2.2"/>`
    + shine(25, 16.4, 3.4, 1.4, -30, '.7')
    + lens(25.5, 26.5, 4.3, 1.4, .4, '#5A2204') + lens(38.5, 26.5, 4.3, 1.4, .4, '#5A2204')
    + brow(21, 19.4, 29, 21.6, '#5A2204') + brow(35, 20.2, 42.4, 18, '#5A2204')
    + grin(32, 34.4, 7.6, 6.4, '#5A2204')
    + `</g>`,

    // 2. Wind-Up Waddler: a red tin robot, one arm waving, a brass key turning in its side
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + key(48.6, 41, 0, .82)
    + limb('M14 36L7.5 27', STEEL, '#C8D0E0', 5.4)
    + `<path d="M5 28.5C2.6 26.5 2.8 22.4 5.6 21.2L7.2 24.6L9.8 22.4C11.6 25 10.6 28.6 8 29.6Z" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.6"/>`
    + limb('M24 51V56M40 51V56', STEEL, '#C8D0E0', 5.4)
    + `<rect x="16.5" y="55" width="14" height="6" rx="3" fill="${url('red')}" stroke="#5A0A14" stroke-width="2"/><rect x="33.5" y="55" width="14" height="6" rx="3" fill="${url('red')}" stroke="#5A0A14" stroke-width="2"/>`
    + `<rect x="13.5" y="29" width="37" height="23" rx="5" fill="${url('red')}" stroke="#5A0A14" stroke-width="2.4"/>`
    + `<rect x="21" y="34" width="22" height="13" rx="2.6" fill="#FFF2E6" stroke="#5A0A14" stroke-width="1.6"/>`
    + `<circle cx="26" cy="40.5" r="3.2" fill="#FFF" stroke="#5A0A14" stroke-width="1.2"/><path d="M26 40.5L27.8 38.4" stroke="#5A0A14" stroke-width="1.2"/>`
    + `<circle cx="33.6" cy="38" r="1.6" fill="#3FE6FF" stroke="#5A0A14" stroke-width=".8"/><circle cx="38.4" cy="38" r="1.6" fill="#FFE03D" stroke="#5A0A14" stroke-width=".8"/><path d="M32 43.4H40" stroke="#5A0A14" stroke-width="1.4"/>`
    + rivet(17, 32.5, '#5A0A14') + rivet(47, 32.5, '#5A0A14') + rivet(17, 48.5, '#5A0A14') + rivet(47, 48.5, '#5A0A14')
    + `<rect x="27.5" y="25" width="9" height="5.5" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.6"/>`
    + limb('M32 7.6V3.6', STEEL, '#C8D0E0', 3.8)
    + `<circle cx="32" cy="3.4" r="5" fill="${url('gy')}"/><circle cx="32" cy="3.4" r="2.5" fill="#FFF27A" stroke="#7A5A00" stroke-width="1.2"/>`
    + `<circle cx="16.2" cy="17" r="3" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.5"/><circle cx="47.8" cy="17" r="3" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.5"/>`
    + `<rect x="17.5" y="7" width="29" height="20" rx="6" fill="${url('red')}" stroke="#5A0A14" stroke-width="2.4"/>`
    + shine(23, 10.6, 4, 1.6, -10) + shine(19.5, 34, 1.4, 3, 0, '.45')
    + lens(25.4, 16, 4.1, -1.5, .3, '#5A0A14') + lens(38.6, 16, 4.1, -1.5, .3, '#5A0A14')
    + grille(26, 21.4, 12, 3.8, '#5A0A14')
    + `</g>`,

    // 3. Toaster Drone: a chrome toaster on two rotors, toast popping out, very pleased with itself
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + limb('M12 27L10 19M52 27L54 19', STEEL, '#C8D0E0', 4.2)
    + `<ellipse cx="10" cy="17" rx="9.4" ry="2.4" fill="#CFEFFF" opacity=".6" stroke="#5A7AA0" stroke-width="1.2"/><ellipse cx="54" cy="17" rx="9.4" ry="2.4" fill="#CFEFFF" opacity=".6" stroke="#5A7AA0" stroke-width="1.2"/>`
    + `<circle cx="10" cy="17.4" r="2.3" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.2"/><circle cx="54" cy="17.4" r="2.3" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.2"/>`
    + `<path d="M17 31V15C15.4 14 15.4 10.4 17.8 9.4C18.8 6.8 21.4 6.4 23.4 7.4C25.4 6.4 28 6.8 29 9.4C31.4 10.4 31.4 14 29.8 15V31Z" fill="${url('toast')}" stroke="#7A3E0A" stroke-width="2"/>`
    + `<path d="M34.2 31V20C32.6 19 32.6 15.4 35 14.4C36 11.8 38.6 11.4 40.6 12.4C42.6 11.4 45.2 11.8 46.2 14.4C48.6 15.4 48.6 19 47 20V31Z" fill="${url('toast')}" stroke="#7A3E0A" stroke-width="2"/>`
    + `<path d="M19.4 14.6Q23.4 11.4 27.4 14.6M36.6 19.6Q40.6 16.4 44.6 19.6" fill="none" stroke="#C47E36" stroke-width="1.2" opacity=".8"/>`
    + `<rect x="5" y="25.5" width="54" height="31" rx="10" fill="${url('chrome')}" stroke="${STEEL}" stroke-width="2.4"/>`
    + `<rect x="15.4" y="25.8" width="16" height="3" rx="1.5" fill="#1A1430"/><rect x="32.6" y="25.8" width="16" height="3" rx="1.5" fill="#1A1430"/>`
    + `<rect x="1.6" y="34" width="4.6" height="8" rx="1.6" fill="#FF4D5A" stroke="${STEEL}" stroke-width="1.4"/>`
    + `<circle cx="51.6" cy="48.6" r="3" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.3"/><path d="M51.6 48.6L53 46.6" stroke="${STEEL}" stroke-width="1.2"/>`
    + `<path d="M10 31.5H34" stroke="#fff" stroke-width="2" opacity=".8"/>`
    + lens(23.5, 40.5, 4.4, 1.6, .5, STEEL) + lens(39.5, 40.5, 4.4, 1.6, .5, STEEL)
    + brow(19.4, 34.6, 27.4, 34, STEEL) + brow(35.6, 33.4, 43.6, 35, STEEL)
    + `<path d="M25.5 49.5Q31 52.6 37.5 48" fill="none" stroke="${STEEL}" stroke-width="2.1"/>`
    + `<rect x="12" y="56" width="9" height="4" rx="2" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.5"/><rect x="43" y="56" width="9" height="4" rx="2" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.5"/>`
    + `</g>`,

    // 4. Boing Bot: a round green head on a big coil spring, mid-bounce, tongue out
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + `<rect x="14" y="54.5" width="36" height="7" rx="3" fill="${url('green')}" stroke="#145A0A" stroke-width="2.2"/>`
    + rivet(19, 58, '#145A0A') + rivet(45, 58, '#145A0A')
    + [51, 46.5, 42, 37.5].map((y) => `<ellipse cx="32" cy="${y}" rx="11.5" ry="3" fill="none" stroke="${STEEL}" stroke-width="4.4"/><ellipse cx="32" cy="${y}" rx="11.5" ry="3" fill="none" stroke="#D6DCEA" stroke-width="2"/><path d="M21.5 ${f(y - 1.4)}Q26 ${f(y - 3)} 31 ${f(y - 3)}" stroke="#fff" stroke-width="1" fill="none"/>`).join('')
    + `<path d="M10.5 9Q7 14 8.5 20M5 12.6Q3 16 4 20M53.5 9Q57 14 55.5 20M59 12.6Q61 16 60 20" fill="none" stroke="#B8FFA8" stroke-width="1.8" opacity=".85"/>`
    + `<circle cx="13.6" cy="21" r="3.2" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.5"/><circle cx="50.4" cy="21" r="3.2" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.5"/>`
    + `<circle cx="32" cy="20.5" r="17" fill="${url('green')}" stroke="#145A0A" stroke-width="2.4"/>`
    + `<path d="M17.5 27Q32 35 46.5 27" fill="none" stroke="#268A1A" stroke-width="1.3" opacity=".6"/>`
    + shine(23, 9.6, 5, 2.2, -28)
    + lens(25.3, 18.4, 4.6, .8, -.8, '#145A0A') + lens(38.7, 18.4, 4.6, .8, -.8, '#145A0A')
    + grin(32, 26.6, 6.4, 6, '#145A0A')
    + `</g>`,

    // 5. Kettle Whistler: a teal teapot bot whistling through its spout, eyes half shut
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + `<path d="M5 18C2 16 3 11.5 6.5 11.5C7 8.5 11 7.5 12.5 10C15 8.5 18 11 16.5 13.5" fill="#fff" stroke="#9AD8E0" stroke-width="1.4" opacity=".9"/>`
    + `<path d="M10.5 5.5C9.5 3.5 11.5 1.6 13.4 2.6" fill="none" stroke="#fff" stroke-width="1.8" opacity=".8"/>`
    + limb('M47 30C58.5 29 60.5 46.5 48.5 50', '#064A44', '#46E4D0', 6)
    + `<path d="M17.5 47C10.5 45 7 39 4.5 27.5C4 25.5 6 24 7.6 24.6L9.4 25.4C12 34 15 37 20 38.5Z" fill="${url('teal')}" stroke="#064A44" stroke-width="2.2"/>`
    + `<ellipse cx="32" cy="43" rx="20.5" ry="16.5" fill="${url('teal')}" stroke="#064A44" stroke-width="2.4"/>`
    + `<rect x="17" y="26" width="30" height="5" rx="2.5" fill="${url('brass')}" stroke="#5A3A04" stroke-width="1.6"/>`
    + `<path d="M20.5 26.5C20.5 20 25.5 16.5 32 16.5C38.5 16.5 43.5 20 43.5 26.5Z" fill="${url('teal')}" stroke="#064A44" stroke-width="2.2"/>`
    + `<circle cx="32" cy="13.4" r="3.4" fill="${url('brass')}" stroke="#5A3A04" stroke-width="1.6"/>`
    + rivet(21.5, 28.5, '#5A3A04', 1.1) + rivet(42.5, 28.5, '#5A3A04', 1.1)
    + shine(19.5, 37.5, 2.4, 5, 24) + shine(26.5, 20, 3, 1.3, -20)
    + lens(25.2, 40.5, 4.4, 1.2, 1, '#064A44') + lens(38.8, 40.5, 4.4, 1.2, 1, '#064A44')
    + `<path d="M19.4 39.4Q25.2 32.6 31 39.4ZM33 39.4Q38.8 32.6 44.6 39.4Z" fill="#2ED8C3" stroke="#064A44" stroke-width="1.7"/>`
    + `<ellipse cx="32.5" cy="50.6" rx="3" ry="3.4" fill="#3A0A2A" stroke="#064A44" stroke-width="1.8"/>`
    + `<ellipse cx="21" cy="47.6" rx="2.6" ry="1.5" fill="#FF6FA8" opacity=".5"/><ellipse cx="44" cy="47.6" rx="2.6" ry="1.5" fill="#FF6FA8" opacity=".5"/>`
    + `</g>`,

    // 6. Tick Trickster: a blue alarm clock with twin bells, about to ring at the worst moment
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + limb('M20 52L15 59M44 52L49 59', STEEL, '#C8D0E0', 5)
    + `<path d="M8.5 20.5C5.5 15 7.5 8.5 13 6.5C17.5 5 22 7 24 10.5Z" fill="${url('brass')}" stroke="#5A3A04" stroke-width="2"/>`
    + `<path d="M55.5 20.5C58.5 15 56.5 8.5 51 6.5C46.5 5 42 7 40 10.5Z" fill="${url('brass')}" stroke="#5A3A04" stroke-width="2"/>`
    + limb('M32 14V6.5', '#5A3A04', '#FFD86A', 4)
    + `<circle cx="32" cy="5.4" r="2.6" fill="${url('brass')}" stroke="#5A3A04" stroke-width="1.4"/>`
    + `<path d="M19 4.6L17.4 2.4M45 4.6L46.6 2.4M60 10L62.4 8.8M4 10L1.6 8.8" stroke="#FFF27A" stroke-width="1.8"/>`
    + `<circle cx="32" cy="36" r="22" fill="${url('blue')}" stroke="#0C1C66" stroke-width="2.4"/>`
    + `<rect x="52.6" y="33" width="5.4" height="6" rx="1.6" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.4"/>`
    + `<circle cx="32" cy="36" r="16.4" fill="${url('dial')}" stroke="#0C1C66" stroke-width="2"/>`
    + `<path d="${Array.from({ length: 12 }, (_, k) => { const a = (k * 30 * Math.PI) / 180; return `M${f(32 + 14.4 * Math.cos(a))} ${f(36 + 14.4 * Math.sin(a))}L${f(32 + (k % 3 ? 12.8 : 11.6) * Math.cos(a))} ${f(36 + (k % 3 ? 12.8 : 11.6) * Math.sin(a))}`; }).join('')}" stroke="#4A5070" stroke-width="1.4"/>`
    + shine(19, 21, 4.4, 2, -40)
    + `<path d="M32 30L32 24.4M32 30L36.4 27.4" stroke="#0C1C66" stroke-width="2"/><circle cx="32" cy="30" r="1.5" fill="#FF4D5A"/>`
    + lens(25.6, 36.5, 3.9, 1.4, .6, '#0C1C66') + lens(38.4, 36.5, 3.9, 1.4, .6, '#0C1C66')
    + grin(32, 42.6, 6.2, 5.2, '#0C1C66')
    + `</g>`,

    // 7. Bright Spark: a light-bulb bot glowing with a bad idea, filament grin, wire legs
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + `<circle cx="32" cy="21" r="28" fill="${url('gy')}" opacity=".55"/>`
    + `<path d="M8.6 21H5M55.4 21H59M13.4 5.4L10.6 2.6M50.6 5.4L53.4 2.6M13.6 36.4L10.8 39.2M50.4 36.4L53.2 39.2" stroke="#FFF27A" stroke-width="2.6"/>`
    + limb('M27 52L24 59M37 52L40 59', STEEL, '#C8D0E0', 4.4)
    + `<ellipse cx="22.6" cy="60" rx="4.6" ry="2.2" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.5"/><ellipse cx="41.4" cy="60" rx="4.6" ry="2.2" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.5"/>`
    + `<path d="M23.5 41.5H40.5L39.6 50.4Q32 53.6 24.4 50.4Z" fill="${url('steel')}" stroke="${STEEL}" stroke-width="2"/>`
    + `<path d="M24 44.4Q32 46.6 40 44.4M24.4 47.6Q32 49.8 39.6 47.6" fill="none" stroke="${STEEL}" stroke-width="1.4"/>`
    + `<path d="M32 3.5C42.5 3.5 50 11 50 21C50 27.5 46.5 31.5 43.5 35C41.5 37.5 41 39.5 41 42H23C23 39.5 22.5 37.5 20.5 35C17.5 31.5 14 27.5 14 21C14 11 21.5 3.5 32 3.5Z" fill="${url('bulb')}" stroke="#6A4A00" stroke-width="2.4"/>`
    + `<path d="M28 41.6V32M36 41.6V32" stroke="#B88A20" stroke-width="1.3"/>`
    + `<path d="M24.6 29L27.4 33L30.2 29.4L33 33L35.8 29.4L38.6 33L40.6 29.4" fill="none" stroke="#FF8A1A" stroke-width="2.6"/><path d="M24.6 29L27.4 33L30.2 29.4L33 33L35.8 29.4L38.6 33L40.6 29.4" fill="none" stroke="#FFFBE0" stroke-width="1"/>`
    + shine(22.5, 12, 4.4, 2.2, -40, '.85')
    + lens(25.5, 20.5, 4.3, 1.5, .4, '#6A4A00') + lens(38.5, 20.5, 4.3, 1.5, .4, '#6A4A00')
    + brow(21.4, 13.6, 29, 14.8, '#6A4A00') + brow(35, 14.8, 42.6, 13.6, '#6A4A00')
    + `</g>`,

    // 8. Can Crawler: a purple tin can scuttling on six spider legs, ring-pull on its head
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + limb('M17 36L8 30L3 43M17 41L9 41L6.5 55M19 46L14.5 51L15 61M47 36L56 30L61 43M47 41L55 41L57.5 55M45 46L49.5 51L49 61', STEEL, '#C8D0E0', 4.4)
    + `<path d="M16 14V48C16 51.5 23 54.5 32 54.5C41 54.5 48 51.5 48 48V14Z" fill="${url('can')}" stroke="#2A0E66" stroke-width="2.4"/>`
    + `<path d="M16 22.5C16 26 23 28.5 32 28.5C41 28.5 48 26 48 22.5M16 44C16 47.5 23 50 32 50C41 50 48 47.5 48 44" fill="none" stroke="#2A0E66" stroke-width="1.6"/>`
    + `<path d="M16 44V22.5C16 26 23 28.5 32 28.5C41 28.5 48 26 48 22.5V44C48 47.5 41 50 32 50C23 50 16 47.5 16 44Z" fill="#fff" opacity=".12"/>`
    + `<ellipse cx="32" cy="14" rx="16" ry="5.2" fill="${url('steel')}" stroke="#2A0E66" stroke-width="2.2"/>`
    + `<ellipse cx="32" cy="14" rx="12.4" ry="3.6" fill="none" stroke="#7A84A0" stroke-width="1.1"/>`
    + `<path d="M33 14.6L40 12.2C43 11.2 44.6 13.8 42.4 15.2L36 17.4" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.5"/><circle cx="34.2" cy="14.6" r="1.4" fill="${STEEL}"/>`
    + `<path d="M20.5 30V44" stroke="#fff" stroke-width="2.4" opacity=".55"/>`
    + lens(25.6, 34.5, 4.3, 1.4, .3, '#2A0E66') + lens(38.4, 34.5, 4.3, 1.4, .3, '#2A0E66')
    + brow(21.6, 28.8, 29, 30.4, '#2A0E66') + brow(35, 29.4, 42.6, 27, '#2A0E66')
    + `<path d="M25 41.6L27.4 45.4L29.8 42.2L32.2 46L34.6 42.2L37 45.4L39.2 41.6Q32 43.4 25 41.6Z" fill="#fff" stroke="#2A0E66" stroke-width="1.5"/>`
    + `</g>`,

    // 9. Magnet Mite: a pink horseshoe magnet on its silver tips, pulling in someone's bolt
    `<g stroke-linecap="round" stroke-linejoin="round">`
    + `<path d="M24.5 50.5L27.5 47.5M39.5 50.5L36.5 47.5" stroke="#FFF27A" stroke-width="1.8"/>`
    + `<path d="M28.6 52.6L32 50.6L35.4 52.6V56.4L32 58.4L28.6 56.4Z" fill="${url('steel')}" stroke="${STEEL}" stroke-width="1.6"/><circle cx="32" cy="54.5" r="1.4" fill="${STEEL}"/>`
    + `<path d="M7 58V30C7 15.5 18 5 32 5C46 5 57 15.5 57 30V58H43V30C43 24 38 19.5 32 19.5C26 19.5 21 24 21 30V58Z" fill="${url('pink')}" stroke="#5A0838" stroke-width="2.4"/>`
    + `<path d="M7 45.5H21V58H7ZM43 45.5H57V58H43Z" fill="${url('chrome')}" stroke="#5A0838" stroke-width="2.2"/>`
    + `<path d="M10 52H18M46 52H54" stroke="#fff" stroke-width="1.6" opacity=".8"/>`
    + `<path d="M11.5 40V30C11.5 21 17 13.5 24 11" fill="none" stroke="#FFC2E8" stroke-width="2.2" opacity=".75"/>`
    + `<path d="M3.5 48L1.5 46M3 54L.6 55M60.5 48L62.5 46M61 54L63.4 55" stroke="#FFF27A" stroke-width="1.6"/>`
    + lens(24.2, 13.4, 3.9, 1.2, .5, '#5A0838') + lens(39.8, 13.4, 3.9, 1.2, .5, '#5A0838')
    + `<path d="M28.6 15Q32 19.2 35.4 15" fill="none" stroke="#5A0838" stroke-width="1.9"/>`
    + brow(20.4, 7, 27.4, 8.6, '#5A0838') + brow(36.6, 8.6, 43.6, 7, '#5A0838')
    + `</g>`,
  ],
};
