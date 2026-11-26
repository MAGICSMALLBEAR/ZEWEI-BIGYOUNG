// 大量資料回歸（與 PWA mobile/bulk_regression_test.mjs 同一份 app/fixtures/bulk_regression.json）：
// CSV 兩批（1,000 列上限、與命盤庫重複的人）、重複群組、1,000 張複習卡進度衝突、長整合報告與預覽畫面。
// 複習卡與報告章節以與 PWA 相同的公式重建，基準檔只存結果與校驗碼。
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/chart_import.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/organizer.dart';
import 'package:ziwei/research_tools.dart';
import 'package:ziwei/research_ui.dart';

String _p2(int v) => v.toString().padLeft(2, '0');

/// 兩端相同的字串校驗碼（UTF-16 碼元，同 bulk_regression_test.mjs checksum）
int _checksum(String s) {
  var h = 0;
  for (final c in s.codeUnits) {
    h = (h * 31 + c) % 2147483647;
  }
  return h;
}

/// 複習卡（同 bulk_regression_test.mjs 的 card 公式）
Map<String, dynamic> _card(int k, String side) {
  final tie = k % 7 == 0;
  final later = side == 'I' ? k % 3 == 0 : k % 3 != 0;
  final at = DateTime.utc(2026).add(Duration(milliseconds: k * 3600000 + (tie || !later ? 0 : 60000)));
  return {
    'question': '第 $k 題：${side == 'L' ? '本機' : '匯入'}的問題',
    'answer': '答案' * (1 + k % 5) + (side == 'I' && k % 11 == 0 ? '（修正）' : ''),
    'source': '大耕初階班 p${k % 120}',
    'due': '2026-${_p2(1 + k % 12)}-${_p2(1 + k % 28)}',
    'streak': side == 'I' && k % 97 == 0 ? -1 : (k * (side == 'L' ? 3 : 5)) % 6,
    'mistakes': k % 4,
    'attempts': 4 + k % 9,
    'lastResult': const ['new', 'correct', 'wrong'][k % 3],
    'updatedAt': at.toIso8601String(),
    if (k % 13 == 0) 'archived': true,
    if (k % 17 == 0) 'customIntervals': const [1, 2, 5, 10],
  };
}

/// 長報告章節（同 bulk_regression_test.mjs）
final _chapters = [
  for (var k = 0; k < 60; k++) '【第 ${k + 1} 章】\n${'${'宮位、星曜與四化的整理內容。' * (40 + k % 20)}\n' * 3}',
  '  ',
  '',
];

