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
      lateZi: '當日',
      leap: '下月',
      huoLing: '火順鈴逆',
      tianma: '月馬',
      xiaoxian: '皆順',
      shenshaRule: '陰陽順逆',
    );
    expect(roundTrip.isDefault, isFalse);
    expect(zw.School.fromJson(roundTrip.toJson()), roundTrip);

    final cWu = zw.chartFromSolar(1988, 8, 15, 10, 20, '女', school: const zw.School(wu: '貪陰陽機'));
    expect(cWu.sihuaMap, {'祿': '貪狼', '權': '太陰', '科': '太陽', '忌': '天機'});
    expect(cWu.palaces[0].stars.contains('太陽'), isTrue);
    expect(cWu.palaces[3].stars.contains('貪狼'), isTrue);

    final cRen = zw.chartFromSolar(1992, 4, 6, 7, 34, '男', school: const zw.School(ren: '梁紫府武'));
    expect(cRen.sihuaMap, {'祿': '天梁', '權': '紫微', '科': '天府', '忌': '武曲'});
    expect(cRen.palaces[11].stars.contains('天府'), isTrue);

    Map<String, int> hlPos(zw.Chart ch) => {
          for (var i = 0; i < 12; i++)
            for (final s in ch.palaces[i].stars)
              if (s == '火星' || s == '鈴星') s: i,
        };
    expect(hlPos(zw.chartFromSolar(1988, 8, 15, 10, 20, '女', school: const zw.School(huoLing: '火順鈴逆'))),
        {'火星': 7, '鈴星': 5});
    expect(hlPos(zw.chartFromSolar(1988, 8, 15, 10, 20, '女', school: const zw.School(huoLing: '陰男陽女逆'))),
        {'火星': 9, '鈴星': 5});

    final cTm = zw.chartFromSolar(1991, 9, 10, 14, 0, '女', school: const zw.School(tianma: '月馬'));
    expect([for (var i = 0; i < 12; i++) if (cTm.palaces[i].stars.contains('天馬')) i], [11]);

    final cXx = zw.chartFromSolar(1991, 9, 10, 14, 0, '女', school: const zw.School(xiaoxian: '皆順'));
    expect((zw.xiaoxian(cXx, 1995).mingIndex, zw.xiaoxian(cXx, 1996).mingIndex), (3, 4));

    final ssAlt = ss.shenshaOf(zw.chartFromSolar(1988, 8, 15, 10, 20, '女', school: const zw.School(shenshaRule: '陰陽順逆')));
    expect({'天才': ssAlt['天才'], '天壽': ssAlt['天壽'], '三台': ssAlt['三台'], '八座': ssAlt['八座']},
        {'天才': 11, '天壽': 9, '三台': 7, '八座': 7});
  });
}
