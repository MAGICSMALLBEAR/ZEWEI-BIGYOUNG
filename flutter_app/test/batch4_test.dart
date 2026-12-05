import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/extra.dart' as ex;
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart' show ZiweiApp;
import 'package:ziwei/rectification.dart' as rect;
import 'package:ziwei/zeri.dart' as zr;
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

void main() {
  test('合盤進階：交叉飛星、忌沖、主星配對與大限同步對照', () {
    final me = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final other = zw.chartFromSolar(1992, 3, 18, 14, 20, '女');
    final deep = ex.synastryDeep(me, other, targetYear: 2026);
    expect(deep.aToB.length, 6);
    expect(deep.bToA.length, 6);
    expect(
      deep.aToB.every(
        (r) => r.items.any((it) => it.hua == '忌' && it.clashPalace.isNotEmpty),
      ),
      isTrue,
    );
    expect(deep.starMatch.meStars.isNotEmpty, isTrue);
    expect(deep.decadeSync.year, 2026);
    expect(deep.decadeSync.me.palace, '田宅');
    expect(deep.decadeSync.other.palace, '子女');
    expect(deep.compositeScore, 74);
  });

  test('擇日進階：生肖／日柱避沖與連動流年大限', () {
    final me = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final plain = zr.zeriRange(me, 'contract', 2026, 11, 10, 15);
    final adv = zr.zeriRange(me, 'contract', 2026, 11, 10, 15, advanced: true);
    expect(plain.length, 15);
    expect(adv.length, 15);
    expect(adv.first.score, -6);
    const markers = ['避沖', '合太歲', '三合日', '日柱六合', '連動', '警示'];
    expect(
      plain.every((d) => d.reasons.every((r) => !markers.any(r.contains))),
      isTrue,
    );
    expect(
      adv.any((d) => d.reasons.any((r) => markers.any(r.contains))),
      isTrue,
    );
  });

  test('擇日進階：晚子時「隔日」與「當日」設定應正確對應出生日支避沖與六合', () {
    final cNext = zw.chartFromSolar(
      1990, 7, 12, 23, 30, '男',
      school: const zw.School(lateZi: '隔日'),
    );
    final cSame = zw.chartFromSolar(
      1990, 7, 12, 23, 30, '男',
      school: const zw.School(lateZi: '當日'),
    );
    final advNext = zr.zeriRange(cNext, 'contract', 2026, 11, 10, 15, advanced: true);
    final advSame = zr.zeriRange(cSame, 'contract', 2026, 11, 10, 15, advanced: true);
    expect(advNext[9].reasons, contains('避沖：當日酉沖出生日支卯 -2'));
    expect(advNext[10].reasons, contains('日柱六合：當日戌與出生日支卯六合 +1'));
    expect(advSame[8].reasons, contains('避沖：當日申沖出生日支寅 -2'));
    expect(advSame[11].reasons, contains('日柱六合：當日亥與出生日支寅六合 +1'));
  });

  test('定盤進階：外貌身形特徵、專項規則檢查與多維特徵勾選計分', () {
    expect(rect.rectifyTraitOptions.length, 12);
    for (final h in [0, 6, 12, 18]) {
      final c = zw.chartFromSolar(1990, 7, 12, h, 30, '男');
      final prof = rect.inspectCandidateProfile(c);
      expect(prof.appearance.summary, contains('體型：'));
      expect(prof.appearance.summary, contains('臉型：'));
      expect(prof.siblingsNote, startsWith('手足：'));
      expect(prof.marriageNote, startsWith('婚姻：'));
      expect(prof.careerNote, startsWith('職業：'));
      final rules = rect.evaluateTraits(c, const ['body_lean', 'body_solid', 'car_manage']);
      expect(rules.length, 3);
    }
    final cands = rect.compareBirthHours(
      1990, 7, 12, '男', const zw.School(), const [],
      traits: const ['body_solid', 'car_manage'],
    );
    expect(cands.length, 13);
    expect(cands.every((c) => c.traitTotal == 2 && c.total == 2), isTrue);
  });

  testWidgets('第四批 UI 整合：擇日避沖開關與定盤外貌特徵顯示', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ZiweiApp(
      loadLibrary: () async => LibraryData(),
      saveLibrary: (_) async {},
    ));
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      if (find.text('運勢').evaluate().isNotEmpty) break;
    }

    await openTool(tester, '擇日');
    expect(find.byKey(const ValueKey('zeri-advanced')), findsOneWidget);
    expect(find.text('納入生肖／日柱避沖與大限流年連動'), findsOneWidget);

    Navigator.of(tester.element(find.byKey(const ValueKey('zeri-advanced')))).pop();
    await tester.pumpAndSettle();

    await openTool(tester, '定盤');
    expect(find.textContaining('外貌：'), findsWidgets);
    expect(find.textContaining('手足：'), findsWidgets);
  });
}
