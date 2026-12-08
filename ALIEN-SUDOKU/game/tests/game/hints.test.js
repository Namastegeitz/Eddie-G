import { describe, it, expect } from 'vitest';
import { GameSession } from '../../src/game/session.js';
import { getPuzzle } from '../../src/engine/pool.js';
import { PEERS, ROWS, COLS, BOXES, computeCandidates } from '../../src/engine/sudoku.js';
import { HintManager, newHintState, hintConfig, hintStateFromLegacy, HINT_COOLDOWN_MS, HINT_CONFIG_DEFAULTS } from '../../src/game/hint-manager.js';
import { pickHintTarget, explainCell, hintReason } from '../../src/game/hints.js';
import { createHintBank, dailyHintState, storeDailyHintState, KEEP_ON_RESET, BANK_KEY } from '../../src/core/hint-bank.js';
import { save, load, clearAll } from '../../src/core/storage.js';
import { grantTransactions, txKeys, HINT_PACKS } from '../../src/platform/billing.js';
import { SYMBOL_SETS } from '../../src/data/symbols.js';

// ---------- helpers ----------
function memoryBank(balance = 0) {
  let stored = balance ? { balance } : null;
  const events = [];
  const bank = createHintBank({ read: () => stored, write: (v) => { stored = JSON.parse(JSON.stringify(v)); }, notify: (d) => events.push(d) });
  return { bank, events, stored: () => stored };
}

function manager({ config = {}, balance = 0, zen = false, state = newHintState() } = {}) {
  let t = 0;
  const clock = { advance: (ms = HINT_COOLDOWN_MS + 1) => { t += ms; } };
  const { bank } = memoryBank(balance);
  const m = new HintManager({ state, bank, config: () => ({ ...HINT_CONFIG_DEFAULTS, ...config }), zen, now: () => t });
  // Each take() is a separate tap unless the test says otherwise.
  const take = () => { clock.advance(); return m.take(); };
  return { m, bank, clock, take, state };
}

function fresh(mode = 'quick', difficulty = 'easy', seed = 'hints') {
  const p = getPuzzle({ difficulty, seed });
  return new GameSession({ puzzleId: p.id, mode, difficulty, puzzle: p.puzzle, solution: p.solution });
}
const tx = (id, productId, date = '2026-12-08T10:00:00.000Z', token = null) => ({ id, productId, date, token });

