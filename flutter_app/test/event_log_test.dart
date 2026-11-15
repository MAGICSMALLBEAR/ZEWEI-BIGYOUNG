import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/event_log.dart';
import 'package:ziwei/event_log_ui.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('年度回顧計算 12 流月引動與實際事件對照及應驗率', () {
    final chart = zw.chartFromSolar(1992, 4, 6, 7, 34, '男');
    // 2026 丙午年，流月 1..12
    final mp1 = zw.monthPeriod(chart, 2026, 1);
    final luStar = mp1.sihuaMap['祿']!;
    final luPalace = chart.palaces.firstWhere((p) => p.stars.contains(luStar)).name;

    final events = <Map<String, dynamic>>[
      {
        'id': 'ev1',
        'profile': 'p1',
        'title': '農曆正月工作獲益',
        'year': 2026,
        'month': 1,
        'palace': luPalace,
        'direction': '吉',
        'outcome': '應驗',
        'notes': '升職',
      },
      {
        'id': 'ev2',
        'profile': 'p1',
        'title': '年底未驗證事件',
        'year': 2026,
        'month': 12,
        'palace': '官祿',
        'direction': '凶',
        'outcome': '未應驗',
      },
    ];

    final review = buildAnnualReview(chart, 2026, events);
    expect(review.months.length, 12);
    expect(review.months.first.events.length, 1);
    expect(review.months.first.events.first.matchedMonth, isTrue);
    expect(review.verifiedCount, 2);
    expect(review.hitCount, 1);
    expect(review.hitRate, 0.5);
  });

  testWidgets('EventLogPage 可切換事件日誌與年度回顧並新增事件', (tester) async {
    final chart = zw.chartFromSolar(1992, 4, 6, 7, 34, '男');
    List<Map<String, dynamic>> saved = const [];
    await tester.pumpWidget(
      MaterialApp(
        home: EventLogPage(
          chart: chart,
          ownerKey: 'p1',
          ownerLabel: '測試命主',
          allEvents: const [
            {
              'id': 'e1',
              'profile': 'p1',
              'title': '轉職成功',
              'year': 2026,
              'month': 3,
              'palace': '官祿',
              'direction': '吉',
              'outcome': '應驗',
            }
          ],
          initialYear: 2026,
          onSaveEvents: (next) async => saved = next,
        ),
      ),
    );

    expect(find.text('轉職成功'), findsOneWidget);
    await tester.tap(find.text('年度回顧'));
    await tester.pumpAndSettle();
    expect(find.text('12 流月引動與實際事件對照'), findsOneWidget);
    expect(find.textContaining('人工驗證應驗率：100%'), findsOneWidget);
    expect(saved, isEmpty); // 尚未修改
  });
}
