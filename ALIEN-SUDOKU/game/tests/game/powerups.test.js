import { describe, it, expect } from 'vitest';
import { GameSession, COMBO_WINDOW_MS } from '../../src/game/session.js';
import {
  POWERUPS, POWERUP_ORDER, DROP_ODDS, BASE_ODDS, oddsFor, rollRarity, rollPowerup, rollWinRewards,
  normalizeInventory, addToInventory, takeFromInventory, emptyInventory, MAX_OWNED,
  scanCandidates, PowerupManager, powerupsFor, powerupsEnabled, MAX_PER_PUZZLE,
  FREEZE_MS, STASIS_MS, WARP_MS, WELCOME_GIFT, normalizePowerState,
} from '../../src/game/powerups.js';
import { REMOTE_DEFAULTS } from '../../src/platform/remote.js';
import { getPuzzle } from '../../src/engine/pool.js';
import { computeCandidates, BOXES } from '../../src/engine/sudoku.js';
import { Rival, resolveRival } from '../../src/game/rival.js';
import { createRng } from '../../src/engine/rng.js';
import { starsFor } from '../../src/data/sectors.js';

const bit = (v) => 1 << (v - 1);

function fresh(mode = 'quick', difficulty = 'easy', seed = 'pu') {
  const p = getPuzzle({ difficulty, seed });
  const duel = mode === 'duel' ? { rival: resolveRival({ rival: 'zorp' }), seed: 7 } : undefined;
  return new GameSession({ puzzleId: p.id, mode, difficulty, puzzle: p.puzzle, solution: p.solution, duel });
}
const firstEmpty = (s) => s.board.findIndex((v) => v === 0);
const wrongFor = (s, i) => (s.solution[i] % 9) + 1;
/** A plain inventory for tests: { count, spend } over a Map-like object. */
function bag(start = {}) {
  const inv = normalizeInventory(start);
  return { inv, count: (id) => inv[id] || 0, spend: (id) => takeFromInventory(inv, id) };
}
const allOf = (n = 5) => Object.fromEntries(POWERUP_ORDER.map((id) => [id, n]));
/** A box with at least `min` empty cells. */
const openBox = (s, min = 2) => BOXES.findIndex((cells) => cells.filter((c) => !s.board[c]).length >= min);

describe('power-up inventory', () => {
  it('adds, takes and never goes below zero or above the cap', () => {
    const inv = emptyInventory();
    expect(addToInventory(inv, [{ id: 'probe' }, { id: 'probe' }, { id: 'sweep' }])).toEqual({ probe: 2, sweep: 1 });
    expect(addToInventory(inv, { radar: 3, nonsense: 4 })).toEqual({ radar: 3 });
    expect(inv).toMatchObject({ probe: 2, radar: 3, sweep: 1, shield: 0 });
    expect(takeFromInventory(inv, 'shield')).toBe(false);
    expect(takeFromInventory(inv, 'sweep')).toBe(true);
    expect(takeFromInventory(inv, 'sweep')).toBe(false);
    expect(inv.sweep).toBe(0);
    addToInventory(inv, { warp: 500 });
    expect(inv.warp).toBe(MAX_OWNED);
  });

  it('normalizes old or broken saves', () => {
    expect(normalizeInventory(null)).toEqual(emptyInventory());
    expect(normalizeInventory({ probe: '3', radar: -2, shield: 1.7, bogus: 9 })).toEqual({ ...emptyInventory(), probe: 3, shield: 1 });
    expect(normalizePowerState({ used: ['probe', 'nope'], shield: 1, freezeMs: 999_999, radar: 12 }))
      .toEqual({ used: ['probe'], shield: true, blocked: 0, freezeMs: FREEZE_MS, warpMs: 0, stasisMs: 0, radar: 0 });
  });

  it('the welcome gift is 2 of each common and 1 of each uncommon', () => {
    for (const [id, n] of Object.entries(WELCOME_GIFT)) expect(n).toBe(POWERUPS[id].rarity === 'common' ? 2 : 1);
    expect(Object.keys(WELCOME_GIFT).sort()).toEqual(POWERUP_ORDER.filter((id) => POWERUPS[id].rarity !== 'rare').sort());
  });
});

