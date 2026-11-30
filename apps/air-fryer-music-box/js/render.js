// Turns a recording into sound and pictures, faster than real time:
// - renderAudio(): plays the notes through the same sound engine into an
//   OfflineAudioContext, so the file sounds exactly like what you heard
// - boardAt(): what the board shows at a moment (lit keys, display text)
// - BoardPainter: draws the board into a canvas, one video frame at a time
import { AudioEngine } from './audio.js';
import { VOICES } from './save.js';
import { FRYER, displayNote } from './music.js';
import { lengthMs } from './tunes.js';
import { cells, FONT, segmentPolygons } from './segments.js';

export const RATE = 48000;
export const LEAD = 0.4;   // seconds of quiet before the first note (the 8.8.8. test shows)
export const TAIL = 1.8;   // seconds after the last note, so the music box rings out
export const FPS = 30;

export const durationOf = (tune) => LEAD + lengthMs(tune) / 1000 + TAIL;
const voiceOf = (e, fallback) => (e.v != null && VOICES[e.v]) || fallback;

export async function renderAudio(tune, { voice = 'box', volume = 0.8 } = {}) {
  const C = window.OfflineAudioContext || window.webkitOfflineAudioContext;
  if (!C) throw new Error('This browser can’t make sound files.');
  const ctx = new C(2, Math.ceil(durationOf(tune) * RATE), RATE);
  const eng = new AudioEngine().attach(ctx, volume);
  for (const e of tune.events) eng.note(voiceOf(e, voice), e.m, LEAD + e.t / 1000, (e.d || 200) / 1000);
  return ctx.startRendering();
}

// What the board shows at time t (seconds into the file).
export function boardAt(tune, t) {
  const ms = (t - LEAD) * 1000;
  const lit = new Set();
  let shown = null;
  for (const e of tune.events) {
    if (e.t > ms) break;
    if (ms < e.t + Math.max(130, (e.d || 200) * 0.8)) lit.add(e.k);
    if (ms - e.t < 1400) shown = e;
  }
  const text = t < LEAD ? '8.8.8.' : shown ? displayNote(shown.m) : '---';
  return { lit, text };
}

// ---------------------------------------------------------------- the board, drawn for video
const W = 720;

// Where each key sits in the video. Up to 8 keys: the classic 4 x 2 board.
// More: up to 8 columns and as many rows as needed, keys shrinking to fit the
// area under the display (y 290-700) with room for their labels.
export function keyLayout(n) {
  if (n <= 8) {
    const xs = [120, 280, 440, 600], ys = [372, 560];
    return { r: 62, font: 21, gap: 26, at: Array.from({ length: 8 }, (_, k) => ({ x: xs[k % 4], y: ys[Math.floor(k / 4)] })) };
  }
  const cols = Math.min(8, Math.max(4, Math.ceil(n / 3))), rows = Math.ceil(n / cols);
  const cw = 648 / cols, ch = 410 / rows;
  const font = Math.max(13, Math.min(21, Math.round(cw / 5.2)));
  const r = Math.floor(Math.min(62, cw * 0.4, (ch - font - 14) / 2));
  return {
    r, font, gap: font + 5,
    at: Array.from({ length: n }, (_, k) => ({ x: 36 + cw * (k % cols + 0.5), y: 290 + ch * Math.floor(k / cols) + (ch - font - 6) / 2 }))
  };
}
// How many keys a recording's video shows: the 8 of the real board, or more if it used more.
export const keysShown = (tune) => Math.max(8, 1 + Math.max(0, ...tune.events.map((e) => e.k)));

const springs = (squash) => Array.from({ length: 6 }, (_, i) => `<ellipse cx="50" cy="${74 - (74 - (38 + i * 6.2)) * squash}" rx="${25 - i * 0.4}" ry="${8.5 * (0.75 + 0.25 * squash)}" fill="none" stroke="url(#st)" stroke-width="2.6"/>`).join('');
const DEFS = `<defs>
  <radialGradient id="ho" cx="50%" cy="40%" r="60%"><stop offset="0" stop-color="#050506"/><stop offset=".85" stop-color="#0b0c0f"/><stop offset="1" stop-color="#2a2d34"/></radialGradient>
  <radialGradient id="pa" cx="42%" cy="38%" r="70%"><stop offset="0" stop-color="#d98a4f"/><stop offset=".6" stop-color="#9c4a1c"/><stop offset="1" stop-color="#5e2a0d"/></radialGradient>
  <radialGradient id="gl" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#cdd7ff"/><stop offset=".45" stop-color="#5f7dff" stop-opacity=".85"/><stop offset="1" stop-color="#2c46ff" stop-opacity="0"/></radialGradient>
  <linearGradient id="st" x1="0" x2="1"><stop offset="0" stop-color="#6d727c"/><stop offset=".35" stop-color="#f2f4f8"/><stop offset=".7" stop-color="#9aa0aa"/><stop offset="1" stop-color="#e4e7ec"/></linearGradient>
  <linearGradient id="bd" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#22252c"/><stop offset="1" stop-color="#111317"/></linearGradient>
  <radialGradient id="bl" cx="50%" cy="30%" r="60%"><stop offset="0" stop-color="#2a3a8a" stop-opacity=".33"/><stop offset="1" stop-color="#2a3a8a" stop-opacity="0"/></radialGradient>
  <linearGradient id="cu" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b8622a"/><stop offset="1" stop-color="#8b4219"/></linearGradient>
</defs>`;
const keySVG = (lit, r) => `<g transform="scale(${r * 2 / 100})"><circle cx="50" cy="50" r="47" fill="url(#ho)"/><circle cx="50" cy="56" r="33" fill="url(#pa)"/>${lit ? '<circle cx="50" cy="54" r="40" fill="url(#gl)"/>' : ''}${springs(lit ? 0.68 : 1)}</g>`;

