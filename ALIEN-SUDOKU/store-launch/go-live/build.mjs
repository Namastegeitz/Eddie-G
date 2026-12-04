#!/usr/bin/env node
/* Builds the Go Live page: steps.mjs (+ ../listing/listing.json) into page.html -> index.html.

   node build.mjs [artifact-url]
   The artifact url (https://claude.ai/artifact/…) makes "Copy a link to this step" give a full link. */
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { STEPS, TRACKS } from './steps.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const CHAT = 'https://claude.ai/code/session_01QbbmFKRNJTBH2f6MDSenmD';
const url = process.argv[2] || readArtUrl();

// Checks: unique ids, known tracks, needs point at real steps, every link is https.
const ids = new Set();
const problems = [];
for (const s of STEPS) {
  if (ids.has(s.id)) problems.push(`duplicate id ${s.id}`);
  ids.add(s.id);
  if (!TRACKS.some((t) => t.id === s.track)) problems.push(`${s.id}: unknown track ${s.track}`);
  if (!s.todo?.length) problems.push(`${s.id}: no todo`);
  for (const l of s.links || []) {
    if (!/^(https:\/\/|\{)/.test(l.u)) problems.push(`${s.id}: link not https: ${l.u}`);
    if (/^\{/.test(l.u) && !l.fb) problems.push(`${s.id}: link ${l.t} needs a fallback`);
  }
  for (const k of (s.send || '').match(/\{(\w+)\}/g) || []) {
    if (!STEPS.some((x) => (x.inputs || []).some((f) => `{${f.k}}` === k))) problems.push(`${s.id}: ${k} is not an input`);
  }
}
for (const s of STEPS) for (const n of s.needs || []) if (!ids.has(n)) problems.push(`${s.id}: needs unknown ${n}`);
if (problems.length) { console.error(problems.join('\n')); process.exit(1); }

const data = JSON.stringify({ TRACKS, STEPS, CHAT }).replace(/</g, '\\u003c');
const page = readFileSync(join(here, 'page.html'), 'utf8')
  .replace('/*__DATA__*/null', data)
  .replace('__ART_URL__', url && url.startsWith('https://') ? url : '');
writeFileSync(join(here, 'index.html'), page);
console.log(`index.html: ${STEPS.length} steps in ${TRACKS.length} tracks, ${(page.length / 1024).toFixed(0)} KB${url ? `, links to ${url}` : ''}`);

function readArtUrl() {
  try { return JSON.parse(readFileSync(join(here, 'artifact.json'), 'utf8')).url; } catch { return ''; }
}
