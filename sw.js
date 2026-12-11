// Shidoku service worker.
// The page itself is fetched network-first, so a new release shows up on the next
// normal load (no hard refresh). The cache is only the offline fallback.
// Bump CACHE on every release: that also tells open copies of the game to offer a refresh.
const CACHE = 'shidoku-v11';
const SHELL = ['./', './index.html', './manifest.webmanifest', './icon-192.png', './icon-512.png', './icon-180.png',
  './fonts/fredoka-latin-500-normal.woff2', './fonts/fredoka-latin-600-normal.woff2',
  './fonts/nunito-latin-400-normal.woff2', './fonts/nunito-latin-700-normal.woff2', './fonts/nunito-latin-800-normal.woff2'];

self.addEventListener('install', e => {
  // cache:'reload' skips the browser's HTTP cache so the new shell is really new.
  e.waitUntil(caches.open(CACHE)
    .then(c => c.addAll(SHELL.map(u => new Request(u, {cache: 'reload'}))))
    .then(() => self.skipWaiting()));
});

self.addEventListener('activate', e => {
  e.waitUntil(caches.keys()
    .then(keys => Promise.all(keys.filter(k => k !== CACHE).map(k => caches.delete(k))))
    .then(() => self.clients.claim()));
});

function isPage(req) {
  if (req.mode === 'navigate') return true;
  const p = new URL(req.url).pathname;
  return p.endsWith('/') || p.endsWith('.html') || p.endsWith('.webmanifest');
}

self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET' || new URL(req.url).origin !== self.location.origin) return;

  if (isPage(req)) {
    // Network first, revalidating past the HTTP cache; fall back to the cached copy offline.
    e.respondWith((async () => {
      const c = await caches.open(CACHE);
      try {
        const r = await fetch(req, {cache: 'no-cache'});
        if (r && r.ok) c.put(req, r.clone());
        return r;
      } catch (err) {
        return (await c.match(req, {ignoreSearch: true})) || (await c.match('./index.html')) || Response.error();
      }
    })());
    return;
  }

  // Icons and other static files: serve from cache, refresh in the background.
  e.respondWith((async () => {
    const c = await caches.open(CACHE);
    const hit = await c.match(req);
    const net = fetch(req).then(r => { if (r && r.ok) c.put(req, r.clone()); return r; }).catch(() => hit);
    return hit || net;
  })());
});
