// 神煞雜曜驗證：dart run tool/test_shensha.dart
import 'dart:convert';
import 'dart:io';

import '../lib/palace_tools.dart';
import '../lib/shensha.dart';
import '../lib/ziwei.dart' as zw;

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
      const names = zw.palaceNames;
      expect(names[(cc.mingIndex - pos['天傷']!) % 12] == '交友', '$y 天傷不在交友');
      expect(names[(cc.mingIndex - pos['天使']!) % 12] == '疾厄', '$y 天使不在疾厄');
    }
  }
  // 命主、身主、十二神：與 iztro 300 張盤對照（app/fixtures/iztro_gods.json）
  final iz = jsonDecode(File('../app/fixtures/iztro_gods.json').readAsStringSync());
  var godChecks = 0;
  for (final e in iz['charts'] as List) {
    final b = e['in'] as List;
    // iztro 的閏月採「月中」：閏月 16 日起算下個月
    final cc = zw.chartFromSolar(b[0], b[1], b[2], b[3], b[4], b[5],
        school: const zw.School(leap: '月中'));
    final tag = b.join(' ');
    expect(cc.bureau == e['bureau'], '$tag 五行局 ${cc.bureau} ≠ ${e['bureau']}');
    expect(mingZhu(cc) == e['ming'], '$tag 命主 ${mingZhu(cc)} ≠ ${e['ming']}');
    expect(shenZhu(cc) == e['shen'], '$tag 身主 ${shenZhu(cc)} ≠ ${e['shen']}');
    final gods = twelveGodsOf(cc);
    for (final g in twelveGodGroups) {
      for (var z = 0; z < 12; z++) {
        godChecks++;
        expect(gods[g.key]![z] == e['gods'][g.key][z],
            '$tag ${g.label} ${zw.zhiChars[z]}宮 ${gods[g.key]![z]} ≠ ${e['gods'][g.key][z]}');
      }
    }
  }
  print('十二神 $godChecks 格、命主身主 ${(iz['charts'] as List).length} 張與 ${iz['source']} 對照');
  // 來因宮：宮干＝生年干、不落子丑；壬年取寅、辛年取卯
  for (var y = 1984; y < 1994; y++) {
    final cc = zw.chartFromSolar(y, 6, 15, 10, 0, '男');
    final li = laiyinIndex(cc);
    expect(cc.palaces[li].gan == zw.ganChars[cc.yearGan] && li >= 2, '$y 來因宮 ${cc.palaces[li].zhi}');
    if (cc.yearGan == 8) expect(li == zw.yin, '壬年來因應在寅');
    if (cc.yearGan == 7) expect(li == zw.mao, '辛年來因應在卯');
    // 向心自化＝對宮宮干化入本宮；離心＝本宮自化
    for (final h in selfHuaOf(cc)) {
      final src = h.centripetal ? zw.opposite(h.palace) : h.palace;
      final quad = zw.sihuaQuad(zw.ganChars.indexOf(cc.palaces[src].gan), cc.geng);
      expect(quad[['祿', '權', '科', '忌'].indexOf(h.hua)] == h.star && cc.palaces[h.palace].stars.contains(h.star),
          '$y ${h.kind}自化${h.hua} ${h.star} 不符');
    }
  }
  if (fails == 0) {
    print('PASS 神煞雜曜測試全部通過（${shenshaList.length} 顆）');
  } else {
    print('$fails problems');
    exit(1);
  }
}
