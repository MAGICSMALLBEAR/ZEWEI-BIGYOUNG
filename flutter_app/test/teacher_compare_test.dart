// 三師說法對照（F8）：資料規則、宮位選取、瀏覽頁篩選
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/teacher_compare.dart';
import 'package:ziwei/ziwei.dart' as zw;

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pumpAndSettle();
}

void main() {
  late TeacherCompare tc;
  setUpAll(() {
    tc = TeacherCompare(jsonDecode(File('assets/teacher_compare.json').readAsStringSync()) as Map<String, dynamic>);
  });

  test('每項至少兩位老師，判定與吉凶傾向一致', () {
    expect(tc.items.length, greaterThanOrEqualTo(300));
    for (final it in tc.items) {
      final views = (it['views'] as List).cast<Map<String, dynamic>>();
      expect(views.length, greaterThanOrEqualTo(2), reason: it['key'] as String);
      final tones = views.map((v) => v['tone']).toSet();
      final clear = views.where((v) => v['tone'] != '中').map((v) => v['tone']).toList();
      final expected = tones.containsAll(['吉', '凶'])
          ? '分歧'
          : (clear.length >= 2 && clear.toSet().length == 1 ? '一致' : '各有側重');
      expect(it['verdict'], expected, reason: it['key'] as String);
      expect(teacherCompareVerdicts, contains(it['verdict']));
    }
    for (final v in teacherCompareVerdicts) {
      expect(tc.filter(verdict: v), isNotEmpty, reason: v);
    }
  });

  test('宮位選取：主星在前、只取本宮、生年四化接在最後', () {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    var total = 0;
    for (final p in c.palaces) {
      final list = tc.forPalace(p.name, p.stars, p.sihuaMarks);
      total += list.length;
      expect(list.map((it) => it['key']).toSet().length, list.length);
      var seenNonMain = false, seenSihua = false;
      for (final it in list) {
        expect(it['palace'], p.name);
        if (it['kind'] == 'sihua') {
          seenSihua = true;
          expect(p.sihuaMarks.values.map((h) => '化$h'), contains(it['subject']));
        } else {
          expect(seenSihua, isFalse, reason: '四化要排在星之後');
          expect(p.stars, contains(it['subject']));
          final isMain = zw.mainStars.contains(it['subject']);
          if (!isMain) seenNonMain = true;
          if (isMain) expect(seenNonMain, isFalse, reason: '主星要排在前面');
        }
      }
    }
    expect(total, greaterThan(0));
  });

  test('搜尋比對星名、宮名與說法內容', () {
    final byStar = tc.filter(query: '天機');
    expect(byStar, isNotEmpty);
    expect(byStar.every((it) =>
        '${it['subject']}${it['palace']}${(it['views'] as List).map((v) => v['text']).join()}'.contains('天機')), isTrue);
    expect(tc.filter(verdict: '分歧', query: '夫妻').every((it) => it['verdict'] == '分歧'), isTrue);
    expect(tc.filter(query: '這個詞不會出現在任何說法裡ㄅㄆㄇ'), isEmpty);
  });

  testWidgets('瀏覽頁：預設看分歧，切換篩選與搜尋', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TeacherComparePage()));
    await _settle(tester);
    expect(find.byKey(const ValueKey('teacher-compare-page')), findsOneWidget);
    final divergent = tc.filter(verdict: '分歧').length;
    expect(find.text('$divergent 項'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('tc-filter-一致')));
    await _settle(tester);
    expect(find.text('${tc.filter(verdict: '一致').length} 項'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '天機');
    await _settle(tester);
    expect(find.text('${tc.filter(verdict: '一致', query: '天機').length} 項'), findsOneWidget);
  });

  testWidgets('宮位面板：有資料才顯示「三師對照」，點開看並列說法', (tester) async {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final p = c.palaces.firstWhere((p) => tc.forPalace(p.name, p.stars, p.sihuaMarks).isNotEmpty);
    final list = tc.forPalace(p.name, p.stars, p.sihuaMarks);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: TeacherCompareSection(palace: p.name, stars: p.stars, sihuaMarks: p.sihuaMarks)))));
    await _settle(tester);
    expect(find.text('三師對照（${list.length} 項）'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('tc-${list.first['key']}')));
    await _settle(tester);
    final teacher = ((list.first['views'] as List).first as Map)['teacher'] as String;
    expect(find.text(teacher), findsWidgets);

    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: TeacherCompareSection(palace: '命宮', stars: [], sihuaMarks: {}))));
    await _settle(tester);
    expect(find.byKey(const ValueKey('teacher-compare-section')), findsNothing);
  });
}
