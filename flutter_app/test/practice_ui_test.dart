// 講義範例盤練習畫面：清單依章節篩選與狀態、作答檢核題、寫結論、翻開對照（提示、講義原文、實戰提示）、自評「不會」進複習卡
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/lecture_pages.dart';
import 'package:ziwei/practice.dart';
import 'package:ziwei/practice_ui.dart';
import 'package:ziwei/research_tools.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final examples = ((jsonDecode(File('assets/jian_examples.json').readAsStringSync()) as Map)['examples'] as List)
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();
  final ex = examples.firstWhere((e) => e['id'] == 'ch11-26-36');
  setUp(() {
    rootBundle.clear();
    LecturePages.reset();
    Practice.reset();
  });

  Future<void> big(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  testWidgets('作答 → 翻開對照 → 結論提示、講義原文、實戰提示 → 自評不會進複習卡', (tester) async {
    await big(tester);
    final learning = <String, dynamic>{};
    var saves = 0;
    await tester.pumpWidget(MaterialApp(home: PracticePage(example: ex, learning: () => learning, save: () async => saves++)));
    expect(find.text('正桃花何時來？'), findsOneWidget);
    expect(find.byKey(const ValueKey('quiz-board')), findsOneWidget);
    final chart = Practice.chartOf(ex);
    final checks = Practice.checkpoints(chart, ex);
    expect(checks.length, 5);
    expect(find.text('1. ${checks[0].prompt}'), findsOneWidget);
    // 第 1 題答錯、第 2 題答對
    await tester.tap(find.byKey(ValueKey('pr-q0-opt${(checks[0].answer + 1) % 4}')));
    await tester.tap(find.byKey(ValueKey('pr-q1-opt${checks[1].answer}')));
    await tester.pumpAndSettle();
    expect(find.text('✗ ${checks[0].basis}'), findsOneWidget);
    expect(find.text('✓ ${checks[1].basis}'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('pr-conclusion')), '夫妻宮借紫微、貪狼，宮干化忌入官祿');
    await tester.tap(find.byKey(const ValueKey('pr-reveal')));
    await tester.pumpAndSettle();
    final rec = learning[Practice.keyOf(ex)] as Map;
    expect(Practice.validRecord(rec), isTrue);
    expect(rec['attempts'], 1);
    expect(rec['score'], 1);
    expect(rec['answers'], [(checks[0].answer + 1) % 4, checks[1].answer, -1, -1, -1]);
    expect(find.text('檢核題 1/5'), findsOneWidget);
    expect(find.textContaining('・夫妻宮主星：紫微、貪狼（借對宮）'), findsOneWidget);
    expect(find.byKey(const ValueKey('pr-miss')), findsOneWidget);
    expect(find.textContaining('如何從「夫妻宮」看明年愛情運（p35）'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pr-lecture')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(find.text('簡少年講義 ch11-26　第 36 頁'), findsOneWidget);
    await tester.tap(find.text('關閉'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('pr-self-不會')));
    await tester.enterText(find.byKey(const ValueKey('pr-after')), '課程：先看流年夫妻宮');
    await tester.tap(find.byKey(const ValueKey('pr-save')));
    await tester.pumpAndSettle();
    final rec2 = learning[Practice.keyOf(ex)] as Map;
    expect(rec2['attempts'], 1, reason: '儲存自評不算新的一次');
    expect(rec2['self'], '不會');
    expect(rec2['after'], '課程：先看流年夫妻宮');
    final card = learning[Practice.cardKey(ex)] as Map;
    expect(ResearchTools.validCard(card), isTrue);
    expect(card['answer'], contains('看完課程後的正解：課程：先看流年夫妻宮'));
    expect(find.text('已存檔，並加入複習卡（教材複習卡與錯題本）'), findsOneWidget);
    expect(saves, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('清單：載入 60 張、依章節篩選、顯示做過的狀態與待確認題目', (tester) async {
    await big(tester);
    final learning = <String, dynamic>{
      Practice.keyOf(ex): Practice.record(null, conclusion: 'x', answers: [0, 0, 0, 0, 0], score: 4, total: 5, self: '部分', newAttempt: true),
    };
    await tester.pumpWidget(MaterialApp(home: PracticeListPage(learning: () => learning, save: () async {})));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(find.textContaining('講義 60 張範例盤（已做 1 張）'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pr-ch-Ch12 愛情實戰')));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key as ValueKey).value}'.startsWith('pr-ex-')),
        findsNWidgets(examples.where((e) => e['chapter'] == 'Ch12 愛情實戰').length));
    expect(find.textContaining('做過 1 次・檢核 4/5・自評 部分'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pr-ch-全部')));
    await tester.pumpAndSettle();
    expect(find.text('ch7-8 p12　四化範例盤（自由判讀）（題目待確認）'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('pr-ex-ch11-26-131')), 400, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('紫微地氣風水：座位調整範例盤（題目待確認）'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('pr-ex-ch11-26-36')), -400, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const ValueKey('pr-ex-ch11-26-36')));
    await tester.pumpAndSettle();
    expect(find.text('正桃花何時來？'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
