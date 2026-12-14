// Fills the Google Play kit folder (the repository's "Monkey See Monkey Do"
// folder) with the parts that live elsewhere in the project, so they are
// always the current version:
//   03-store-listing   text from release/00-shared/store-text.md
//   04-graphics        icon, feature graphic and screenshots from release/00-shared
//   02-app-bundle      the newest Android App Bundle (.aab), if one is built
//   06-in-app-products the product list from docs/store-products.csv
// The guides and answer sheets in that folder are written by hand.
//   node scripts/make_play_folder.mjs
import { readFileSync, writeFileSync, mkdirSync, copyFileSync, readdirSync, existsSync, rmSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const kit = join(root, '..', '..', 'Monkey See Monkey Do');
const cfg = JSON.parse(readFileSync(join(root, 'release/config.json'), 'utf8'));
const made = [];
const out = (rel, text) => { const f = join(kit, rel); mkdirSync(dirname(f), { recursive: true }); writeFileSync(f, text); made.push(rel); };
const copy = (from, rel) => { const f = join(kit, rel); mkdirSync(dirname(f), { recursive: true }); copyFileSync(from, f); made.push(rel); };

// ---------------------------------------------------------------- store listing text
const storeText = readFileSync(join(root, 'release/00-shared/store-text.md'), 'utf8');
const field = (name) => {
  const m = storeText.match(new RegExp('### ' + name + ' \\(limit (\\d+)\\)\\n```\\n([\\s\\S]*?)\\n```'));
  if (!m) throw new Error(`store-text.md has no field ${name}`);
  const text = m[2];
  if ([...text].length > Number(m[1])) throw new Error(`${name} is ${[...text].length} characters, over its limit of ${m[1]}`);
  return { text, limit: Number(m[1]) };
};
const listing = [
  ['play-title', '03-store-listing/1-app-name.txt'],
  ['play-short', '03-store-listing/2-short-description.txt'],
  ['play-description', '03-store-listing/3-full-description.txt'],
  ['whats-new', '03-store-listing/4-release-notes.txt'],
];
const counts = [];
for (const [name, rel] of listing) {
  const { text, limit } = field(name);
  out(rel, text + '\n');
  counts.push(`${rel.split('/')[1]}: ${[...text].length} of ${limit} characters`);
}
out('03-store-listing/character-counts.txt', counts.join('\n') + '\n');
out('03-store-listing/5-contact-details.txt', [
  `Email address (shown publicly): ${cfg.supportEmail || '(not set yet: release/config.json supportEmail)'}`,
  `Website: ${cfg.betaUrl}`,
  `Privacy policy: ${cfg.privacyUrl}`,
  `Support page: ${cfg.supportUrl}`,
  `Terms of use (trader declaration): ${cfg.termsUrl}`,
].join('\n') + '\n');

// ---------------------------------------------------------------- graphics
const shared = join(root, 'release/00-shared');
copy(join(shared, 'icons/google-play-512.png'), '04-graphics/app-icon-512x512.png');
copy(join(shared, 'art/play-feature-graphic-1024x500.png'), '04-graphics/feature-graphic-1024x500.png');
for (const [from, to] of [['android-phone', 'phone'], ['android-tablet-7in', 'tablet-7-inch'], ['android-tablet-10in', 'tablet-10-inch']]) {
  const dir = join(shared, 'screenshots', from);
  rmSync(join(kit, '04-graphics', to), { recursive: true, force: true });
  if (!existsSync(dir)) { console.log(`no ${from} screenshots yet: node scripts/make_store_art.cjs ${from === 'android-phone' ? 'android' : 'tablet'}`); continue; }
  for (const f of readdirSync(dir).filter((x) => /\.(jpe?g|png)$/i.test(x)).sort()) copy(join(dir, f), `04-graphics/${to}/${f}`);
}

// ---------------------------------------------------------------- the app bundle
const aab = join(root, 'mobile/android/app/build/outputs/bundle/release/app-release.aab');
const bundleDir = join(kit, '02-app-bundle');
mkdirSync(bundleDir, { recursive: true });
for (const f of readdirSync(bundleDir).filter((x) => x.endsWith('.aab'))) rmSync(join(bundleDir, f));
if (existsSync(aab)) {
  let signed = false;
  try { signed = /META-INF\/[^\s/]+\.(RSA|EC|DSA)\b/.test(execFileSync('unzip', ['-l', aab], { encoding: 'utf8' })); } catch { /* unzip missing: treat as unsigned */ }
  copy(aab, `02-app-bundle/monkey-see-monkey-do-${cfg.version}-build${cfg.build}${signed ? '' : '-unsigned'}.aab`);
} else {
  console.log('no app bundle yet: build it with  cd mobile && npm run android:release');
}

// ---------------------------------------------------------------- in-app products
const csv = readFileSync(join(root, 'docs/store-products.csv'), 'utf8').trim().split('\n');
const parse = (line) => [...line.matchAll(/"([^"]*)"|([^,]+)/g)].map((m) => m[1] ?? m[2]);
const header = parse(csv[0]);
const rows = csv.slice(1).map((l) => Object.fromEntries(parse(l).map((v, i) => [header[i], v])));
const q = (v) => `"${String(v).replaceAll('"', '""')}"`;
const lines = ['Product ID,Name,Description,US price (USD),Purchase option ID,In the game'];
for (const r of rows) {
  const kind = r.google_type.includes('non-consumable') ? 'bought once, restorable' : 'can be bought again';
  lines.push([r.product_id, r.name, r.description, r.usd_price, 'buy', kind].map(q).join(','));
}
out('06-in-app-products/products.csv', lines.join('\n') + '\n');

console.log(`Google Play kit updated (${made.length} files):\n  ${kit}`);
