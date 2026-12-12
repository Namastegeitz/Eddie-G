// Pass-through service worker for the game folder. It has no fetch handler,
// so every request goes to the network as usual; it exists so the broader
// offline worker at the site root doesn't serve stale copies of the game.
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (e) => e.waitUntil(self.clients.claim()));
