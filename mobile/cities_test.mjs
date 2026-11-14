// 離線城市表：搜尋與 Flutter 版對跑（app/fixtures/cities.json 由 flutter_app/tool/export_cities.dart 產生），
// 並檢查瀏覽器時區換算（Intl）的歷史日光節約。用法：node cities_test.mjs
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const C = require('./cities.js');
const X = require('./extra.js')(require('./ziwei.js'));
const read = (u) => JSON.parse(readFileSync(new URL(u, import.meta.url), 'utf8'));
const DATA = read('../app/fixtures/cities.json');
C.load(read('./cities.json'));
const app = read('../flutter_app/assets/cities.json');
const pwa = read('./cities.json');

const fails = [];
let n = 0;
const check = (ok, msg) => { n++; if (!ok) fails.push(msg); };
const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b);

check(eq(app, pwa), 'App 與 PWA 的 cities.json 應相同');
check(pwa.cities.length === DATA.count && DATA.count >= 1900, '城市數 ' + pwa.cities.length);
const exclude = new Set(Object.keys(X.PLACES));
for (const s of DATA.search) {
  const got = C.search(s.q, { exclude }).map((c) => c.key);
  check(eq(got, s.keys), '搜尋「' + s.q + '」：' + got.slice(0, 5).join(' | ') + ' ≠ ' + s.keys.slice(0, 5).join(' | '));
}
for (const k of DATA.keys) check(C.cityKey(k.q) === k.key, '正規化 ' + k.q + '：' + C.cityKey(k.q) + ' ≠ ' + k.key);
for (const m of DATA.match) check((C.match(m.name, m.lon) || {}).key === (m.key || undefined), '比對 ' + m.name);

// 常見城市一定要有
['台北', '高雄', '香港', '澳門', '東京', '首爾', '新加坡', '吉隆坡', '洛杉磯', '紐約', '倫敦', '雪梨', '溫哥華', '上海', '北京']
  .forEach((name) => check(C.search(name).some((c) => c.name === name), '缺少 ' + name));
// 英文、去重音
check(C.search('sao paulo')[0] && C.search('sao paulo')[0].en === 'São Paulo', 'São Paulo 去重音可搜');
check(C.search('Los Angeles, US')[0].zone === 'America/Los_Angeles', '洛杉磯時區');

// 時區換算（含歷史日光節約）
const off = (z, y, m, d, h, mi) => C.zoneOffset(z, { y, m, d, h, mi });
check(off('America/Los_Angeles', 1990, 7, 12, 4, 56) === -420, '洛杉磯 1990 夏令 UTC−7');
check(off('America/Los_Angeles', 1990, 1, 12, 4, 56) === -480, '洛杉磯 1990 冬 UTC−8');
check(off('Asia/Taipei', 1979, 7, 15, 12, 0) === 540, '台北 1979 夏令 UTC+9');
check(off('Asia/Taipei', 2000, 7, 15, 12, 0) === 480, '台北 2000 UTC+8');
check(off('Europe/London', 1970, 1, 15, 12, 0) === 60, '倫敦 1970 英國標準時間 UTC+1');
check(off('Asia/Kolkata', 2000, 1, 1, 0, 0) === 330, '印度 UTC+5:30');
check(off('Asia/Kathmandu', 2000, 1, 1, 0, 0) === 345, '尼泊爾 UTC+5:45');
check(off('Australia/Sydney', 2020, 1, 15, 12, 0) === 660, '雪梨 1 月夏令 UTC+11');
check(C.linkPlaceOf(C.search('洛杉磯')[0].key).zone === 'America/Los_Angeles', '城市鍵 → 連結地點');

if (fails.length) {
  console.log('FAIL ' + fails.length + ' / ' + n);
  fails.slice(0, 20).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 離線城市表 ' + n + ' 項（' + pwa.cities.length + ' 個城市，搜尋與 Flutter 版一致）');