describe('Salvage Crate odds', () => {
  it('every difficulty row adds up to 100 and harder tilts toward rarer drops', () => {
    for (const o of Object.values(DROP_ODDS)) expect(o.common + o.uncommon + o.rare).toBe(100);
    expect(DROP_ODDS.easy).toEqual({ common: 60, uncommon: 35, rare: 5 });
    const order = ['easy', 'medium', 'hard', 'alien'];
    for (let k = 1; k < order.length; k++) {
      expect(DROP_ODDS[order[k]].rare).toBeGreaterThan(DROP_ODDS[order[k - 1]].rare);
      expect(DROP_ODDS[order[k]].common).toBeLessThan(DROP_ODDS[order[k - 1]].common);
    }
    expect(oddsFor('some-new-difficulty')).toBe(BASE_ODDS);
  });

  it('rolls exactly by the table (injected random source)', () => {
    expect(rollRarity('easy', () => 0)).toBe('rare');
    expect(rollRarity('easy', () => 0.0499)).toBe('rare');
    expect(rollRarity('easy', () => 0.05)).toBe('uncommon');
    expect(rollRarity('easy', () => 0.3999)).toBe('uncommon');
    expect(rollRarity('easy', () => 0.4)).toBe('common');
    expect(rollRarity('alien', () => 0.13)).toBe('rare');
    const seq = (...xs) => () => xs.shift();
    expect(rollPowerup('easy', seq(0.01, 0.9))).toBe('sweep');
    expect(rollPowerup('easy', seq(0.2, 0))).toBe('shield');
    expect(rollPowerup('easy', seq(0.2, 0.5))).toBe('freeze');
    expect(rollPowerup('easy', seq(0.2, 0.99))).toBe('warp');
    expect(rollPowerup('easy', seq(0.9, 0.1))).toBe('probe');
    expect(rollPowerup('easy', seq(0.9, 0.6))).toBe('radar');
  });

  it('a seeded run lands near 60 / 35 / 5 on Easy, rarer on Alien', () => {
    const tally = (diff) => {
      const rng = createRng(`crates:${diff}`);
      const n = { common: 0, uncommon: 0, rare: 0 };
      for (let k = 0; k < 20000; k++) n[POWERUPS[rollPowerup(diff, rng)].rarity]++;
      return Object.fromEntries(Object.entries(n).map(([r, c]) => [r, c / 200]));
    };
    const easy = tally('easy');
    expect(easy.common).toBeCloseTo(60, -0.5);
    expect(easy.uncommon).toBeCloseTo(35, -0.5);
    expect(easy.rare).toBeCloseTo(5, -0.3);
    const alien = tally('alien');
    expect(alien.rare).toBeGreaterThan(easy.rare * 2);
    // The same seed gives the same crates.
    const a = createRng('same'); const b = createRng('same');
    expect(Array.from({ length: 30 }, () => rollPowerup('hard', a))).toEqual(Array.from({ length: 30 }, () => rollPowerup('hard', b)));
  });

  it('a win gives 1, a 3-star win 2, plus first-3-star and streak bonuses', () => {
    const rng = createRng('wins');
    expect(rollWinRewards({ difficulty: 'easy', stars: 1 }, rng)).toHaveLength(1);
    expect(rollWinRewards({ difficulty: 'easy', stars: 2 }, rng)).toHaveLength(1);
    expect(rollWinRewards({ difficulty: 'easy', stars: 3 }, rng).map((x) => x.reason)).toEqual(['win', 'three-star']);
    expect(rollWinRewards({ difficulty: 'hard', stars: 3, firstThreeStar: true }, rng).map((x) => x.reason)).toEqual(['win', 'three-star', 'first-three-star']);
    expect(rollWinRewards({ difficulty: 'medium', stars: 2, streak: 3 }, rng).map((x) => x.reason)).toEqual(['win', 'streak']);
    expect(rollWinRewards({ difficulty: 'medium', stars: 2, streak: 4 }, rng)).toHaveLength(1);
    expect(rollWinRewards({ difficulty: 'medium', stars: 2, streak: 7 }, rng)).toHaveLength(2);
    expect(rollWinRewards({ difficulty: 'medium', stars: 0 }, rng)).toHaveLength(1); // Zen
    for (const it of rollWinRewards({ difficulty: 'alien', stars: 3, firstThreeStar: true, streak: 7 }, rng)) expect(POWERUPS[it.id]).toBeTruthy();
  });
});

