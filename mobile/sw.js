/* 離線快取：第一次載入後即可飛航模式使用 */
const CACHE = 'ziwei-v20';  // v20：講義原文與影片跳播、課程收藏筆記、全文搜尋、AI 助教
const ASSETS = ['./', './index.html', './ziwei.js', './kb.js', './patterns.js', './topics.js', './teachers.js', './app.js', './share.js', './extra.js', './lectures.js', './shensha.js', './fortune_curve.js', './divination.js', './tools.js', './zeri.js', './bazi.js', './prefs.js', './flying.js', './learn.js', './lecture_pages.json',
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
