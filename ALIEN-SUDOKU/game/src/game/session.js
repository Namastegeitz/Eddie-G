/* ============================================================
   GameSession — one puzzle being played. Pure logic, no DOM,
   so it can be unit-tested and saved/restored as JSON.

   Values are 1..9 (glyph index + 1), 0 = empty. Cells are
   indexed 0..80 (row * 9 + col). Notes are 9-bit masks.

   Rules carried over from the original game:
   - A wrong glyph is rejected (never kept) and costs a life.
   - 3 lives; at 0 the game is lost (unless Zen mode).
   - Erasing never costs anything.
   Power-ups (game/powerups.js) act here: Probe Scan / Quantum Sweep
   write notes, Glyph Radar marks cells until the next move, Force
   Shield stops one wrong glyph, Chrono Freeze stops the clock (Stasis
   Field holds the Duel rival) and Warp Combo doubles the score.
   ============================================================ */

import { PEERS, ROWS, COLS, BOXES, computeCandidates } from '../engine/sudoku.js';
import { pickHintTarget } from './hints.js';
import { normalizeHintState, hintStateFromLegacy } from './hint-manager.js';
import { normalizePowerState, scanCandidates, MAX_PER_PUZZLE, FREEZE_MS, STASIS_MS, WARP_MS, ZEN_HIDDEN } from './powerups.js';

/** Classic rule: 3 tries. Players can choose up to 25 (Settings → Tries per puzzle). */
export const MAX_MISTAKES = 3;
export const TRIES_CHOICES = [3, 5, 10, 25];
export const DEFAULT_TRIES = 25;
/** Tries the visitors give back with their gift (second chance). */
export const reviveTriesFor = (maxTries) => Math.max(1, Math.round(maxTries / 5));
const UNDO_LIMIT = 200;

// Scoring: every correct glyph scores once per cell; quick consecutive correct
// moves build a combo; finished rows/columns/boxes and the win add bonuses.
export const DIFF_MULT = { easy: 1, medium: 1.5, hard: 2, alien: 3, ultra: 3.75, quantum: 7.5 };
export const COMBO_WINDOW_MS = 8000;
export const MAX_COMBO_STEP = 10;
const BASE_POINTS = 10;
const UNIT_POINTS = 50;
const WIN_POINTS = 200;
const PERFECT_POINTS = 300;
const PAR_SECONDS = { easy: 300, medium: 600, hard: 900, alien: 1500, ultra: 1875, quantum: 3750 };

const rowOf = (i) => Math.floor(i / 9);
const colOf = (i) => i % 9;
const boxOf = (i) => Math.floor(rowOf(i) / 3) * 3 + Math.floor(colOf(i) / 3);
const bit = (v) => 1 << (v - 1);
const countBits = (m) => { let n = 0; for (; m; m &= m - 1) n++; return n; };

export class GameSession {
  /**
   * @param {object} o
   * @param {number[]} o.puzzle    81 values, 0 = empty
   * @param {number[]} o.solution  81 values
   * @param {string}   o.mode      'quick' | 'campaign' | 'daily' | 'zen' | 'duel'
   * @param {object}  [o.duel]     Alien Duel only: { rival (resolved config), seed, clock, outcome }
   *                               outcome: null while racing, then 'player' or 'rival' (who finished first)
   * @param {string}   o.difficulty
   */
  constructor(o) {
    this.puzzleId = o.puzzleId || null;
    this.mode = o.mode || 'quick';
    this.difficulty = o.difficulty || 'medium';
    this.sector = o.sector ?? null;
    this.level = o.level ?? null;
    this.date = o.date ?? null;
    this.zen = this.mode === 'zen';
    this.maxMistakes = Math.min(25, Math.max(1, o.maxMistakes || MAX_MISTAKES));
    this.symbolSet = o.symbolSet || null;
    // An alien holiday's game (data/holidays.js): its Daily or "Play the event". Kept in the save,
    // so a resumed game keeps the holiday look.
    this.holiday = typeof o.holiday === 'string' && o.holiday ? o.holiday : null;
    this.bg = o.bg || null;
    this.duel = this.mode === 'duel' && o.duel ? { clock: 0, outcome: null, ...o.duel } : null;

    this.puzzle = o.puzzle.slice();
    this.solution = o.solution.slice();
    this.board = o.board ? o.board.slice() : o.puzzle.slice();
    this.fixed = o.fixed ? o.fixed.slice() : o.puzzle.map((v) => v !== 0);
    this.hinted = o.hinted ? o.hinted.slice() : new Array(81).fill(false);
    this.notes = o.notes ? o.notes.slice() : new Array(81).fill(0);

    this.mistakes = o.mistakes || 0;
    this.hints = o.hints || 0;            // hints used in this game (saved with the result as hintsUsed)
    // Per-game hint counters (game/hint-manager.js). Saves from before 1.5.0 only kept `hints`.
    this.hintState = o.hintState ? normalizeHintState(o.hintState) : hintStateFromLegacy(this.hints);
    this.notesPlaced = o.notesPlaced || 0;
    this.revived = !!o.revived;
    this.elapsedMs = o.elapsedMs || 0;
    this.status = o.status || 'playing'; // 'playing' | 'won' | 'lost'
    this.autoRemoveNotes = o.autoRemoveNotes ?? true;
    this.undoStack = [];
    this.completedUnits = new Set(o.completedUnits || []);
    if (!o.completedUnits) this._recomputeCompletedUnits();

    this.score = o.score || 0;
    this.combo = o.combo || 0;
    this.bestCombo = o.bestCombo || 0;
    this.lastCorrectAt = o.lastCorrectAt ?? null;
    this.scoredCells = new Set(o.scoredCells || []);
    this.scoredUnits = new Set(o.scoredUnits || [...this.completedUnits]);
    this.winBonus = o.winBonus || 0;
    // Power-ups used on this puzzle and the ones still running (game/powerups.js).
    this.pu = normalizePowerState(o.pu);
    this._radarCells = null;
  }

