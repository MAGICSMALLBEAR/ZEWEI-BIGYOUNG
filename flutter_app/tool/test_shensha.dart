// 神煞雜曜驗證：dart run tool/test_shensha.dart
import 'dart:io';
import '../lib/ziwei.dart' as zw;
import '../lib/shensha.dart';

int fails = 0;
void expect(bool ok, String msg) {
  if (!ok) {
    fails++;
    print('FAIL $msg');
  }
}

void main() {
  // 簡少年 ch1-6 範例盤：2016-08-17 12:54 男（丙申年七月十五日午時，陽男木三局）
  final c = zw.chartFromSolar(2016, 8, 17, 12, 54, '男');
  expect(c.yearGz == '丙申', '年干支 ${c.yearGz}');
  expect(c.lunar.month == 7 && c.lunar.day == 15, '農曆 ${c.lunar.month}/${c.lunar.day}');
  final by = shenshaByPalace(c);
  for (var i = 0; i < 12; i++) {
    final p = c.palaces[i];
    print('${p.gan}${p.zhi} ${p.name.padRight(3, '　')} ${p.stars.join(' ')} ｜ ${by[i].join(' ')}');
  }
  // 講義 p48：辰宮 華蓋、蜚廉、旬空、截空
  for (final s in ['華蓋', '蜚廉', '旬空', '截空']) {
    expect(by[zw.chen].contains(s), '辰宮應有 $s');
  }
  // 規則抽查
  expect(jiekong(0) == zw.shen && jiekong(5) == zw.you, '甲己截空申酉');
  expect(jiekong(1) == zw.wei && jiekong(6) == zw.wu, '乙庚截空未午');
  expect(xunkong(0, 0) == zw.xu, '甲子旬空戌');
  expect(xunkong(1, 1) == zw.hai, '乙丑旬空亥');
  // 每顆雜曜都排得進盤
  for (var y = 1930; y < 2040; y += 7) {
    for (var h = 0; h < 24; h += 5) {
      final cc = zw.chartFromSolar(y, (y % 12) + 1, (y % 27) + 1, h, 0, y.isEven ? '男' : '女');
      final pos = shenshaOf(cc);
      expect(pos.length == shenshaList.length, '$y 星數 ${pos.length}');
      expect(pos.values.every((v) => v >= 0 && v < 12), '$y 位置越界');
      final names = zw.palaceNames;
      expect(names[(cc.mingIndex - pos['天傷']!) % 12] == '交友', '$y 天傷不在交友');
      expect(names[(cc.mingIndex - pos['天使']!) % 12] == '疾厄', '$y 天使不在疾厄');
    }
  }
  if (fails == 0) {
    print('PASS 神煞雜曜測試全部通過（${shenshaList.length} 顆）');
  } else {
    print('$fails problems');
    exit(1);
  }
}
