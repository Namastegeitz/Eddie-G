/* =====================================================================
   Alien Protocol: Android tester sign-up and email pipeline
   (Google Apps Script web app, owned by the game's support Gmail)

   Sign-up page  -> doPost  : new tester row + email 1 (confirm link)
   Link pages    -> doGet   : confirm (sends email 2), check-in, unsubscribe
   Daily trigger -> dailyRun: day 2, 7 and 13 emails, the reward email, clean-up

   Script Properties (Project Settings > Script Properties):
     REWARD_CODE   the NeuroForge premium code. Only here, never in the repo.
     OWNER_EMAIL   where previews, dry-run emails and the daily summary go
     DRY_RUN       true = every email goes to OWNER_EMAIL instead of the tester
     WEBAPP_URL    (optional) not needed: links point at the sign-up page
     SHEET_ID      written by setup()

   The reward gate is rewardEligible(): confirmed, checked in ("Still playing"),
   not unsubscribed, 14 full days since confirming, not sent before.
   Pure functions (no Google services) sit at the top so tests can run them in node.
   ===================================================================== */

var CONFIG_DEFAULTS = {
  SIGNUP_PAGE_URL: 'https://namastegeitz.github.io/Eddie-G/alien-sudoku/testers/',
  GROUP_URL: 'https://groups.google.com/g/alien-protocol-testers',
  OPTIN_URL: 'https://play.google.com/apps/testing/com.eddieg.aliensudoku',
  NEUROFORGE_URL: 'https://neuroforged.surge.sh',
  SENDER_NAME: 'Alien Protocol',
  DAILY_HOUR: '10',
  MAX_SIGNUPS_PER_HOUR: '40',
};

var SHEET_NAME = 'Testers';
var COLUMNS = ['email', 'firstName', 'android', 'consentAt', 'signedUpAt', 'source', 'token',
  'confirmSentAt', 'confirmedAt', 'welcomeSentAt', 'day2SentAt', 'day7SentAt', 'day13SentAt',
  'checkinAt', 'rewardSentAt', 'unsubscribedAt'];
var DAY = 86400000;
var REWARD_DAYS = 14;
var DRIPS = [{ key: 'day2', day: 2 }, { key: 'day7', day: 7 }, { key: 'day13', day: 13 }];
var RESEND_AFTER_MS = 60 * 60 * 1000;      // a second confirm email at most once an hour
var KEEP_UNCONFIRMED_DAYS = 7;
var KEEP_AFTER_TEST_DAYS = 30;              // the page promises: deleted within 30 days after the test

// ---------------------------------------------------------------------
// Pure helpers (tested in node: store-launch/testers/test/)
// ---------------------------------------------------------------------

function normalizeEmail(s) { return String(s == null ? '' : s).trim().toLowerCase(); }

