// Phone extras, used only where they exist:
// - inside the iOS / Android app (Capacitor): haptic taps, hide the splash
// - in a phone browser: vibration (Android Chrome), "Install app" prompt
// The Capacitor bridge is injected by the app shell, so the web build needs
// no extra libraries.

function bridge() {
  const C = window.Capacitor;
  if (!C || typeof C.nativePromise !== 'function') return null;
  const p = typeof C.getPlatform === 'function' ? C.getPlatform() : 'web';
  return p === 'web' ? null : C;
}

const hasPlugin = (C, name) => !!(C && C.PluginHeaders && C.PluginHeaders.some((h) => h.name === name));
const call = (C, plugin, method, opts = {}) => (hasPlugin(C, plugin) ? C.nativePromise(plugin, method, opts).catch(() => null) : Promise.resolve(null));

export function isIOS() {
  const ua = navigator.userAgent || '';
  return /iPad|iPhone|iPod/.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1);
}

export const isStandalone = () => window.matchMedia?.('(display-mode: standalone)').matches || navigator.standalone === true;

export function setupPlatform() {
  const C = bridge();
  const platform = C ? C.getPlatform() : 'web';
  document.documentElement.dataset.platform = platform;
  if (C) call(C, 'SplashScreen', 'hide', { fadeOutDuration: 200 });

  const canVibrate = hasPlugin(C, 'Haptics') || typeof navigator.vibrate === 'function';
  const vibrate = (kind = 'tap') => {
    if (hasPlugin(C, 'Haptics')) {
      if (kind === 'error') call(C, 'Haptics', 'notification', { type: 'ERROR' });
      else call(C, 'Haptics', 'impact', { style: 'LIGHT' });
      return;
    }
    try { navigator.vibrate?.(kind === 'error' ? [40, 40, 40] : 8); } catch { /* not allowed */ }
  };
  return { platform, native: !!C, canVibrate, vibrate };
}

// Chrome/Edge/Android: show our own Install button when the browser offers one.
export function setupInstall(button) {
  let ev = null;
  window.addEventListener('beforeinstallprompt', (e) => { e.preventDefault(); ev = e; button.hidden = false; });
  window.addEventListener('appinstalled', () => { button.hidden = true; ev = null; });
  button.addEventListener('click', async () => {
    if (!ev) return;
    ev.prompt();
    try { await ev.userChoice; } catch { /* dismissed */ }
    ev = null;
    button.hidden = true;
  });
}

// ---------------------------------------------------------------- saving files
// Hands a finished file to the person:
//  - in a Claude artifact: Claude's own download prompt (the "downloads" capability)
//  - in the iPhone / Android app: the share sheet (Save to Files, Photos, Messages...)
//  - in a browser: a normal download
let downloadsP = null;
export function claudeDownloads() {
  if (!downloadsP) {
    const use = window.claude && typeof window.claude.use === 'function' ? window.claude.use : null;
    downloadsP = use ? Promise.resolve(use.call(window.claude, 'downloads')).catch(() => null) : Promise.resolve(null);
  }
  return downloadsP;
}
export const inClaude = () => !!(window.claude && typeof window.claude.use === 'function');

function blobToBase64(blob) {
  return new Promise((ok, no) => {
    const r = new FileReader();
    r.onload = () => ok(String(r.result).split(',')[1] || '');
    r.onerror = () => no(r.error);
    r.readAsDataURL(blob);
  });
}

export async function saveFile(blob, name) {
  const dl = await claudeDownloads();
  if (dl) { await dl.save({ filename: name, data: blob }); return 'saved'; }
  if (inClaude()) throw Object.assign(new Error('Downloads aren’t available here.'), { code: 'unavailable' });
  const C = bridge();
  if (C && hasPlugin(C, 'Filesystem') && hasPlugin(C, 'Share')) {
    const r = await C.nativePromise('Filesystem', 'writeFile', { path: name, data: await blobToBase64(blob), directory: 'CACHE', recursive: true });
    try { await C.nativePromise('Share', 'share', { title: name, files: [r.uri] }); } catch (e) { if (!/cancel/i.test(String(e && e.message))) throw e; return 'cancelled'; }
    return 'shared';
  }
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = name;
  a.rel = 'noopener';
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 120000);
  return 'downloaded';
}

// Phone browsers: the system share sheet (Save Video, AirDrop, Messages...).
// Not inside Claude (its frame blocks it) and not in the phone apps (they use saveFile).
export function canShareFile(blob, name) {
  if (inClaude() || bridge() || !navigator.canShare) return false;
  try { return navigator.canShare({ files: [new File([blob], name, { type: blob.type })] }); } catch { return false; }
}
export const shareFile = (blob, name) => navigator.share({ files: [new File([blob], name, { type: blob.type })], title: name });

export function registerServiceWorker() {
  if (!('serviceWorker' in navigator) || bridge()) return;
  if (!/^https?:$/.test(location.protocol)) return;
  window.addEventListener('load', () => { navigator.serviceWorker.register('sw.js').catch(() => {}); });
}
