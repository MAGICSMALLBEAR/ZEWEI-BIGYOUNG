import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/cards_chart_link.dart';
import 'package:ziwei/cards_data.dart';
import 'package:ziwei/cards_ui.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('全部 70 張牌卡與命盤連動計算正確（主星／雙星／空宮／四化／雜曜／長生）', () {
    final chart = zw.chartFromSolar(1992, 4, 6, 7, 34, '男');
    final ov = zw.overlay(chart, 2026);
    for (final c in allZiweiCards) {
      final link = linkCardToChart(c, chart, overlay: ov);
      if (c.id != 'main.空宮') {
        expect(link.matches, isNotEmpty, reason: '${c.id} 應對應到宮位');
      }
    }
    final luCard = allZiweiCards.firstWhere((c) => c.id == 'aux.化祿');
    final luLink = linkCardToChart(luCard, chart, overlay: ov);
    expect(luLink.matches.any((m) => m.palaceIndex == 4 && m.title.contains('生年化祿')), isTrue);

    final qishaCard = allZiweiCards.firstWhere((c) => c.id == 'main.紫微七殺');
    final qishaLink = linkCardToChart(qishaCard, chart, overlay: ov);
    expect(qishaLink.indices, {5}); // 紫殺同坐巳宮

    final lifeCard = allZiweiCards.firstWhere((c) => c.id == 'life.長生');
    final lifeLink = linkCardToChart(lifeCard, chart, overlay: ov);
    expect(lifeLink.matches.single.title, contains('長生'));
  });

  testWidgets('ZiweiCardsPage 傳入命盤時可抽牌並點選在盤面高亮', (tester) async {
    final chart = zw.chartFromSolar(1992, 4, 6, 7, 34, '男');
    Set<int>? located;
    await tester.pumpWidget(
      MaterialApp(
        home: ZiweiCardsPage(
          chart: chart,
          overlay: zw.overlay(chart, 2026),
          onLocatePalaces: (indices, focus, label) => located = indices,
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('cd-quick')));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.text('命盤連動落點'), findsWidgets);
    final btn = find.text('在盤面高亮').first;
    await tester.ensureVisible(btn);
    await tester.tap(btn);
    await tester.pumpAndSettle();
    expect(located, isNotNull);
  });
}