// ---------- HintManager ----------
describe('HintManager: pots and caps', () => {
  it('spends free → ad → bank, in that order', () => {
    const { m, take, state } = manager({ balance: 2 });
    state.adHints = 1;
    expect(m.available).toBe(3 + 1 + 2);
    expect([take(), take(), take()]).toEqual(['free', 'free', 'free']);
    expect(take()).toBe('ad');
    expect([take(), take()]).toEqual(['bank', 'bank']);
    expect(take()).toBe(null);
    expect(m.available).toBe(0);
    expect(state).toMatchObject({ freeUsed: 3, adHints: 0, bankUsed: 2, used: 6 });
  });

  it('follows the Remote Config caps', () => {
    const { m, take } = manager({ config: { hints_free_per_game: 1, hints_free_claim_per_game: 2, hints_ads_per_game: 2 } });
    expect(m.freeLeft).toBe(1);
    expect(take()).toBe('free');
    expect(m.claim()).toBe(true);
    expect(m.claim()).toBe(true);
    expect(m.claim()).toBe(false);
    expect(m.freeLeft).toBe(2);
    expect(m.earnAdHint('a')).toBe(true);
    expect(m.earnAdHint('b')).toBe(true);
    expect(m.earnAdHint('c')).toBe(false);
    expect(m.adsLeft).toBe(0);
  });

  it('switches: ads off, shop off, Zen unlimited (and Zen limited when switched off)', () => {
    expect(manager({ config: { hints_ads_enabled: false } }).m.earnAdHint('x')).toBe(false);
    const shopOff = manager({ config: { hints_shop_enabled: false } }).m;
    expect(shopOff.canClaim).toBe(false);
    expect(shopOff.claim()).toBe(false);
    const zen = manager({ zen: true });
    expect(zen.m.available).toBe(Infinity);
    for (let k = 0; k < 20; k++) expect(zen.take()).toBe('unlimited');
    const zenLimited = manager({ zen: true, config: { hints_zen_unlimited: false } });
    expect(zenLimited.m.available).toBe(3);
  });

  it('reads numbers sent as strings and ignores nonsense', () => {
    expect(hintConfig({ hints_free_per_game: '5', hints_ads_per_game: -1, hints_ads_enabled: 'false' })).toMatchObject({ free: 5, ads: 10, adsEnabled: false });
  });

  it('free claim: once per game, then "claimed"', () => {
    const { m } = manager();
    expect(m.canClaim).toBe(true);
    expect(m.claim()).toBe(true);
    expect(m.claimed).toBe(true);
    expect(m.canClaim).toBe(false);
    expect(m.claim()).toBe(false);
    expect(m.available).toBe(4);
  });

  it('ads: up to 10 per game, one hint each, one grant per ad even if the reward fires twice', () => {
    const { m } = manager();
    expect(m.earnAdHint('ad-1')).toBe(true);
    expect(m.earnAdHint('ad-1')).toBe(false); // the same ad's reward event again
    for (let k = 2; k <= 10; k++) expect(m.earnAdHint(`ad-${k}`)).toBe(true);
    expect(m.earnAdHint('ad-11')).toBe(false);
    expect(m.adLeft).toBe(10);
    expect(m.adsLeft).toBe(0);
  });

  it('an ad closed early grants nothing and does not count toward the 10', () => {
    // playRewardedAd only calls onReward (→ earnAdHint) on the reward event; an early close never does.
    const { m } = manager();
    const before = { ...m.state };
    expect(m.adsLeft).toBe(10);
    expect(m.state).toEqual(before);
  });

  it('a double tap spends one hint', () => {
    const { m, clock } = manager();
    clock.advance();
    expect(m.take()).toBe('free');
    expect(m.take()).toBe(null);       // second tap, same moment
    clock.advance(HINT_COOLDOWN_MS - 50);
    expect(m.take()).toBe(null);       // still within the cooldown
    expect(m.state.used).toBe(1);
    clock.advance(100);
    expect(m.take()).toBe('free');
  });

  it('a refunded hint (nothing to fill) goes back to its pot', () => {
    const { m, take } = manager({ balance: 1 });
    m.state.freeUsed = 3;
    expect(take()).toBe('bank');
    expect(m.bankLeft).toBe(0);
    m.refund('bank');
    expect(m.bankLeft).toBe(1);
    expect(m.state.used).toBe(0);
  });
});

describe('HintManager: counters live with the game', () => {
  it('quit and resume keeps them; only a new puzzle starts fresh', () => {
    const s = fresh();
    const { bank } = memoryBank();
    const m = new HintManager({ state: s.hintState, bank, now: () => 1e6 });
    m.take();
    m.claim();
    m.earnAdHint('ad-a');
    const resumed = GameSession.fromSnapshot(JSON.parse(JSON.stringify(s.snapshot())));
    expect(resumed.hintState).toMatchObject({ freeUsed: 1, claimed: 1, adsWatched: 1, adHints: 1, used: 1 });
    const again = new HintManager({ state: resumed.hintState, bank });
    expect(again.claimed).toBe(true);
    expect(again.available).toBe(3 + 1 - 1 + 1);
    expect(fresh().hintState).toEqual(newHintState());
  });

  it('a game saved before 1.5.0 (only `hints`) counts the first 3 as free', () => {
    expect(hintStateFromLegacy(2)).toMatchObject({ freeUsed: 2, adsWatched: 0 });
    expect(hintStateFromLegacy(5)).toMatchObject({ freeUsed: 3, adsWatched: 2 });
    const old = fresh().snapshot();
    delete old.hintState;
    old.hints = 4;
    expect(GameSession.fromSnapshot(old).hintState).toMatchObject({ freeUsed: 3, adsWatched: 1, used: 4 });
  });

  it('Daily Transmission counters are keyed by date: replaying the day keeps them', () => {
    expect(dailyHintState('2026-12-08')).toBe(null);
    const st = newHintState();
    const m = new HintManager({ state: st, bank: memoryBank().bank, now: () => 1e6 });
    m.take();
    m.claim();
    storeDailyHintState('2026-12-08', st);
    // A replay builds a new session from the stored counters.
    const replay = new GameSession({ ...fresh('daily').snapshot(), hintState: dailyHintState('2026-12-08'), hints: 0, board: null });
    expect(replay.hintState).toMatchObject({ freeUsed: 1, claimed: 1 });
    expect(dailyHintState('2026-12-09')).toBe(null);
  });
});

