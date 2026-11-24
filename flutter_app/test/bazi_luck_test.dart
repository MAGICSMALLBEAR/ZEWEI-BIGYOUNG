// 八字整合：十神、藏干十神、大運、起運、日主強弱（App 與 PWA 全面對照見 app/fixtures/bazi.json、mobile/bazi_test.mjs）
// 兩張範例盤的十神、藏干、起運與大運，與使用者提供的其他排盤工具截圖逐項一致
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/bazi.dart' as bz;
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('十神：同我比劫、我生食傷、我剋財、剋我官殺、生我印，陰陽相同取前者', () {
    // 日主戊（陽土）
    expect([for (var g = 0; g < 10; g++) bz.tenGodOf(4, g)].join(), '殺官梟印比劫食傷才財');
    // 日主乙（陰木）
    expect([for (var g = 0; g < 10; g++) bz.tenGodOf(1, g)].join(), '劫比傷食財才官殺印梟');
  });

  test('1958-03-12 08:20 男：陽年男順行，8 年 1 月 4 天起運，丙辰 9 歲起', () {
    final c = zw.chartFromSolar(1958, 3, 12, 8, 20, '男');
    final p = bz.baziPillars(c);
    expect(bz.pillarsText(p), '戊戌 乙卯 戊子 丙辰');
    expect(bz.stemTenGods(p), ['比', '官', '主', '梟']);
    expect(bz.hiddenTenGods(p).map((e) => e.join()), ['比傷印', '官', '財', '比官財']);
    final l = bz.baziLuck(c);
    expect(l.forward, isTrue);
    expect(l.term.name, '清明');
    expect([l.years, l.months, l.days, l.startAge], [8, 1, 4, 9]);
    expect([for (var i = 0; i < 10; i++) '${bz.gz(l.pillars[i])}${l.ageAt(i)}'].join(' '),
        '丙辰9 丁巳19 戊午29 己未39 庚申49 辛酉59 壬戌69 癸亥79 甲子89 乙丑99');
    expect(l.yearAt(0), 1966);
    expect(l.stepAtAge(8), isNull);
    expect(l.stepAtAge(9), 0);
    expect(l.stepAtAge(28), 1);
    expect(bz.baziLuckText(c), '8年1月4天起運・虛歲9・順行');
    expect(l.startText, '出生後 8 年 1 月 4 天起運');
  });

  test('1953-07-03 14:10 男：陰年男逆行，9 年 0 月 29 天起運，丁巳 10 歲起', () {
    final c = zw.chartFromSolar(1953, 7, 3, 14, 10, '男');
    final p = bz.baziPillars(c);
    expect(bz.pillarsText(p), '癸巳 戊午 乙卯 癸未');
    expect(bz.stemTenGods(p), ['梟', '財', '主', '梟']);
    expect(bz.hiddenTenGods(p).map((e) => e.join()), ['傷財官', '食才', '比', '才食比']);
    final l = bz.baziLuck(c);
    expect(l.forward, isFalse);
    expect(l.term.name, '芒種');
    expect([l.years, l.months, l.days, l.startAge], [9, 0, 29, 10]);
    expect([for (var i = 0; i < 4; i++) '${bz.gz(l.pillars[i])}${l.ageAt(i)}'].join(' '), '丁巳10 丙辰20 乙卯30 甲寅40');
  });

  test('日主強弱：天干 10、地支年 10 月 30 日 15 時 15，比劫印合計', () {
    final a = bz.dayStrength(zw.chartFromSolar(1958, 3, 12, 8, 20, '男'));
    // 年干戊 10＋戌中戊 6、丁 1＋時干丙 10＋辰中戊 9 ＝ 36
    expect(a.score, 36);
    expect(a.label, '身弱');
    expect(a.deLing, isFalse, reason: '卯月木剋土');
    expect(a.parts.fold<int>(0, (s, e) => s + e.$4), 360);
    final b = bz.dayStrength(zw.chartFromSolar(1953, 7, 3, 14, 10, '男'));
    // 癸 10＋癸 10＋卯中乙 15＋未中乙 1.5 ＝ 36.5 → 37
    expect(b.score, 37);
    expect(bz.dayStrengthText(zw.chartFromSolar(1953, 7, 3, 14, 10, '男')), '乙木　身弱 37 分');
    // 分數只會在 0–100
    for (var y = 1950; y < 2030; y += 7) {
      final s = bz.dayStrength(zw.chartFromSolar(y, 5, 9, 10, 0, '女'));
      expect(s.score, inInclusiveRange(0, 100));
    }
  });

  test('藏干表：本氣在前', () {
    expect(bz.hiddenStems.length, 12);
    expect([for (final h in bz.hiddenStems) zw.ganChars[h.first]].join(), '癸己甲乙戊丙丁己庚辛戊壬');
    expect(bz.charElement('丙'), 1);
    expect(bz.charElement('子'), 4);
    expect(bz.charElement('命'), isNull);
  });
}
