/* ============================================================
   Alien holidays: four limited-time events a year, each with its
   own alien lineup (glyphs/<key>.js), board look (HOLIDAY_THEMES in
   data/themes.js, styles/themes.css), sky (scene/deepfield/palettes.js
   HOLIDAY_PALETTES) and backdrop plate (public/space/holiday-<key>).

   Windows are local calendar dates, inclusive, like the Daily
   Transmission. One may cross the new year (Comet New Year).
   During an event:
   - the menu shows a banner (name, days left, event progress) with
     "Play the event" (Quick Play at the last Quick Play difficulty,
     in the holiday lineup; params.holiday, kept in the saved game);
   - the Daily Transmission plays in the holiday lineup and look
     (same puzzle as always; only the look changes);
   - 3 wins in any mode keep that holiday's crew for good
     (core/profile.js, profile.holidays); a kept crew can be picked
     as "your lineup" in Settings (settings.symbolSet).

   Switch: Remote Config `holidays_enabled` (default true). Off hides
   the banner, the holiday Daily look, the holiday sky and the event
   win count; crews already kept stay kept and usable.

   Test hooks: `?holiday=<key>` with `#e2e` (or a dev build) forces an
   event on whatever the date; every function takes a date for tests
   (the browser tests fix the clock with page.clock.setFixedTime).

   To add a holiday: an entry here (key, name, short, window, crew, feel;
   no overlapping dates), a glyph module in glyphs/ registered in
   glyphs/index.js HOLIDAY_LINEUPS (same key), a HOLIDAY_THEMES entry and
   CSS, a HOLIDAY_PALETTES entry, and its plate
   (tools/plates/render-plates.mjs holiday-<key>).
   ============================================================ */

import { remote } from '../platform/remote.js';

/** Wins during an event (any mode, any difficulty) that keep its crew. */
export const HOLIDAY_WINS = 3;

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/** start / end: [month (1-12), day], inclusive. In calendar order from the autumn. */
export const HOLIDAYS = {
  haunted: {
    key: 'haunted',
    name: 'Haunted Nebula',
    short: 'Haunted Nebula', // where space is tight (the play screen's eyebrow)
    start: [10, 24],
    end: [11, 1],
    crew: 'Spooklings',
    feel: 'Ghost aliens, pumpkin moons and witchy comets',
  },
  frostlight: {
    key: 'frostlight',
    name: 'Frostlight Festival',
    short: 'Frostlight',
    start: [12, 15],
    end: [12, 30],
    crew: 'Frostlings',
    feel: 'Ice-crystal aliens, lantern light and falling star-snow',
  },
  newyear: {
    key: 'newyear',
    name: 'Comet New Year',
    short: 'Comet New Year',
    start: [12, 31],
    end: [1, 3],
    crew: 'Countdown Crew',
    feel: 'Firework comets, confetti and a ticking clock-creature',
  },
  hearts: {
    key: 'hearts',
    name: 'Pulsar Hearts',
    short: 'Pulsar Hearts',
    start: [2, 9],
    end: [2, 15],
    crew: 'Sweetheart Pulsars',
    feel: 'Heart pulsars, love letters and cupid probes',
  },
};
export const HOLIDAY_KEYS = Object.keys(HOLIDAYS);
export const isHoliday = (key) => Object.prototype.hasOwnProperty.call(HOLIDAYS, key);
/** Each holiday's lineup has the holiday's key (glyphs/index.js HOLIDAY_LINEUPS, THEMES). */
export const holidayLineup = (key) => (isHoliday(key) ? key : null);

const pad = (n) => String(n).padStart(2, '0');
/** A Date, 'YYYY-MM-DD' or nothing (now) -> [year, month 1-12, day] on the local calendar. */
function ymd(date) {
  if (typeof date === 'string') {
    const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(date);
    if (m) return [Number(m[1]), Number(m[2]), Number(m[3])];
  }
  const d = date instanceof Date && !Number.isNaN(date.getTime()) ? date : new Date();
  return [d.getFullYear(), d.getMonth() + 1, d.getDate()];
}
const keyOf = (y, m, d) => `${y}-${pad(m)}-${pad(d)}`;
const md = ([m, d]) => m * 100 + d;
/** Whole days from a to b (both [y, m, d]); local noon, so DST never shifts a day. */
const daysBetween = (a, b) => Math.round((new Date(b[0], b[1] - 1, b[2], 12) - new Date(a[0], a[1] - 1, a[2], 12)) / 86_400_000);