function boardSVG(L) {
  const keys = L.at.map(({ x, y }) => `<g transform="translate(${x - L.r} ${y - L.r})">${keySVG(false, L.r)}</g>`).join('');
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${W}" viewBox="0 0 ${W} ${W}">${DEFS}
    <rect width="${W}" height="${W}" fill="#0f1013"/>
    <rect x="36" y="112" width="648" height="590" rx="40" fill="url(#bd)" stroke="#2e323b"/>
    <rect x="36" y="112" width="648" height="590" rx="40" fill="url(#bl)"/>
    <rect x="60" y="134" width="600" height="142" rx="12" fill="url(#cu)"/>
    <rect x="216" y="148" width="288" height="114" rx="10" fill="#05060a" stroke="#141414" stroke-width="3"/>
    <rect x="82" y="214" width="46" height="34" rx="4" fill="#151515"/>
    <rect x="604" y="206" width="32" height="44" rx="6" fill="#1d6e54"/>
    ${keys}</svg>`;
}
const spriteSVG = (r) => `<svg xmlns="http://www.w3.org/2000/svg" width="${r * 2}" height="${r * 2}" viewBox="0 0 ${r * 2} ${r * 2}">${DEFS}${keySVG(true, r)}</svg>`;

function loadSVG(svg) {
  return new Promise((ok, no) => {
    const img = new Image();
    img.onload = () => ok(img);
    img.onerror = () => no(new Error('Couldn’t draw the board.'));
    img.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg);
  });
}

export class BoardPainter {
  static async create(tune, subtitle) {
    const p = new BoardPainter();
    p.tune = tune;
    p.subtitle = subtitle;
    p.canvas = document.createElement('canvas');
    p.canvas.width = W;
    p.canvas.height = W;
    p.g = p.canvas.getContext('2d');
    p.L = keyLayout(keysShown(tune));
    [p.bg, p.sprite] = await Promise.all([loadSVG(boardSVG(p.L)), loadSVG(spriteSVG(p.L.r))]);
    try { await document.fonts?.ready; } catch { /* system font is fine */ }
    p.segs = segmentPolygons().map((d) => ({ ...d, path: d.points ? new Path2D('M' + d.points.replace(/ /g, 'L') + 'Z') : null }));
    p.total = durationOf(tune);
    return p;
  }

  draw(t) {
    const g = this.g;
    const { lit, text } = boardAt(this.tune, t);
    g.drawImage(this.bg, 0, 0);
    // title and name
    g.fillStyle = '#eceff4';
    g.font = '700 38px "Barlow Semi Condensed", Barlow, system-ui, sans-serif';
    g.textBaseline = 'alphabetic';
    g.textAlign = 'left';
    g.fillText('Air Fryer Music Box', 40, 58);
    g.fillStyle = '#a3abb9';
    g.font = '400 22px Barlow, system-ui, sans-serif';
    g.fillText(this.subtitle, 40, 92);
    // LED display (3 digits, 7 segments each)
    const cs = cells(text);
    g.save();
    g.translate(226, 150);
    g.scale(1.14, 1.06);
    for (const s of this.segs) {
      const c = cs[s.digit];
      const on = s.seg === 'p' ? c.dp : (FONT[c.ch] || '').includes(s.seg);
      g.save();
      g.translate(s.dx, s.dy);
      g.transform(1, 0, Math.tan(-7 * Math.PI / 180), 1, 0, 0);
      g.fillStyle = on ? '#9fb3ff' : '#1a2044';
      g.shadowColor = on ? '#4060ff' : 'transparent';
      g.shadowBlur = on ? 10 : 0;
      if (s.seg === 'p') { g.beginPath(); g.arc(s.cx, s.cy, 4.6, 0, Math.PI * 2); g.fill(); } else g.fill(s.path);
      g.restore();
    }
    g.restore();
    // keys
    g.textAlign = 'center';
    const L = this.L;
    g.font = `700 ${L.font}px "Barlow Semi Condensed", Barlow, system-ui, sans-serif`;
    L.at.forEach(({ x, y }, k) => {
      if (lit.has(k)) g.drawImage(this.sprite, x - L.r, y - L.r);
      g.fillStyle = lit.has(k) ? '#b3c2ff' : '#d7dce6';
      g.fillText(FRYER[k], x, y + L.r + L.gap);
    });
    // progress
    const f = Math.max(0, Math.min(1, t / this.total));
    g.fillStyle = '#262a33';
    g.fillRect(36, 708, 648, 4);
    g.fillStyle = '#4f6fff';
    g.fillRect(36, 708, 648 * f, 4);
    return this.canvas;
  }
}
