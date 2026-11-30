// Your recorded tunes: cleaning them up, and share codes you can paste
// into another phone. Pure: no DOM.
//
// A tune (a recording) is { id, name, made, events: [{ k, m, t, v, d }] }:
//   k = key 0-23 (which key lights), m = MIDI note heard, t = ms from the start,
//   v = which sound played it (index into VOICES in save.js; missing = the current sound),
//   d = how long the note was meant to sound, in ms (missing = until the next note).

export const MAX_TUNES = 50;
export const MAX_EVENTS = 5000;
export const MAX_MS = 10 * 60 * 1000;
export const MAX_NAME = 40;
const PREFIX = 'AFMB1-';

export function cleanName(name, fallback = 'My tune') {
  const s = String(name ?? '').replace(/[\u0000-\u001f\u007f]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, MAX_NAME);
  return s || fallback;
}

// Keeps only well-formed events, sorted, starting at 0. Returns [] if nothing usable.
export function cleanEvents(list) {
  if (!Array.isArray(list)) return [];
  const ev = [];
  for (const e of list.slice(0, MAX_EVENTS)) {
    if (!e || typeof e !== 'object') continue;
    const k = Number(e.k), m = Number(e.m), t = Number(e.t);
    if (!Number.isInteger(k) || k < 0 || k > 23) continue;
    if (!Number.isInteger(m) || m < 24 || m > 108) continue;
    if (!Number.isFinite(t) || t < 0 || t > MAX_MS) continue;
    const x = { k, m, t: Math.round(t) };
    const v = Number(e.v), d = Number(e.d);
    if (e.v != null && Number.isInteger(v) && v >= 0 && v <= 4) x.v = v;
    if (e.d != null && Number.isFinite(d) && d >= 40 && d <= 5000) x.d = Math.round(d);
    ev.push(x);
  }
  ev.sort((a, b) => a.t - b.t);
  const t0 = ev.length ? ev[0].t : 0;
  return ev.map((e) => ({ ...e, t: e.t - t0 }));
}

export function cleanTune(raw, i = 0) {
  if (!raw || typeof raw !== 'object') return null;
  const events = cleanEvents(raw.events);
  if (!events.length) return null;
  const made = Number.isFinite(Number(raw.made)) ? Number(raw.made) : 0;
  const id = typeof raw.id === 'string' && /^[\w-]{1,40}$/.test(raw.id) ? raw.id : 't' + Date.now().toString(36) + i;
  return { id, name: cleanName(raw.name, `Tune ${i + 1}`), made, events };
}

export const lengthMs = (tune) => (tune.events.length ? tune.events[tune.events.length - 1].t : 0);

// Events -> player timeline in seconds. Each note rings until the next one (max 0.8 s).
export function tuneTimeline(tune) {
  const ev = tune.events;
  const events = ev.map((e, i) => ({
    k: e.k, m: e.m, t: e.t / 1000, v: e.v,
    d: e.d ? e.d / 1000 : i + 1 < ev.length ? Math.max(0.08, Math.min(0.8, (ev[i + 1].t - e.t) / 1000)) : 0.5
  }));
  return { events, end: (lengthMs(tune) / 1000) + 0.6 };
}

function toB64Url(str) {
  const bytes = new TextEncoder().encode(str);
  let bin = '';
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function fromB64Url(s) {
  const b64 = s.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((s.length + 3) % 4);
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return new TextDecoder().decode(bytes);
}

// Compact rows [key, note, gap from the note before, sound, length]; the last
// two only when known (codes from version 1.0 have just the first three).
export const eventRow = (x, t) => (x.v == null && x.d == null ? [x.k, x.m, t] : [x.k, x.m, t, x.v ?? -1, x.d ?? 0]);
export const rowEvent = (r, t) => (Array.isArray(r) ? { k: r[0], m: r[1], t, v: r[3] === -1 ? undefined : r[3], d: r[4] || undefined } : null);

export function encodeTune(tune) {
  let last = 0;
  const e = tune.events.map((x) => { const r = eventRow(x, x.t - last); last = x.t; return r; });
  return PREFIX + toB64Url(JSON.stringify({ n: tune.name, e }));
}

export function decodeTune(code) {
  // Line breaks a messaging app adds are ignored; words around the code are too.
  const m = /AFMB1-([A-Za-z0-9_-]*)/.exec(String(code ?? '').replace(/[\r\n]+/g, ''));
  if (!m) throw new Error('That isn’t a music box code. Codes start with AFMB1-.');
  let data;
  try { data = JSON.parse(fromB64Url(m[1])); } catch { throw new Error('That code is damaged. Copy the whole code and try again.'); }
  if (!data || !Array.isArray(data.e)) throw new Error('That code has no notes in it.');
  let t = 0;
  const events = cleanEvents(data.e.slice(0, MAX_EVENTS).map((r) => { t += Number(Array.isArray(r) ? r[2] : NaN); return rowEvent(r, t); }));
  if (!events.length) throw new Error('That code has no notes in it.');
  return { name: cleanName(data.n, 'Shared tune'), events };
}
