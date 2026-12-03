import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/chart_list_parser.dart';
import 'package:ziwei/voice_birth_parser.dart';
import 'package:ziwei/ziwei.dart';

void main() {
  group('無效國曆日期嚴格攔截', () {
    test('isValidSolarDate 與 chartFromSolar 拒絕不存在日期與越界年份', () {
      const bad = [
        (2000, 2, 30),
        (2023, 2, 29),
        (1900, 2, 29),
        (2100, 2, 29),
        (2024, 4, 31),
        (2024, 0, 10),
        (2024, 13, 1),
        (2024, 1, 0),
        (1599, 12, 31),
        (2601, 1, 1),
      ];
      for (final (y, m, d) in bad) {
        expect(isValidSolarDate(y, m, d), isFalse, reason: '$y-$m-$d');
        expect(() => chartFromSolar(y, m, d, 12, 0, '男'), throwsArgumentError,
            reason: '$y-$m-$d');
      }
      expect(() => toLunar(2000, 2, 30), throwsArgumentError);
      expect(() => toLunar(2023, 2, 29), throwsArgumentError);
      expect(() => hourZhi(-1), throwsArgumentError);
      expect(() => hourZhi(24), throwsArgumentError);
    });

    test('合法閏年 2/29 與上下界日期皆可排盤', () {
      for (final y in [1600, 2000, 2024, 2400]) {
        expect(isValidSolarDate(y, 2, 29), isTrue);
        final c = chartFromSolar(y, 2, 29, 23, 30, '男');
        expect(c.palaces.length, 12);
      }
      expect(chartFromSolar(1600, 1, 1, 0, 0, '女').palaces.length, 12);
      expect(chartFromSolar(2600, 12, 31, 23, 59, '女').palaces.length, 12);
    });

    test('VoiceBirthParser 與 ChartListParser 拒絕不存在日期', () {
      final v1 = VoiceBirthParser.parse('2000年2月30日 下午3點 男');
      expect(v1.isValid, isFalse);
      expect(v1.solarDate, isNull);

      final v2 = VoiceBirthParser.parse('2023年2月29日 早上8點 女');
      expect(v2.isValid, isFalse);
      expect(v2.solarDate, isNull);

      expect(ChartListParser.parseYmd('2000-02-30'), isNull);
      expect(ChartListParser.parseYmd('1599-12-31'), isNull);
      expect(ChartListParser.parseYmd('2024-02-29'), DateTime(2024, 2, 29));
    });
  });

  group('早／晚子時跨日與換年邊界矩陣', () {
    test('閏年 2/28 23:59（隔日）與 2/29 00:00 一致，當日則不同日', () {
      final c0 = chartFromSolar(2024, 2, 29, 0, 0, '男',
          school: const School(lateZi: '隔日'));
      final cNext = chartFromSolar(2024, 2, 28, 23, 59, '男',
          school: const School(lateZi: '隔日'));
      final cSame = chartFromSolar(2024, 2, 28, 23, 59, '男',
          school: const School(lateZi: '當日'));

      expect(hourZhi(cNext.hour), 0);
      expect(hourZhi(c0.hour), 0);
      expect(cNext.mingIndex, c0.mingIndex);
      expect(cNext.lunar.year, c0.lunar.year);
      expect(cNext.lunar.month, c0.lunar.month);
      expect(cNext.lunar.day, c0.lunar.day);
      expect(cSame.lunar.day, isNot(c0.lunar.day));
    });

    test('平年 2/28 23:30 隔日與 3/1 00:30 一致；除夕 2024-02-09 23:30 跨農曆年', () {
      final f28 = chartFromSolar(2023, 2, 28, 23, 30, '女',
          school: const School(lateZi: '隔日'));
      final m01 = chartFromSolar(2023, 3, 1, 0, 30, '女',
          school: const School(lateZi: '隔日'));
      expect([f28.lunar.year, f28.lunar.month, f28.lunar.day],
          [m01.lunar.year, m01.lunar.month, m01.lunar.day]);

      final eveNext = chartFromSolar(2024, 2, 9, 23, 30, '男',
          school: const School(lateZi: '隔日'));
      final eveSame = chartFromSolar(2024, 2, 9, 23, 30, '男',
          school: const School(lateZi: '當日'));
      expect([eveNext.lunar.year, eveNext.lunar.month, eveNext.lunar.day],
          [2024, 1, 1]);
      expect(eveSame.lunar.year, 2023);
      expect(eveSame.lunar.month, 12);
    });
  });
}