/**
 * The occurrence of a holiday that contains a date: { start, end, year } ('YYYY-MM-DD',
 * year = the year it starts in), or null when the date is outside it.
 */
export function holidayWindow(key, date) {
  const h = HOLIDAYS[key];
  if (!h) return null;
  const [y, m, d] = ymd(date);
  const now = m * 100 + d;
  const wraps = md(h.start) > md(h.end);
  let year = null;
  if (!wraps) { if (now >= md(h.start) && now <= md(h.end)) year = y; }
  else if (now >= md(h.start)) year = y;
  else if (now <= md(h.end)) year = y - 1;
  if (year == null) return null;
  return { start: keyOf(year, ...h.start), end: keyOf(year + (wraps ? 1 : 0), ...h.end), year };
}

/** The holiday whose window holds a date (calendar only; no switch, no test override). */
export function holidayOn(date) {
  return HOLIDAY_KEYS.map((k) => HOLIDAYS[k]).find((h) => holidayWindow(h.key, date)) || null;
}

/** Remote Config `holidays_enabled` (default true). */
export const holidaysEnabled = () => remote('holidays_enabled') !== false;

/**
 * `?holiday=<key>` forces an event on, for tests and previews: only with `#e2e` in the
 * address or in a dev build. null when there is none.
 */
export function holidayOverride(loc = typeof location !== 'undefined' ? location : null) {
  if (!loc) return null;
  const dev = typeof import.meta !== 'undefined' && import.meta.env?.DEV && import.meta.env?.MODE !== 'test';
  if (!String(loc.hash || '').includes('e2e') && !dev) return null;
  const key = new URLSearchParams(loc.search || '').get('holiday');
  return isHoliday(key) ? key : null;
}

/**
 * The event that is on for the player now (or on `date`): the forced one (test hook), else
 * the one whose window holds the local date. null when none, or when the switch is off.
 */
export function activeHoliday(date = new Date(), { enabled = holidaysEnabled(), override = holidayOverride() } = {}) {
  if (!enabled) return null;
  if (override && HOLIDAYS[override]) return HOLIDAYS[override];
  return holidayOn(date);
}

/**
 * Days the event has left, today included (1 = the last day). A forced event outside its
 * window counts as just started.
 */
export function holidayDaysLeft(holiday, date = new Date()) {
  const h = typeof holiday === 'string' ? HOLIDAYS[holiday] : holiday;
  if (!h) return 0;
  const w = holidayWindow(h.key, date);
  if (!w) return daysBetween([2001, ...h.start], [md(h.start) > md(h.end) ? 2002 : 2001, ...h.end]) + 1;
  return daysBetween(ymd(date), ymd(w.end)) + 1;
}

/** "6 days left" / "Last day". */
export function daysLeftText(n) {
  return n <= 1 ? 'Last day' : `${n} days left`;
}

/**
 * Which year's event a date belongs to, for the win count: '<key>-<year it started>'.
 * A forced event outside its window counts toward the date's own year.
 */
export function eventId(key, date = new Date()) {
  const w = holidayWindow(key, date);
  return `${key}-${w ? w.year : ymd(date)[0]}`;
}

/** "Dec 15 – 30", "Dec 31 – Jan 3". */
export function holidayDates(key) {
  const h = HOLIDAYS[key];
  if (!h) return '';
  const [sm, sd] = h.start, [em, ed] = h.end;
  return sm === em ? `${MONTHS[sm - 1]} ${sd} – ${ed}` : `${MONTHS[sm - 1]} ${sd} – ${MONTHS[em - 1]} ${ed}`;
}

/** "Collect during Frostlight Festival, Dec 15 – 30" for a crew not kept yet. */
export const collectText = (key) => `Collect during ${HOLIDAYS[key].name}, ${holidayDates(key)}`;

/** "1/3 to keep the crew", or "Crew kept" once it is. */
export function progressText(wins, kept) {
  if (kept) return 'Crew kept';
  return `${Math.min(HOLIDAY_WINS, Math.max(0, wins | 0))}/${HOLIDAY_WINS} to keep the crew`;
}
