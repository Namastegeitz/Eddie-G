#!/usr/bin/env node
/* The launch checklist, made from the same steps as the Go Live page (steps.mjs), so the two never drift.

   node checklist.mjs
     -> ../CHECKLIST.md                (the checklist in the repository, readable on GitHub)
     -> checklist-email.html           (the same checklist as an email body, inline styles only)
     -> checklist-email.txt            (plain-text email body)

   Every step links to its own screen on the Go Live page (…#g3), which opens in the Claude app on a
   phone. Links that need the owner's own Play Console / App Store Connect address use the general
   address here; the Go Live page fills in the exact one after G2 / A3. */
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { STEPS, TRACKS } from './steps.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const GO = JSON.parse(readFileSync(join(here, 'artifact.json'), 'utf8')).url;
const CHAT = 'https://claude.ai/code/session_01QbbmFKRNJTBH2f6MDSenmD';
const DATE = process.env.CHECKLIST_DATE || new Date().toISOString().slice(0, 10);

const stepUrl = (s) => `${GO}#${s.id}`;
const linkUrl = (l) => (/^\{/.test(l.u) ? l.fb : l.u);
const whereWord = { phone: 'on your phone', computer: 'on a computer', either: 'phone or computer' };
const meta = (s) => [s.time, s.cost, whereWord[s.where], s.opt ? 'optional' : ''].filter(Boolean).join(' · ');
const sendText = (s) => (s.send || '').replace(/\{(\w+)\}/g, (_, k) => {
  const f = STEPS.flatMap((x) => x.inputs || []).find((i) => i.k === k);
  return `[${f ? f.l : k}]`;
});
const byId = Object.fromEntries(STEPS.map((s) => [s.id, s]));
const needs = (s) => (s.needs || []).map((n) => byId[n]?.code || n).join(', ');

// What is waiting on the owner right now (Dec 2026): the first steps of each track.
const NOW = [
  { code: 'R1', t: 'Make the support Gmail and send it to Claude (you are on this step).' },
  { code: 'R2', t: 'Attach alien-sudoku-upload.jks in the Claude chat and type its password there. Claude signs Alien Protocol 1.5.0 (versionCode 6) and sends you the Google Play upload file.' },
  { code: 'G1', t: 'Start the Play Console account ($25). Google\'s ID check takes a few days.' },
  { code: 'A1', t: 'Start the Apple Developer Program ($99 a year). Apple\'s check takes 1 to 2 days. Both stores can run side by side.' },
];

const HOW = [
  `Open the Go Live page on your Android phone: ${GO} . It opens in the Claude app (signed in with the same account) and starts where you left off. Press Start or Continue.`,
  'Every step below has its own link that opens that exact screen. The page has the buttons to the right pages, the text to copy, and boxes you can tick.',
  `When a step says "Send Claude", tap Send to Claude on that screen. It wakes your Claude chat (${CHAT}), Claude does its part, and the answer shows up on the page.`,
  'Never type a password, key file or .p8 on the page. Attach those in the Claude chat only.',
];

// ---------------- Markdown ----------------
function md() {
  const o = [];
  o.push('# Alien Protocol: launch checklist', '');
  o.push(`Made ${DATE} from the Go Live steps (\`go-live/steps.mjs\`, rebuild with \`node go-live/checklist.mjs\`).`, '');
  o.push('## Start here (Android phone)', '');
  HOW.forEach((h, i) => o.push(`${i + 1}. ${h}`));
  o.push('', '## Waiting on you now', '');
  for (const n of NOW) { const s = STEPS.find((x) => x.code === n.code); o.push(`- [ ] **${n.code}** ${n.t} [Open ${n.code}](${stepUrl(s)})`); }
  for (const tr of TRACKS) {
    o.push('', `## ${tr.name} (${tr.note})`, '');
    for (const s of STEPS.filter((x) => x.track === tr.id)) {
      o.push(`### [ ] ${s.code}. ${s.title}`, '');
      o.push(`*${meta(s)}*${s.needs?.length ? ` · after ${needs(s)}` : ''} · [Open ${s.code} on the Go Live page](${stepUrl(s)})`, '');
      o.push(s.why, '');
      for (const l of s.links || []) o.push(`- ${l.t}: ${linkUrl(l)}${l.m ? ` (${l.m})` : ''}`);
      if (s.links?.length) o.push('');
      for (const t of s.todo) o.push(`- [ ] ${t}`);
      o.push('');
      if (s.send) o.push(`**Send Claude:** "${sendText(s)}"`, '');
      if (s.claude?.next) o.push(`**Claude then:** ${s.claude.next}`, '');
      if (s.wait) o.push(`**Wait:** ${s.wait.l}, usually about ${s.wait.d} day${s.wait.d > 1 ? 's' : ''}.`, '');
      if (s.clock) o.push(`**Clock:** ${s.clock.l}, ${s.clock.d} days (the page counts down).`, '');
    }
  }
  return o.join('\n');
}

// ---------------- Email (HTML, inline styles) ----------------
const esc = (t) => String(t).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const a = (href, text) => `<a href="${esc(href)}" style="color:#7c4dff;font-weight:600">${esc(text)}</a>`;
const box = '<span style="font-size:17px;line-height:1">&#9744;</span>';
function html() {
  const o = [];
  o.push('<!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head>');
  o.push('<body style="margin:0;padding:0;background:#f4f1fb"><div style="max-width:640px;margin:0 auto;padding:20px 16px;font-family:Arial,Helvetica,sans-serif;font-size:15px;line-height:1.5;color:#1d1530">');
  o.push('<h1 style="font-size:22px;margin:0 0 4px">Alien Protocol: your launch checklist</h1>');
  o.push(`<p style="margin:0 0 16px;color:#5b5370">Google Play, the App Store, then the PC stores · ${esc(DATE)}</p>`);
  o.push(`<p style="margin:0 0 20px"><a href="${esc(GO)}" style="display:inline-block;background:#7c4dff;color:#fff;text-decoration:none;font-weight:700;padding:12px 20px;border-radius:10px">Open Go Live in the Claude app</a></p>`);
  o.push('<h2 style="font-size:18px;margin:24px 0 8px">Start here (Android phone)</h2><ol style="margin:0;padding-left:20px">');
  for (const h of HOW) o.push(`<li style="margin:0 0 6px">${esc(h).replace(esc(GO), a(GO, 'the Go Live page')).replace(esc(CHAT), a(CHAT, 'your Claude chat'))}</li>`);
  o.push('</ol>');
  o.push('<h2 style="font-size:18px;margin:24px 0 8px">Waiting on you now</h2>');
  for (const n of NOW) { const s = STEPS.find((x) => x.code === n.code); o.push(`<p style="margin:0 0 8px">${box} <b>${n.code}</b> ${esc(n.t)} ${a(stepUrl(s), `Open ${n.code}`)}</p>`); }
  for (const tr of TRACKS) {
    o.push(`<h2 style="font-size:19px;margin:32px 0 4px;padding-top:12px;border-top:2px solid #d9cff5">${esc(tr.name)}</h2><p style="margin:0 0 12px;color:#5b5370">${esc(tr.note)}</p>`);
    for (const s of STEPS.filter((x) => x.track === tr.id)) {
      o.push('<div style="background:#fff;border:1px solid #e2dbf4;border-radius:12px;padding:14px 16px;margin:0 0 14px">');
      o.push(`<p style="margin:0 0 2px;font-size:16px">${box} <b>${s.code}. ${esc(s.title)}</b></p>`);
      o.push(`<p style="margin:0 0 6px;color:#5b5370;font-size:13px">${esc(meta(s))}${s.needs?.length ? ` · after ${esc(needs(s))}` : ''}</p>`);
      o.push(`<p style="margin:0 0 8px">${esc(s.why)}</p>`);
      o.push(`<p style="margin:0 0 8px">${a(stepUrl(s), `Open ${s.code} on the Go Live page`)}</p>`);
      if (s.links?.length) {
        o.push('<p style="margin:0 0 8px;font-size:14px">');
        o.push(s.links.map((l) => `${a(linkUrl(l), l.t)}${l.m ? ` <span style="color:#5b5370">(${esc(l.m)})</span>` : ''}`).join('<br>'));
        o.push('</p>');
      }
      o.push('<ul style="list-style:none;margin:0 0 6px;padding:0">');
      for (const t of s.todo) o.push(`<li style="margin:0 0 4px;padding-left:24px;text-indent:-24px">${box}&nbsp; ${esc(t)}</li>`);
      o.push('</ul>');
      if (s.send) o.push(`<p style="margin:8px 0 0;font-size:14px"><b>Send Claude:</b> "${esc(sendText(s))}"</p>`);
      if (s.claude?.next) o.push(`<p style="margin:4px 0 0;font-size:14px"><b>Claude then:</b> ${esc(s.claude.next)}</p>`);
      if (s.wait) o.push(`<p style="margin:4px 0 0;font-size:14px"><b>Wait:</b> ${esc(s.wait.l)}, usually about ${s.wait.d} day${s.wait.d > 1 ? 's' : ''}.</p>`);
      if (s.clock) o.push(`<p style="margin:4px 0 0;font-size:14px"><b>Clock:</b> ${esc(s.clock.l)}, ${s.clock.d} days.</p>`);
      o.push('</div>');
    }
  }
  o.push(`<p style="margin:24px 0 0;color:#5b5370;font-size:13px">The boxes here are for reading; tick them on the Go Live page, which remembers them on every phone. Full guides: store-launch/STEP-BY-STEP.md and store-launch/iap-setup.md in the repository.</p>`);
  o.push('</div></body></html>');
  return o.join('\n');
}

// ---------------- Email (plain text) ----------------
function txt() {
  const o = [];
  o.push('ALIEN SUDOKU: YOUR LAUNCH CHECKLIST', `Google Play, the App Store, then the PC stores (${DATE})`, '');
  o.push('START HERE (ANDROID PHONE)');
  HOW.forEach((h, i) => o.push(`${i + 1}. ${h}`));
  o.push('', 'WAITING ON YOU NOW');
  for (const n of NOW) { const s = STEPS.find((x) => x.code === n.code); o.push(`[ ] ${n.code} ${n.t}`, `    ${stepUrl(s)}`); }
  for (const tr of TRACKS) {
    o.push('', '='.repeat(60), `${tr.name.toUpperCase()} (${tr.note})`, '='.repeat(60));
    for (const s of STEPS.filter((x) => x.track === tr.id)) {
      o.push('', `[ ] ${s.code}. ${s.title}`, `    ${meta(s)}${s.needs?.length ? ` · after ${needs(s)}` : ''}`, `    ${s.why}`, `    Open: ${stepUrl(s)}`);
      for (const l of s.links || []) o.push(`    ${l.t}: ${linkUrl(l)}${l.m ? ` (${l.m})` : ''}`);
      for (const t of s.todo) o.push(`    [ ] ${t}`);
      if (s.send) o.push(`    Send Claude: "${sendText(s)}"`);
      if (s.claude?.next) o.push(`    Claude then: ${s.claude.next}`);
      if (s.wait) o.push(`    Wait: ${s.wait.l}, about ${s.wait.d} day(s).`);
      if (s.clock) o.push(`    Clock: ${s.clock.l}, ${s.clock.d} days.`);
    }
  }
  return o.join('\n');
}

writeFileSync(join(here, '..', 'CHECKLIST.md'), md() + '\n');
writeFileSync(join(here, 'checklist-email.html'), html() + '\n');
writeFileSync(join(here, 'checklist-email.txt'), txt() + '\n');
console.log(`checklist: ${STEPS.length} steps → CHECKLIST.md, checklist-email.html, checklist-email.txt`);
