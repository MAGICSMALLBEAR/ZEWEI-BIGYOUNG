import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/yingqi.dart';
import 'package:ziwei/yingqi_ui.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('scanYingqi scans 10 years (120 months) and returns ranked hits with evidence', () {
    final chart = zw.chartFromSolar(1990, 5, 15, 10, 0, '男');
    final rep = scanYingqi(
      chart,
      startYear: 2026,
      target: defaultYingqiTargets.first,
    );

    expect(rep.startYear, 2026);
    expect(rep.yearsCount, 10);
    expect(rep.yearlyBest.length, 10);
    expect(rep.topMonths, isNotEmpty);
    expect(rep.topMonths.length, lessThanOrEqualTo(24));
    for (var i = 1; i < rep.topMonths.length; i++) {
      expect(rep.topMonths[i].score, lessThanOrEqualTo(rep.topMonths[i - 1].score));
    }
    expect(rep.topMonths.first.evidence, isNotEmpty);

    final customRep = scanYingqi(
      chart,
      startYear: 2026,
      customPalace: '財帛',
      customDirection: '凶',
    );
    expect(customRep.direction, '凶');
    expect(customRep.primaryPalace, '財帛');
    expect(customRep.topMonths, isNotEmpty);
  });

  testWidgets('YingqiPage renders targets, custom mode, and triggers jump callback', (tester) async {
    final chart = zw.chartFromSolar(1990, 5, 15, 10, 0, '男');
    int? pickedYear;
    int? pickedMonth;

    await tester.pumpWidget(MaterialApp(
      home: YingqiPage(
        chart: chart,
        initialStartYear: 2026,
        onSelectPeriod: (y, m) {
          pickedYear = y;
          pickedMonth = m;
        },
      ),
    ));

    expect(find.text('應期查詢（未來 10 年掃描）'), findsOneWidget);
    expect(find.text('2026 – 2035（10 年 120 月）'), findsOneWidget);
    expect(find.text('結婚／脫單感情'), findsOneWidget);

    await tester.tap(find.text('買房／置產搬遷'));
    await tester.pumpAndSettle();
    expect(find.textContaining('主看【田宅】'), findsOneWidget);

    await tester.tap(find.text('切換盤面至此年月').first);
    await tester.pumpAndSettle();
    expect(pickedYear, isNotNull);
    expect(pickedMonth, inInclusiveRange(1, 12));
  });
}