  get diffMult() { return DIFF_MULT[this.difficulty] || 1; }
  get comboMult() { return 1 + (Math.min(this.combo, MAX_COMBO_STEP) - 1) * 0.1; }

  static fromSnapshot(s) { return new GameSession(s); }

  snapshot() {
    return {
      v: 1,
      puzzleId: this.puzzleId, mode: this.mode, difficulty: this.difficulty,
      sector: this.sector, level: this.level, date: this.date,
      symbolSet: this.symbolSet, bg: this.bg,
      ...(this.holiday ? { holiday: this.holiday } : {}),
      duel: this.duel ? { ...this.duel } : null,
      puzzle: this.puzzle, solution: this.solution, board: this.board,
      fixed: this.fixed, hinted: this.hinted, notes: this.notes,
      mistakes: this.mistakes, hints: this.hints, hintState: { ...this.hintState, adTokens: [...this.hintState.adTokens] },
      notesPlaced: this.notesPlaced, revived: this.revived, elapsedMs: Math.round(this.elapsedMs), status: this.status, maxMistakes: this.maxMistakes,
      completedUnits: [...this.completedUnits],
      score: this.score, combo: this.combo, bestCombo: this.bestCombo, lastCorrectAt: this.lastCorrectAt,
      scoredCells: [...this.scoredCells], scoredUnits: [...this.scoredUnits], winBonus: this.winBonus,
      pu: normalizePowerState(this.pu),
    };
  }

  // ---------------- Queries ----------------
  get playing() { return this.status === 'playing'; }
  get livesLeft() { return this.zen ? Infinity : Math.max(0, this.maxMistakes - this.mistakes); }
  get filledCount() { return this.board.reduce((n, v) => n + (v ? 1 : 0), 0); }
  get hasProgress() { return this.board.some((v, i) => v && !this.puzzle[i]) || this.notes.some((m) => m) || this.mistakes > 0; }

  isEditable(i) { return !this.fixed[i]; }

  /** How many of glyph v are still missing from the board. */
  remaining(v) {
    let n = 0;
    for (let i = 0; i < 81; i++) if (this.board[i] === v) n++;
    return 9 - n;
  }

  // ---------------- Moves ----------------
  /**
   * Try to place v (1..9) in cell i.
   * Returns { result: 'placed'|'rejected'|'fixed'|'same'|'over', units: [unitKey], won, lost }
   */
  place(i, v) {
    if (!this.playing) return { result: 'over' };
    if (this.fixed[i]) return { result: 'fixed' };
    if (this.board[i] === v) return { result: 'same' };
    this._moved();

    if (v !== this.solution[i]) {
      // Force Shield: the wrong glyph bounces off. No try, no star, the combo keeps going.
      if (this.pu.shield) {
        this.pu.shield = false;
        this.pu.blocked++;
        return { result: 'shielded', wrongValue: v };
      }
      this.mistakes++;
      this.combo = 0;
      this.lastCorrectAt = null;
      const lost = !this.zen && this.mistakes >= this.maxMistakes;
      if (lost) this.status = 'lost';
      return { result: 'rejected', lost, wrongValue: v };
    }

    const entry = { i, prevValue: this.board[i], prevNotes: this.notes[i], peerNotes: [] };
    this.board[i] = v;
    this.notes[i] = 0;
    if (this.autoRemoveNotes) {
      for (const p of PEERS[i]) {
        if (this.notes[p] & bit(v)) {
          entry.peerNotes.push([p, this.notes[p]]);
          this.notes[p] &= ~bit(v);
        }
      }
    }
    this._pushUndo(entry);
    const units = this._newlyCompletedUnits(i);
    const points = this._scorePlacement(i, units);
    const won = this._checkWin();
    return { result: 'placed', units, won, points, combo: this.combo };
  }

