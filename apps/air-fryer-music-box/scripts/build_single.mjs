// Packs the whole app into one HTML file (code, styles, fonts and icon inline):
//   dist/air-fryer-music-box.html   opens from disk or any web host, no install
//   dist/artifact/index.html        the same page, for the claude.ai artifact
//   node scripts/build_single.mjs
import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync, mkdirSync, rmSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const dist = join(root, 'dist');
mkdirSync(join(dist, 'artifact'), { recursive: true });

const tmp = join(dist, '.bundle.js');
execFileSync('npx', ['--yes', 'esbuild@0.24.2', join(root, 'js/main.js'), '--bundle', '--format=iife', '--minify', '--target=es2020,chrome87,safari14,firefox78', '--legal-comments=none', '--log-level=warning', `--outfile=${tmp}`], { stdio: 'inherit' });
const js = readFileSync(tmp, 'utf8').replace(/<\/script/gi, '<\\/script');
rmSync(tmp);

const css = readFileSync(join(root, 'css/app.css'), 'utf8')
  .replace(/url\('\.\.\/assets\/fonts\/([^']+)'\)/g, (_, f) => `url(data:font/woff2;base64,${readFileSync(join(root, 'assets/fonts', f)).toString('base64')})`);
const html = readFileSync(join(root, 'index.html'), 'utf8');
const body = html.slice(html.indexOf('<!--APP-START-->') + 16, html.indexOf('<!--APP-END-->')).trim();
const icon = `data:image/svg+xml;base64,${readFileSync(join(root, 'assets/icons/icon.svg')).toString('base64')}`;
let commit = '';
try { commit = execFileSync('git', ['rev-parse', '--short', 'HEAD'], { cwd: root }).toString().trim(); } catch { /* not a git checkout */ }

const page = `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Air Fryer Music Box</title>
<meta name="theme-color" content="#0f1013">
<meta name="color-scheme" content="dark">
<link rel="icon" href="${icon}">
<!-- Air Fryer Music Box, single-file build ${new Date().toISOString().slice(0, 10)}${commit ? ' from ' + commit : ''} -->
<style>${css}</style>
</head>
<body>
${body}
<script>window.AFMB_SINGLE_FILE = true;</script>
<script>${js}</script>
</body>
</html>
`;
writeFileSync(join(dist, 'air-fryer-music-box.html'), page);
writeFileSync(join(dist, 'artifact', 'index.html'), page);
console.log(`dist/air-fryer-music-box.html: ${(page.length / 1024).toFixed(0)} KB`);
