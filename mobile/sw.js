/* 離線快取：第一次載入後即可飛航模式使用 */
const CACHE = 'ziwei-v18';  // v18：顯示設定（字級、字型、深色、宮名、中宮）、四柱與節氣
const ASSETS = ['./', './index.html', './ziwei.js', './kb.js', './patterns.js', './topics.js', './teachers.js', './app.js', './share.js', './extra.js', './lectures.js', './shensha.js', './fortune_curve.js', './divination.js', './tools.js', './zeri.js', './bazi.js', './prefs.js',
                './manifest.webmanifest', './icon-180.png', './icon-512.png'];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(CACHE).then((c) => c.addAll(ASSETS)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (e) => {
  e.waitUntil(caches.keys().then((keys) =>
    Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k)))
  ).then(() => self.clients.claim()));
});

self.addEventListener('fetch', (e) => {
  if (e.request.method !== 'GET') return;
  e.respondWith(
    caches.match(e.request).then((hit) => hit || fetch(e.request).then((res) => {
      const copy = res.clone();
      caches.open(CACHE).then((c) => c.put(e.request, copy)).catch(() => {});
      return res;
    }).catch(() => caches.match('./index.html')))
  );
});