  /** Points for a correct placement (once per cell) plus any newly finished units. */
  _scorePlacement(i, units) {
    let points = 0;
    const warp = this.pu.warpMs > 0; // Warp Combo: double points, and the combo window never runs out
    if (!this.scoredCells.has(i)) {
      this.scoredCells.add(i);
      const quick = this.lastCorrectAt != null && (warp || this.elapsedMs - this.lastCorrectAt <= COMBO_WINDOW_MS);
      this.combo = quick ? this.combo + 1 : 1;
      this.bestCombo = Math.max(this.bestCombo, this.combo);
      this.lastCorrectAt = this.elapsedMs;
      points += Math.round(BASE_POINTS * this.diffMult * this.comboMult);
    }
    for (const u of units) {
      if (this.scoredUnits.has(u)) continue;
      this.scoredUnits.add(u);
      points += Math.round(UNIT_POINTS * this.diffMult);
    }
    if (warp) points *= 2;
    this.score += points;
    return points;
  }

  /** Toggle pencil mark v in empty cell i. */
  toggleNote(i, v) {
    if (!this.playing || this.fixed[i] || this.board[i]) return { result: 'blocked' };
    this._moved();
    this._pushUndo({ i, prevValue: 0, prevNotes: this.notes[i], peerNotes: [] });
    const had = this.notes[i] & bit(v);
    this.notes[i] ^= bit(v);
    if (!had) this.notesPlaced++;
    return { result: had ? 'removed' : 'added' };
  }

  /** Clear value and notes of cell i. */
  erase(i) {
    if (!this.playing || this.fixed[i]) return { result: 'blocked' };
    if (!this.board[i] && !this.notes[i]) return { result: 'empty' };
    this._moved();
    this._pushUndo({ i, prevValue: this.board[i], prevNotes: this.notes[i], peerNotes: [] });
    this.board[i] = 0;
    this.notes[i] = 0;
    this._recomputeCompletedUnits();
    return { result: 'erased' };
  }

  /** Fill every empty cell's notes with its legal candidates. */
  autoNotes() {
    if (!this.playing) return { result: 'over' };
    const cands = computeCandidates(this.board);
    this._moved();
    this._pushUndo({ allNotes: this.notes.slice() });
    for (let i = 0; i < 81; i++) this.notes[i] = this.board[i] ? 0 : cands[i];
    return { result: 'filled' };
  }

  clearAllNotes() {
    if (!this.playing || !this.notes.some((m) => m)) return { result: 'empty' };
    this._moved();
    this._pushUndo({ allNotes: this.notes.slice() });
    this.notes.fill(0);
    return { result: 'cleared' };
  }

  undo() {
    if (!this.playing) return null;
    const e = this.undoStack.pop();
    if (!e) return null;
    this._moved();
    if (e.allNotes) {
      // Also takes back a Probe Scan or Quantum Sweep's notes (the power-up stays used).
      this.notes = e.allNotes;
      return { i: null, power: e.power || null };
    }
    this.board[e.i] = e.prevValue;
    this.notes[e.i] = e.prevNotes;
    for (const [p, mask] of e.peerNotes) this.notes[p] = mask;
    this._recomputeCompletedUnits();
    return { i: e.i };
  }

  get canUndo() { return this.playing && this.undoStack.length > 0; }

