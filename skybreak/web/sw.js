// Offline play: fresh files when there is a connection, the saved copy when there is not.
const C = 'skybreak', F = ['./', 'game.js', 'gl.js', 'input.js', 'sim.js', 'levels.json', 'runner.json', 'sound.json', 'manifest.webmanifest', 'icon-192.png', 'icon-512.png', 'sound/fx.mp3', ...Array.from({ length: 10 }, (_, i) => `sound/world${i + 1}.mp3`)];
self.addEventListener('install', e => e.waitUntil(caches.open(C).then(c => c.addAll(F)).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET' || new URL(e.request.url).origin !== location.origin) return;
  e.respondWith(fetch(e.request).then(r => { if (r.status === 200) { const k = r.clone(); caches.open(C).then(c => c.put(e.request, k)); } return r; }).catch(() => caches.match(e.request, { ignoreSearch: true })));
});
