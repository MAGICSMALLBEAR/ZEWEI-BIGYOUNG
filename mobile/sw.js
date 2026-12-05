/* 離線快取：第一次載入後即可飛航模式使用 */
const CACHE_PREFIX = 'ziwei-' + encodeURIComponent(new URL(self.registration.scope).pathname) + '-';
const VERSION = 'v89';
const CACHE = CACHE_PREFIX + VERSION;
const ASSETS = ['./', './index.html', './escape.js', './ziwei.js', './ziwei_dart.js', './ziwei_compiled.js', './kb.js', './patterns.js', './topics.js', './overlay_rules.js', './teachers.js', './classical_encyclopedia.js', './classical_texts.js', './encyclopedia.js', './tool_menu.js', './dark_flip.js', './annotate_ui.js', './lesson_ui.js', './report_ui.js', './insight_ui.js', './app.js', './share.js', './extra.js', './lectures.js', './shensha.js', './fortune_curve.js', './tools.js', './zeri.js', './almanac.js', './almanac.json', './perpetual_calendar.js', './bazi.js', './board_themes.js', './prefs.js', './chart_text.js', './unknown_hour.js', './chart_type.js', './flying.js', './annotate.js', './lesson.js', './lesson_recording.js', './rule_hits.js', './teacher_compare.js', './usage_stats.js', './learning_path.js', './learning_path.json', './teacher_compare.json', './ai_providers.js', './learn.js', './backup_crypto.js', './backup.js', './cards.js', './health.js', './calendar.js', './daily.js', './link.js', './qrcode.js', './cities.js', './cities.json', './career.js', './natal_topics.js', './natal.js', './ai_context.js', './lecture_pages.json',
                './storage.js', './library_store.js', './auto_backup.js', './ai_ui.js', './organizer.js', './organizer_ui.js', './personal_data.js', './personal_ui.js', './chart_comparison_tools.js', './research.js', './study_marks.js', './xlsx_reader.js', './chart_import.js', './research_ui.js', './star_system.js', './relations.js', './zigua.js', './relation.js', './quiz.js', './practice.js', './jian_examples.json', './time_stack.js', './companion.js', './voice_birth.js', './chart_ocr.js', './chart_list.js',
                './images/companions/fortune_fox_alert.webp', './images/companions/fortune_fox_happy.webp', './images/companions/fortune_fox_idle.webp', './images/companions/fortune_fox_speaking.webp', './images/companions/fortune_fox_thinking.webp',
                './images/companions/golden_crow_alert.webp', './images/companions/golden_crow_happy.webp', './images/companions/golden_crow_idle.webp', './images/companions/golden_crow_speaking.webp', './images/companions/golden_crow_thinking.webp',
                './images/companions/master_gengyun_alert.webp', './images/companions/master_gengyun_happy.webp', './images/companions/master_gengyun_idle.webp', './images/companions/master_gengyun_speaking.webp', './images/companions/master_gengyun_thinking.webp',
                './images/companions/moon_rabbit_alert.webp', './images/companions/moon_rabbit_happy.webp', './images/companions/moon_rabbit_idle.webp', './images/companions/moon_rabbit_speaking.webp', './images/companions/moon_rabbit_thinking.webp',
                './images/companions/wenqu_cat_alert.webp', './images/companions/wenqu_cat_happy.webp', './images/companions/wenqu_cat_idle.webp', './images/companions/wenqu_cat_speaking.webp', './images/companions/wenqu_cat_thinking.webp',
                './images/companions/xiaogeng_alert.webp', './images/companions/xiaogeng_happy.webp', './images/companions/xiaogeng_idle.webp', './images/companions/xiaogeng_speaking.webp', './images/companions/xiaogeng_thinking.webp',
                './images/companions/xuanjia_turtle_alert.webp', './images/companions/xuanjia_turtle_happy.webp', './images/companions/xuanjia_turtle_idle.webp', './images/companions/xuanjia_turtle_speaking.webp', './images/companions/xuanjia_turtle_thinking.webp',
                './manifest.webmanifest', './icon-180.png', './icon-512.png'];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(CACHE).then((c) => c.addAll(ASSETS)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (e) => {
  e.waitUntil(caches.keys().then((keys) =>
    // 舊版 ziwei-v* 沒有 scope，保留給原部署；只管理目前部署自己的快取。
    Promise.all(keys.filter((k) => k.startsWith(CACHE_PREFIX) && k !== CACHE).map((k) => caches.delete(k)))
  ).then(() => self.clients.claim()));
});

self.addEventListener('fetch', (e) => {
  if (e.request.method !== 'GET') return;
  const url = new URL(e.request.url);
  const scope = new URL(self.registration.scope);
  if (url.origin !== scope.origin || !url.pathname.startsWith(scope.pathname)) return;
  const asset = ASSETS.some((p) => new URL(p, scope).href === url.href);
  // 節氣風景與紫微牌卡插畫：第一次看過後離線可用
  const runtimeSolar = (url.pathname.startsWith(scope.pathname + 'solar_terms/') || url.pathname.startsWith(scope.pathname + 'cards/')) && url.pathname.endsWith('.webp');
  const navigation = e.request.mode === 'navigate';
  if (!asset && !runtimeSolar && !navigation) return;
  e.respondWith(
    caches.open(CACHE).then((cache) => cache.match(e.request).then((hit) => hit || fetch(e.request).then((res) => {
      if ((asset || runtimeSolar) && res.ok && res.type !== 'opaque') e.waitUntil(cache.put(e.request, res.clone()).catch(() => {}));
      return res;
    }).catch(async () => navigation
      ? (await cache.match(new URL('./index.html', scope).href)) || Response.error()
      : Response.error())))
  );
});