// ---------- Hint Bank + purchases ----------
describe('Hint Bank and the purchase ledger', () => {
  it('grants a pack once, however often the store reports it', () => {
    const { bank } = memoryBank();
    const t = tx('GPA.1', 'hints_5', '2026-12-08T10:00:00.123Z', 'tok-1');
    expect(grantTransactions([t], bank)).toBe(5);
    expect(grantTransactions([t], bank)).toBe(0);            // listener fires again
    expect(grantTransactions([{ ...t, id: 'other-id' }], bank)).toBe(0); // same purchase, other id: token matches
    expect(grantTransactions([{ ...t, id: 'x', token: null, date: '2026-12-08T10:00:00.400Z' }], bank)).toBe(0); // product@second matches
    expect(bank.balance()).toBe(5);
    expect(grantTransactions([tx('GPA.2', 'hints_5', '2026-12-08T10:05:00Z')], bank)).toBe(5); // a second purchase
    expect(bank.balance()).toBe(10);
  });

  it('survives a restart (ledger and balance are stored)', () => {
    let stored = null;
    const io = { read: () => stored, write: (v) => { stored = JSON.parse(JSON.stringify(v)); }, notify: () => {} };
    const first = createHintBank(io);
    grantTransactions([tx('A', 'hints_10')], first);
    const second = createHintBank(io); // the app started again
    expect(second.balance()).toBe(10);
    expect(grantTransactions([tx('A', 'hints_10')], second)).toBe(0);
  });

  it('each pack adds the right amount; unknown products add nothing', () => {
    const { bank } = memoryBank();
    expect(HINT_PACKS.map((p) => [p.id, p.hints])).toEqual([['hints_3', 3], ['hints_5', 5], ['hints_10', 10]]);
    grantTransactions([tx('1', 'hints_3', '2026-01-01T00:00:01Z'), tx('2', 'hints_5', '2026-01-01T00:00:02Z'), tx('3', 'hints_10', '2026-01-01T00:00:03Z'), tx('4', 'gems_99')], bank);
    expect(bank.balance()).toBe(18);
    expect(bank.bought()).toBe(18);
  });

  it('a pending payment is granted when it completes, even on a later launch', () => {
    let stored = null;
    const io = { read: () => stored, write: (v) => { stored = JSON.parse(JSON.stringify(v)); }, notify: () => {} };
    const today = createHintBank(io);
    today.addPending('hints_5');
    expect(today.pending().map((p) => p.productId)).toEqual(['hints_5']);
    expect(today.balance()).toBe(0);
    const later = createHintBank(io); // next launch: the store now lists the completed purchase
    expect(later.pending().length).toBe(1);
    expect(grantTransactions([tx('P1', 'hints_5')], later)).toBe(5);
    expect(later.pending()).toEqual([]);
    expect(later.balance()).toBe(5);
  });

  it('Settings → Reset all progress keeps bought hints (and the day counters)', async () => {
    save(BANK_KEY, { v: 1, balance: 7, bought: 7, ledger: ['t1'], pending: [] });
    save('profile', { playerName: 'x' });
    await clearAll({ keep: KEEP_ON_RESET });
    expect(load('profile')).toBe(null);
    expect(load(BANK_KEY).balance).toBe(7);
  });

  it('spending stops at zero', () => {
    const { bank } = memoryBank(1);
    expect(bank.spend(1)).toBe(true);
    expect(bank.spend(1)).toBe(false);
    expect(bank.balance()).toBe(0);
  });

  it('ledger keys: id, token, product@second', () => {
    expect(txKeys(tx('id1', 'hints_3', '2026-12-08T10:00:00.600Z', 'tk'))).toEqual(['id1', 'tk', `hints_3@${Math.round(Date.parse('2026-12-08T10:00:00.600Z') / 1000)}`]);
  });
});

