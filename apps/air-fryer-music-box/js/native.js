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

export function registerServiceWorker() {
  if (!('serviceWorker' in navigator) || bridge()) return;
  if (!/^https?:$/.test(location.protocol)) return;
  window.addEventListener('load', () => { navigator.serviceWorker.register('sw.js').catch(() => {}); });
}
