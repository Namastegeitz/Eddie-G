// Tests for the tester pipeline: node --test store-launch/testers/test/*.test.mjs
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { loadScript } from './gas-stubs.mjs';

const DAY = 86400000;
const CODE = 'TESTCODE-77';
const OWNER = 'owner@example.com';
const props = (extra = {}) => ({ REWARD_CODE: CODE, OWNER_EMAIL: OWNER, DRY_RUN: 'false', ...extra });
const signup = (email = 'tester@example.com', extra = {}) => ({ email, firstName: 'Nova', android: true, consent: true, website: '', source: 'facebook', ...extra });

function ready(extra) {
  const s = loadScript({ props: props(extra) });
  s.ctx.setup();
  return s;
}

// ---------------- pure rules ----------------

test('validateSignup: email, Android, consent and the bot trap', () => {
  const { ctx } = loadScript();
  assert.equal(ctx.validateSignup(signup()).ok, true);
  assert.equal(ctx.validateSignup(signup()).data.email, 'tester@example.com');
  assert.equal(ctx.validateSignup(signup(' Tester@Example.COM ')).data.email, 'tester@example.com');
  assert.match(ctx.validateSignup(signup('not-an-email')).error, /valid email/);
  assert.match(ctx.validateSignup(signup(undefined, { android: false })).error, /Android/);
  assert.match(ctx.validateSignup(signup(undefined, { consent: '' })).error, /agree/);
  assert.equal(ctx.validateSignup(signup(undefined, { android: 'on', consent: 'on' })).ok, true);
  const bot = ctx.validateSignup(signup(undefined, { website: 'http://spam' }));
  assert.equal(bot.ok, false); assert.equal(bot.silent, true);
  assert.equal(ctx.validateSignup(signup(undefined, { firstName: '<b>Nova</b>' })).data.firstName, 'bNova/b');
  // Nothing a sheet would read as a formula.
  assert.equal(ctx.validateSignup(signup(undefined, { firstName: '=HYPERLINK("http://x","y")' })).data.firstName, 'HYPERLINK("http://x","y")');
  assert.equal(ctx.validateSignup(signup(undefined, { firstName: ' +-@Nova' })).data.firstName, 'Nova');
  assert.equal(ctx.validateSignup(signup(undefined, { source: '-cmd' })).data.source, 'cmd');
  assert.equal(ctx.validateSignup(signup('=1+1@example.com')).ok, false);
  assert.equal(ctx.validateSignup(signup('+tag@example.com')).ok, false);
  assert.equal(ctx.validateSignup(signup('first.last+tag@example.com')).ok, true);
});

test('rewardEligible: confirmed + checked in + subscribed + 14 full days + not sent', () => {
  const { ctx } = loadScript();
  const now = Date.UTC(2027, 0, 20);
  const base = { confirmedAt: now - 14 * DAY, checkinAt: now - 5 * DAY, unsubscribedAt: '', rewardSentAt: '' };
  assert.equal(ctx.rewardEligible(base, now), true);
  assert.equal(ctx.rewardEligible({ ...base, confirmedAt: now - 14 * DAY + 1 }, now), false, 'one ms short of 14 days');
  assert.equal(ctx.rewardEligible({ ...base, confirmedAt: '' }, now), false, 'not confirmed');
  assert.equal(ctx.rewardEligible({ ...base, checkinAt: '' }, now), false, 'never checked in');
  assert.equal(ctx.rewardEligible({ ...base, unsubscribedAt: now - DAY }, now), false, 'unsubscribed');
  assert.equal(ctx.rewardEligible({ ...base, rewardSentAt: now - DAY }, now), false, 'already sent');
  assert.equal(ctx.rewardEligible({ ...base, confirmedAt: new Date(now - 30 * DAY) }, now), true, 'Date values work');
});

