'use strict';

// STELLAR POS app-shell cache. Business data remains in Hive/IndexedDB.
// This worker caches only same-origin application resources; Firebase and
// other remote API traffic is deliberately left to the browser/network.
const CACHE_PREFIX = 'stellar-pos-app-shell-';
const CACHE_NAME = CACHE_PREFIX + 'v1';
const CORE_ASSETS = [
  './',
  './index.html',
  './flutter_bootstrap.js',
  './flutter.js',
  './manifest.json',
  './favicon.png',
  './icons/Icon-192.png',
  './icons/Icon-512.png',
];

function isApplicationResource(url) {
  if (url.origin !== self.location.origin) return false;
  const path = url.pathname;
  if (/\/(__|api|identitytoolkit|securetoken|googleapis)(\/|$)/i.test(path)) {
    return false;
  }
  return path.endsWith('/index.html') ||
    path.endsWith('/flutter_bootstrap.js') ||
    path.endsWith('/flutter.js') ||
    path.endsWith('/main.dart.js') ||
    path.endsWith('/manifest.json') ||
    path.endsWith('/favicon.png') ||
    path.includes('/assets/') ||
    path.includes('/canvaskit/') ||
    path.includes('/icons/');
}

async function networkFirst(request, fallbackRequest) {
  const cache = await caches.open(CACHE_NAME);
  try {
    // Revalidate on each online visit so a deployment is not hidden behind
    // an old Cache Storage entry. The browser HTTP cache remains server-managed.
    const freshRequest = new Request(request, { cache: 'no-store' });
    const response = await fetch(freshRequest);
    if (response && response.ok && response.type !== 'opaque') {
      await cache.put(request, response.clone());
    }
    return response;
  } catch (error) {
    const cached = await cache.match(request) ||
      (fallbackRequest ? await cache.match(fallbackRequest) : null);
    if (cached) return cached;
    throw error;
  }
}

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE_NAME);
    await cache.addAll(CORE_ASSETS.map((asset) =>
      new Request(new URL(asset, self.registration.scope), { cache: 'reload' })
    ));
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const names = await caches.keys();
    await Promise.all(names
      .filter((name) => name.startsWith(CACHE_PREFIX) && name !== CACHE_NAME)
      .map((name) => caches.delete(name)));
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (!isApplicationResource(url)) return;

  if (request.mode === 'navigate') {
    event.respondWith(networkFirst(request, new URL('./index.html', self.registration.scope).href));
    return;
  }

  event.respondWith(networkFirst(request));
});
