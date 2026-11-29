// Builds dist/www: the version you host on the web and that the phone apps load.
//   - one bundled, minified script (app.js) older phone browsers can run
//   - minified styles, fonts, icons, manifest and the offline service worker
//   node scripts/build_web.mjs
import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync, mkdirSync, rmSync, cpSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const out = join(root, 'dist', 'www');
// iPhone iOS 14.5+ Safari, Android Chrome / WebView 87+ (2020 onwards)
const TARGET = 'es2020,chrome87,safari14,firefox78';
const esbuild = (args) => execFileSync('npx', ['--yes', 'esbuild@0.24.2', ...args, '--minify', `--target=${TARGET}`, '--legal-comments=none', '--log-level=warning'], { stdio: 'inherit' });

rmSync(out, { recursive: true, force: true });
mkdirSync(join(out, 'css'), { recursive: true });
esbuild([join(root, 'js/main.js'), '--bundle', '--format=iife', `--outfile=${join(out, 'app.js')}`]);
esbuild([join(root, 'css/app.css'), `--outfile=${join(out, 'css/app.css')}`]);
cpSync(join(root, 'assets'), join(out, 'assets'), { recursive: true });
cpSync(join(root, 'manifest.webmanifest'), join(out, 'manifest.webmanifest'));
cpSync(join(root, 'sw.js'), join(out, 'sw.js'));
cpSync(join(root, 'mobile', 'update-webview.html'), join(out, 'update-webview.html'));

let html = readFileSync(join(root, 'index.html'), 'utf8');
html = html.replace('<script type="module" src="js/main.js"></script>', '<script src="app.js" defer></script>');
if (!html.includes('src="app.js"')) throw new Error('index.html: could not swap in app.js');
writeFileSync(join(out, 'index.html'), html);
execFileSync('node', [join(root, 'scripts/build_sw.mjs'), out], { stdio: 'inherit' });

const kb = (f) => (readFileSync(join(out, f)).length / 1024).toFixed(0) + ' KB';
console.log(`dist/www ready: app.js ${kb('app.js')}, css ${kb('css/app.css')}`);
