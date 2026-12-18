/* Drawing helpers for the soft (Easy) lineups: glossy kawaii eyes, blush, gradients
   and highlights in the Soft Visitors style. Every id gets the lineup's prefix
   (softKit('blm') -> "blm-eye", "blm-pink", ...), so lineups never clash. */

export const INK = '#4A3366';
const n = (v) => +v.toFixed(2);

export function softKit(prefix) {
  const id = (name) => `${prefix}-${name}`;
  const url = (name) => `url(#${prefix}-${name})`;
  /** Soft radial gradient lit from the top left: highlight, body, shade. */
  const rg = (name, a, b, c) => `<radialGradient id="${id(name)}" cx=".38" cy=".3" r=".85"><stop offset="0" stop-color="${a}"/><stop offset=".55" stop-color="${b}"/><stop offset="1" stop-color="${c}"/></radialGradient>`;
  /** Vertical linear gradient. */
  const lg = (name, a, b) => `<linearGradient id="${id(name)}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`;
  const eyeDefs = `<linearGradient id="${id('eye')}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2A1B3E"/><stop offset=".55" stop-color="#3D2B5C"/><stop offset="1" stop-color="#7A62B0"/></linearGradient>`;
  /** Big glossy eye: dark gradient, one big and one small sparkle. */
  const eye = (x, y, rx, ry) => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="${url('eye')}"/>`
    + `<circle cx="${n(x - rx * 0.36)}" cy="${n(y - ry * 0.4)}" r="${n(rx * 0.42)}" fill="#fff"/>`
    + `<circle cx="${n(x + rx * 0.38)}" cy="${n(y + ry * 0.45)}" r="${n(rx * 0.2)}" fill="#fff" opacity=".9"/>`;
  /** Happy closed eye (^). */
  const happy = (x, y, w, sw = 2.3) => `<path d="M${n(x - w)} ${n(y + w * 0.35)}Q${x} ${n(y - w * 0.95)} ${n(x + w)} ${n(y + w * 0.35)}" fill="none" stroke="${INK}" stroke-width="${sw}" stroke-linecap="round"/>`;
  const blush = (x, y, rx, ry, c = '#FF8FB3', o = '.6') => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}" fill="${c}" opacity="${o}"/>`;
  /** Small closed smile. */
  const smile = (x, y, w, sw = 1.6) => `<path d="M${n(x - w)} ${y}Q${x} ${n(y + w * 1.1)} ${n(x + w)} ${y}" fill="none" stroke="${INK}" stroke-width="${sw}" stroke-linecap="round"/>`;
  /** Open happy mouth with a tongue. */
  const mouth = (x, y, w, h) => `<path d="M${n(x - w)} ${y}Q${x} ${n(y + h * 0.22)} ${n(x + w)} ${y}Q${n(x + w * 0.85)} ${n(y + h)} ${x} ${n(y + h)}Q${n(x - w * 0.85)} ${n(y + h)} ${n(x - w)} ${y}Z" fill="#7B3D63" stroke="${INK}" stroke-width="1.4" stroke-linejoin="round"/>`
    + `<ellipse cx="${x}" cy="${n(y + h * 0.72)}" rx="${n(w * 0.55)}" ry="${n(h * 0.24)}" fill="#FF8FAE"/>`;
  /** Little round "o" mouth. */
  const oh = (x, y, r) => `<ellipse cx="${x}" cy="${y}" rx="${r}" ry="${n(r * 1.15)}" fill="#7B3D63" stroke="${INK}" stroke-width="1.3"/>`;
  /** White gloss highlight. */
  const shine = (x, y, rx, ry, rot = 0, o = '.75') => `<ellipse cx="${x}" cy="${y}" rx="${rx}" ry="${ry}"${rot ? ` transform="rotate(${rot} ${x} ${y})"` : ''} fill="#fff" opacity="${o}"/>`;
  const dot = (x, y, r, fill = '#fff', o = '.8') => `<circle cx="${x}" cy="${y}" r="${r}" fill="${fill}" opacity="${o}"/>`;
  /** Four-point sparkle. */
  const sparkle = (x, y, r, fill = '#fff', stroke = null) => `<path d="M${x} ${n(y - r)}Q${n(x + r * 0.16)} ${n(y - r * 0.16)} ${n(x + r)} ${y}Q${n(x + r * 0.16)} ${n(y + r * 0.16)} ${x} ${n(y + r)}Q${n(x - r * 0.16)} ${n(y + r * 0.16)} ${n(x - r)} ${y}Q${n(x - r * 0.16)} ${n(y - r * 0.16)} ${x} ${n(y - r)}Z" fill="${fill}"${stroke ? ` stroke="${stroke}" stroke-width="1.2" stroke-linejoin="round"` : ''}/>`;
  return { id, url, rg, lg, eyeDefs, eye, happy, blush, smile, mouth, oh, shine, dot, sparkle };
}
