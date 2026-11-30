// Saves your tunes, stars and settings to your Claude account when the music
// box is opened as a Claude artifact, so they follow you to any phone or
// computer you open it on. Everywhere else (installed web app, phone apps,
// the single file) there is no account and this does nothing.
//
// Storage: one private folder per person (data/users/<id>/, which nobody
// else can read, the artifact's owner included):
//   settings        settings + stars + ids of deleted tunes
//   tune-<id>       one document per tune
import { cleanState } from './save.js';
import { cleanTune, eventRow, rowEvent } from './tunes.js';

const SETTINGS = ['keys', 'voice', 'scale', 'octave', 'speed', 'volume', 'labels', 'vibrate', 'bootTest', 'loop', 'learnSong', 'count'];
const MAX_DELETED = 300;
const PREFIX = 'tune-';

export const tuneDoc = (t) => ({ name: t.name, made: t.made, e: t.events.map((x) => eventRow(x, x.t)) });

export function tuneFromDoc(id, body) {
  if (!body || !Array.isArray(body.e)) return null;
  return cleanTune({ id, name: body.name, made: body.made, events: body.e.map((r) => rowEvent(r, Array.isArray(r) ? r[2] : NaN)) });
}

export function settingsDoc(S, deleted) {
  const d = { v: 1, stars: { ...S.stars }, deleted: [...deleted].slice(-MAX_DELETED) };
  for (const k of SETTINGS) d[k] = S[k];
  return d;
}

// Combines what this device has with what the account has.
//   settings: the account's win (they were the last ones saved anywhere), except the open tab
//   stars:    the best of both
//   tunes:    everything from both, minus tunes deleted on another device
// remote: Map of doc id -> body. Returns { state, deleted }.
export function merge(local, remote) {
  const set = remote.get('settings');
  const deleted = new Set(Array.isArray(set?.deleted) ? set.deleted.filter((x) => typeof x === 'string').slice(-MAX_DELETED) : []);
  const tunes = new Map();
  for (const [id, body] of remote) {
    if (!id.startsWith(PREFIX)) continue;
    const t = tuneFromDoc(id.slice(PREFIX.length), body);
    if (t) tunes.set(t.id, t);
  }
  for (const t of local.tunes) if (!tunes.has(t.id) && !deleted.has(t.id)) tunes.set(t.id, t);
  const stars = { ...local.stars };
  if (set && set.stars && typeof set.stars === 'object') {
    for (const [k, v] of Object.entries(set.stars)) stars[k] = Math.max(stars[k] || 0, Number(v) || 0);
  }
  // take each of the account's settings only if it is a valid value
  const fromSet = set ? Object.fromEntries(SETTINGS.filter((k) => k in set).map((k) => [k, set[k]])) : {};
  const checked = cleanState({ ...local, ...fromSet });
  const good = Object.fromEntries(Object.keys(fromSet).filter((k) => checked[k] === fromSet[k]).map((k) => [k, fromSet[k]]));
  const raw = { ...local, ...good, tab: local.tab, stars };
  raw.tunes = [...tunes.values()].sort((a, b) => (b.made || 0) - (a.made || 0));
  raw.count = Math.max(Number(local.count) || 0, Number(set?.count) || 0);
  return { state: cleanState(raw), deleted };
}

// The live link to one person's folder. push() is called after every save;
// it writes only the documents that changed, one write at a time.
export class Cloud {
  constructor(col, onError) {
    this.col = col;
    this.onError = onError;
    this.last = new Map();     // doc id -> JSON last written (or read)
    this.deleted = new Set();
    this.q = Promise.resolve();
    this.dead = false;
  }

  // Reads the account's folder. Call adopt() with this device's latest state after it.
  async fetch() {
    const snap = await this.col.get();
    this.remote = new Map(snap.docs.filter((d) => d.exists).map((d) => [d.id, d.data()]));
    for (const [id, body] of this.remote) this.last.set(id, JSON.stringify(body));
  }

  adopt(local) {
    const { state, deleted } = merge(local, this.remote || new Map());
    this.deleted = deleted;
    return state;
  }

  push(S) {
    if (this.dead) return;
    const want = new Map();
    for (const t of S.tunes) { this.deleted.delete(t.id); want.set(PREFIX + t.id, JSON.stringify(tuneDoc(t))); }
    for (const id of this.last.keys()) if (id.startsWith(PREFIX) && !want.has(id)) this.deleted.add(id.slice(PREFIX.length));
    want.set('settings', JSON.stringify(settingsDoc(S, this.deleted)));
    for (const [id, json] of want) {
      if (this.last.get(id) === json) continue;
      this.last.set(id, json);
      this.enqueue(() => this.col.doc(id).set(JSON.parse(json)));
    }
    for (const id of [...this.last.keys()]) {
      if (want.has(id)) continue;
      this.last.delete(id);
      this.enqueue(() => this.col.doc(id).delete());
    }
  }

  enqueue(op) {
    this.q = this.q.then(async () => {
      if (this.dead) return;
      try { await op(); } catch (e) {
        if (e && e.code === 'unavailable') {
          await new Promise((r) => setTimeout(r, 800 + Math.random() * 800));
          try { await op(); return; } catch (e2) { e = e2; }
        }
        if (e && (e.code === 'revoked' || e.code === 'invalid_argument' || e.code === 'not_granted' || e.code === 'capability_disabled')) this.dead = true;
        this.onError(e);
      }
    });
    return this.q;
  }

  flush() { return this.q; }
}

// Connects when the page runs inside Claude and the viewer has an account
// folder. Resolves null otherwise (within about 10 s at most).
export async function connectCloud(onError) {
  const claude = typeof window !== 'undefined' ? window.claude : null;
  if (!claude || typeof claude.use !== 'function') return null;
  try {
    const [db, user] = await Promise.all([claude.use('db'), claude.use('user')]);
    if (!db || !user || typeof user.id !== 'function') return null;
    const id = await user.id();
    if (!id) return null;
    return new Cloud(db.collection('data/users/' + id), onError);
  } catch {
    return null;
  }
}

export function withTimeout(p, ms) {
  let t;
  return Promise.race([p, new Promise((_, no) => { t = setTimeout(() => no(Object.assign(new Error('timeout'), { code: 'timeout' })), ms); })]).finally(() => clearTimeout(t));
}