function isValidEmail(s) {
  // No leading = + - so a sheet never reads an address as a formula.
  return typeof s === 'string' && s.length <= 254 && /^[^\s@<>()",;:=+\-][^\s@<>()",;:]*@[^\s@<>()",;:]+\.[a-z]{2,}$/i.test(s);
}

/** Text that is safe to put in a sheet cell (never starts like a formula). */
function sheetSafe(s) { return String(s).replace(/^[=+\-@\s]+/, ''); }

function truthy(v) { return v === true || /^(true|on|yes|1)$/i.test(String(v == null ? '' : v)); }

/** Milliseconds for a stored time: number, Date (from any realm), ISO string, or null. */
function toTime(v) {
  if (v === null || v === undefined || v === '') return null;
  if (typeof v === 'number') return isFinite(v) ? v : null;
  if (Object.prototype.toString.call(v) === '[object Date]') { var t = v.getTime(); return isNaN(t) ? null : t; }
  var p = Date.parse(String(v));
  return isNaN(p) ? null : p;
}

/** Whole days since `from` (-1 when there is no time). */
function daysSince(from, now) {
  var f = toTime(from);
  return f === null ? -1 : Math.floor((now - f) / DAY);
}

function isToken(s) { return /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(String(s || '')); }

/** Sign-up form -> { ok, data } or { ok:false, error } ({ silent:true } for the bot trap). */
function validateSignup(input) {
  input = input || {};
  if (String(input.website || '').trim() !== '') return { ok: false, silent: true, error: 'bot' };
  var email = normalizeEmail(input.email);
  if (!isValidEmail(email)) return { ok: false, error: 'Please enter a valid email address.' };
  if (!truthy(input.android)) return { ok: false, error: 'This test is for Android phones only.' };
  if (!truthy(input.consent)) return { ok: false, error: 'Please agree to get the test emails (6 at most).' };
  var firstName = sheetSafe(String(input.firstName || '').replace(/[<>{}\r\n\t]/g, '').trim()).slice(0, 40).trim();
  var source = sheetSafe(String(input.source || '').toLowerCase().replace(/[^a-z0-9_-]/g, '')).slice(0, 30);
  return { ok: true, data: { email: email, firstName: firstName, source: source } };
}

/** What a sign-up does for this address: create, reset (rejoin after unsubscribing), resend, wait, already. */
function signupDecision(t, now) {
  if (!t) return { action: 'create' };
  if (toTime(t.unsubscribedAt) !== null) return { action: 'reset' };
  if (toTime(t.confirmedAt) !== null) return { action: 'already' };
  var last = toTime(t.confirmSentAt);
  if (last !== null && now - last < RESEND_AFTER_MS) return { action: 'wait' };
  return { action: 'resend' };
}

function newTester(data, now, token) {
  var t = {};
  for (var i = 0; i < COLUMNS.length; i++) t[COLUMNS[i]] = '';
  t.email = data.email;
  t.firstName = data.firstName || '';
  t.source = data.source || '';
  t.android = true;
  t.consentAt = now;
  t.signedUpAt = now;
  t.token = token;
  return t;
}

/** THE REWARD GATE. */
function rewardEligible(t, now) {
  return !!t &&
    toTime(t.confirmedAt) !== null &&
    toTime(t.checkinAt) !== null &&
    toTime(t.unsubscribedAt) === null &&
    toTime(t.rewardSentAt) === null &&
    daysSince(t.confirmedAt, now) >= REWARD_DAYS;
}

/** The one email this tester should get now: welcome, reward, day2, day7, day13, or null. */
function pickEmail(t, now) {
  if (!t || toTime(t.unsubscribedAt) !== null) return null;
  var c = toTime(t.confirmedAt);
  if (c === null) return null;
  if (toTime(t.welcomeSentAt) === null) return 'welcome';
  if (rewardEligible(t, now)) return 'reward';
  if (toTime(t.rewardSentAt) !== null) return null;
  var d = daysSince(c, now);
  // Only the latest drip that is due; earlier ones it skips are marked done by sentUpdates.
  for (var i = DRIPS.length - 1; i >= 0; i--) {
    if (d >= DRIPS[i].day) return toTime(t[DRIPS[i].key + 'SentAt']) === null ? DRIPS[i].key : null;
  }
  return null;
}

/** Fields to store after sending `key` (a drip also closes the earlier drips it replaced). */
function sentUpdates(t, key, now) {
  var u = {};
  u[key + 'SentAt'] = now;
  var isDrip = DRIPS.some(function (d) { return d.key === key; });
  for (var i = 0; isDrip && i < DRIPS.length; i++) {
    if (DRIPS[i].key === key) break;
    if (toTime(t[DRIPS[i].key + 'SentAt']) === null) u[DRIPS[i].key + 'SentAt'] = now;
  }
  return u;
}

/** A tap on a link page: confirm, checkin or unsub. Returns { updates, send: [keys], response }. */
function linkDecision(action, t, now) {
  var c = toTime(t.confirmedAt);
  var unsub = toTime(t.unsubscribedAt) !== null;
  var out = { updates: {}, send: [], response: { ok: true } };
  if (action === 'unsub') {
    if (!unsub) out.updates.unsubscribedAt = now;
    out.response = { ok: true, status: 'unsubscribed' };
    return out;
  }
  if (unsub) {
    out.response = { ok: false, status: 'unsubscribed', error: 'You unsubscribed, so this link no longer works. Sign up again to rejoin.' };
    return out;
  }
  if (action === 'confirm') {
    if (c === null) { c = now; out.updates.confirmedAt = now; }
    if (toTime(t.welcomeSentAt) === null) out.send.push('welcome');
    out.response = { ok: true, status: 'confirmed', day14: c + REWARD_DAYS * DAY };
    return out;
  }
  if (action === 'checkin') {
    if (c === null) {
      out.response = { ok: false, status: 'unconfirmed', error: 'Please confirm your email first: tap the link in the first email we sent.' };
      return out;
    }
    if (toTime(t.checkinAt) === null) out.updates.checkinAt = now;
    var after = merge(t, out.updates);
    var rewardNow = rewardEligible(after, now) && toTime(t.welcomeSentAt) !== null;
    if (rewardNow) out.send.push('reward');
    out.response = {
      ok: true, status: 'checked-in', day14: c + REWARD_DAYS * DAY,
      rewardSent: toTime(t.rewardSentAt) !== null || rewardNow,
    };
    return out;
  }
  return { updates: {}, send: [], response: { ok: false, error: 'Unknown action.' } };
}

/** True when this row should be deleted (the privacy promise on the sign-up page). */
function retentionDue(t, now) {
  var u = toTime(t.unsubscribedAt), c = toTime(t.confirmedAt), s = toTime(t.signedUpAt), r = toTime(t.rewardSentAt);
  if (u !== null) return now - u >= KEEP_AFTER_TEST_DAYS * DAY;
  if (c === null) return s !== null && now - s >= KEEP_UNCONFIRMED_DAYS * DAY;
  var end = c + (REWARD_DAYS + KEEP_AFTER_TEST_DAYS) * DAY;
  if (r !== null) end = Math.max(end, r + KEEP_AFTER_TEST_DAYS * DAY);
  return now >= end;
}

function merge(a, b) {
  var o = {}, k;
  for (k in a) o[k] = a[k];
  for (k in b) o[k] = b[k];
  return o;
}

function linksFor(t, pageUrl) {
  var base = pageUrl + (pageUrl.indexOf('?') >= 0 ? '&' : '?');
  return {
    confirm: base + 'confirm=' + t.token,
    checkin: base + 'checkin=' + t.token,
    unsub: base + 'unsub=' + t.token,
  };
}

var TEMPLATES = {
  confirm: {
    subject: 'Confirm your spot: Alien Protocol tester',
    body: 'Hi {{FIRST_NAME}},\n\n' +
      'Thanks for signing up to test Alien Protocol on Android! Please confirm your email so we can send your invite:\n\n' +
      '{{CONFIRM_LINK}}\n\n' +
      "Didn't sign up? Ignore this email and you won't hear from us again.\n\n" +
      '{{UNSUB_LINE}}',
  },
  welcome: {
    subject: "You're in! Install Alien Protocol (2 minutes)",
    body: 'Welcome to the Alien Protocol test crew, {{FIRST_NAME}}! 👽\n\n' +
      'On your Android phone, with the same Google account as this email:\n' +
      '1. Join the tester group: {{GROUP_URL}}\n' +
      '2. Open this link and tap "Become a tester": {{OPTIN_URL}}\n' +
      '3. Tap "Download it on Google Play" and install.\n\n' +
      'Google needs testers to stay in for 14 days in a row before the game can go public, so please keep it installed and play a puzzle now and then.\n\n' +
      'Thank-you gift: stay in the test for the 14 days, tap "Still playing" when we check in, and you\'ll get full Premium in NeuroForge, my other game.\n\n' +
      'Bugs or ideas? In the game: Settings > Send feedback or report a bug.\n\n' +
      '{{UNSUB_LINE}}',
  },
  day2: {
    subject: 'Alien Protocol: did it install?',
    body: 'Quick check that the game installed.\n\n' +
      'If the Play link says "App not available":\n' +
      '- Join the group first, with the same Google account your Play Store uses: {{GROUP_URL}}\n' +
      '- Open the link again and tap "Become a tester": {{OPTIN_URL}}\n' +
      '- Wait 10 minutes and try once more.\n\n' +
      "Still stuck? Reply with a screenshot and I'll help.\n\n" +
      '{{UNSUB_LINE}}',
  },
  day7: {
    subject: 'Alien Protocol: halfway! Still playing?',
    body: 'Halfway there (day 7 of 14). Thank you!\n\n' +
      'Still playing? Tap here so I know (this is what keeps your NeuroForge gift on track):\n' +
      '{{CHECKIN_LINK}}\n\n' +
      'Worth trying this week: the Daily Transmission, Alien Duel against the computer rival, and the Campaign.\n' +
      'Please keep the game installed until day 14. Google only counts testers who stay.\n\n' +
      '{{UNSUB_LINE}}',
  },
  day13: {
    subject: 'Alien Protocol: one more day',
    body: 'One more day! Please keep the game installed: the test counts until tomorrow.\n' +
      '{{CHECKIN_REMINDER}}\n' +
      '{{UNSUB_LINE}}',
  },
  reward: {
    subject: 'Thank you! Your NeuroForge Premium code',
    body: 'You did it, {{FIRST_NAME}}! The Alien Protocol test is complete. Thank you for helping launch the game. 🛸\n\n' +
      'Your thank-you gift, full Premium in NeuroForge:\n' +
      '1. Open NeuroForge: {{NEUROFORGE_URL}}\n' +
      '2. At the bottom of the main screen, type the code: {{REWARD_CODE}}\n' +
      '3. Premium is unlocked.\n\n' +
      "Keep Alien Protocol installed: you'll get the public version and every update automatically.\n\n" +
      'Thanks again,\nEddie G\n\n' +
      '{{UNSUB_LINE}}',
  },
};

/** { subject, body } for one email. The reward code is filled in only for the reward email. */
function renderEmail(key, t, ctx) {
  var tpl = TEMPLATES[key];
  if (!tpl) throw new Error('No email template ' + key);
  var cfg = ctx.config || CONFIG_DEFAULTS;
  var links = linksFor(t, cfg.SIGNUP_PAGE_URL);
  if (key === 'reward' && !String(ctx.rewardCode || '').trim()) throw new Error('REWARD_CODE is not set: the reward email was not sent.');
  var checkedIn = toTime(t.checkinAt) !== null;
  var vars = {
    FIRST_NAME: t.firstName || 'there',
    CONFIRM_LINK: links.confirm,
    CHECKIN_LINK: links.checkin,
    CHECKIN_REMINDER: checkedIn ? '' : '\nHaven\'t tapped "Still playing" yet? Do it now to get your NeuroForge gift: ' + links.checkin + '\n',
    UNSUB_LINE: 'No more emails? Unsubscribe: ' + links.unsub,
    GROUP_URL: cfg.GROUP_URL,
    OPTIN_URL: cfg.OPTIN_URL,
    NEUROFORGE_URL: cfg.NEUROFORGE_URL,
    REWARD_CODE: key === 'reward' ? String(ctx.rewardCode).trim() : '',
  };
  var fill = function (s) { return s.replace(/\{\{([A-Z_]+)\}\}/g, function (m, name) { return name in vars ? vars[name] : m; }); };
  return { subject: fill(tpl.subject), body: fill(tpl.body).replace(/\n{3,}/g, '\n\n') };
}

/** Plain text -> simple HTML (escaped, links clickable). */
function toHtml(text) {
  var esc = String(text).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  esc = esc.replace(/https?:\/\/[^\s<]+/g, function (u) { return '<a href="' + u + '">' + u + '</a>'; });
  return '<div style="font-family:Arial,sans-serif;font-size:15px;line-height:1.5;color:#222">' + esc.replace(/\n/g, '<br>') + '</div>';
}

function rowToTester(header, row) {
  var t = {};
  for (var i = 0; i < header.length; i++) t[header[i]] = row[i];
  t.email = normalizeEmail(t.email);
  return t;
}

function testerToRow(header, t) {
  var row = [];
  for (var i = 0; i < header.length; i++) row.push(cellValue(header[i], t[header[i]]));
  return row;
}

/** Times are kept as Dates in the sheet so the owner can read them. */
function cellValue(key, v) {
  if (v === null || v === undefined) return '';
  if (/At$/.test(key) && typeof v === 'number') return new Date(v);
  return v;
}

// ---------------------------------------------------------------------
// Web app endpoints
// ---------------------------------------------------------------------

function doPost(e) {
  var res;
  try { res = handleSignup(parseInput(e)); } catch (err) {
    console.error(err && err.stack || err);
    res = { ok: false, error: 'Something went wrong on our side. Please try again in a minute.' };
  }
  return jsonOut(res);
}

function doGet(e) {
  var p = (e && e.parameter) || {};
  var res;
  try { res = handleLink(String(p.a || ''), String(p.t || '')); } catch (err) {
    console.error(err && err.stack || err);
    res = { ok: false, error: 'Something went wrong on our side. Please try again in a minute.' };
  }
  return jsonOut(res);
}

function parseInput(e) {
  var out = {};
  if (e && e.postData && e.postData.contents) {
    try { var j = JSON.parse(e.postData.contents); if (j && typeof j === 'object') out = j; } catch (x) { /* a form post */ }
  }
  if (e && e.parameter) for (var k in e.parameter) if (!(k in out)) out[k] = e.parameter[k];
  return out;
}

function handleSignup(input) {
  var v = validateSignup(input);
  if (!v.ok) return v.silent ? { ok: true, status: 'check-email' } : { ok: false, error: v.error };
  if (!underHourlyCap()) return { ok: false, error: 'Lots of sign-ups right now. Please try again in an hour.' };
  var lock = LockService.getScriptLock();
  lock.waitLock(20000);
  try {
    var store = openStore();
    var now = Date.now();
    var hit = store.find(v.data.email);
    var d = signupDecision(hit ? hit.t : null, now);
    if (d.action === 'already') return { ok: true, status: 'already' };
    if (d.action === 'wait') return { ok: true, status: 'check-email' };
    var t, row;
    if (d.action === 'resend') { t = hit.t; row = hit.row; }
    else {
      t = newTester(v.data, now, Utilities.getUuid());
      if (hit) { store.replace(hit.row, t); row = hit.row; } else { row = store.append(t); }
    }
    sendTemplate('confirm', t);
    store.set(row, { confirmSentAt: now });
    return { ok: true, status: 'check-email' };
  } finally {
    lock.releaseLock();
  }
}

function handleLink(action, token) {
  if (['confirm', 'checkin', 'unsub'].indexOf(action) < 0) return { ok: false, error: 'Unknown action.' };
  if (!isToken(token)) return { ok: false, error: 'This link is not complete. Open it straight from the email.' };
  var lock = LockService.getScriptLock();
  lock.waitLock(20000);
  try {
    var store = openStore();
    var hit = store.findByToken(token);
    if (!hit) return { ok: false, status: 'unknown', error: 'This link has expired. Sign up again on the testers page.' };
    var now = Date.now();
    var d = linkDecision(action, hit.t, now);
    store.set(hit.row, d.updates);
    var t = merge(hit.t, d.updates);
    for (var i = 0; i < d.send.length; i++) {
      try {
        sendTemplate(d.send[i], t);
        var u = sentUpdates(t, d.send[i], now);
        store.set(hit.row, u);
        t = merge(t, u);
      } catch (err) {
        console.error('send ' + d.send[i] + ' failed (the daily run will retry): ' + err);
      }
    }
    return d.response;
  } finally {
    lock.releaseLock();
  }
}

// ---------------------------------------------------------------------
// Daily run (time trigger made by setup)
// ---------------------------------------------------------------------

function dailyRun() {
  var lock = LockService.getScriptLock();
  lock.waitLock(30000);
  var stats = { sent: {}, deleted: 0, skippedQuota: 0, errors: [] };
  try {
    var store = openStore();
    var now = Date.now();
    for (var i = 0; i < store.rows.length; i++) {
      var r = store.rows[i];
      var key = pickEmail(r.t, now);
      if (!key) continue;
      if (MailApp.getRemainingDailyQuota() < 2) { stats.skippedQuota++; continue; }
      try {
        sendTemplate(key, r.t);
        var u = sentUpdates(r.t, key, now);
        store.set(r.row, u);
        r.t = merge(r.t, u);
        stats.sent[key] = (stats.sent[key] || 0) + 1;
      } catch (err) {
        stats.errors.push(key + ': ' + err);
      }
    }
    // Clean-up from the bottom so the row numbers above stay right.
    for (var j = store.rows.length - 1; j >= 0; j--) {
      if (retentionDue(store.rows[j].t, now)) { store.remove(store.rows[j].row); stats.deleted++; }
    }
    sendSummary(store, stats, now);
  } finally {
    lock.releaseLock();
  }
  return stats;
}

function sendSummary(store, stats, now) {
  var owner = prop('OWNER_EMAIL');
  var sentTotal = 0;
  for (var k in stats.sent) sentTotal += stats.sent[k];
  var newToday = store.rows.filter(function (r) { var s = toTime(r.t.signedUpAt); return s !== null && now - s < DAY; }).length;
  if (!owner || (!sentTotal && !stats.deleted && !newToday && !stats.errors.length && !stats.skippedQuota)) return;
  var rows = store.rows.map(function (r) { return r.t; });
  var count = function (f) { return rows.filter(f).length; };
  var lines = [
    'Alien Protocol testers, ' + new Date(now).toDateString() + (prop('DRY_RUN') === 'true' ? ' (DRY RUN: emails went to you)' : ''),
    '',
    'On the list: ' + rows.length + ' (new in the last day: ' + newToday + ')',
    'Confirmed: ' + count(function (t) { return toTime(t.confirmedAt) !== null; }),
    'Checked in ("Still playing"): ' + count(function (t) { return toTime(t.checkinAt) !== null; }),
    'Rewards sent: ' + count(function (t) { return toTime(t.rewardSentAt) !== null; }),
    'Unsubscribed: ' + count(function (t) { return toTime(t.unsubscribedAt) !== null; }),
    '',
    'Sent today: ' + (sentTotal ? JSON.stringify(stats.sent) : 'none') + '. Deleted (privacy clean-up): ' + stats.deleted + '.',
  ];
  if (stats.skippedQuota) lines.push('Waiting for tomorrow (daily email limit): ' + stats.skippedQuota);
  if (stats.errors.length) lines.push('Errors: ' + stats.errors.join(' | '));
  MailApp.sendEmail({ to: owner, subject: 'Alien Protocol testers: daily summary', body: lines.join('\n'), name: prop('SENDER_NAME') });
}

// ---------------------------------------------------------------------
// Owner tools: run these from the Apps Script editor
// ---------------------------------------------------------------------

/** Run once: makes the sheet, remembers it, and creates the daily trigger. */
function setup() {
  var props = PropertiesService.getScriptProperties();
  var ss = props.getProperty('SHEET_ID') ? SpreadsheetApp.openById(props.getProperty('SHEET_ID')) : SpreadsheetApp.getActiveSpreadsheet();
  if (!ss) throw new Error('Open this script from the Google Sheet (Extensions > Apps Script) and run setup again.');
  props.setProperty('SHEET_ID', ss.getId());
  var sh = ss.getSheetByName(SHEET_NAME) || ss.insertSheet(SHEET_NAME);
  if (sh.getLastRow() === 0) {
    sh.appendRow(COLUMNS);
    sh.setFrozenRows(1);
    sh.getRange(1, 1, 1, COLUMNS.length).setFontWeight('bold');
  }
  // Emails and tokens stay plain text (no automatic number or date guessing).
  sh.getRange(2, COLUMNS.indexOf('email') + 1, sh.getMaxRows() - 1, 1).setNumberFormat('@');
  sh.getRange(2, COLUMNS.indexOf('token') + 1, sh.getMaxRows() - 1, 1).setNumberFormat('@');
  ScriptApp.getProjectTriggers().forEach(function (tr) {
    if (tr.getHandlerFunction() === 'dailyRun') ScriptApp.deleteTrigger(tr);
  });
  ScriptApp.newTrigger('dailyRun').timeBased().everyDays(1).atHour(Number(prop('DAILY_HOUR')) || 10).create();
  var missing = ['REWARD_CODE', 'OWNER_EMAIL', 'DRY_RUN'].filter(function (k) { return !props.getProperty(k); });
  var msg = 'Setup done: sheet "' + SHEET_NAME + '" ready, daily run at ' + prop('DAILY_HOUR') + ':00.' +
    (missing.length ? ' Still missing Script Properties: ' + missing.join(', ') : ' All Script Properties are set.');
  console.log(msg);
  return msg;
}

/** Sends all 6 emails to OWNER_EMAIL with sample links, so you can read them. Changes nothing. */
function previewAllEmails() {
  var owner = prop('OWNER_EMAIL');
  if (!owner) throw new Error('Set the OWNER_EMAIL Script Property first.');
  var sample = newTester({ email: owner, firstName: 'Eddie', source: 'preview' }, Date.now(), '00000000-0000-4000-8000-000000000000');
  var keys = ['confirm', 'welcome', 'day2', 'day7', 'day13', 'reward'];
  keys.forEach(function (key, i) {
    var m = renderEmail(key, sample, { config: config(), rewardCode: prop('REWARD_CODE') || '(REWARD_CODE not set yet)' });
    MailApp.sendEmail({ to: owner, subject: '[PREVIEW ' + (i + 1) + '/6] ' + m.subject, body: m.body, htmlBody: toHtml(m.body), name: prop('SENDER_NAME') });
  });
  return 'Sent 6 previews to ' + owner;
}

// ---------------------------------------------------------------------
// Google services glue
// ---------------------------------------------------------------------

function prop(k) {
  var v = PropertiesService.getScriptProperties().getProperty(k);
  return v !== null && v !== undefined && v !== '' ? v : (CONFIG_DEFAULTS[k] || '');
}

function config() {
  var c = {};
  for (var k in CONFIG_DEFAULTS) c[k] = prop(k);
  return c;
}

function sendTemplate(key, t) {
  var dry = prop('DRY_RUN') === 'true';
  var owner = prop('OWNER_EMAIL');
  if (dry && !owner) throw new Error('DRY_RUN is on but OWNER_EMAIL is not set.');
  var m = renderEmail(key, t, { config: config(), rewardCode: key === 'reward' ? prop('REWARD_CODE') : '' });
  var to = dry ? owner : t.email;
  var subject = dry ? '[DRY RUN for ' + t.email + '] ' + m.subject : m.subject;
  MailApp.sendEmail({ to: to, subject: subject, body: m.body, htmlBody: toHtml(m.body), name: prop('SENDER_NAME') });
}

function underHourlyCap() {
  var cache = CacheService.getScriptCache();
  var key = 'signups-' + Math.floor(Date.now() / 3600000);
  var n = Number(cache.get(key) || 0);
  if (n >= (Number(prop('MAX_SIGNUPS_PER_HOUR')) || 40)) return false;
  cache.put(key, String(n + 1), 3700);
  return true;
}

function jsonOut(obj) {
  return ContentService.createTextOutput(JSON.stringify(obj)).setMimeType(ContentService.MimeType.JSON);
}

function openStore() {
  var id = prop('SHEET_ID');
  var ss = id ? SpreadsheetApp.openById(id) : SpreadsheetApp.getActiveSpreadsheet();
  var sh = ss && ss.getSheetByName(SHEET_NAME);
  if (!sh) throw new Error('No "' + SHEET_NAME + '" sheet: run setup() first.');
  var values = sh.getDataRange().getValues();
  var header = values[0].map(String);
  var rows = [];
  for (var i = 1; i < values.length; i++) {
    if (!values[i].join('')) continue;
    rows.push({ row: i + 1, t: rowToTester(header, values[i]) });
  }
  return {
    rows: rows,
    find: function (email) {
      for (var j = 0; j < rows.length; j++) if (rows[j].t.email === email) return rows[j];
      return null;
    },
    findByToken: function (token) {
      for (var j = 0; j < rows.length; j++) if (String(rows[j].t.token) === token) return rows[j];
      return null;
    },
    append: function (t) {
      sh.appendRow(testerToRow(header, t));
      var r = { row: sh.getLastRow(), t: t };
      rows.push(r);
      return r.row;
    },
    replace: function (rowNum, t) {
      sh.getRange(rowNum, 1, 1, header.length).setValues([testerToRow(header, t)]);
    },
    set: function (rowNum, fields) {
      for (var k in fields) {
        var c = header.indexOf(k);
        if (c >= 0) sh.getRange(rowNum, c + 1).setValue(cellValue(k, fields[k]));
      }
    },
    remove: function (rowNum) { sh.deleteRow(rowNum); },
  };
}
