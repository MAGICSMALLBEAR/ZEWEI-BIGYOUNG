// 看盤題庫畫面：出題、答錯進複習卡與統計、答對、換來源、小盤隱藏四化、最常錯題型（與 PWA dom_test.mjs 同流程）
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/quiz.dart';
import 'package:ziwei/quiz_ui.dart';
import 'package:ziwei/research_tools.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
  final allTypes = [for (final t in Quiz.types) t.id];

  testWidgets('出題 → 答錯（進複習卡、記統計）→ 下一題答對 → 換隨機生辰、顯示四化', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final learning = <String, dynamic>{};
    var saves = 0;
    await tester.pumpWidget(MaterialApp(
        home: QuizPage(
      current: chart,
      currentLabel: '測試盤',
      records: const [],
      chartOf: (_) => null,
      school: const zw.School(),
      learning: () => learning,
      save: () async => saves++,
      year: 2026,
      seed: 100,
    )));
    expect(find.text('開始出題'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('quiz-next')));
    await tester.pumpAndSettle();
    final q1 = Quiz.next(chart, allTypes, 101, year: 2026)!;
    expect(find.text(q1.prompt), findsOneWidget);
    expect(find.byKey(const ValueKey('quiz-board')), findsOneWidget);
    expect(find.textContaining('測試盤'), findsOneWidget);

    final wrong = (q1.answer + 1) % 4;
    await tester.tap(find.byKey(ValueKey('quiz-opt-$wrong')));
    await tester.pumpAndSettle();
    expect(find.text('答錯了，正解是 ${'ABCD'[q1.answer]}'), findsOneWidget);
    expect(find.text('依據：${q1.basis}'), findsOneWidget);
    expect(find.text('已加入複習卡（教材複習卡與錯題本）'), findsOneWidget);
    final card = learning['${ResearchTools.cardPrefix}quiz-${q1.type}-${q1.seed}'];
    expect(ResearchTools.validCard(card), isTrue);
    expect((card as Map)['question'], startsWith('【測試盤】${q1.prompt}'));
    expect(learning['${Quiz.statPrefix}${q1.type}'], containsPair('attempts', 1));
    expect(learning['${Quiz.statPrefix}${q1.type}'], containsPair('correct', 0));
    expect(saves, 1);

    await tester.tap(find.byKey(const ValueKey('quiz-next')));
    await tester.pumpAndSettle();
    final q2 = Quiz.next(chart, allTypes, 102, year: 2026)!;
    expect(find.text(q2.prompt), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('quiz-opt-${q2.answer}')));
    await tester.pumpAndSettle();
    expect(find.text('答對了'), findsOneWidget);
    expect(learning.keys.where((k) => k.startsWith(ResearchTools.cardPrefix)).length, 1, reason: '答對不加卡');

    // 小盤預設隱藏四化；打開後生年化忌的星帶「忌」
    final jiStar = chart.palaces.expand((p) => p.sihuaMarks.entries).firstWhere((e) => e.value == '忌').key;
    expect(find.text('$jiStar忌'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('quiz-hide-hua')));
    await tester.pumpAndSettle();
    expect(find.text('$jiStar忌'), findsOneWidget);

    // 換成隨機生辰
    await tester.tap(find.byKey(const ValueKey('quiz-source-隨機生辰')));
    await tester.tap(find.byKey(const ValueKey('quiz-next')));
    await tester.pumpAndSettle();
    final b = Quiz.randomBirth(103);
    final rc = zw.chartFromSolar(b.y, b.m, b.d, b.h, b.mi, b.gender);
    expect(find.text(Quiz.next(rc, allTypes, 103, year: 2026)!.prompt), findsOneWidget);
    expect(find.textContaining('隨機生辰\n'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('只選一種題型、沒有目前命盤時從命盤庫出題、顯示最常錯題型', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final learning = <String, dynamic>{
      '${Quiz.statPrefix}flank': {'attempts': 4, 'correct': 1, 'updatedAt': '2026-11-26T00:00:00.000Z'},
    };
    final rec = {'name': '庫裡的人', 'date': '1985-03-04', 'time': '10:20', 'gender': '女'};
    final recChart = zw.chartFromSolar(1985, 3, 4, 10, 20, '女');
    await tester.pumpWidget(MaterialApp(
        home: QuizPage(
      current: null,
      records: [rec],
      chartOf: (_) => recChart,
      school: const zw.School(),
      learning: () => learning,
      save: () async {},
      year: 2026,
      seed: 7,
    )));
    expect(find.text('最常錯：夾宮（25%，4 題）'), findsOneWidget);
    expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('quiz-source-命盤庫隨機'))).selected, isTrue);
    expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('quiz-source-目前命盤'))).onSelected, isNull);
    // 取消其他題型，只留流年命宮
    for (final t in Quiz.types.where((t) => t.id != 'annualMing')) {
      await tester.tap(find.byKey(ValueKey('quiz-type-${t.id}')));
    }
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('quiz-next')));
    await tester.pumpAndSettle();
    final q = Quiz.next(recChart, const ['annualMing'], 8, year: 2026)!;
    expect(q.type, 'annualMing');
    expect(find.text(q.prompt), findsOneWidget);
    expect(find.textContaining('庫裡的人\n'), findsOneWidget);

    // 切換為講義範例盤
    await tester.tap(find.byKey(const ValueKey('quiz-source-講義範例盤')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('quiz-next')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(find.textContaining('講義 '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
