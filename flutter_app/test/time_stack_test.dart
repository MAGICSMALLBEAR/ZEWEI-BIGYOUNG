// 時間疊盤解析：解析文字與 PWA 逐字一致（app/fixtures/time_stack_reading.json）＋頁面
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/time_stack.dart';
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

void main() {
  final kb = {
    for (final e in (jsonDecode(File('../knowledge/base.json').readAsStringSync()) as Map)['entries'] as List)
      (e as Map)['id'] as String: e
  };
  String full(String p) => p == '命宮' || p.endsWith('宮') ? p : '$p宮';
  String meaning(String p) => (kb['palace.${full(p)}']?['summary'] as String?) ?? p;
  String? starPalace(String s, String p) => kb['star.$s.${full(p)}']?['summary'] as String?;
  final teach = ((jsonDecode(File('assets/teachers.json').readAsStringSync()) as Map)['entries'] as List)
      .cast<Map<String, dynamic>>();
  final rules = jsonDecode(File('../knowledge/overlay_rules.json').readAsStringSync()) as Map<String, dynamic>;
  String? auxPalace(String s, String p) => stackAuxText([
        for (final e in teach)
          if (e['type'] == 'star_palace' &&
              ((e['stars'] as List?)?.length == 1 ? (e['stars'] as List).first == s : e['star'] == s) &&
              e['palace'] == p)
            e
      ]);

  test('解析文字與 PWA 相同（含進階班 p9 範例）', () {
    final cases = jsonDecode(File('../app/fixtures/time_stack_reading.json').readAsStringSync()) as List;
    expect(cases, hasLength(5));
    for (final raw in cases) {
      final c = raw as Map;
      final i = c['input'] as Map;
      final b = (i['birth'] as List).cast<int>();
      final chart = zw.chartFromSolar(b[0], b[1], b[2], b[3], b[4], i['gender'] as String);
      final ts = timeStack(
          chart,
          i['scale'] as String,
          stackPeriods(chart, i['year'] as int,
              month: i['month'] as int?, day: i['day'] as int?, hourZhi: i['hourZhi'] as int?));
      List<List<String>> lines(int idx) => [
            for (final (k, t) in stackReading(ts, idx,
                meaning: meaning,
                starPalace: starPalace,
                natalStars: chart.palaces[idx].stars,
                auxPalace: auxPalace,
                rules: rules))
              [k, t]
          ];
      expect(lines(c['index'] as int), c['lines'], reason: '${i['scale']} ${c['index']}');
      expect(lines(c['highlight'] as int), c['highlightLines']);
    }
  });

  test('缺層與尺度視窗', () {
    final chart = zw.chartFromSolar(1960, 1, 15, 13, 0, '男');
    final ps = stackPeriods(chart, 2028);
    expect(timeStack(chart, '流年', ps).cells[4].names, ['夫妻', '官祿', '財帛']);
    final d = timeStack(chart, '流日', ps);
    expect(d.missing, ['流月', '流日']);
    expect(stackWindows['大限'], ['本命', '大限']);
  });

  testWidgets('從功能選單開時間疊盤：切尺度、選宮位、宮位面板也能開', (tester) async {
    rootBundle.clear();
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ZiweiApp(loadLibrary: () async => LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2})));
    for (var i = 0; i < 20 && find.text('命宮').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await openTool(tester, '時間疊盤解析');
    expect(find.byKey(const ValueKey('time-stack-sheet')), findsOneWidget);
    expect(find.textContaining('疊：流年・大限・本命'), findsOneWidget);
    expect(find.textContaining('流年命宮（'), findsWidgets);
    // 沒選流月時，流月以下的尺度不能選
    final dayChip = tester.widget<ChoiceChip>(find.byKey(const ValueKey('time-stack-scale-流日')));
    expect(dayChip.onSelected, isNull);
    await tester.tap(find.byKey(const ValueKey('time-stack-scale-大限')));
    await tester.pumpAndSettle();
    expect(find.textContaining('疊：大限・本命'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('time-stack-focus-財帛')));
    await tester.pumpAndSettle();
    expect(find.textContaining('大限財帛（'), findsWidgets);
    expect(find.textContaining('依據：大耕進階班 p7–9'), findsOneWidget);
    // 0.52.0 頁內選日期：選流月、流日、流時看更細的尺度（不改運限列），再改回運限列
    Future<void> pick(String key, String label) async {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await pick('time-stack-month', '3 月');
    expect(find.textContaining('疊：流月・流年・大限'), findsOneWidget);
    await pick('time-stack-day', '8 日');
    expect(find.textContaining('疊：流日・流月・流年'), findsOneWidget);
    await pick('time-stack-hour', '寅時');
    expect(find.textContaining('疊：流時・流日・流月'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('time-stack-follow-bar')));
    await tester.pumpAndSettle();
    expect(find.textContaining('疊：流年・大限・本命'), findsOneWidget);
    expect(find.byKey(const ValueKey('time-stack-follow-bar')), findsNothing);
  });
}
