// 雙人看盤：流運同步、左右對調、各自換人與流年、八字資訊、寬窄版面（PWA 對應見 mobile/dom_test.mjs）
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/dual_chart_ui.dart';
import 'package:ziwei/similar_charts.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  final a = zw.chartFromSolar(1958, 3, 12, 8, 20, '男');
  final b = zw.chartFromSolar(1953, 7, 3, 14, 10, '男');
  final records = [
    {'id': 'r1', 'name': '乙同學', 'date': '1992-03-01', 'time': '10:00', 'gender': '女', 'place': ''},
    {'id': 'r2', 'name': '丙同學', 'date': '1985-11-03', 'time': '22:10', 'gender': '男', 'place': ''},
  ];

  test('流運同步：兩邊同一年；不同步時只改一邊', () {
    expect(syncedYears(true, 1, 2030, (2026, 2026)), (2030, 2030));
    expect(syncedYears(false, 1, 2030, (2026, 2020)), (2026, 2030));
    expect(syncedYears(false, 0, 2001, (2026, 2020)), (2001, 2020));
  });

  test('盤面層：出生前與超出大限只剩本命；童限以大限色標示', () {
    expect(dualLayers(a, 1950).map((e) => e.$1), ['本命']);
    expect(dualLayers(a, 2026).map((e) => e.$1), ['本命', '大限', '流年']);
    expect(dualLayers(a, 1959).map((e) => e.$1), ['本命', '大限', '流年'], reason: '虛歲 2 為童限');
    expect(dualOverlay(a, 2300), isNull);
    // 同一年：兩人虛歲不同，大限各自對上
    expect(dualOverlay(a, 2026)!.age, 69);
    expect(dualOverlay(b, 2026)!.age, 74);
  });

  Future<void> pumpPage(WidgetTester tester, Size size, {DualSide? right}) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      home: DualChartPage(
        left: DualSide('甲方', a),
        right: right,
        records: records,
        chartOf: (r) => chartFromRecord(r),
        settings: const {},
        initialYear: 2026,
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('寬螢幕左右並排：同步換年、左右對調、八字資訊', (tester) async {
    await pumpPage(tester, const Size(1200, 1000), right: DualSide('乙方', b));
    final left = tester.getTopLeft(find.byKey(const ValueKey('dual-board-0')));
    final right = tester.getTopLeft(find.byKey(const ValueKey('dual-board-1')));
    expect(right.dx, greaterThan(left.dx), reason: '寬螢幕左右並排');
    expect(find.textContaining('2026 丙午年 虛歲 69'), findsOneWidget);
    expect(find.textContaining('2026 丙午年 虛歲 74'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('dual-next-0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('2027 丁未年 虛歲 70'), findsOneWidget);
    expect(find.textContaining('2027 丁未年 虛歲 75'), findsOneWidget, reason: '同步時兩邊一起換年');

    await tester.tap(find.byKey(const ValueKey('dual-sync')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dual-prev-1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('2027 丁未年 虛歲 70'), findsOneWidget);
    expect(find.textContaining('2026 丙午年 虛歲 74'), findsOneWidget, reason: '不同步時只改右邊');

    await tester.tap(find.byKey(const ValueKey('dual-swap')));
    await tester.pumpAndSettle();
    final names = tester.widgetList<ActionChip>(find.byType(ActionChip)).map((c) => (c.label as Text).data).toList();
    expect(names, ['乙方', '甲方']);
    expect(tester.getTopLeft(find.textContaining('虛歲 74')).dx, lessThan(tester.getTopLeft(find.textContaining('虛歲 70')).dx));

    expect(find.byKey(const ValueKey('dual-bazi-pillars')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('dual-bazi-1')));
    await tester.pumpAndSettle();
    expect(find.text('八字 戊戌 乙卯 戊子 丙辰'), findsOneWidget);
    expect(find.textContaining('大運：壬戌（69–78 歲）'), findsOneWidget, reason: '甲方虛歲 70 在壬戌運');

    await tester.tap(find.byKey(const ValueKey('dual-cell-甲方-5')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('手機直式上下排列；右邊從命盤庫選人', (tester) async {
    await pumpPage(tester, const Size(430, 900));
    expect(find.text('從命盤庫選擇對照的命盤'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('dual-pick-1')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('dual-pick-search')), '丙');
    await tester.pumpAndSettle();
    expect(find.text('乙同學'), findsNothing);
    await tester.tap(find.text('丙同學'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dual-board-1')), findsOneWidget);
    final top0 = tester.getTopLeft(find.byKey(const ValueKey('dual-pick-0')));
    await tester.scrollUntilVisible(find.byKey(const ValueKey('dual-board-1')), 300);
    expect(tester.getTopLeft(find.byKey(const ValueKey('dual-board-1'))).dx, closeTo(top0.dx, 40), reason: '手機上下排列');
    expect(tester.takeException(), isNull);
  });
}
