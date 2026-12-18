/* Drawing helpers for the holiday lineups (Haunted Nebula, Frostlight Festival, Comet New
   Year, Pulsar Hearts): cartoon aliens with an ink outline, glossy gradients lit from the
   top left and friendly faces. Every id gets the lineup's prefix (holidayKit('hn', ...)
   -> "hn-ghost"), so lineups never clash. */

const n = (v) => +(+v).toFixed(2);

export function holidayKit(prefix, ink) {
  const id = (name) => `${prefix}-${name}`;
  const url = (name) => `url(#${prefix}-${name})`;
  /** Radial gradient lit from the top left: highlight, body, shade. */
  const rg = (name, a, b, c, { cx = '.36', cy = '.28', r = '.85' } = {}) =>
    `<radialGradient id="${id(name)}" cx="${cx}" cy="${cy}" r="${r}"><stop offset="0" stop-color="${a}"/><stop offset=".5" stop-color="${b}"/><stop offset="1" stop-color="${c}"/></radialGradient>`;
  /** Linear gradient, top to bottom unless told otherwise. stops: [[offset, color, opacity?]]. */
  const lg = (name, stops, { x1 = 0, y1 = 0, x2 = 0, y2 = 1 } = {}) =>
    `<linearGradient id="${id(name)}" x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}">${stops.map(([o, c, a]) => `<stop offset="${o}" stop-color="${c}"${a != null ? ` stop-opacity="${a}"` : ''}/>`).join('')}</linearGradient>`;
  /** Soft glow that fades to nothing. */
  const glow = (name, c, a = 0.85) => `<radialGradient id="${id(name)}"><stop offset="0" stop-color="${c}" stop-opacity="${a}"/><stop offset="1" stop-color="${c}" stop-opacity="0"/></radialGradient>`;

  const join = 'stroke-linejoin="round" stroke-linecap="round"';
  /** A filled shape with the ink outline. */
  const P = (d, fill, sw = 2.2, extra = '') => `<path d="${d}" fill="${fill}" stroke="${ink}" stroke-width="${sw}" ${join}${extra}/>`;
  const C = (x, y, r, fill, sw = 2.2, extra = '') => `<circle cx="${n(x)}" cy="${n(y)}" r="${n(r)}" fill="${fill}" stroke="${ink}" stroke-width="${sw}"${extra}/>`;
  const E = (x, y, rx, ry, fill, sw = 2.2, rot = 0) => `<ellipse cx="${n(x)}" cy="${n(y)}" rx="${n(rx)}" ry="${n(ry)}"${rot ? ` transform="rotate(${rot} ${n(x)} ${n(y)})"` : ''} fill="${fill}" stroke="${ink}" stroke-width="${sw}"/>`;
  /** An open line (no fill). */
  const L = (d, sw = 2, color = ink, extra = '') => `<path d="${d}" fill="none" stroke="${color}" stroke-width="${sw}" ${join}${extra}/>`;
  /** A line drawn twice: ink outline, colored core (stems, legs, ribbons). */
  const L2 = (d, w, core) => L(d, w, ink) + L(d, n(w * 0.5), core);

  /** Round cartoon eye: white, ink pupil looking a little up-right, a glint. */
  const eye = (x, y, r = 3.2, dx = 0.22, dy = -0.12) =>
    `<circle cx="${n(x)}" cy="${n(y)}" r="${n(r)}" fill="#fff" stroke="${ink}" stroke-width="1.1"/>`
    + `<circle cx="${n(x + dx * r)}" cy="${n(y + dy * r)}" r="${n(r * 0.6)}" fill="${ink}"/>`
    + `<circle cx="${n(x + dx * r - r * 0.24)}" cy="${n(y + dy * r - r * 0.26)}" r="${n(r * 0.24)}" fill="#fff"/>`;
  /** Solid shiny eye (ink oval with a glint). */
  const dotEye = (x, y, rx = 2.2, ry = 2.8) =>
    `<ellipse cx="${n(x)}" cy="${n(y)}" rx="${n(rx)}" ry="${n(ry)}" fill="${ink}"/>`
    + `<circle cx="${n(x - rx * 0.32)}" cy="${n(y - ry * 0.36)}" r="${n(rx * 0.42)}" fill="#fff"/>`;
  /** Happy closed eye (^). */
  const happy = (x, y, w = 2.8, sw = 1.8) => L(`M${n(x - w)} ${n(y + w * 0.4)}Q${n(x)} ${n(y - w)} ${n(x + w)} ${n(y + w * 0.4)}`, sw);
  /** Closed smile. */
  const smile = (x, y, w = 4, sw = 1.6, deep = 1) => L(`M${n(x - w)} ${n(y)}Q${n(x)} ${n(y + w * 0.95 * deep)} ${n(x + w)} ${n(y)}`, sw);
  /** Open happy mouth with a tongue. */
  const grin = (x, y, w = 4.4, h = 4.2, fill = '#6B1F3A', tongue = '#FF8FAE') =>
    `<path d="M${n(x - w)} ${n(y)}Q${n(x)} ${n(y + h * 0.25)} ${n(x + w)} ${n(y)}Q${n(x + w * 0.8)} ${n(y + h)} ${n(x)} ${n(y + h)}Q${n(x - w * 0.8)} ${n(y + h)} ${n(x - w)} ${n(y)}Z" fill="${fill}" stroke="${ink}" stroke-width="1.3" ${join}/>`
    + `<ellipse cx="${n(x)}" cy="${n(y + h * 0.72)}" rx="${n(w * 0.5)}" ry="${n(h * 0.22)}" fill="${tongue}"/>`;
  /** Little "o" mouth. */
  const oh = (x, y, r = 2.2, fill = '#6B1F3A') => `<ellipse cx="${n(x)}" cy="${n(y)}" rx="${n(r)}" ry="${n(r * 1.2)}" fill="${fill}" stroke="${ink}" stroke-width="1.1"/>`;
  const cheek = (x, y, rx = 2.8, ry = 1.7, c = '#FF8FB8', o = '.6') => `<ellipse cx="${n(x)}" cy="${n(y)}" rx="${n(rx)}" ry="${n(ry)}" fill="${c}" opacity="${o}"/>`;
  /** White gloss highlight. */
  const shine = (x, y, rx, ry, rot = -35, o = '.6') => `<ellipse cx="${n(x)}" cy="${n(y)}" rx="${n(rx)}" ry="${n(ry)}"${rot ? ` transform="rotate(${rot} ${n(x)} ${n(y)})"` : ''} fill="#fff" opacity="${o}"/>`;
  /** Four-point sparkle. */
  const sparkle = (x, y, r, fill = '#fff', o = '1') => `<path d="M${n(x)} ${n(y - r)}Q${n(x + r * 0.18)} ${n(y - r * 0.18)} ${n(x + r)} ${n(y)}Q${n(x + r * 0.18)} ${n(y + r * 0.18)} ${n(x)} ${n(y + r)}Q${n(x - r * 0.18)} ${n(y + r * 0.18)} ${n(x - r)} ${n(y)}Q${n(x - r * 0.18)} ${n(y - r * 0.18)} ${n(x)} ${n(y - r)}Z" fill="${fill}" opacity="${o}"/>`;
  /** A heart's path, centered on x, y, w wide. */
  const heartD = (x, y, w) => {
    const s = w / 52;
    const p = (a, b) => `${n(x + a * s)} ${n(y + b * s)}`;
    return `M${p(0, 22)}C${p(-17, 11)} ${p(-26, 2)} ${p(-26, -8)}C${p(-26, -17)} ${p(-19, -23)} ${p(-12, -23)}C${p(-6, -23)} ${p(-2, -20)} ${p(0, -15)}C${p(2, -20)} ${p(6, -23)} ${p(12, -23)}C${p(19, -23)} ${p(26, -17)} ${p(26, -8)}C${p(26, 2)} ${p(17, 11)} ${p(0, 22)}Z`;
  };
  /** A star's path: k points, outer radius R, inner r, turned rot degrees. */
  const starD = (x, y, R, r, k = 5, rot = 0) => {
    let d = '';
    for (let i = 0; i < k * 2; i++) {
      const a = ((rot - 90) * Math.PI) / 180 + (i * Math.PI) / k;
      const rr = i % 2 ? r : R;
      d += `${i ? 'L' : 'M'}${n(x + Math.cos(a) * rr)} ${n(y + Math.sin(a) * rr)}`;
    }
    return `${d}Z`;
  };
  /** A star with soft round points (good for plump star bodies). */
  const softStarD = (x, y, R, r, k = 5, rot = 0) => {
    const pts = [];
    for (let i = 0; i < k * 2; i++) {
      const a = ((rot - 90) * Math.PI) / 180 + (i * Math.PI) / k;
      const rr = i % 2 ? r : R;
      pts.push([x + Math.cos(a) * rr, y + Math.sin(a) * rr]);
    }
    const mid = (a, b) => [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2];
    let d = `M${n(mid(pts[pts.length - 1], pts[0])[0])} ${n(mid(pts[pts.length - 1], pts[0])[1])}`;
    for (let i = 0; i < pts.length; i++) {
      const m = mid(pts[i], pts[(i + 1) % pts.length]);
      d += `Q${n(pts[i][0])} ${n(pts[i][1])} ${n(m[0])} ${n(m[1])}`;
    }
    return `${d}Z`;
  };
  /** Points around a circle, for rays and petals: [[x, y, angle°], ...]. */
  const ring = (x, y, r, k, rot = 0) => Array.from({ length: k }, (_, i) => {
    const deg = rot + (360 * i) / k;
    const a = ((deg - 90) * Math.PI) / 180;
    return [n(x + Math.cos(a) * r), n(y + Math.sin(a) * r), n(deg)];
  });

  return { id, url, rg, lg, glow, P, C, E, L, L2, eye, dotEye, happy, smile, grin, oh, cheek, shine, sparkle, heartD, starD, softStarD, ring, ink, n };
}
