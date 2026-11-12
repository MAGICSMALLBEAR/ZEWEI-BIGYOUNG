/* 離線快取：第一次載入後即可飛航模式使用 */
const CACHE = 'ziwei-v19';  // v19：飛星連線與箭頭樣式、飛化總表、流年快捷鍵
const ASSETS = ['./', './index.html', './ziwei.js', './kb.js', './patterns.js', './topics.js', './teachers.js', './app.js', './share.js', './extra.js', './lectures.js', './shensha.js', './fortune_curve.js', './divination.js', './tools.js', './zeri.js', './bazi.js', './prefs.js', './flying.js',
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
