// Jaga Pengingat — service worker: notifikasi push & bisa dibuka saat offline.
const CACHE = 'jaga-pengingat-v1';
const HOME = '/pengingat/';

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(CACHE).then((c) => c.addAll([HOME, HOME + 'icon-192.png', HOME + 'manifest.webmanifest'])).catch(() => {}));
  self.skipWaiting();
});
self.addEventListener('activate', (e) => {
  e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== CACHE).map((k) => caches.delete(k)))).then(() => self.clients.claim()));
});

// Halaman utama: ambil versi terbaru, kalau offline pakai salinan terakhir
self.addEventListener('fetch', (e) => {
  const u = new URL(e.request.url);
  if (e.request.mode !== 'navigate' || u.origin !== location.origin || (u.pathname !== HOME && u.pathname !== HOME + 'index.html')) return;
  e.respondWith(fetch(e.request).then((r) => {
    const copy = r.clone();
    caches.open(CACHE).then((c) => c.put(HOME, copy));
    return r;
  }).catch(() => caches.match(HOME)));
});

self.addEventListener('push', (e) => {
  let d = {};
  try { d = e.data ? e.data.json() : {}; } catch (_) { d = { body: e.data ? e.data.text() : '' }; }
  e.waitUntil(self.registration.showNotification(d.title || 'Jaga Pengingat', {
    body: d.body || '',
    icon: d.icon || HOME + 'icon-192.png',
    badge: d.badge || HOME + 'badge-72.png',
    tag: d.tag || undefined,
    renotify: !!d.tag,
    data: { url: d.url || HOME },
  }));
});

self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const url = (e.notification.data && e.notification.data.url) || HOME;
  e.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((list) => {
    for (const c of list) if (c.url.includes(HOME) && 'focus' in c) return c.focus();
    return self.clients.openWindow(url);
  }));
});
