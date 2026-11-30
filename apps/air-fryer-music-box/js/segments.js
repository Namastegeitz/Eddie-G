// The board's blue 3-digit, 7-segment LED display.
//
//    aaa
//   f   b      each digit has 7 bar segments and a decimal point (p)
//    ggg
//   e   c
//    ddd  p

export const FONT = {
  0: 'abcdef', 1: 'bc', 2: 'abdeg', 3: 'abcdg', 4: 'bcfg', 5: 'acdfg', 6: 'acdefg', 7: 'abc', 8: 'abcdefg', 9: 'abcdfg',
  A: 'abcefg', b: 'cdefg', C: 'adef', d: 'bcdeg', E: 'adefg', F: 'aefg', G: 'acdef', H: 'bcefg', L: 'def',
  n: 'ceg', o: 'cdeg', P: 'abefg', r: 'eg', S: 'acdfg', t: 'defg', U: 'bcdef', y: 'bcdfg', '-': 'g', _: 'd', ' ': ''
};

export const DIGITS = 3;

// Everything the app writes on the display besides notes and numbers.
export const WORDS = {
  test: '8.8.8.', idle: '---', rec: 'rEC', play: 'PLy', stop: 'StP', err: 'Err', end: 'End',
  clear: 'CLr', learn: 'Lrn', add: 'Add', loop: 'LP.', oct2: 'o 2', oct3: 'o 3', oct4: 'o 4', oct5: 'o 5', oct6: 'o 6'
};

// "8.8.8." -> [{ch:'8',dp:true} x3]. A dot lights the decimal point of the
// character before it. Unknown characters show as blank.
export function cells(str) {
  const out = [];
  for (const ch of String(str)) {
    if (ch === '.' && out.length && !out[out.length - 1].dp) out[out.length - 1].dp = true;
    else if (out.length < DIGITS) out.push({ ch: ch in FONT ? ch : ' ', dp: false });
  }
  while (out.length < DIGITS) out.push({ ch: ' ', dp: false });
  return out;
}

export const canShow = (str) => [...String(str).replace(/\./g, '')].every((ch) => ch in FONT);

// Which segments are lit, as a set of "digit+segment" ids, e.g. "0a", "2p".
export function litSegments(str) {
  const on = new Set();
  cells(str).forEach((c, i) => {
    for (const s of FONT[c.ch]) on.add(i + s);
    if (c.dp) on.add(i + 'p');
  });
  return on;
}

// Segment shapes in a 236 x 104 box: each digit is moved by (dx, dy) and
// slanted 7 degrees, like the real display.
const T = 9, G = 1.6, W = 44, H = 80;
const hs = (x, y, L) => { const h = T / 2; return `${x},${y} ${x + h},${y - h} ${x + L - h},${y - h} ${x + L},${y} ${x + L - h},${y + h} ${x + h},${y + h}`; };
const vs = (x, y, L) => { const h = T / 2; return `${x},${y} ${x + h},${y + h} ${x + h},${y + L - h} ${x},${y + L} ${x - h},${y + L - h} ${x - h},${y + h}`; };
const seg = {
  a: hs(G, 0, W - 2 * G), g: hs(G, H / 2, W - 2 * G), d: hs(G, H, W - 2 * G),
  f: vs(0, G, H / 2 - 2 * G), b: vs(W, G, H / 2 - 2 * G), e: vs(0, H / 2 + G, H / 2 - 2 * G), c: vs(W, H / 2 + G, H / 2 - 2 * G)
};

// The same shapes as data, for drawing on a canvas (the video export).
export function segmentPolygons() {
  const out = [];
  for (let n = 0; n < DIGITS; n++) {
    for (const [k, p] of Object.entries(seg)) out.push({ digit: n, seg: k, points: p, dx: 22 + n * 72, dy: 12 });
    out.push({ digit: n, seg: 'p', points: '', cx: W + 11, cy: H, dx: 22 + n * 72, dy: 12 });
  }
  return out;
}

// SVG markup for the display. Segments carry data-id so the app can light them.
export function displaySVG() {
  let out = '';
  for (let n = 0; n < DIGITS; n++) {
    out += `<g class="dg" transform="translate(${22 + n * 72},12) skewX(-7)">`;
    for (const [k, p] of Object.entries(seg)) out += `<polygon class="sg" data-id="${n}${k}" points="${p}"/>`;
    out += `<circle class="sg" data-id="${n}p" cx="${W + 11}" cy="${H}" r="4.6"/></g>`;
  }
  return out;
}