test('pickEmail walks welcome, day 2, 7, 13, reward, then stops', () => {
  const { ctx } = loadScript();
  const c = Date.UTC(2027, 0, 1);
  let t = { confirmedAt: c, welcomeSentAt: '', checkinAt: '', unsubscribedAt: '', rewardSentAt: '', day2SentAt: '', day7SentAt: '', day13SentAt: '' };
  const step = (day) => { const now = c + day * DAY; const k = ctx.pickEmail(t, now); if (k) t = { ...t, ...ctx.sentUpdates(t, k, now) }; return k; };
  assert.equal(step(0), 'welcome');
  assert.equal(step(1), null);
  assert.equal(step(2), 'day2');
  assert.equal(step(3), null);
  assert.equal(step(7), 'day7');
  t.checkinAt = c + 7 * DAY;
  assert.equal(step(13), 'day13');
  assert.equal(step(14), 'reward');
  assert.equal(step(15), null);
  assert.equal(step(40), null);
  assert.equal(ctx.pickEmail({ ...t, rewardSentAt: '', confirmedAt: '' }, c + 20 * DAY), null, 'unconfirmed gets nothing');
});

test('a late start sends only the latest drip and marks the skipped ones', () => {
  const { ctx } = loadScript();
  const c = Date.UTC(2027, 0, 1);
  const t = { confirmedAt: c, welcomeSentAt: c, day2SentAt: '', day7SentAt: '', day13SentAt: '', checkinAt: '', unsubscribedAt: '', rewardSentAt: '' };
  assert.equal(ctx.pickEmail(t, c + 9 * DAY), 'day7');
  const u = ctx.sentUpdates(t, 'day7', c + 9 * DAY);
  assert.ok(u.day2SentAt && u.day7SentAt && !u.day13SentAt);
});

test('linkDecision: confirm, check-in, unsubscribe', () => {
  const { ctx } = loadScript();
  const now = Date.UTC(2027, 0, 5);
  const fresh = { confirmedAt: '', welcomeSentAt: '', checkinAt: '', unsubscribedAt: '', rewardSentAt: '' };
  const conf = ctx.linkDecision('confirm', fresh, now);
  assert.equal(conf.updates.confirmedAt, now); assert.deepEqual([...conf.send], ['welcome']); assert.equal(conf.response.status, 'confirmed');
  assert.equal(ctx.linkDecision('checkin', fresh, now).response.status, 'unconfirmed');
  const confirmed = { ...fresh, confirmedAt: now - 3 * DAY, welcomeSentAt: now - 3 * DAY };
  const again = ctx.linkDecision('confirm', confirmed, now);
  assert.equal(again.updates.confirmedAt, undefined, 'confirming twice keeps the first date'); assert.equal(again.send.length, 0);
  const ci = ctx.linkDecision('checkin', confirmed, now);
  assert.equal(ci.updates.checkinAt, now); assert.equal(ci.send.length, 0, 'no reward before day 14');
  const late = ctx.linkDecision('checkin', { ...confirmed, confirmedAt: now - 20 * DAY }, now);
  assert.deepEqual([...late.send], ['reward'], 'a check-in after day 14 sends the reward at once');
  assert.equal(ctx.linkDecision('unsub', confirmed, now).updates.unsubscribedAt, now);
  assert.equal(ctx.linkDecision('checkin', { ...confirmed, unsubscribedAt: now }, now).response.ok, false);
});

test('retentionDue keeps the privacy promise', () => {
  const { ctx } = loadScript();
  const s = Date.UTC(2027, 0, 1);
  assert.equal(ctx.retentionDue({ signedUpAt: s, confirmedAt: '' }, s + 6 * DAY), false);
  assert.equal(ctx.retentionDue({ signedUpAt: s, confirmedAt: '' }, s + 7 * DAY), true, 'unconfirmed: 7 days');
  assert.equal(ctx.retentionDue({ signedUpAt: s, confirmedAt: s, unsubscribedAt: s + DAY }, s + 31 * DAY), true, 'unsubscribed: 30 days');
  assert.equal(ctx.retentionDue({ signedUpAt: s, confirmedAt: s }, s + 43 * DAY), false);
  assert.equal(ctx.retentionDue({ signedUpAt: s, confirmedAt: s }, s + 44 * DAY), true, 'test end + 30 days');
  assert.equal(ctx.retentionDue({ signedUpAt: s, confirmedAt: s, rewardSentAt: s + 40 * DAY }, s + 44 * DAY), false, 'late reward: 30 days after it');
});