describe('scans read the board, never the solution', () => {
  it('scan candidates always keep the true glyph and never add one the board rules out', () => {
    for (const diff of ['easy', 'medium', 'hard', 'alien']) {
      for (let k = 0; k < 6; k++) {
        const p = getPuzzle({ difficulty: diff, seed: `scan${k}` });
        const board = p.puzzle.slice();
        // Some progress: fill a third of the empty cells correctly.
        const rng = createRng(`fill${k}`);
        for (let i = 0; i < 81; i++) if (!board[i] && rng.next() < 0.33) board[i] = p.solution[i];
        const basic = computeCandidates(board);
        const scan = scanCandidates(board);
        for (let i = 0; i < 81; i++) {
          if (board[i]) { expect(scan[i]).toBe(0); continue; }
          expect(scan[i] & bit(p.solution[i])).toBeTruthy();
          expect(scan[i] & ~basic[i]).toBe(0);
        }
      }
    }
  });

  it('is sharper than plain auto-notes on harder puzzles', () => {
    const p = getPuzzle({ difficulty: 'alien', seed: 'sharp' });
    const count = (masks) => masks.reduce((n, m) => { let c = 0; for (; m; m &= m - 1) c++; return n + c; }, 0);
    expect(count(scanCandidates(p.puzzle))).toBeLessThan(count(computeCandidates(p.puzzle)));
  });
});

