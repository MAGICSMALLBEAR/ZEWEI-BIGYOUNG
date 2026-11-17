/* 離線快取：第一次載入後即可飛航模式使用 */
const CACHE = 'ziwei-v35';  // 多輪 AI 對話＋合盤 AI＋進階定盤與事件日誌打通
const ASSETS = ['./', './index.html', './ziwei.js', './kb.js', './patterns.js', './topics.js', './overlay_rules.js', './teachers.js', './app.js', './share.js', './extra.js', './lectures.js', './shensha.js', './fortune_curve.js', './divination.js', './tools.js', './zeri.js', './almanac.js', './almanac.json', './bazi.js', './prefs.js', './chart_text.js', './unknown_hour.js', './flying.js', './learn.js', './backup.js', './cards.js', './health.js', './calendar.js', './daily.js', './link.js', './qrcode.js', './cities.js', './cities.json', './career.js', './natal_topics.js', './natal.js', './ai_context.js', './lecture_pages.json',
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
