// Resonara Conductor: bridge between FLOWSMITH (the web app) and the Conductor (content script).
// FLOWSMITH posts {resonara:"page", type, payload}; the Conductor answers {resonara:"conductor", type, payload}.
(() => {
  if (window.__resonaraBridge) return;
  window.__resonaraBridge = true;
  const version = chrome.runtime.getManifest().version;
  const toPage = (type, payload) => window.postMessage({ resonara: "conductor", type, payload }, location.origin);
  let port = null, active = false, queue = [];
  function connect() {
    try { port = chrome.runtime.connect({ name: "bridge" }); } catch { port = null; return; }
    port.onMessage.addListener((m) => {
      if (m.type === "state") active = ["running", "paused"].includes(m.payload?.status);
      toPage(m.type, m.payload);
    });
    port.onDisconnect.addListener(() => {
      port = null;
      // The browser stops idle extension workers; reconnect straight away only while a run is going.
      if (active && chrome.runtime?.id) setTimeout(connect, 1000);
    });
    for (const m of queue.splice(0)) port.postMessage(m);
  }
  window.addEventListener("message", (e) => {
    if (e.source !== window || e.origin !== location.origin) return;
    const d = e.data;
    if (!d || d.resonara !== "page" || typeof d.type !== "string") return;
    const m = { type: d.type, id: d.id, payload: d.payload };
    if (!chrome.runtime?.id) return;
    if (!port) { queue.push(m); connect(); } else port.postMessage(m);
  });
  document.documentElement.dataset.resonaraConductor = version;
  connect();
  toPage("ready", { version });
})();