describe('power-ups on a GameSession', () => {
  it('Probe Scan fills one box with true candidates, leaves the rest, and undoes', () => {
    const s = fresh();
    const other = firstEmpty(s);
    s.toggleNote(other, s.solution[other]);
    const b = openBox(s);
    const cells = BOXES[b];
    const before = s.notes.slice();
    const r = s.usePowerup('probe', b);
    expect(r.ok).toBe(true);
    const scan = scanCandidates(s.board);
    for (let i = 0; i < 81; i++) {
      if (cells.includes(i) && !s.board[i]) {
        expect(s.notes[i]).toBe(scan[i]);
        expect(s.notes[i] & bit(s.solution[i])).toBeTruthy();
      } else {
        expect(s.notes[i]).toBe(before[i]);
      }
    }
    expect(s.pu.used).toEqual(['probe']);
    expect(s.mistakes).toBe(0);
    expect(s.hints).toBe(0);
    const u = s.undo();
    expect(u.power).toBe('probe');
    expect(s.notes).toEqual(before);
    expect(s.pu.used).toEqual(['probe']); // undo takes the notes back, the power-up stays used
  });

  it('Probe Scan needs a box with room and a valid target', () => {
    const s = fresh();
    expect(s.usePowerup('probe').why).toBe('target');
    expect(s.usePowerup('probe', 9).why).toBe('target');
    for (const c of BOXES[0]) if (!s.board[c]) s.place(c, s.solution[c]);
    expect(s.usePowerup('probe', 0)).toEqual({ ok: false, why: 'full' });
    expect(s.pu.used).toEqual([]);
  });

  it('Quantum Sweep removes wrong notes and gives every empty cell its true candidates', () => {
    const s = fresh('quick', 'hard', 'sweep');
    const empties = s.board.map((v, i) => (v ? -1 : i)).filter((i) => i >= 0);
    // Wrong notes: glyphs a peer already shows, and a cell whose notes leave out the answer.
    const basic = computeCandidates(s.board);
    for (const i of empties.slice(0, 10)) s.notes[i] = 0x1ff & ~basic[i];
    s.notes[empties[11]] = 0x1ff & ~bit(s.solution[empties[11]]);
    const r = s.usePowerup('sweep');
    expect(r.ok).toBe(true);
    expect(r.removed).toBeGreaterThan(0);
    expect(r.added).toBeGreaterThan(0);
    const scan = scanCandidates(s.board);
    for (const i of empties) {
      expect(s.notes[i]).toBe(scan[i]);
      expect(s.notes[i] & bit(s.solution[i])).toBeTruthy();
      expect(s.notes[i] & ~basic[i]).toBe(0);
    }
    s.undo();
    expect(s.notes[empties[11]]).toBe(0x1ff & ~bit(s.solution[empties[11]]));
  });

  it('Glyph Radar lights every cell where the glyph can still go, until the next move', () => {
    const s = fresh();
    const v = s.solution[firstEmpty(s)];
    const r = s.usePowerup('radar', v);
    expect(r.ok).toBe(true);
    const scan = scanCandidates(s.board);
    const want = [];
    for (let i = 0; i < 81; i++) if (!s.board[i] && scan[i] & bit(v)) want.push(i);
    expect(r.cells).toEqual(want);
    // Every empty cell that really holds v is among them.
    for (let i = 0; i < 81; i++) if (!s.board[i] && s.solution[i] === v) expect(r.cells).toContain(i);
    expect(s.pu.radar).toBe(v);
    s.toggleNote(firstEmpty(s), 1);
    expect(s.pu.radar).toBe(0);
    expect(s.radarCells()).toEqual([]);
  });

  it('Glyph Radar refuses a glyph that is all placed', () => {
    const s = fresh();
    const done = [1, 2, 3, 4, 5, 6, 7, 8, 9].find((v) => s.remaining(v) === 0);
    if (done) expect(s.usePowerup('radar', done).why).toBe('done');
    expect(s.usePowerup('radar', 0).why).toBe('target');
  });

  it('Force Shield stops exactly one wrong glyph and keeps the stars', () => {
    const s = fresh();
    expect(s.usePowerup('shield').ok).toBe(true);
    expect(s.usePowerup('shield').why).toBe('active');
    const i = firstEmpty(s);
    const first = s.place(i, wrongFor(s, i));
    expect(first.result).toBe('shielded');
    expect(s.mistakes).toBe(0);
    expect(s.board[i]).toBe(0);
    expect(s.pu.shield).toBe(false);
    expect(s.pu.blocked).toBe(1);
    const second = s.place(i, wrongFor(s, i));
    expect(second.result).toBe('rejected');
    expect(s.mistakes).toBe(1);
    // A clean win with a shielded slip is still 3 stars.
    const t = fresh('quick', 'easy', 'stars');
    t.usePowerup('shield');
    const j = firstEmpty(t);
    t.place(j, wrongFor(t, j));
    for (let k = 0; k < 81; k++) if (!t.board[k]) t.place(k, t.solution[k]);
    expect(t.status).toBe('won');
    expect(starsFor({ mistakes: t.mistakes, hints: t.hints })).toBe(3);
  });

  it('Chrono Freeze stops the clock for 60 s', () => {
    const s = fresh();
    s.tick(5_000);
    expect(s.usePowerup('freeze')).toMatchObject({ ok: true, ms: FREEZE_MS });
    s.tick(30_000);
    expect(s.elapsedMs).toBe(5_000);
    expect(s.usePowerup('freeze').why).toBe('active');
    s.tick(40_000);
    expect(s.elapsedMs).toBe(15_000);
    expect(s.pu.freezeMs).toBe(0);
    s.tick(1_000);
    expect(s.elapsedMs).toBe(16_000);
  });

  it('Warp Combo doubles score for 45 s and the combo never runs out', () => {
    const plain = fresh('quick', 'easy', 'warp');
    const warp = fresh('quick', 'easy', 'warp');
    expect(warp.usePowerup('warp')).toMatchObject({ ok: true, ms: WARP_MS });
    const empties = plain.board.map((v, i) => (v ? -1 : i)).filter((i) => i >= 0).slice(0, 4);
    const a = []; const b = [];
    for (const i of empties) {
      a.push(plain.place(i, plain.solution[i]).points);
      b.push(warp.place(i, warp.solution[i]).points);
      plain.tick(1_000); warp.tick(1_000);
    }
    b.forEach((p, k) => expect(p).toBe(a[k] * 2));
    // A long think: the plain combo resets, the warped one keeps building.
    plain.tick(COMBO_WINDOW_MS + 5_000); warp.tick(COMBO_WINDOW_MS + 5_000);
    const i = plain.board.findIndex((v) => !v);
    plain.place(i, plain.solution[i]);
    warp.place(i, warp.solution[i]);
    expect(plain.combo).toBe(1);
    expect(warp.combo).toBe(5);
    // After 45 s it's over: the window runs out again and points are single.
    warp.tick(WARP_MS);
    expect(warp.pu.warpMs).toBe(0);
    const j = warp.board.findIndex((v) => !v);
    const r = warp.place(j, warp.solution[j]);
    expect(warp.combo).toBe(1);
    expect(r.points).toBe(10 + 50 * r.units.length);
  });

  it('Alien Duel: Chrono Freeze becomes a Stasis Field that holds the rival for 20 s', () => {
    const s = fresh('duel', 'medium', 'duel');
    const rival = new Rival({ puzzle: s.puzzle, solution: s.solution, difficulty: s.difficulty, rival: s.duel.rival, seed: s.duel.seed });
    expect(powerupsFor({ duel: true }).find((p) => p.id === 'freeze').name).toBe('Stasis Field');
    expect(s.usePowerup('freeze')).toMatchObject({ ok: true, stasis: true, ms: STASIS_MS });
    expect(s.pu.freezeMs).toBe(0);
    rival.advance(s.rivalDt(15_000));
    expect(rival.clock).toBe(0);
    s.tick(15_000);
    expect(s.elapsedMs).toBe(15_000); // the player's clock keeps running in a race
    rival.advance(s.rivalDt(10_000));
    expect(rival.clock).toBe(5_000);
    expect(s.pu.stasisMs).toBe(0);
    expect(s.rivalDt(1_000)).toBe(1_000);
    s.duel.outcome = 'rival';
    expect(s.powerupBlocker('freeze')).toBe('race-over');
  });

  it('an armed shield and running timers survive save and resume', () => {
    const s = fresh();
    s.usePowerup('shield');
    s.usePowerup('freeze');
    s.tick(10_000);
    const snap = JSON.parse(JSON.stringify(s.snapshot()));
    const t = GameSession.fromSnapshot(snap);
    expect(t.pu).toMatchObject({ used: ['shield', 'freeze'], shield: true, freezeMs: FREEZE_MS - 10_000 });
    const i = firstEmpty(t);
    expect(t.place(i, wrongFor(t, i)).result).toBe('shielded');
    expect(t.mistakes).toBe(0);
    // Old saves (no power-up state) load clean.
    const { pu, ...old } = snap;
    expect(pu).toBeTruthy();
    expect(GameSession.fromSnapshot(old).pu).toEqual(normalizePowerState(null));
  });

  it('Zen hides the shield, the freeze and the warp', () => {
    const s = fresh('zen');
    expect(powerupsFor({ zen: true }).map((p) => p.id)).toEqual(['probe', 'radar', 'sweep']);
    expect(s.usePowerup('shield').why).toBe('hidden');
    expect(s.usePowerup('freeze').why).toBe('hidden');
    expect(s.usePowerup('warp').why).toBe('hidden');
  });
});