void main() {
  final fx = jsonDecode(File('../app/fixtures/bulk_regression.json').readAsStringSync()) as Map<String, dynamic>;
  CsvPlace? resolvePlace(String p) => p == '台北' ? (id: p, name: p) : null;
  // Dart 預覽的記錄先帶暫時的 legacy: id（LibraryData.record），套用時換成 csv- id；PWA 預覽沒有，比對前拿掉
  String rec(Map r) => Organizer.canonical({...r}..removeWhere((k, v) => k == 'id' && '$v'.startsWith('legacy:')));
  String sig(Map r) => [r['name'], r['date'], r['hourUnknown'] == true ? '' : r['time'], r['gender']].join('|');

  late LibraryData lib;
  late List<CsvEntry> entries;

  setUpAll(() {
    final sw = Stopwatch()..start();
    entries = ChartImport.preview(fx['csv'] as String, [], resolvePlace);
    expect(sw.elapsedMilliseconds, lessThan(3000), reason: '1,000 列預覽太慢');
    // 同一份 CSV 裡重複的人只取第一次出現（同 PWA）
    final seen = <String>{};
    final unique = [
      for (final e in entries)
        if (e.record != null &&
            seen.add(Organizer.canonical([
              e.record!['name'],
              e.record!['date'],
              e.record!['hourUnknown'] == true ? '' : e.record!['time'],
              e.record!['gender'],
              e.record!['place'] ?? '',
            ])))
          e
    ];
    lib = LibraryData(records: []);
    ChartImport.apply(lib, unique, {});
  });

  test('CSV 第一批 1,000 列：每列結果與 PWA 相同，超過 1,000 列擋下', () {
    final p = fx['preview'] as Map;
    final valid = [
      for (final e in entries)
        if (e.record != null) [e.line, rec(e.record!), e.place?['id']]
    ];
    final errors = [for (final e in entries) if (e.record == null) e.line];
    expect(errors, p['errors']);
    expect(valid.length, (p['valid'] as List).length);
    for (var i = 0; i < valid.length; i++) {
      expect(valid[i], (p['valid'] as List)[i], reason: '第 ${valid[i][0]} 列');
    }
    final over = ['姓名,出生日期,出生時間,性別', for (var i = 0; i < 1001; i++) '人$i,1990-01-01,,男'].join('\n');
    expect(() => ChartImport.preview(over, [], resolvePlace), throwsFormatException);
  });

  test('套用後的重複群組與第二批（對照命盤庫）與 PWA 相同', () {
    final sw = Stopwatch()..start();
    final groups = ChartImport.duplicates(lib.records).map((g) => (g.map(sig).toList()..sort()).join(' / ')).toList()..sort();
    expect(sw.elapsedMilliseconds, lessThan(3000), reason: '重複掃描太慢');
    expect(groups, fx['dupGroups']);
    final second = ChartImport.preview(fx['csv2'] as String, lib.records, resolvePlace);
    expect([for (final e in second) [e.line, e.record == null ? null : rec(e.record!)]], fx['second']);
    expect(() => ChartImport.apply(lib, entries, {}), throwsFormatException, reason: '重複匯入同一批要擋下');
  });

  test('1,000 張複習卡進度衝突：保留本機／以匯入為主兩種合併與 PWA 相同', () {
    final l = fx['learning'] as Map;
    final local = <String, dynamic>{'other-setting': 'L'}, incoming = <String, dynamic>{'other-setting': 'I'};
    for (var k = 0; k < 1000; k++) {
      if (k % 10 != 9) local['${ResearchTools.cardPrefix}c$k'] = _card(k, 'L');
      if (k % 10 != 8) incoming['${ResearchTools.cardPrefix}c$k'] = _card(k, 'I');
    }
    Map<String, String> side(Map merged) {
      final ids = {...local.keys, ...incoming.keys}.toList()..sort();
      return {
        for (final id in ids)
          id: !merged.containsKey(id)
              ? '-'
              : Organizer.canonical(merged[id]) == Organizer.canonical(local[id])
                  ? 'L'
                  : Organizer.canonical(merged[id]) == Organizer.canonical(incoming[id])
                      ? 'I'
                      : '?'
      };
    }

    final sw = Stopwatch()..start();
    expect(side(ResearchTools.mergeLearning(local, incoming, false)), l['keep']);
    expect(side(ResearchTools.mergeLearning(local, incoming, true)), l['over']);
    expect(sw.elapsedMilliseconds, lessThan(2000));
  });

  test('長整合報告文字與 PWA 逐字相同', () {
    final r = fx['report'] as Map;
    const record = {'name': '長報告測試', 'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'place': '台北', 'hourUnknown': false};
    final text = ResearchTools.report(record, 2026, _chapters, maskIdentity: false);
    final masked = ResearchTools.report({...record, 'hourUnknown': true}, 2026, _chapters, maskIdentity: true);
    expect(text.substring(0, 120), r['head']);
    expect([text.length, _checksum(text)], [r['length'], r['checksum']]);
    expect([masked.length, _checksum(masked)], [r['maskedLength'], r['maskedChecksum']]);
  });

  test('大量命盤的命盤庫 JSON 往返不掉資料', () {
    final sw = Stopwatch()..start();
    final back = LibraryData.fromJson(jsonDecode(jsonEncode(lib.toJson())) as Map<String, dynamic>);
    expect(sw.elapsedMilliseconds, lessThan(3000));
    expect(back.records.length, lib.records.length);
    expect(Organizer.canonical(back.records), Organizer.canonical(lib.records));
  });

  testWidgets('長整合報告預覽畫面可顯示、匯出內容與預覽相同', (tester) async {
    final chapters = _chapters;
    final local = LibraryData(records: [
      {'id': 'long', 'name': '長報告測試', 'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'place': '台北'},
    ]);
    var exported = '';
    await tester.pumpWidget(MaterialApp(
        home: IntegratedReportPage(
      library: () => local,
      topics: const {'career': '事業'},
      initialYear: 2026,
      supportsPdf: true,
      chartChapters: (_, __, ___, ____, _____) async => chapters,
      export: (text, pdf) async => exported = text,
    )));
    await tester.scrollUntilVisible(find.text('生成預覽'), 180, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('生成預覽'));
    await tester.pumpAndSettle();
    final preview = tester.widget<SelectableText>(find.byType(SelectableText)).data!;
    expect(preview.length, greaterThan(100000));
    expect(preview, contains('【第 60 章】'));
    await tester.tap(find.text('匯出 TXT'));
    await tester.pumpAndSettle();
    expect(exported, preview);
    expect(tester.takeException(), isNull);
  });
}
