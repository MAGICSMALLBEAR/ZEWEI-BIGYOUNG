// mobile/chart_list_test.mjs - 命例清單整批辨識單元測試（與 flutter_app/test/chart_list_parser_test.dart 對應）；資料全為虛構
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const L = require('./chart_list.js');
const I = require('./chart_import.js');

let fails = 0;
function assert(cond, msg) {
  if (!cond) { console.error('FAIL:', msg); fails++; }
}
const eq = (a, b, msg) => assert(JSON.stringify(a) === JSON.stringify(b), msg + '：得到 ' + JSON.stringify(a) + '，應為 ' + JSON.stringify(b));
const ymd = (r) => (r.date ? L.ymd(r.date) : '');
const brief = (r) => [r.name, r.gender, ymd(r), L.timeText(r), r.note];

console.log('--- 測試命例清單整批辨識 (ChartList) ---');

{ // 截圖抄寫的各種變形（與 Dart 共用 app/fixtures/chart_list_cases.json）
  const fs = require('node:fs');
  const { cases } = JSON.parse(fs.readFileSync(new URL('../app/fixtures/chart_list_cases.json', import.meta.url), 'utf8'));
  for (const c of cases) {
    const r = L.parseLine(c.line);
    const got = { name: r.name, gender: r.gender, date: r.date ? L.ymd(r.date) : null, time: L.timeText(r), note: r.note };
    for (const [k, v] of Object.entries(c.expect)) {
      if (k === 'notesHas') v.forEach((w) => assert(r.notes.join('；').includes(w), c.line + ' 的說明應含「' + w + '」：' + r.notes.join('；')));
      else eq(got[k], v, c.line + ' 的 ' + k);
    }
  }
  console.log('  抄寫變形 ' + cases.length + ' 例');
}

{ // 貼上文字逐列解析
  eq(brief(L.parseLine('範例甲 男 1933年7月10日 6:0 無')), ['範例甲', '男', '1933-07-10', '06:00', ''], '文墨天機清單的寫法');
  assert(L.ok(L.parseLine('範例甲 男 1933年7月10日 6:0 無')), '文墨天機清單的寫法應可帶入');
  eq(brief(L.parseLine('2030年運 女 2025年1月29日 0:12 無')).slice(0, 4), ['2030年運', '女', '2025-01-29', '00:12'], '姓名含數字與「年」');
  eq(brief(L.parseLine('測試乙\t女\t1980/8/24\t16:30\t好友')), ['測試乙', '女', '1980-08-24', '16:30', '好友'], 'Tab 分隔與備註');
  eq(brief(L.parseLine('丙,男,民國79年7月12日,下午4:56,')).slice(0, 4), ['丙', '男', '1990-07-12', '16:56'], '逗號分隔、民國年、下午');
  eq(brief(L.parseLine('戊己　女　１９９２年４月２日　１６：００')).slice(0, 4), ['戊己', '女', '1992-04-02', '16:00'], '全形字');

  const lunar = L.parseLine('丁 坤造 農曆 1990年閏五月二十日 寅時');
  eq([lunar.gender, ymd(lunar), L.timeText(lunar)], ['女', '1990-07-12', '04:00'], '明寫農曆才換算，只有時辰填代表時間');
  assert(lunar.notes.join('').includes('已換算') && lunar.notes.join('').includes('代表時間'), '農曆與時辰要提醒');

  const bad = L.parseLine('庚 男 2001年2月30日 1:30');
  assert(L.problems(bad).includes('缺國曆日期'), '不存在的日期要標出');
  eq(L.problems(L.parseLine('辛 男')), ['缺國曆日期'], '沒有日期');
  const noGender = L.parseLine('壬 1990年1月1日 8:00');
  eq(L.problems(noGender), ['缺性別'], '沒有性別');
  eq(L.toCsv([bad, L.parseLine('辛 男'), noGender]).trim().split('\r\n').length, 1, '有問題的列不帶入 CSV');

  const noTime = L.parseLine('癸 女 1975年3月3日');
  eq([L.ok(noTime), L.timeText(noTime)], [true, ''], '沒有時間時匯入為時辰不詳');

  eq(L.parseText('姓名 性別 生辰 備註\n\n甲 男 1990年1月1日 8:00 無\n乙 女 1991年2月2日 9:00 無\n').map((r) => r.name), ['甲', '乙'], '跳過表頭與空行');
}

