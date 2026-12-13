#!/usr/bin/env node
/* Builds the simple Google Play checklist from steps.mjs:
     index.html   one self-contained page: the private claude.ai page (ticks sync through its database)
                  and the desktop file (open it in any browser; ticks stay in that browser)
     email.html   the same 12 steps as an email body (no script, inline styles)
   node build.mjs */
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { STEPS, PHASES, GO, CHAT } from './steps.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const hero = `data:image/jpeg;base64,${readFileSync(join(here, '..', 'assets', 'graphics', 'google-feature-graphic-1024x500.jpg')).toString('base64')}`;
const data = JSON.stringify({ STEPS, PHASES, GO, CHAT }).replace(/</g, '\\u003c');

const page = readFileSync(join(here, 'page.html'), 'utf8')
  .replace('/*__DATA__*/null', data)
  .replace('__HERO__', hero)
  .replaceAll('__CHAT__', CHAT)
  .replaceAll('__GO__', GO);
writeFileSync(join(here, 'index.html'), page);
// small.html: the same page without the header picture, small enough to attach to an email
const small = page.replace(/<img class="hero"[^>]*>\n?/, '').replace(/^[ \t]+/gm, '');
writeFileSync(join(here, 'small.html'), small);

// ---------- email ----------
const esc = (t) => String(t).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const btn = (u, t, bg = '#1e1540', fg = '#ffffff') => `<a href="${esc(u)}" style="display:inline-block;background:${bg};color:${fg};text-decoration:none;font-weight:700;padding:10px 14px;border-radius:10px;margin:0 6px 6px 0;font-size:14px">${esc(t)}</a>`;
const PAGE_URL = process.env.SIMPLE_URL || '';
const o = [];
o.push('<!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head>');
o.push('<body style="margin:0;padding:0;background:#05010f"><div style="max-width:640px;margin:0 auto;padding:20px 14px;font-family:Arial,Helvetica,sans-serif;font-size:16px;line-height:1.5;color:#f3efff;background:#05010f">');
o.push('<h1 style="font-size:26px;line-height:1.15;margin:0 0 6px;color:#39ff9c">Alien Protocol on Google Play</h1>');
o.push('<p style="margin:0 0 14px;color:#bdb4d8">12 steps from today to live. About 3 to 4 weeks, mostly waiting on Google.</p>');
if (PAGE_URL) o.push(`<p style="margin:0 0 6px">${btn(PAGE_URL, 'Open the checklist (tick boxes)', '#39ff9c', '#03140b')}</p>`);
o.push(`<p style="margin:0 0 6px">${btn(CHAT, 'Open your Claude chat')}${btn(GO, 'Open the Go Live page')}</p>`);
o.push('<p style="margin:0 0 18px;color:#bdb4d8;font-size:14px">The attached file Alien-Sudoku-Google-Play-Checklist.html is the same checklist: save it to your desktop and double-click it to open it in your browser.</p>');
o.push('<p style="margin:0 0 6px;font-weight:700">How long it takes</p>');
for (const p of PHASES) o.push(`<p style="margin:0 0 4px;font-size:14px;color:#bdb4d8"><b style="color:#ffd36b">${esc(p.t)}</b> · ${esc(p.s)}</p>`);
STEPS.forEach((s, i) => {
  o.push('<div style="background:#120a2a;border:1px solid #2b1f52;border-radius:14px;padding:14px 16px;margin:16px 0 0">');
  o.push(`<p style="margin:0;font-size:18px;font-weight:700;color:#ffffff"><span style="color:#39ff9c">${i + 1}.</span> ${esc(s.t)}${s.opt ? ' <span style="font-size:12px;color:#241500;background:#ffd36b;border-radius:99px;padding:2px 8px">Optional</span>' : ''}</p>`);
  o.push(`<p style="margin:2px 0 8px;font-size:13px;color:#bdb4d8">${esc(s.time)} · ${esc(s.where)}${s.cost ? ` · <b style="color:#ffd36b">${esc(s.cost)}</b>` : ''}</p>`);
  o.push(`<p style="margin:0 0 8px;color:#d6cff0">${esc(s.why)}</p>`);
  o.push('<ol style="margin:0 0 10px;padding-left:22px">' + s.do.map((d) => `<li style="margin:0 0 4px">${esc(d)}</li>`).join('') + '</ol>');
  if (s.copy) o.push(`<p style="margin:0 0 8px;font-size:14px">Copy: <b style="color:#39ff9c">${esc(s.copy)}</b></p>`);
  if (s.links?.length) o.push(`<p style="margin:0 0 4px">${s.links.map((l) => btn(l.u, l.t)).join('')}</p>`);
  if (s.tell) o.push(`<p style="margin:6px 0 0;font-size:14px;color:#bdb4d8">Tell Claude: <span style="color:#39ff9c">"${esc(s.tell.endsWith('…') ? s.tell : s.tell + '…')}"</span></p>`);
  o.push(`<p style="margin:6px 0 0;font-size:13px"><a href="${esc(`${GO}#${s.go}`)}" style="color:#5ff0ff">Long version: Go Live step ${esc(s.go.toUpperCase())}</a></p>`);
  o.push('</div>');
});
o.push('<p style="margin:22px 0 0;font-size:14px;color:#bdb4d8">Stuck on any screen? Open your Claude chat, say which step you\'re on and add a screenshot. Never type a password or key file on a web page, only in the Claude chat.</p>');
o.push('</div></body></html>');
writeFileSync(join(here, 'email.html'), o.join('\n') + '\n');
console.log(`index.html ${(page.length / 1024).toFixed(0)} KB, small.html ${(small.length / 1024).toFixed(0)} KB, email.html: ${STEPS.length} steps${PAGE_URL ? ', page link ' + PAGE_URL : ''}`);
