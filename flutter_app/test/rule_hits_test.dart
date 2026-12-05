import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/event_log_ui.dart';
import 'package:ziwei/rule_hits.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  final data = jsonDecode(File('../app/fixtures/rule_hits.json').readAsStringSync()) as Map<String, dynamic>;
  final patterns = jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>;
  final charts = {
    for (final e in (data['births'] as Map).entries)
      e.key as String: zw.chartFromSolar(e.value[0] as int, e.value[1] as int, e.value[2] as int,
          e.value[3] as int, e.value[4] as int, e.value[5] as String),
  };
  final events = (data['events'] as List).cast<Map<String, dynamic>>();

  test('規則命中率與基準檔一致（PWA 以同一份對跑）', () {
    final got = ruleHitsReport(events, (p) => charts[p], patData: patterns);
    expect(jsonEncode(got), jsonEncode(data['report']));
  });

  test('說中比例與平常年份：每條規則筆數一致、格局只對同吉凶事件', () {
    final rep = ruleHitsReport(events, (p) => charts[p], patData: patterns);
    final rows = (rep['events'] as List).cast<Map<String, dynamic>>();
    for (final r in (rep['rules'] as List).cast<Map<String, dynamic>>()) {
      expect(r['fired'], (r['eventIds'] as List).length, reason: r['id'] as String);
      if (r['kind'] != null) {
        expect(r['applicable'], rows.where((e) => e['direction'] == r['kind']).length, reason: r['id'] as String);
      }
    }
    final skipped = [for (final s in rep['skipped'] as List) s['id']]..sort();
    expect(skipped, ['x1', 'x2', 'x3', 'x4', 'x6']);
  });

  testWidgets('事件日誌第三頁顯示規則命中率，可切換命盤庫全部', (tester) async {
    final a = charts['A']!;
    // 只用編輯器會產生的完整事件（x 開頭是缺欄位的測試資料）
    final ok = [for (final e in events) if ((e['id'] as String).startsWith('e')) e];
    final mine = [for (final e in ok) if (e['profile'] == 'A') {...e}];
    await tester.pumpWidget(MaterialApp(
      home: EventLogPage(
        chart: a,
        ownerKey: 'A',
        ownerLabel: '測試命主',
        allEvents: [...mine, for (final e in ok) if (e['profile'] == 'B') {...e}],
        initialYear: 2020,
        onSaveEvents: (_) async {},
        chartOfProfile: (p) => charts[p],
        patterns: patterns,
      ),
    ));
    await tester.tap(find.text('規則命中率'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rule-hits')), findsOneWidget);
    expect(find.textContaining('依老師（${mine.length} 筆事件）'), findsOneWidget);
    expect(find.textContaining('大耕（5 條規則'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rule-hits-all')));
    await tester.pumpAndSettle();
    expect(find.textContaining('依老師（${mine.length + ok.where((e) => e['profile'] == 'B').length} 筆事件）'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
