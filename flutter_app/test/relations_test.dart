// 宮位四面（relations.dart）：簡少年 ch11-1 範例盤＋宮位面板顯示
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/relations.dart' as rl;
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  // 簡少年 ch11 p9 範例盤：命宮在戌（天同），對宮辰巨門化權，暗合卯宮貪狼化忌
  final chart = zw.chartFromSolar(1983, 6, 14, 16, 19, '男');

  test('本命：三方四正權重、夾宮要成對、暗合宮四化', () {
    final r = rl.palaceRelations(chart, chart.mingIndex);
    expect(r.layers, ['本命']);
    expect([for (final x in r.szz) x.index], [10, 4, 2, 6]);
    expect([for (final x in r.szz) x.weight], [1.0, 1.0, 0.5, 0.5]);
    expect(r.szz[1].hua, [('本命', '巨門', '權')]);
    expect(r.flank, isEmpty, reason: '左右兩宮沒有成對的星');
    expect(r.anheIndex, 3);
    expect(r.anheHua, [('本命', '貪狼', '忌')]);
    expect(r.tally, {'祿': 0.0, '權': 1.0, '科': 0.5, '忌': 1.0, '吉': 1.0, '煞': 0.5});
  });

  test('疊 2026 大限、流年：流魁流鉞夾命、流年三奇拱、明祿暗祿與明祿暗忌', () {
    final ov = zw.overlay(chart, 2026);
    final r = rl.palaceRelations(chart, chart.mingIndex, rl.relationLayers(chart, ov));
    expect(r.layers, ['本命', '大限', '流年']);
    expect(r.flank.map((f) => '${f.name}:${f.pair.join('|')}'), contains('魁鉞夾:年魁|年鉞'));
    expect(r.gong.map((g) => g.name), containsAll(['昌曲拱', '三奇拱（流年）', '煞忌沖']));
    expect(r.anheCombos, [('明祿暗祿', '吉'), ('明祿暗忌', '凶')]);
  });

  test('祿存宮被羊陀夾：本宮無忌無煞時不成立', () {
    for (var i = 0; i < 12; i++) {
      if (!chart.palaces[i].stars.contains('祿存')) continue;
      final r = rl.palaceRelations(chart, i);
      final yt = r.flank.where((f) => f.pair.join() == '擎羊陀羅').toList();
      expect(yt, hasLength(1));
      final bad = r.szz[0].bad.isNotEmpty || r.szz[0].hua.any((h) => h.$3 == '忌');
      expect(yt.first.ok, bad);
    }
  });

  testWidgets('宮位面板列出三方四正・夾宮・暗合', (tester) async {
    rootBundle.clear();
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ZiweiApp(
        loadLibrary: () async => LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2})));
    for (var i = 0; i < 20 && find.text('命宮').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await tester.longPress(find.text('命宮').first);
    await tester.pumpAndSettle();
    final section = find.byKey(const ValueKey('relations-section'));
    await tester.scrollUntilVisible(section, 400, scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    expect(section, findsOneWidget);
    expect(find.textContaining('三方四正・夾宮・暗合（含大限、流年）'), findsOneWidget);
    expect(find.byKey(const ValueKey('relations-tally')), findsOneWidget);
    expect(find.textContaining('本宮、對宮、夾宮、暗合宮各 100%'), findsOneWidget);
    expect(find.textContaining('對宮 '), findsWidgets);
  });
}
