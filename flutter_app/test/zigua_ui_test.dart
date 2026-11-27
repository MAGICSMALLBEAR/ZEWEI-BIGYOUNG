// 紫微占卦頁：版本切換與記憶、注意事項、時間範圍、數字加總預覽、起卦、兩派對照、一事不二問、紀錄重開卦盤
// （PWA 對應見 mobile/dom_test.mjs）
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/divination_records.dart';
import 'package:ziwei/divination_ui.dart';
import 'package:ziwei/zigua.dart';

void main() {
  final kbList = (jsonDecode(File('assets/kb.json').readAsStringSync())['entries'] as List).cast<Map<String, dynamic>>();
  final data = ZiguaData(
    kb: {for (final e in kbList) e['id'] as String: e},
    teachers: (jsonDecode(File('assets/teachers.json').readAsStringSync())['entries'] as List).cast<Map<String, dynamic>>(),
    patterns: jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>,
  );

  late List<Map<String, dynamic>> records;
  late Map<String, dynamic> settings;
  var saves = 0;
  DivinationStore store() => DivinationStore(
        getRecords: () => records,
        setRecords: (v) async => records = v,
        settings: () => settings,
        saveSettings: () async => saves++,
      );

  setUp(() {
    records = [];
    settings = {};
    saves = 0;
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: DivinationPage(store: store(), data: Future.value(data))));
    await tester.pumpAndSettle();
  }

  final mainList = find.descendant(of: find.byKey(const ValueKey('zg-list')), matching: find.byType(Scrollable)).first;

  Future<void> tap(WidgetTester tester, Finder f) async {
    if (f.evaluate().isEmpty) await tester.scrollUntilVisible(f, 300, scrollable: mainList);
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('版本切換會記住；注意事項與時間範圍依版本', (tester) async {
    await pump(tester);
    expect(find.text('起卦注意事項（簡少年 ch11-26 p126）'), findsOneWidget);
    expect(find.byKey(const ValueKey('zg-range-0')), findsNothing);
    await tap(tester, find.byKey(const ValueKey('zg-school-dageng')));
    expect(settings['divinationSchool'], 'dageng');
    expect(saves, 1);
    expect(find.text('占卦禁忌（大耕《超準紫微牌 1》p015）'), findsOneWidget);
    expect(find.textContaining('作惡之事不能問'), findsOneWidget);
    expect(find.byKey(const ValueKey('zg-range-warn')), findsNothing);
    await tap(tester, find.byKey(const ValueKey('zg-range-2')));
    expect(find.byKey(const ValueKey('zg-range-warn')), findsOneWidget);
  });

  testWidgets('問題必填；數字起卦顯示加總過程；起卦後兩派對照與存檔', (tester) async {
    await pump(tester);
    await tap(tester, find.byKey(const ValueKey('zg-cast')));
    expect(find.byKey(const ValueKey('zg-error')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('zg-question')), '下個月的業績如何');
    await tap(tester, find.byKey(const ValueKey('zg-topic-work')));
    await tap(tester, find.byKey(const ValueKey('zg-method-number')));
    await tester.enterText(find.byKey(const ValueKey('zg-number')), '789');
    await tester.pumpAndSettle();
    expect(find.text('789 → 24 → 6，從子位數到巳'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('zg-cast')));
    expect(find.byKey(const ValueKey('zg-reading-jian')), findsOneWidget);
    expect(find.byKey(const ValueKey('zg-reading-dageng')), findsNothing);
    expect(find.textContaining('數字起卦：789（789 → 24 → 6，從子位數到巳）'), findsOneWidget);
    expect(find.textContaining('簡少年能量影響比例'), findsOneWidget);
    expect(find.textContaining('簡少年斷曰'), findsNothing);
    await tap(tester, find.byKey(const ValueKey('zg-compare')));
    await tester.scrollUntilVisible(find.byKey(const ValueKey('zg-reading-dageng')), 300, scrollable: mainList);
    expect(find.byKey(const ValueKey('zg-reading-dageng')), findsOneWidget);
    expect(find.textContaining('無所謂抵銷'), findsOneWidget);
    await tester.dragUntilVisible(find.byKey(const ValueKey('zg-save')), mainList, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const ValueKey('zg-save')));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tap(tester, find.text('確定儲存'));
    expect(records.single['v'], 2);
    expect(records.single['topicId'], 'work');
    expect(records.single['input'], '789');
    expect(find.text('已存入占卦紀錄（點此修改）'), findsOneWidget);
  });

  testWidgets('一事不二問：簡少年版比對未回饋的相似問題，可以取消', (tester) async {
    records = [
      {'id': 'old', 'time': '2026-11-01T00:00:00.000Z', 'question': '下個月業績如何？', 'topicId': 'work', 'outcome': '未回饋'},
    ];
    await pump(tester);
    await tester.enterText(find.byKey(const ValueKey('zg-question')), '下個月業績如何');
    await tap(tester, find.byKey(const ValueKey('zg-zodiac-龍')));
    await tap(tester, find.byKey(const ValueKey('zg-cast')));
    expect(find.text('一事不二問'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('zg-repeat-record-old')));
    expect(find.textContaining('（舊版時間盤）'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('一事不二問'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('zg-repeat-cancel')));
    expect(find.byKey(const ValueKey('zg-reading-jian')), findsNothing);
    await tap(tester, find.byKey(const ValueKey('zg-cast')));
    await tap(tester, find.byKey(const ValueKey('zg-repeat-go')));
    expect(find.byKey(const ValueKey('zg-reading-jian')), findsOneWidget);
  });

  testWidgets('紀錄庫：新版紀錄可重開同一張卦盤；舊版紀錄照舊顯示', (tester) async {
    final cast = makeCast(method: 'zodiac', input: '兔', seed: 12345, topic: 'love', school: 'dageng', range: '三個月內')!;
    final reading = ziguaRead(ziguaChart(cast), cast, 'dageng', data);
    records = [
      ziguaRecordOf(cast, reading, '他會回來嗎', '2026-11-27T00:00:00.000Z', 'div-new'),
      {'id': 'div-old', 'time': '2026-11-01T00:00:00.000Z', 'question': '舊的問題', 'verdict': '吉', 'verdictTitle': '吉 · 順水推舟',
        'palace': '官祿宮（甲子）', 'number': 3, 'category': '事業工作', 'outcome': '未回饋'},
    ];
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: DivinationRecordsPage(store: store(), data: Future.value(data))));
    await tester.pumpAndSettle();
    expect(find.text('耕'), findsOneWidget);
    await tap(tester, find.text('舊的問題'));
    expect(find.textContaining('（舊版時間盤）'), findsOneWidget);
    expect(find.byKey(const ValueKey('zg-reopen')), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tap(tester, find.text('他會回來嗎'));
    await tap(tester, find.byKey(const ValueKey('zg-reopen')));
    expect(find.byKey(const ValueKey('zg-board')), findsOneWidget);
    expect(find.byKey(const ValueKey('zg-reading-dageng')), findsOneWidget);
    expect(find.textContaining('生肖起卦：兔'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