describe('PowerupManager', () => {
  it('spends from the inventory only when the effect happened, at most 3 per puzzle', () => {
    const s = fresh();
    const inv = bag({ probe: 1, shield: 2, freeze: 1, warp: 1, sweep: 1 });
    const changes = [];
    const m = new PowerupManager({ session: s, inventory: inv, onChange: () => changes.push(1) });
    expect(m.enabled).toBe(true);
    expect(m.owned).toBe(6);
    expect(m.use('radar', 1)).toEqual({ ok: false, why: 'none' });
    expect(m.use('probe', 99).why).toBe('target');
    expect(inv.count('probe')).toBe(1);
    expect(m.use('probe', openBox(s)).ok).toBe(true);
    expect(inv.count('probe')).toBe(0);
    expect(m.use('shield').ok).toBe(true);
    expect(m.use('shield')).toEqual({ ok: false, why: 'active' });
    expect(m.use('freeze').ok).toBe(true);
    expect(m.left).toBe(0);
    expect(m.use('warp')).toEqual({ ok: false, why: 'limit' });
    // What is armed or running says so; everything else is at the limit.
    expect(Object.fromEntries(m.list().map((p) => [p.id, p.blocker]))).toEqual({
      probe: 'limit', radar: 'limit', shield: 'active', freeze: 'active', warp: 'limit', sweep: 'limit',
    });
    expect(inv.count('warp')).toBe(1);
    expect(changes).toHaveLength(3);
    expect(s.pu.used).toHaveLength(MAX_PER_PUZZLE);
    expect(s.mistakes + s.hints).toBe(0); // never costs stars
  });

  it('greys what the player has none of', () => {
    const m = new PowerupManager({ session: fresh(), inventory: bag({ probe: 2 }) });
    const rows = Object.fromEntries(m.list().map((p) => [p.id, p]));
    expect(rows.probe).toMatchObject({ count: 2, blocker: null });
    expect(rows.sweep).toMatchObject({ count: 0, blocker: 'none' });
  });

  it('an armed shield reads as armed even when none are left', () => {
    const inv = bag({ shield: 1 });
    const m = new PowerupManager({ session: fresh(), inventory: inv });
    expect(m.use('shield').ok).toBe(true);
    expect(inv.count('shield')).toBe(0);
    expect(m.blocker('shield')).toBe('active');
    expect(m.blocker('warp')).toBe('none');
  });

  it('Remote Config off hides everything and uses nothing', () => {
    expect(REMOTE_DEFAULTS.powerups_enabled).toBe(true);
    expect(powerupsEnabled({})).toBe(true);
    expect(powerupsEnabled({ powerups_enabled: false })).toBe(false);
    expect(powerupsEnabled({ powerups_enabled: 'false' })).toBe(false);
    const s = fresh();
    const inv = bag(allOf());
    const m = new PowerupManager({ session: s, inventory: inv, config: () => ({ ...REMOTE_DEFAULTS, powerups_enabled: false }) });
    expect(m.enabled).toBe(false);
    expect(m.list()).toEqual([]);
    expect(m.owned).toBe(0);
    expect(m.use('shield')).toEqual({ ok: false, why: 'off' });
    expect(inv.count('shield')).toBe(5);
    // A game saved with tech running: switching off stops it (what was used stays used).
    s.usePowerup('shield'); s.usePowerup('warp');
    s.stopPowerups();
    expect(s.pu).toMatchObject({ used: ['shield', 'warp'], shield: false, warpMs: 0 });
  });
});