  /**
   * Hint: put the right glyph in one cell (game/hints.js picks it: a wrong glyph first, then the
   * selected empty cell, then the easiest one). The cell locks, gets the hint marker, scores
   * nothing and is never a mistake; its glyph leaves the notes of its row, column and box.
   * Returns { i, value, kind, technique, unit, wrongValue?, units, won, points } or null.
   */
  hint(selected = null) {
    if (!this.playing) return null;
    const t = pickHintTarget({ board: this.board, solution: this.solution, fixed: this.fixed, selected });
    if (!t) return null;
    this._moved();
    const { i, value } = t;
    this.board[i] = value;
    this.notes[i] = 0;
    this.fixed[i] = true;
    this.hinted[i] = true;
    this.hints++;
    for (const p of PEERS[i]) this.notes[p] &= ~bit(value);
    // Undo history can't step back over a locked hint cell.
    this.undoStack = this.undoStack.filter((e) => e.i !== i);
    this.scoredCells.add(i);           // a hinted cell never scores
    this.combo = 0;
    this.lastCorrectAt = null;
    const units = this._newlyCompletedUnits(i);
    for (const u of units) this.scoredUnits.add(u);
    const won = this._checkWin();
    return { ...t, units, won, points: 0 };
  }

  /** Second chance after losing: the visitors' gift of a few tries (a fifth of the limit, at least 1). */
  revive() {
    if (this.status !== 'lost') return false;
    this.mistakes = this.maxMistakes - reviveTriesFor(this.maxMistakes);
    this.status = 'playing';
    this.revived = true;
    return true;
  }

  /** Back to the starting clues (keeps time, mistakes and hints). */
  restart() {
    this.board = this.puzzle.slice();
    this.notes.fill(0);
    for (let i = 0; i < 81; i++) if (this.hinted[i]) this.board[i] = this.solution[i];
    this.undoStack = [];
    this._moved();
    this._recomputeCompletedUnits();
  }

  /** The game clock moves on by ms of play (Chrono Freeze holds it; Warp Combo runs down). */
  tick(ms) {
    if (!this.playing || !(ms > 0)) return;
    const pu = this.pu;
    let run = ms;
    if (pu.freezeMs > 0) {
      const held = Math.min(run, pu.freezeMs);
      pu.freezeMs -= held;
      run -= held;
    }
    if (pu.warpMs > 0) pu.warpMs = Math.max(0, pu.warpMs - ms);
    this.elapsedMs += run;
  }

  /** Alien Duel: how much of dt the rival gets to play (none while the Stasis Field holds it). */
  rivalDt(dt) {
    if (!(dt > 0) || this.pu.stasisMs <= 0) return Math.max(0, dt || 0);
    const held = Math.min(dt, this.pu.stasisMs);
    this.pu.stasisMs -= held;
    return dt - held;
  }

  // ---------------- Power-ups (game/powerups.js) ----------------
  /**
   * Why this power-up can't act on this puzzle right now, or null. Inventory and the
   * Remote Config switch are PowerupManager's business. `target` (optional): box or glyph.
   */
  powerupBlocker(id, target = null) {
    if (!this.playing) return 'over';
    if (this.zen && ZEN_HIDDEN.includes(id)) return 'hidden';
    if (this.duel && id === 'freeze' && this.duel.outcome) return 'race-over';
    if (this.powerupRunning(id)) return 'active';
    if (this.pu.used.length >= MAX_PER_PUZZLE) return 'limit';
    const empty = this.board.some((v) => !v);
    switch (id) {
      case 'probe':
        if (!empty) return 'full';
        if (target != null && !(BOXES[target] || []).some((c) => !this.board[c])) return 'full';
        return null;
      case 'radar':
        if (!empty) return 'full';
        if (target != null && (!(target >= 1 && target <= 9) || this.remaining(target) === 0)) return 'done';
        return null;
      case 'shield': case 'freeze': case 'warp': return null;
      case 'sweep': return empty ? null : 'full';
      default: return 'hidden';
    }
  }

  /** True while this power-up's effect is on: the shield armed, a freeze, stasis or warp counting down. */
  powerupRunning(id) {
    switch (id) {
      case 'shield': return this.pu.shield;
      case 'freeze': return (this.duel ? this.pu.stasisMs : this.pu.freezeMs) > 0;
      case 'warp': return this.pu.warpMs > 0;
      default: return false;
    }
  }

