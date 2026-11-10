// 門派設定與流月／流日／流時的引擎驗收（純計算，不開畫面）
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  group('門派設定', () {
    test('預設值與不帶設定排出的盤完全相同', () {
      final a = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      final b = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School());
      expect(b.mingIndex, a.mingIndex);
      expect([for (final p in b.palaces) p.stars.join()], [for (final p in a.palaces) p.stars.join()]);
      expect(const zw.School().isDefault, isTrue);
    });

    test('晚子時：隔日推到隔天、當日不推，時辰都是子時', () {
      final next = zw.chartFromSolar(2026, 3, 1, 23, 30, '男');
      final same = zw.chartFromSolar(2026, 3, 1, 23, 30, '男', school: const zw.School(lateZi: '當日'));
      expect(next.hourZhiIndex, 0);
      expect(same.hourZhiIndex, 0);
      expect(next.lunar.day, same.lunar.day + 1);
      // 01:00 前的早子時不受設定影響
      final early = zw.chartFromSolar(2026, 3, 1, 0, 30, '男', school: const zw.School(lateZi: '當日'));
      expect(early.lunar.day, zw.chartFromSolar(2026, 3, 1, 0, 30, '男').lunar.day);
    });

    test('閏月預設「月中」（與 iztro 相同）：1990-07-12 閏五月二十日算六月，命宮在巳', () {
      expect(const zw.School().leap, '月中');
      final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      expect([c.month, zw.zhiChars[c.mingIndex], c.bureau], [6, '巳', '金四局']);
      final old = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));
      expect([old.month, zw.zhiChars[old.mingIndex]], [5, '辰']);
      // 舊設定檔沒有 leap 欄位 → 月中；明確寫本月 → 本月
      expect(zw.School.fromJson({}).leap, '月中');
      expect(zw.School.fromJson({'leap': '本月'}).leap, '本月');
    });

    test('閏月：2023 閏二月（3/22 起）三種算法', () {
      final lun = zw.toLunar(2023, 4, 10);
      expect([lun.month, lun.isLeap, lun.day], [2, true, 20]);
      int m(int y, int mo, int d, String rule) =>
          zw.chartFromSolar(y, mo, d, 10, 0, '女', school: zw.School(leap: rule)).month;
      expect(m(2023, 4, 10, '本月'), 2);
      expect(m(2023, 4, 10, '下月'), 3);
      expect(m(2023, 4, 10, '月中'), 3); // 閏二月二十
      expect(m(2023, 3, 25, '月中'), 2); // 閏二月初四
      expect(m(2023, 3, 25, '下月'), 3);
      // 非閏月不受影響
      expect(m(2023, 5, 10, '下月'), zw.toLunar(2023, 5, 10).month);
      // 月份不同，命宮跟著移一格
      final a = zw.chartFromSolar(2023, 4, 10, 10, 0, '女', school: const zw.School(leap: '本月'));
      final b = zw.chartFromSolar(2023, 4, 10, 10, 0, '女', school: const zw.School(leap: '下月'));
      expect((b.mingIndex - a.mingIndex) % 12, 1);
    });

    test('設定檔讀寫：不認得的值退回預設', () {
      const s = zw.School(geng: '陽武陰同', lateZi: '當日', leap: '月中');
      final back = zw.School.fromJson(s.toJson());
      expect(back.toJson(), s.toJson());
      final bad = zw.School.fromJson({'geng': '亂寫', 'lateZi': 3, 'leap': '下月'});
      expect([bad.geng, bad.lateZi, bad.leap], [zw.defaultGeng, '隔日', '下月']);
    });
  });

  group('流月／流日／流時（大耕入門班 p021–022）', () {
    final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', school: const zw.School(leap: '本月'));

    test('流月：斗君起正月順行，月干五虎遁', () {
      final dj = zw.doujun(chart, 2026);
      for (var m = 1; m <= 12; m++) {
        expect(zw.monthPeriod(chart, 2026, m).mingIndex, (dj + m - 1) % 12);
      }
      // 丙午年：丙辛之歲起庚寅 → 正月庚寅、二月辛卯
      expect(zw.monthPeriod(chart, 2026, 1).label, '1月 庚寅');
      expect(zw.monthPeriod(chart, 2026, 2).label, '2月 辛卯');
      expect(zw.monthPeriod(chart, 2026, 1).stars.keys, ['月祿', '月羊', '月陀']);
    });

    test('流日：自流月宮位起初一順行；日干支對萬年曆', () {
      final mp = zw.monthPeriod(chart, 2026, 3);
      for (final d in [1, 2, 13, 30]) {
        expect(zw.dayPeriod(chart, 2026, 3, d).$1.mingIndex, (mp.mingIndex + d - 1) % 12);
      }
      // 2000-01-01 戊午日、1949-10-01 甲子日
      for (final (y, mo, d, gz) in [(2000, 1, 1, '戊午'), (1949, 10, 1, '甲子')]) {
        final l = zw.toLunar(y, mo, d);
        final (p, solar) = zw.dayPeriod(chart, l.year, l.month, l.day, leap: l.isLeap);
        expect('${zw.ganChars[p.gan]}${zw.zhiChars[p.zhi]}', gz);
        expect(solar, '$y-${mo.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}');
      }
    });

    test('流時：自流日宮位起子時順行，時干五鼠遁', () {
      final l = zw.toLunar(2000, 1, 1); // 戊午日
      final (dp, _) = zw.dayPeriod(chart, l.year, l.month, l.day);
      expect(zw.hourPeriod(chart, dp, 0).mingIndex, dp.mingIndex);
      expect(zw.hourPeriod(chart, dp, 5).mingIndex, (dp.mingIndex + 5) % 12);
      expect(zw.hourPeriod(chart, dp, 0).label, '子時 壬子'); // 戊癸日起壬子
      expect(zw.hourPeriod(chart, dp, 1).label, '丑時 癸丑');
    });

    test('閏月與月份天數', () {
      expect(zw.leapMonthOf(2023), 2);
      expect(zw.leapMonthOf(2026), isNull);
      expect(zw.daysInLunarMonth(2023, 2, leap: true), anyOf(29, 30));
      expect(zw.lunarMonthOf(2023, 12), isNotNull); // 十二月落在下一個歲實表
      // 閏月流日的國曆日期正確
      final (_, solar) = zw.dayPeriod(chart, 2023, 2, 20, leap: true);
      expect(solar, '2023-04-10');
    });
  });
}
