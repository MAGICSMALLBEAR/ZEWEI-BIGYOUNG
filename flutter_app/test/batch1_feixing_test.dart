import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ziwei/flying_table_ui.dart';
import 'package:ziwei/palace_tools.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  final chart = zw.chartFromSolar(1990, 5, 15, 14, 30, '男');

  test('FlyingTable 忌沖計算與 mostClashed 與對宮化忌吻合', () {
    final t = FlyingTable(chart);
    for (var i = 0; i < 12; i++) {
      final opp = zw.opposite(i);
      final expected = t.into(opp, '忌').length;
      expect(t.clashCount(i), expected);
      expect(t.clashInto(i).length, expected);
    }
    final top = t.mostClashed();
    if (top.isNotEmpty) {
      final maxVal = t.clashCount(top.first);
      for (var i = 0; i < 12; i++) {
        expect(t.clashCount(i) <= maxVal, isTrue);
      }
    }
  });

  test('來因宮體用展開、星曜陰陽、生年×自化交感、同組串聯、活盤飛星與河洛暗合', () {
    expect(starGenderLabel('太陽'), '男（陽）');
    expect(starGenderLabel('太陰'), '女（陰）');
    expect(starGenderLabel('火星'), '中性');

    final ly = laiyinDetail(chart);
    expect(ly.palace, greaterThanOrEqualTo(2));
    expect(ly.oppositePalace, zw.opposite(ly.palace));
    expect(ly.birthStars.length, 4);
    expect(ly.tiYongSummary, contains('體位為'));
    expect(ly.tiYongSummary, contains('氣數位在'));

    final reactions = birthSelfReactions(chart);
    for (final r in reactions) {
      expect(chart.palaces[r.palace].sihuaMarks.values, contains(r.birthHua));
      expect(r.summary, isNotEmpty);
    }

    final chains = selfHuaChains(chart);
    for (final ch in chains) {
      expect(ch.items.length, greaterThanOrEqualTo(2));
      expect(ch.summary, isNotEmpty);
    }

    final layers = <(String, zw.Period?)>[
      ('本命', null),
      ('大限', zw.decadeOf(chart, 35)),
      ('流年', zw.yearPeriod(2025)),
    ];
    final pf = periodFlyingFrom(chart, chart.mingIndex, layers);
    expect(pf.length, 4);
    for (final pm in pf) {
      expect(pm.sourceRoles.length, 3);
      expect(pm.targetRoles.length, 3);
      expect(pm.clashRoles.length, 3);
    }

    final relMing = heluoAndAnheOf(chart, chart.mingIndex);
    // 命宮(0) 共宗 疾厄(5) -> mingIndex - 5
    expect(relMing.heluoPartner, (chart.mingIndex - 5) % 12);
    expect(relMing.heluoLabel, contains('一六共宗'));
    expect(relMing.anhePartner, zw.anhe(chart.mingIndex));

    final fudeIdx = (chart.mingIndex - 10) % 12;
    final relFude = heluoAndAnheOf(chart, fudeIdx);
    expect(relFude.heluoPartner, isNull);
  });

  testWidgets('FlyingTableView 顯示忌沖欄位與摘要', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: FlyingTableView(chart: chart)),
      ),
    ));
    expect(find.text('忌沖'), findsOneWidget);
    expect(find.textContaining('被忌沖最多'), findsWidgets);
  });
}