  /**
   * Apply a power-up. `target`: the box (0..8) for 'probe', the glyph (1..9) for 'radar'.
   * Returns { ok: true, id, ... } or { ok: false, why }. Never costs a try or a star.
   */
  usePowerup(id, target = null) {
    if ((id === 'probe' || id === 'radar') && target == null) return { ok: false, why: 'target' };
    if (id === 'probe' && !(Number.isInteger(target) && target >= 0 && target <= 8)) return { ok: false, why: 'target' };
    if (id === 'radar' && !(Number.isInteger(target) && target >= 1 && target <= 9)) return { ok: false, why: 'target' };
    const why = this.powerupBlocker(id, target);
    if (why) return { ok: false, why };
    let out = {};
    switch (id) {
      case 'probe': out = { box: target, ...this._scanNotes(BOXES[target], id) }; break;
      case 'sweep': out = this._scanNotes(null, id); break;
      case 'radar':
        this._moved();
        this.pu.radar = target;
        out = { glyph: target, cells: this.radarCells() };
        break;
      case 'shield': this.pu.shield = true; break;
      case 'freeze':
        if (this.duel) { this.pu.stasisMs = STASIS_MS; out = { stasis: true, ms: STASIS_MS }; } else { this.pu.freezeMs = FREEZE_MS; out = { ms: FREEZE_MS }; }
        break;
      case 'warp': this.pu.warpMs = WARP_MS; out = { ms: WARP_MS }; break;
      default: return { ok: false, why: 'hidden' };
    }
    this.pu.used.push(id);
    return { ok: true, id, ...out };
  }

  /** Glyph Radar: the empty cells where its glyph can still go (cleared by the next move). */
  radarCells() {
    const v = this.pu.radar;
    if (!v || !this.playing) return [];
    if (!this._radarCells) {
      const cand = scanCandidates(this.board);
      this._radarCells = [];
      for (let i = 0; i < 81; i++) if (!this.board[i] && cand[i] & bit(v)) this._radarCells.push(i);
    }
    return this._radarCells;
  }

  /** Probe Scan (one box) and Quantum Sweep (the whole board): notes become the true candidates. */
  _scanNotes(cells, power) {
    this._moved();
    const cand = scanCandidates(this.board);
    const prev = this.notes.slice();
    const targets = (cells || ROWS.flat()).filter((i) => !this.board[i]);
    let added = 0;
    let removed = 0;
    const changed = [];
    for (const i of targets) {
      const was = this.notes[i];
      if (was === cand[i]) continue;
      added += countBits(cand[i] & ~was);
      removed += countBits(was & ~cand[i]);
      this.notes[i] = cand[i];
      changed.push(i);
    }
    if (changed.length) this._pushUndo({ allNotes: prev, power });
    return { cells: targets, changed, added, removed };
  }

  /** Remote Config switched power-ups off: nothing keeps running (what was used stays used). */
  stopPowerups() {
    this.pu = normalizePowerState({ used: this.pu.used, blocked: this.pu.blocked });
    this._radarCells = null;
  }

  /** A move ends Glyph Radar. */
  _moved() {
    this.pu.radar = 0;
    this._radarCells = null;
  }

  // ---------------- Internals ----------------
  _pushUndo(e) {
    this.undoStack.push(e);
    if (this.undoStack.length > UNDO_LIMIT) this.undoStack.shift();
  }

  _unitCells(key) {
    const [type, n] = key.split(':');
    return (type === 'row' ? ROWS : type === 'col' ? COLS : BOXES)[Number(n)];
  }

  _unitDone(cells) { return cells.every((c) => this.board[c] === this.solution[c]); }

  _newlyCompletedUnits(i) {
    const fresh = [];
    for (const key of [`row:${rowOf(i)}`, `col:${colOf(i)}`, `box:${boxOf(i)}`]) {
      if (this.completedUnits.has(key)) continue;
      if (this._unitDone(this._unitCells(key))) { this.completedUnits.add(key); fresh.push(key); }
    }
    return fresh;
  }

  _recomputeCompletedUnits() {
    this.completedUnits = new Set();
    for (let n = 0; n < 9; n++) {
      if (this._unitDone(ROWS[n])) this.completedUnits.add(`row:${n}`);
      if (this._unitDone(COLS[n])) this.completedUnits.add(`col:${n}`);
      if (this._unitDone(BOXES[n])) this.completedUnits.add(`box:${n}`);
    }
  }

  _checkWin() {
    for (let i = 0; i < 81; i++) if (this.board[i] !== this.solution[i]) return false;
    this.status = 'won';
    this.winBonus = this._winBonus();
    this.score += this.winBonus;
    return true;
  }

  _winBonus() {
    const perfect = this.mistakes === 0 && this.hints === 0 ? PERFECT_POINTS : 0;
    const par = PAR_SECONDS[this.difficulty] || 600;
    const timeBonus = Math.max(0, Math.round((par - this.elapsedMs / 1000) / 2));
    return Math.round((WIN_POINTS + perfect + timeBonus) * this.diffMult);
  }

  unitCells(key) { return this._unitCells(key); }
}