{ // AI 照抄結果
  const a = L.parseAiJson('```json\n{"rows": [' +
    '{"name": "甲乙", "gender": "男", "birth": "1987年6月15日 12:37", "note": "無", "unsure": []},' +
    '{"name": "丙丁", "gender": "女", "birth": "1970年9月23日 2:30", "note": "", "unsure": ["name", "其他"]},' +
    '{"name": "", "gender": "", "birth": "", "note": ""}' +
    '], "unreadable": "最後一列被裁到"}\n```');
  eq(a.rows.length, 2, 'AI 列數');
  eq(brief(a.rows[0]), ['甲乙', '男', '1987-06-15', '12:37', ''], 'AI 第一列');
  eq(a.rows[1].unsure, ['name'], 'AI 不確定欄位');
  eq(a.unreadable, '最後一列被裁到', 'AI unreadable');
  let threw = false;
  try { L.parseAiJson('看不懂'); } catch (_) { threw = true; }
  assert(threw, '不是 JSON 時丟出錯誤');
}

{ // 合併與 CSV
  const a = L.parseText('甲 男 1990年1月1日 8:00\n乙 女 1991年2月2日 9:00');
  const b = L.parseText('乙 女 1991年2月2日 9:00\n丙 男 1992年3月3日 10:00');
  const m = L.merge(a, b);
  eq([m.rows.map((r) => r.name), m.dropped], [['甲', '乙', '丙'], 1], '多張截圖重疊的列只留一筆');

  const rows = L.parseText('甲 男 1990年1月1日 8:00 同事\n乙 女 1991年2月2日\n丙 男 1992年3月3日 10:00');
  rows[0].category = '朋友';
  rows[0].note = '同事, "老"朋友';
  rows[2].selected = false;
  const csv = L.toCsv(rows);
  const lines = csv.trim().split('\r\n');
  eq(lines[0], I.template.split('\r\n')[0], 'CSV 標題列與匯入範本一致');
  eq(lines.slice(1), ['甲,1990-01-01,08:00,男,,,,,朋友,截圖匯入,"同事, ""老""朋友"', '乙,1991-02-02,,女,,,,,其他,截圖匯入,'], 'CSV 內容');
  const plan = I.preview(csv, [], () => null);
  eq(plan.map((e) => e.error || null), [null, null], 'CSV 可直接匯入');
  eq([plan[1].record.hourUnknown, plan[0].record.category, plan[0].record.notes], [true, '朋友', '同事, "老"朋友'], '匯入後的欄位');
}

{ // 確認表手動輸入
  eq(L.ymd(L.parseYmd('2001/2/28')), '2001-02-28', '日期斜線');
  eq(L.parseYmd('2001-02-30'), null, '不存在的日期');
  eq(L.parseHm('7:5'), [7, 5], '時間');
  eq(L.parseHm('24:00'), null, '超出範圍的時間');
}

{ // App 與 PWA 的看圖指示逐字相同
  const dart = require('node:fs').readFileSync(new URL('../flutter_app/lib/chart_list_parser.dart', import.meta.url), 'utf8');
  const m = /const chartListAiPrompt = '''([\s\S]*?)''';/.exec(dart);
  assert(m && m[1] === L.LIST_AI_PROMPT, 'App 與 PWA 的命例清單 AI 看圖指示應逐字相同');
}

if (fails) {
  console.error(`\n${fails} 項失敗`);
  process.exit(1);
}
console.log('PASS: 所有 ChartList 命例清單整批辨識測試全部通過！');
