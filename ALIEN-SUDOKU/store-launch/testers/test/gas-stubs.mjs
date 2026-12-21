// In-memory stand-ins for the Google Apps Script services Code.gs uses, so the whole
// pipeline (sign-up, links, daily run) can be tested in node. Not a full emulator:
// only the calls Code.gs makes.
import { readFileSync } from 'node:fs';
import { randomUUID } from 'node:crypto';
import vm from 'node:vm';

const CODE = readFileSync(new URL('../apps-script/Code.gs', import.meta.url), 'utf8');

export function loadScript({ props = {}, quota = 100, start = Date.UTC(2026, 11, 22, 10) } = {}) {
  const env = {
    clock: start,
    outbox: [],
    quota,
    props: { ...props },
    cache: new Map(),
    triggers: [],
    sheets: new Map(),
  };

  const makeSheet = (name) => {
    const data = [];
    const width = () => data.reduce((m, r) => Math.max(m, r.length), 0);
    const cell = (r, c) => { while (data.length < r) data.push([]); const row = data[r - 1]; while (row.length < c) row.push(''); return row; };
    const range = (r, c, nr = 1, nc = 1) => ({
      setValue(v) { cell(r, c)[c - 1] = v; return this; },
      setValues(vals) { vals.forEach((row, i) => row.forEach((v, j) => { cell(r + i, c + j)[c + j - 1] = v; })); return this; },
      setFontWeight() { return this; },
      setNumberFormat() { return this; },
    });
    return {
      name, data,
      getLastRow: () => data.length,
      getMaxRows: () => 1000,
      appendRow(arr) { data.push([...arr]); },
      setFrozenRows() {},
      getRange: range,
      getDataRange: () => ({ getValues: () => (data.length ? data : [[]]).map((r) => { const w = width(); const c = [...r]; while (c.length < w) c.push(''); return c; }) }),
      deleteRow(r) { data.splice(r - 1, 1); },
    };
  };
  const ss = {
    getId: () => 'sheet-1',
    getSheetByName: (n) => env.sheets.get(n) || null,
    insertSheet: (n) => { const s = makeSheet(n); env.sheets.set(n, s); return s; },
  };

  const ctx = {
    console: { log() {}, error() {}, warn() {} },
    SpreadsheetApp: { openById: () => ss, getActiveSpreadsheet: () => ss },
    LockService: { getScriptLock: () => ({ waitLock() {}, releaseLock() {} }) },
    CacheService: { getScriptCache: () => ({ get: (k) => (env.cache.has(k) ? env.cache.get(k) : null), put: (k, v) => env.cache.set(k, v) }) },
    PropertiesService: { getScriptProperties: () => ({
      getProperty: (k) => (k in env.props ? env.props[k] : null),
      setProperty: (k, v) => { env.props[k] = String(v); },
    }) },
    MailApp: {
      sendEmail(o) { if (env.quota <= 0) throw new Error('quota'); env.quota--; env.outbox.push({ ...o, at: env.clock }); },
      getRemainingDailyQuota: () => env.quota,
    },
    Utilities: { getUuid: () => randomUUID() },
    ContentService: {
      MimeType: { JSON: 'json' },
      createTextOutput: (s) => ({ content: s, setMimeType() { return this; } }),
    },
    ScriptApp: {
      getProjectTriggers: () => env.triggers.slice(),
      deleteTrigger: (t) => { env.triggers.splice(env.triggers.indexOf(t), 1); },
      newTrigger: (fn) => {
        const t = { getHandlerFunction: () => fn };
        const b = { timeBased: () => b, everyDays: () => b, atHour: () => b, create: () => { env.triggers.push(t); return t; } };
        return b;
      },
    },
    __now: () => env.clock,
  };
  vm.createContext(ctx);
  vm.runInContext('Date.now = function () { return __now(); };', ctx);
  vm.runInContext(CODE, ctx, { filename: 'Code.gs' });

  const api = {
    ctx, env,
    advanceDays(n) { env.clock += n * 86400000; },
    advanceMs(ms) { env.clock += ms; },
    post(body) { return JSON.parse(ctx.doPost({ postData: { contents: JSON.stringify(body), type: 'text/plain' }, parameter: {} }).content); },
    get(a, t) { return JSON.parse(ctx.doGet({ parameter: { a, t } }).content); },
    mailTo(addr) { return env.outbox.filter((m) => m.to === addr); },
    tokenFrom(mail, kind) { const m = mail.body.match(new RegExp(`[?&]${kind}=([0-9a-f-]{36})`)); return m && m[1]; },
    rows() { const s = env.sheets.get('Testers'); return s ? s.data.slice(1) : []; },
  };
  return api;
}