test('emails: every placeholder filled, the code only in the reward email', () => {
  const { ctx } = loadScript();
  const t = ctx.newTester({ email: 'a@b.co', firstName: 'Nova' }, Date.now(), '11111111-2222-4333-8444-555555555555');
  for (const key of ['confirm', 'welcome', 'day2', 'day7', 'day13', 'reward']) {
    const m = ctx.renderEmail(key, t, { rewardCode: CODE });
    assert.ok(!/\{\{/.test(m.subject + m.body), `${key} has an unfilled placeholder`);
    assert.equal((m.subject + m.body).includes(CODE), key === 'reward', `${key}: code ${key === 'reward' ? 'missing' : 'leaked'}`);
    assert.match(m.body, /Unsubscribe: https:\/\/namastegeitz\.github\.io\/Eddie-G\/alien-sudoku\/testers\/\?unsub=11111111-/);
  }
  assert.match(ctx.renderEmail('confirm', t, { rewardCode: CODE }).body, /confirm=11111111-2222-4333-8444-555555555555/);
  assert.match(ctx.renderEmail('day13', t, {}).body, /Still playing" yet\?/);
  assert.doesNotMatch(ctx.renderEmail('day13', { ...t, checkinAt: Date.now() }, {}).body, /Still playing" yet\?/);
  assert.throws(() => ctx.renderEmail('reward', t, { rewardCode: '' }), /REWARD_CODE/);
  assert.match(ctx.toHtml('see https://x.io/a?b=1 <b>'), /<a href="https:\/\/x\.io\/a\?b=1">/);
  assert.match(ctx.toHtml('<b>'), /&lt;b&gt;/);
});

// ---------------- the whole pipeline with stand-in Google services ----------------

test('full journey: sign up, confirm, drips, check-in, reward on day 14', () => {
  const s = ready();
  const email = 'nova@example.com';
  assert.equal(s.post(signup(email)).status, 'check-email');
  let mine = s.mailTo(email);
  assert.equal(mine.length, 1); assert.match(mine[0].subject, /Confirm your spot/);
  const token = s.tokenFrom(mine[0], 'confirm');
  assert.ok(token);

  s.advanceDays(3); s.ctx.dailyRun();
  assert.equal(s.mailTo(email).length, 1, 'nothing until confirmed');

  const conf = s.get('confirm', token);
  assert.equal(conf.status, 'confirmed');
  mine = s.mailTo(email);
  assert.equal(mine.length, 2); assert.match(mine[1].subject, /You're in/);
  assert.match(mine[1].body, /groups\.google\.com\/g\/alien-protocol-testers/);
  assert.match(mine[1].body, /apps\/testing\/com\.eddieg\.aliensudoku/);

  const subjects = () => s.mailTo(email).map((m) => m.subject);
  for (let d = 1; d <= 16; d++) {
    s.advanceDays(1); s.ctx.dailyRun();
    if (d === 7) assert.equal(s.get('checkin', token).status, 'checked-in');
  }
  const got = subjects();
  assert.deepEqual(got, [
    'Confirm your spot: Alien Protocol tester',
    "You're in! Install Alien Protocol (2 minutes)",
    'Alien Protocol: did it install?',
    'Alien Protocol: halfway! Still playing?',
    'Alien Protocol: one more day',
    'Thank you! Your NeuroForge Premium code',
  ]);
  const reward = s.mailTo(email).at(-1);
  assert.ok(reward.body.includes(CODE));
  assert.ok(reward.at - conf.day14 >= 0, 'reward not before day 14');
  assert.ok(s.mailTo(email).slice(0, -1).every((m) => !m.body.includes(CODE)), 'code only in the reward');
  assert.ok(s.mailTo(OWNER).length > 0, 'owner gets daily summaries');
  assert.ok(s.mailTo(OWNER).every((m) => !m.body.includes(CODE)), 'summaries never show the code');
});

test('never checked in: no reward on day 14; a late check-in sends it at once', () => {
  const s = ready();
  const email = 'quiet@example.com';
  s.post(signup(email));
  const token = s.tokenFrom(s.mailTo(email)[0], 'confirm');
  s.get('confirm', token);
  for (let d = 1; d <= 16; d++) { s.advanceDays(1); s.ctx.dailyRun(); }
  const subs = s.mailTo(email).map((m) => m.subject);
  assert.ok(!subs.some((x) => /Premium code/.test(x)), 'no reward without a check-in');
  assert.match(s.mailTo(email).find((m) => /one more day/.test(m.subject)).body, /Still playing" yet\?/);
  const r = s.get('checkin', token);
  assert.equal(r.rewardSent, true);
  assert.match(s.mailTo(email).at(-1).subject, /Premium code/);
  s.advanceDays(1); s.ctx.dailyRun();
  assert.equal(s.mailTo(email).filter((m) => /Premium code/.test(m.subject)).length, 1, 'sent once');
});

test('unsubscribe stops everything, reward included', () => {
  const s = ready();
  const email = 'bye@example.com';
  s.post(signup(email));
  const token = s.tokenFrom(s.mailTo(email)[0], 'confirm');
  s.get('confirm', token);
  s.advanceDays(7); s.ctx.dailyRun();
  s.get('checkin', token);
  assert.equal(s.get('unsub', token).status, 'unsubscribed');
  const before = s.mailTo(email).length;
  for (let d = 0; d < 20; d++) { s.advanceDays(1); s.ctx.dailyRun(); }
  assert.equal(s.mailTo(email).length, before);
  assert.equal(s.get('checkin', token).ok, false, 'old links stop working');
});

test('unconfirmed sign-ups get one email and are deleted after 7 days', () => {
  const s = ready();
  s.post(signup('ghost@example.com'));
  assert.equal(s.rows().length, 1);
  for (let d = 0; d < 8; d++) { s.advanceDays(1); s.ctx.dailyRun(); }
  assert.equal(s.mailTo('ghost@example.com').length, 1);
  assert.equal(s.rows().length, 0);
});

test('repeat sign-ups: no spam, resend after an hour, "already" once confirmed', () => {
  const s = ready();
  const email = 'twice@example.com';
  s.post(signup(email)); s.post(signup(email)); s.post(signup(email.toUpperCase()));
  assert.equal(s.mailTo(email).length, 1);
  assert.equal(s.rows().length, 1);
  s.advanceMs(61 * 60 * 1000);
  s.post(signup(email));
  assert.equal(s.mailTo(email).length, 2, 'resend after an hour, same link');
  assert.equal(s.tokenFrom(s.mailTo(email)[1], 'confirm'), s.tokenFrom(s.mailTo(email)[0], 'confirm'));
  s.get('confirm', s.tokenFrom(s.mailTo(email)[0], 'confirm'));
  assert.equal(s.post(signup(email)).status, 'already');
});

test('bot trap and bad input: nothing stored or sent', () => {
  const s = ready();
  assert.equal(s.post(signup('bot@example.com', { website: 'x' })).ok, true);
  assert.equal(s.post(signup('bad')).ok, false);
  assert.equal(s.post(signup('ios@example.com', { android: false })).ok, false);
  assert.equal(s.rows().length, 0);
  assert.equal(s.env.outbox.length, 0);
  assert.equal(s.get('confirm', 'not-a-token').ok, false);
  assert.equal(s.get('confirm', '00000000-0000-4000-8000-000000000000').status, 'unknown');
  assert.equal(s.get('delete', '00000000-0000-4000-8000-000000000000').ok, false);
});

test('DRY_RUN sends everything to the owner', () => {
  const s = ready({ DRY_RUN: 'true' });
  s.post(signup('dry@example.com'));
  assert.equal(s.mailTo('dry@example.com').length, 0);
  const m = s.mailTo(OWNER)[0];
  assert.match(m.subject, /^\[DRY RUN for dry@example\.com\] Confirm/);
});

test('missing reward code: held back and reported, sent once the code is set', () => {
  const s = ready({ REWARD_CODE: '' });
  const email = 'wait@example.com';
  s.post(signup(email));
  const token = s.tokenFrom(s.mailTo(email)[0], 'confirm');
  s.get('confirm', token);
  s.advanceDays(7); s.ctx.dailyRun(); s.get('checkin', token);
  s.advanceDays(7); s.ctx.dailyRun();
  assert.ok(!s.mailTo(email).some((m) => /Premium code/.test(m.subject)));
  assert.match(s.mailTo(OWNER).at(-1).body, /REWARD_CODE is not set/);
  s.env.props.REWARD_CODE = CODE;
  s.advanceDays(1); s.ctx.dailyRun();
  assert.ok(s.mailTo(email).at(-1).body.includes(CODE));
});

test('responses never carry the code; setup keeps one daily trigger', () => {
  const s = ready();
  s.ctx.setup();
  assert.equal(s.env.triggers.length, 1);
  const r1 = s.post(signup('json@example.com'));
  const token = s.tokenFrom(s.mailTo('json@example.com')[0], 'confirm');
  const r2 = s.get('confirm', token);
  s.advanceDays(15);
  const r3 = s.get('checkin', token);
  for (const r of [r1, r2, r3]) assert.ok(!JSON.stringify(r).includes(CODE));
  assert.equal(r3.rewardSent, true);
});

test('daily email limit: waits for tomorrow instead of failing', () => {
  const s = ready();
  for (let i = 0; i < 3; i++) {
    const e = `q${i}@example.com`;
    s.post(signup(e));
    s.get('confirm', s.tokenFrom(s.mailTo(e)[0], 'confirm'));
  }
  s.advanceDays(2);
  s.env.quota = 2;
  s.ctx.dailyRun();
  const day2 = s.env.outbox.filter((m) => /did it install/.test(m.subject)).length;
  assert.equal(day2, 1, 'sends while 2+ are left, keeping one for the summary');
  assert.match(s.mailTo(OWNER).at(-1).body, /Waiting for tomorrow \(daily email limit\): 2/);
  s.env.quota = 100; s.advanceDays(1); s.ctx.dailyRun();
  assert.equal(s.env.outbox.filter((m) => /did it install/.test(m.subject)).length, 3);
});

test('EMAILS.md shows exactly what the script sends', async () => {
  const { readFile } = await import('node:fs/promises');
  const md = await readFile(new URL('../EMAILS.md', import.meta.url), 'utf8');
  const { ctx } = loadScript();
  for (const [key, tpl] of Object.entries(ctx.TEMPLATES)) {
    assert.ok(md.includes('Subject: `' + tpl.subject + '`'), `${key}: subject differs in EMAILS.md`);
    assert.ok(md.includes('```\n' + tpl.body + '\n```'), `${key}: text differs in EMAILS.md`);
  }
});

test('nothing in this folder holds a real-looking reward code or a private address', async () => {
  const { readdir, readFile } = await import('node:fs/promises');
  const root = new URL('../', import.meta.url);
  const files = (await readdir(root, { recursive: true })).filter((f) => /\.(gs|html|md|mjs|txt)$/.test(f));
  for (const f of files) {
    const text = await readFile(new URL(f, root), 'utf8');
    assert.doesNotMatch(text, /REWARD_CODE\s*[:=]\s*['"][A-Z0-9]{3,}['"]/, `${f} sets a reward code`);
    assert.doesNotMatch(text.replaceAll('you@gmail.com', ''), /@gmail\.com/i, `${f} names a Gmail address`);
  }
});
