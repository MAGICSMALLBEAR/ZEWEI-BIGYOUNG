import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/shensha.dart' as ss;
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('擴充流派設定：預設與多選項計算及 JSON 序列化一致', () {
    const def = zw.School();
    expect(def.isDefault, isTrue);
    expect(zw.School.fromJson(const {'geng': '不存在', 'huoLing': '錯'}), def);

    const roundTrip = zw.School(
      geng: '陽武同相',
      wu: '貪陰陽機',
      ren: '梁紫府武',
      gui: '破巨陽貪',
      lateZi: '當日',
      leap: '下月',
      huoLing: '火順鈴逆',
      kuiyue: '文墨寅午',
      tianma: '月馬',
      xiaoxian: '皆順',
      shenshaRule: '陰陽順逆',
      yearSwitch: '立春',
      flowStarLevel: '完整十流曜',
      brightnessSchool: '中州',
      chartMode: '人盤',
    );
    expect(roundTrip.isDefault, isFalse);
    expect(zw.School.fromJson(roundTrip.toJson()), roundTrip);

    final cWu = zw.chartFromSolar(1988, 8, 15, 10, 20, '女',
        school: const zw.School(wu: '貪陰陽機'));
    expect(cWu.sihuaMap, {'祿': '貪狼', '權': '太陰', '科': '太陽', '忌': '天機'});
    expect(cWu.palaces[0].stars.contains('太陽'), isTrue);
    expect(cWu.palaces[3].stars.contains('貪狼'), isTrue);

    final cRen = zw.chartFromSolar(1992, 4, 6, 7, 34, '男',
        school: const zw.School(ren: '梁紫府武'));
    expect(cRen.sihuaMap, {'祿': '天梁', '權': '紫微', '科': '天府', '忌': '武曲'});
    expect(cRen.palaces[11].stars.contains('天府'), isTrue);

    Map<String, int> hlPos(zw.Chart ch) => {
          for (var i = 0; i < 12; i++)
            for (final s in ch.palaces[i].stars)
              if (s == '火星' || s == '鈴星') s: i,
        };
    expect(
        hlPos(zw.chartFromSolar(1988, 8, 15, 10, 20, '女',
            school: const zw.School(huoLing: '火順鈴逆'))),
        {'火星': 7, '鈴星': 5});
    expect(
        hlPos(zw.chartFromSolar(1988, 8, 15, 10, 20, '女',
            school: const zw.School(huoLing: '陰男陽女逆'))),
        {'火星': 9, '鈴星': 5});

    final cTm = zw.chartFromSolar(1991, 9, 10, 14, 0, '女',
        school: const zw.School(tianma: '月馬'));
    expect([
      for (var i = 0; i < 12; i++)
        if (cTm.palaces[i].stars.contains('天馬')) i
    ], [
      11
    ]);

    final cXx = zw.chartFromSolar(1991, 9, 10, 14, 0, '女',
        school: const zw.School(xiaoxian: '皆順'));
    expect((zw.xiaoxian(cXx, 1995).mingIndex, zw.xiaoxian(cXx, 1996).mingIndex),
        (3, 4));

    final ssAlt = ss.shenshaOf(zw.chartFromSolar(1988, 8, 15, 10, 20, '女',
        school: const zw.School(shenshaRule: '陰陽順逆')));
    expect({
      '天才': ssAlt['天才'],
      '天壽': ssAlt['天壽'],
      '三台': ssAlt['三台'],
      '八座': ssAlt['八座']
    }, {
      '天才': 11,
      '天壽': 9,
      '三台': 7,
      '八座': 7
    });
  });

  test('第三批門派擴充：癸干變體／立春換年／全十流曜／中州亮度／天地人三盤', () {
    // 1. 癸干四化變體：1993 癸酉年
    final cGuiDef = zw.chartFromSolar(1993, 5, 10, 10, 0, '男');
    final cGuiAlt = zw.chartFromSolar(1993, 5, 10, 10, 0, '男',
        school: const zw.School(gui: '破巨陽貪'));
    expect(cGuiDef.sihuaMap['科'], '太陰');
    expect(cGuiAlt.sihuaMap['科'], '太陽');

    // 2. 立春換年：2024-02-04 16:27 左右立春
    final cBefore = zw.chartFromSolar(2024, 2, 4, 10, 0, '男',
        school: const zw.School(yearSwitch: '立春'));
    final cAfter = zw.chartFromSolar(2024, 2, 4, 20, 0, '男',
        school: const zw.School(yearSwitch: '立春'));
    expect(cBefore.yearGz, '癸卯');
    expect(cAfter.yearGz, '甲辰');

    // 3. 流月／流日／流時完整十流曜
    final cCompact = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final cFull = zw.chartFromSolar(1990, 7, 12, 4, 56, '男',
        school: const zw.School(flowStarLevel: '完整十流曜'));
    expect(zw.monthPeriod(cCompact, 2026, 3).stars.length, 3);
    final mpFull = zw.monthPeriod(cFull, 2026, 3);
    final (dpFull, _) = zw.dayPeriod(cFull, 2026, 3, 15);
    final hpFull = zw.hourPeriod(cFull, dpFull, 2);
    expect(mpFull.stars.length, 10);
    expect(dpFull.stars.length, 10);
    expect(hpFull.stars.length, 10);
    expect(
        dpFull.stars.keys.toSet().containsAll(['日祿', '日魁', '日昌', '日馬', '日喜']),
        isTrue);
    expect(hpFull.stars.keys.toSet().containsAll(['時祿', '時鉞', '時曲', '時鸞']),
        isTrue);

    // 4. 亮度流派切換：太陽在戌宮 全書=不 / 中州=陷；全書補齊 60 星含核心輔煞與雜曜
    expect(zw.brightnessTable['太陽']![zw.xu], '不');
    expect(zw.zhongzhouBrightnessTable['太陽']![zw.xu], '陷');
    expect(zw.zhongzhouBrightnessTable['火星']![zw.wei], '閒');
    expect(zw.zhongzhouBrightnessTable['左輔']![zw.hai], '閒');
    expect(zw.brightnessTable.length, 60);
    for (final e in zw.brightnessTable.entries) {
      expect(e.value.length, 12, reason: e.key);
      expect(RegExp(r'^[廟旺得利平不陷-]+$').hasMatch(e.value), isTrue,
          reason: '${e.key}: ${e.value}');
    }
    expect(zw.starBrightness('天刑', zw.yin), '廟');
    expect(zw.starBrightness('天姚', zw.mao), '廟');
    expect(zw.starBrightness('大耗', zw.zi), '旺');
    expect(zw.starBrightness('左輔', zw.chou), '廟');
    expect(zw.starBrightness('截空', zw.zi), '陷');

    // 4b. 魁鉞起法切換：1981 辛酉年 & 2021 辛丑流年
    final cKy = zw.chartFromSolar(1981, 6, 15, 10, 0, '男',
        school: const zw.School(kuiyue: '文墨寅午'));
    expect(cKy.palaces.indexWhere((p) => p.stars.contains('天魁')), zw.yin);
    expect(cKy.palaces.indexWhere((p) => p.stars.contains('天鉞')), zw.wu);
    final ypKy = zw.yearPeriod(2021, school: cKy.school);
    expect(ypKy.stars['年魁'], zw.yin);
    expect(ypKy.stars['年鉞'], zw.wu);

    // 5. 中州天地人三盤立極：地盤=身宮立極，人盤=福德宮(origMing+2)立極，星曜落宮不變
    final cTian = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final cDi = zw.chartFromSolar(1990, 7, 12, 4, 56, '男',
        school: const zw.School(chartMode: '地盤'));
    final cRen = zw.chartFromSolar(1990, 7, 12, 4, 56, '男',
        school: const zw.School(chartMode: '人盤'));
    expect(cDi.mingIndex, cDi.shenIndex);
    expect(cDi.palaces[cDi.shenIndex].name, '命宮');
    expect(cRen.mingIndex, (cTian.mingIndex + 2) % 12);
    expect(cRen.palaces[(cTian.mingIndex + 2) % 12].name, '命宮');
    expect(cDi.ziweiIndex, cTian.ziweiIndex);
    expect(cRen.ziweiIndex, cTian.ziweiIndex);
  });
}
