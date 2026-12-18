import { describe, it, expect, vi, afterEach } from 'vitest';

// Fresh module state per test (profile, storage and Remote Config keep in-memory state).
async function loadProfile(stored = null) {
  vi.resetModules();
  const storage = await import('../../src/core/storage.js');
  await storage.initStorage();
  if (stored) storage.save('profile', stored);
  const profile = await import('../../src/core/profile.js');
  const events = await import('../../src/core/events.js');
  const remote = await import('../../src/platform/remote.js');
  profile.initProfile();
  return { ...profile, ...events, remote, storage };
}

const win = (extra = {}) => ({ mode: 'quick', difficulty: 'easy', won: true, ms: 200_000, mistakes: 0, hints: 0, revived: false, notes: 0, ...extra });
const at = (iso) => vi.setSystemTime(new Date(`${iso}T12:00:00`));

afterEach(() => vi.useRealTimers());

describe('alien holidays in the profile', () => {
  it('3 wins during an event, in any mode and difficulty, keep its crew for good (once, with an event)', async () => {
    vi.useFakeTimers({ toFake: ['Date'] });
    at('2026-12-20');
    const P = await loadProfile();
    const heard = [];
    P.on('holiday-kept', (k) => heard.push(k));
    expect(P.holidayProgress('frostlight')).toEqual({ wins: 0, kept: false });
    const r1 = P.recordResult(win({ mode: 'daily', date: '2026-12-20', difficulty: 'hard' }));
    expect(r1.holiday).toEqual({ key: 'frostlight', wins: 1, kept: false, justKept: false });
    // Losses count for nothing.
    expect(P.recordResult(win({ won: false })).holiday).toBe(null);
    P.recordResult(win({ mode: 'zen', zen: true, difficulty: 'alien' }));
    expect(P.holidayProgress('frostlight')).toEqual({ wins: 2, kept: false });
    const r3 = P.recordResult(win({ mode: 'duel', difficulty: 'medium' }));
    expect(r3.holiday).toEqual({ key: 'frostlight', wins: 3, kept: true, justKept: true });
    expect(heard).toEqual(['frostlight']);
    expect(r3.achievements.map((a) => a.id)).toContain('holiday-spirit');
    // A 4th win keeps counting but keeps nothing twice.
    expect(P.recordResult(win()).holiday).toMatchObject({ wins: 4, justKept: false, kept: true });
    expect(heard).toEqual(['frostlight']);
    expect(P.keptHolidays()).toEqual(['frostlight']);
    // Saved with the profile.
    expect(P.storage.load('profile').holidays).toMatchObject({ kept: ['frostlight'], wins: { 'frostlight-2026': 4 } });
  });

  it('wins outside an event count for nothing; each year\'s event counts on its own', async () => {
    vi.useFakeTimers({ toFake: ['Date'] });
    at('2026-12-10');
    const P = await loadProfile();
    expect(P.recordResult(win()).holiday).toBe(null);
    at('2026-12-31');
    P.recordResult(win());
    at('2027-01-02');
    P.recordResult(win());
    expect(P.holidayProgress('newyear')).toEqual({ wins: 2, kept: false });
    expect(P.getProfile().holidays.wins).toEqual({ 'newyear-2026': 2 });
    // Next year's New Year starts again from 0.
    at('2027-12-31');
    expect(P.holidayProgress('newyear')).toEqual({ wins: 0, kept: false });
    expect(P.recordResult(win()).holiday).toMatchObject({ key: 'newyear', wins: 1 });
    // Dec 30 -> Dec 31: Frostlight's last day, then New Year's first.
    at('2027-12-30');
    expect(P.recordResult(win()).holiday.key).toBe('frostlight');
  });

  it('the switch off: no event, no count; crews already kept stay kept and usable', async () => {
    vi.useFakeTimers({ toFake: ['Date'] });
    at('2026-12-20');
    const P = await loadProfile({ holidays: { v: 1, kept: ['haunted'], wins: { 'haunted-2026': 3 } }, settings: { symbolSet: 'haunted' } });
    P.remote.overrideRemote({ holidays_enabled: false });
    expect(P.recordResult(win()).holiday).toBe(null);
    expect(P.holidayProgress('frostlight')).toEqual({ wins: 0, kept: false });
    expect(P.keptHolidays()).toEqual(['haunted']);
    expect(P.settings().symbolSet).toBe('haunted');
    const G = await import('../../src/ui/glyphs.js');
    P.setSetting('difficultyAliens', false);
    expect(G.setKeyFor({ mode: 'quick', difficulty: 'easy' })).toBe('haunted');
    // An event game saved earlier falls back to the everyday lineup.
    expect(G.setKeyFor({ mode: 'quick', difficulty: 'easy', holiday: 'frostlight' })).toBe('haunted');
  });

  it('old saves get safe defaults; broken holiday data is cleaned up', async () => {
    const old = await loadProfile({ settings: { symbolSet: 'planets' }, stats: { byDiff: { easy: { won: 2, played: 3 } } } });
    expect(old.getProfile().holidays).toEqual({ v: 1, kept: [], wins: {} });
    expect(old.keptHolidays()).toEqual([]);
    expect(old.settings().symbolSet).toBe('planets'); // untouched
    const broken = await loadProfile({ holidays: { kept: ['hearts', 'hearts', 'easter', 5], wins: { 'hearts-2027': 2.7, 'easter-2026': 3, 'hearts-x': 1, 'frostlight-2026': -1, 'newyear-2026': 'lots' } } });
    expect(broken.getProfile().holidays).toEqual({ v: 1, kept: ['hearts'], wins: { 'hearts-2027': 2 } });
    const junk = await loadProfile({ holidays: 'yes' });
    expect(junk.getProfile().holidays).toEqual({ v: 1, kept: [], wins: {} });
  });

  it('a kept crew can be your lineup; one not kept cannot', async () => {
    const kept = await loadProfile({ holidays: { kept: ['frostlight'] }, settings: { symbolSet: 'frostlight' } });
    expect(kept.settings().symbolSet).toBe('frostlight');
    expect(kept.isHolidayKept('frostlight')).toBe(true);
    const notKept = await loadProfile({ holidays: { kept: [] }, settings: { symbolSet: 'frostlight' } });
    expect(notKept.settings().symbolSet).toBe('encounters');
  });

  it('an event game plays in the holiday crew in every mode; other games are unchanged', async () => {
    const P = await loadProfile();
    const G = await import('../../src/ui/glyphs.js');
    for (const mode of ['quick', 'daily', 'zen', 'campaign']) expect(G.setKeyFor({ mode, difficulty: 'hard', holiday: 'hearts' })).toBe('hearts');
    expect(G.setKeyFor({ mode: 'quick', difficulty: 'hard' })).toBe('hostile');
    expect(G.setKeyFor({ mode: 'quick', difficulty: 'hard', holiday: 'easter' })).toBe('hostile');
    expect(P.settings().symbolSet).toBe('encounters');
  });

  it('the saved game keeps the holiday, so a resumed game keeps its look', async () => {
    await loadProfile();
    const { GameSession } = await import('../../src/game/session.js');
    const puzzle = new Array(81).fill(0);
    const solution = new Array(81).fill(1);
    const s = new GameSession({ mode: 'quick', difficulty: 'easy', puzzle, solution, holiday: 'newyear' });
    const snap = JSON.parse(JSON.stringify(s.snapshot()));
    expect(snap.holiday).toBe('newyear');
    expect(GameSession.fromSnapshot(snap).holiday).toBe('newyear');
    // Saves without it (every save before holidays) load as before.
    const plain = new GameSession({ mode: 'quick', difficulty: 'easy', puzzle, solution });
    expect(plain.holiday).toBe(null);
    expect('holiday' in plain.snapshot()).toBe(false);
  });
});
