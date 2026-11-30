// 紫微占卦頁：版本切換與記憶、注意事項、時間範圍、數字加總預覽、起卦、兩派對照、一事不二問、紀錄重開卦盤
// （PWA 對應見 mobile/dom_test.mjs）
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/divination_records.dart';
import 'package:ziwei/divination_ui.dart';
import 'package:ziwei/organizer.dart';
import 'package:ziwei/zigua.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  final kbList = (jsonDecode(File('assets/kb.json').readAsStringSync())['entries'] as List).cast<Map<String, dynamic>>();
  final data = ZiguaData(
    kb: {for (final e in kbList) e['id'] as String: e},
    teachers: (jsonDecode(File('assets/teachers.json').readAsStringSync())['entries'] as List).cast<Map<String, dynamic>>(),
    patterns: jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>,
  );

  late List<Map<String, dynamic>> records;
  late Map<String, dynamic> settings;
  late Map<String, Map<String, dynamic>> followups;
  var saves = 0;
  DivinationStore store({bool remind = false}) => DivinationStore(
        getRecords: () => records,
        setRecords: (v) async => records = v,
        settings: () => settings,
        saveSettings: () async => saves++,
        feedbackOf: remind ? (id) => followups[id] : null,
        setFeedback: remind ? (r, due, state) async => followups[r['id'] as String] = {'due': due, 'state': state} : null,
      );

  setUp(() {
    records = [];
    settings = {};
    followups = {};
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

  testWidgets('大耕版數字推算：預設宮位、單位與超出時間範圍提示；問 AI 帶入卦盤文字', (tester) async {
    final cast = makeCast(method: 'number', input: '789', seed: 37, topic: 'income', school: 'dageng', range: '三個月內')!;
    String? doc;
    await tester.binding.setSurfaceSize(const Size(900, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [
      ZiguaResultView(cast: cast, data: data, question: '下個月會進多少財', onAskAi: (d) => doc = d),
    ]))));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('zg-numbers')), findsOneWidget);
    final chart = ziguaChart(cast);
    final want = ziguaNumbers(chart, const ['財帛', '福德'], range: '三個月內', unit: '週');
    for (final x in (want['combos'] as List).cast<Map>()) {
      expect(find.byKey(ValueKey('zg-num-${x['kind']}-${x['expr']}')), findsOneWidget);
    }
    expect(find.textContaining('超出', findRichText: true), findsNothing);
    await tester.tap(find.byKey(const ValueKey('zg-num-unit-週')));
    await tester.pumpAndSettle();
    final over = (want['combos'] as List).cast<Map>().where((x) => x['over'] == true).length;
    expect(find.textContaining('超出「三個月內」', findRichText: true), findsNWidgets(over));
    // 取消一宮：剩一個本數
    await tester.tap(find.byKey(const ValueKey('zg-num-palace-福德')));
    await tester.pumpAndSettle();
    final one = ziguaNumbers(chart, const ['財帛']);
    expect(find.byKey(ValueKey('zg-num-本數-${(one['combos'] as List).single['expr']}')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('zg-ask-ai')));
    expect(doc, contains('問題：下個月會進多少財'));
    expect(doc, contains('數字推算（洛書九宮數'));
    expect(doc, contains('命宮（依起卦地支立極）：'));
    expect(doc, contains('不是任何人的本命盤'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('簡少年版不顯示數字推算；沒有 AI 時不顯示問 AI', (tester) async {
    final cast = makeCast(method: 'zodiac', input: '兔', seed: 9, topic: 'income', school: 'jian')!;
    await tester.binding.setSurfaceSize(const Size(900, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: ListView(children: [ZiguaResultView(cast: cast, data: data, question: 'q')]))));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('zg-numbers')), findsNothing);
    expect(find.byKey(const ValueKey('zg-ask-ai')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('zg-compare')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('zg-numbers')), findsOneWidget);
  });

  testWidgets('回饋提醒：存檔預設依時間範圍排入待回驗，記下應驗後自動完成', (tester) async {
    final cast = makeCast(method: 'zodiac', input: '兔', seed: 12345, topic: 'love', school: 'dageng', range: '一個月內')!;
    final reading = ziguaRead(ziguaChart(cast), cast, 'dageng', data);
    final base = ziguaRecordOf(cast, reading, '他會回來嗎', '2026-11-27T00:00:00.000Z', 'div-r');
    final st = store(remind: true);
    Map<String, dynamic>? result;
    await tester.binding.setSurfaceSize(const Size(900, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () async => result = await DivinationSaveDialog.show(context, st, records.isEmpty ? base : records.first,
                    isEdit: records.isNotEmpty),
                child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('ds-remind-30'))).selected, isTrue);
    await tester.tap(find.byKey(const ValueKey('ds-remind-7')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('確定儲存'));
    await tester.pumpAndSettle();
    final days = takeDivinationRemind(result!);
    expect(days, 7);
    expect(result!.containsKey(divinationRemindKey), isFalse);
    final now = DateTime(2026, 11, 29);
    await st.saveRecord(result!, remindDays: days, now: now);
    expect(records.single['id'], 'div-r');
    expect(followups['div-r'], {'due': Organizer.today(DateTime(2026, 12, 6)), 'state': 'open'});
    // 再編輯：保留現有提醒；記下應驗後提醒自動完成
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('ds-remind-keep'))).selected, isTrue);
    await tester.tap(find.widgetWithText(ChoiceChip, '應驗'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ds-remind-done')), findsOneWidget);
    await tester.tap(find.text('確定儲存'));
    await tester.pumpAndSettle();
    await st.saveRecord(result!, remindDays: takeDivinationRemind(result!), now: now);
    expect(followups['div-r']!['state'], 'done');
    expect(records.single['outcome'], '應驗');
  });

  testWidgets('應驗統計頁：依版本、起卦方式、問題類型分組', (tester) async {
    records = [
      for (var k = 0; k < 6; k++)
        {
          'id': 'r$k',
          'v': 2,
          'school': k < 5 ? 'jian' : 'dageng',
          'method': 'zodiac',
          'topicId': 'love',
          'outcome': k < 3 ? '應驗' : (k == 3 ? '不準' : '部分應驗'),
        },
      {'id': 'r9', 'v': 2, 'school': 'jian', 'method': 'number', 'topicId': 'work', 'outcome': '未回饋'},
      {'id': 'old', 'outcome': '應驗'},
    ];
    await tester.pumpWidget(MaterialApp(home: ZiguaStatsPage(records: records)));
    await tester.pumpAndSettle();
    expect(find.text('已回饋 6 筆・尚未回饋 1 筆・舊版時間盤 1 筆不列入'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('zs-row-jian')), matching: find.text('3・60%')), findsOneWidget);
    // 大耕版只有 1 筆：只列筆數
    expect(find.descendant(of: find.byKey(const ValueKey('zs-row-dageng')), matching: find.text('1')), findsOneWidget);
    expect(find.byKey(const ValueKey('zs-row-love')), findsOneWidget);
    expect(find.byKey(const ValueKey('zs-row-work')), findsNothing);
  });

  testWidgets('紀錄庫的應驗統計按鈕', (tester) async {
    await tester.pumpWidget(MaterialApp(home: DivinationRecordsPage(store: store(), data: Future.value(data))));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dv-stats')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('zs-empty')), findsOneWidget);
  });

  testWidgets('大耕命盤起卦（進階班 p16）：只在大耕版、要有命盤；太歲入卦與運限官祿宮起卦，存檔後可重開同一張卦盤', (tester) async {
    final me = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    await tester.binding.setSurfaceSize(const Size(900, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // 簡少年版沒有命盤起卦
    await tester.pumpWidget(MaterialApp(home: DivinationPage(store: store(), data: Future.value(data), chart: me)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('zg-method-natal')), findsNothing);
    await tap(tester, find.byKey(const ValueKey('zg-school-dageng')));
    await tap(tester, find.byKey(const ValueKey('zg-method-natal')));
    expect(find.textContaining('卦盤命宮代表對方'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('zg-question')), '新認識的他是什麼樣的人');
    // 太歲入卦：沒選生肖要提示
    await tap(tester, find.byKey(const ValueKey('zg-cast')));
    expect(find.text('請點對方的生肖。'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('zg-natal-zodiac-馬')));
    await tap(tester, find.byKey(const ValueKey('zg-natal-gan-0')));
    await tap(tester, find.byKey(const ValueKey('zg-cast')));
    expect(find.byKey(const ValueKey('zg-reading-dageng')), findsOneWidget);
    expect(find.textContaining('命盤起卦：太歲入卦：對方屬馬、甲年生，卦盤命宮在午'), findsOneWidget);
    expect(find.byKey(const ValueKey('zg-role-dageng-檢查')), findsOneWidget);
    expect(find.byKey(const ValueKey('zg-role-dageng-外顯')), findsOneWidget);
    // 運限官祿宮起卦：2026 流年官祿宮在戌
    await tap(tester, find.byKey(const ValueKey('zg-natal-career')));
    await tap(tester, find.byKey(const ValueKey('zg-natal-layer-流年')));
    while (tester.widget<Text>(find.byKey(const ValueKey('zg-natal-year'))).data != '2026') {
      final y = int.parse(tester.widget<Text>(find.byKey(const ValueKey('zg-natal-year'))).data!);
      await tap(tester, find.byKey(ValueKey(y > 2026 ? 'zg-natal-year-dec' : 'zg-natal-year-inc')));
    }
    await tap(tester, find.byKey(const ValueKey('zg-cast')));
    expect(find.textContaining('運限官祿宮起卦：2026年的流年官祿宮（戌），卦盤命宮在戌'), findsOneWidget);
    expect(find.textContaining('流年四化（丙干）'), findsWidgets);
    await tester.dragUntilVisible(find.byKey(const ValueKey('zg-save')), mainList, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const ValueKey('zg-save')));
    await tap(tester, find.text('確定儲存'));
    expect(records.single['method'], 'natal');
    expect((records.single['natal'] as Map)['layer'], '流年');
    // 紀錄庫重開同一張卦盤
    await tester.pumpWidget(MaterialApp(home: DivinationRecordsPage(store: store(), data: Future.value(data))));
    await tester.pumpAndSettle();
    await tap(tester, find.text('新認識的他是什麼樣的人'));
    await tap(tester, find.byKey(const ValueKey('zg-reopen')));
    expect(find.textContaining('運限官祿宮起卦：2026年的流年官祿宮（戌），卦盤命宮在戌'), findsOneWidget);
    expect(find.textContaining('流年四化（丙干）'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('大耕命盤起卦：沒有命盤時提示先排盤', (tester) async {
    await pump(tester);
    await tap(tester, find.byKey(const ValueKey('zg-school-dageng')));
    await tap(tester, find.byKey(const ValueKey('zg-method-natal')));
    expect(find.textContaining('目前沒有命盤'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('zg-question')), '他是什麼樣的人');
    await tap(tester, find.byKey(const ValueKey('zg-natal-zodiac-兔')));
    await tap(tester, find.byKey(const ValueKey('zg-cast')));
    expect(find.textContaining('請先在盤面排好自己的命盤'), findsWidgets);
    expect(find.byKey(const ValueKey('zg-reading-dageng')), findsNothing);
    // 換回簡少年版時起卦方式回到生肖
    await tap(tester, find.byKey(const ValueKey('zg-school-jian')));
    expect(find.byKey(const ValueKey('zg-method-natal')), findsNothing);
    expect(find.byKey(const ValueKey('zg-zodiac-兔')), findsOneWidget);
  });
}