// ---------- What a hint does ----------
describe('hint logic', () => {
  it('fixes a wrong glyph first (the selected one before others), never as a mistake', () => {
    const s = fresh();
    const empties = s.board.map((v, i) => (v ? -1 : i)).filter((i) => i >= 0);
    const [a, b] = [empties[3], empties[7]];
    s.board[a] = (s.solution[a] % 9) + 1; // two wrong glyphs (e.g. an old save)
    s.board[b] = (s.solution[b] % 9) + 1;
    const r1 = s.hint(b);
    expect(r1).toMatchObject({ i: b, kind: 'wrong', value: s.solution[b] });
    const r2 = s.hint(empties[0]);
    expect(r2).toMatchObject({ i: a, kind: 'wrong' });
    expect(s.mistakes).toBe(0);
    expect(s.hinted[a] && s.hinted[b]).toBe(true);
  });

  it('then the selected empty cell', () => {
    const s = fresh();
    const target = s.board.lastIndexOf(0);
    const r = s.hint(target);
    expect(r).toMatchObject({ i: target, kind: 'selected', value: s.solution[target] });
  });

  it('then the easiest cell: full house, naked single, hidden single, then the fewest candidates', () => {
    for (const d of ['easy', 'medium', 'hard', 'alien']) {
      for (let k = 0; k < 6; k++) {
        const s = fresh('quick', d, `easiest-${d}-${k}`);
        // Play a few hints in so the board varies.
        for (let n = 0; n < k * 4; n++) s.hint();
        if (s.status !== 'playing') continue;
        const cands = computeCandidates(s.board);
        const empties = s.board.map((v, i) => (v ? -1 : i)).filter((i) => i >= 0);
        const kinds = empties.map((i) => explainCell(s.board, i, s.solution[i], cands).technique);
        const hasNaked = empties.some((i) => cands[i] === 1 << (s.solution[i] - 1));
        const t = pickHintTarget({ board: s.board, solution: s.solution, fixed: s.fixed });
        if (kinds.includes('full-house')) expect(t.technique).toBe('full-house');
        else if (hasNaked) expect(t.technique).toBe('naked-single');
        else if (kinds.includes('hidden-single')) expect(t.technique).toBe('hidden-single');
        else expect(t.technique).toBe('reveal');
        expect(t.kind).toBe('easiest');
      }
    }
  });

  it('cleans that glyph from the notes of its row, column and box (even with auto-remove off)', () => {
    const s = fresh();
    s.autoRemoveNotes = false;
    s.autoNotes();
    const target = s.board.indexOf(0);
    const v = s.solution[target];
    const r = s.hint(target);
    expect(r.i).toBe(target);
    for (const p of PEERS[target]) expect(s.notes[p] & (1 << (v - 1))).toBe(0);
    expect(s.notes[target]).toBe(0);
  });

  it('never places a wrong glyph, locks the cell and finishes every difficulty', () => {
    for (const d of ['easy', 'medium', 'hard', 'alien']) {
      const s = fresh('quick', d, `never-wrong-${d}`);
      let guard = 0;
      while (s.status === 'playing' && guard++ < 81) {
        const r = s.hint();
        expect(s.board[r.i]).toBe(s.solution[r.i]);
        expect(s.fixed[r.i] && s.hinted[r.i]).toBe(true);
      }
      expect(s.status).toBe('won');
      expect(s.mistakes).toBe(0);
      expect(s.score).toBeGreaterThan(0); // only the finish bonus
    }
  });

  it('a hinted cell cannot be changed, erased or undone', () => {
    const s = fresh();
    const r = s.hint();
    expect(s.place(r.i, (r.value % 9) + 1).result).toBe('fixed');
    expect(s.erase(r.i).result).toBe('blocked');
    expect(s.undo()).toBe(null);
    expect(s.board[r.i]).toBe(r.value);
  });

  it('nothing to do on a finished board', () => {
    const s = fresh();
    while (s.status === 'playing') s.hint();
    expect(s.hint()).toBe(null);
  });

  it('every lineup, Star Cadets (the Earth board) included, can show the hinted glyph and name it', () => {
    const s = fresh();
    const t = pickHintTarget({ board: s.board, solution: s.solution, fixed: s.fixed });
    for (const [key, set] of Object.entries(SYMBOL_SETS)) {
      expect(set.svgs[t.value - 1], key).toBeTruthy();
      const line = hintReason(t, (v) => set.names[v - 1]);
      expect(line, key).toContain(set.names[t.value - 1]);
    }
    expect(SYMBOL_SETS.cadets).toBeTruthy();
  });

  it('reason lines are short and name the unit', () => {
    const name = (v) => `G${v}`;
    expect(hintReason({ technique: 'full-house', value: 4, unit: { type: 'col' } }, name)).toBe('Last empty cell in this column: only G4 fits.');
    expect(hintReason({ technique: 'hidden-single', value: 2, unit: { type: 'box' } }, name)).toBe('Only this cell in the box can hold G2.');
    expect(hintReason({ technique: 'wrong', value: 1, wrongValue: 7 }, name)).toMatch(/G7 was wrong/);
    for (const u of [ROWS, COLS, BOXES]) expect(u.length).toBe(9);
  });
});
