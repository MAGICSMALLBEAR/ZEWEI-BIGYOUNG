// 匯出命主、身主、十二神對照資料給 PWA 與 Python 版對跑：
//   dart run tool/export_gods.dart   → ../app/fixtures/gods.json
import 'dart:convert';
import 'dart:io';

import '../lib/palace_tools.dart';
import '../lib/shensha.dart';
import '../lib/ziwei.dart' as zw;

void main() {
  final iz = jsonDecode(File('../app/fixtures/iztro_gods.json').readAsStringSync());
  final charts = [];
  for (final e in iz['charts'] as List) {
    final b = e['in'] as List;
    for (final leap in ['本月', '月中']) {
      final c = zw.chartFromSolar(b[0], b[1], b[2], b[3], b[4], b[5],
          school: zw.School(leap: leap));
      charts.add({
        'in': b,
        'leap': leap,
        'ming': mingZhu(c),
        'shen': shenZhu(c),
        'gods': twelveGodsOf(c),
        'laiyin': laiyinIndex(c),
        'selfHua': {
          for (final g in zw.gengVariants.keys)
            g: [
              for (final h in selfHuaOf(zw.chartFromSolar(b[0], b[1], b[2], b[3], b[4], b[5],
                  school: zw.School(leap: leap, geng: g))))
                [h.palace, h.hua, h.star, h.centripetal]
            ]
        },
      });
    }
  }
  final out = {
    'groups': [
      for (final g in twelveGodGroups)
        {'key': g.key, 'label': g.label, 'rule': g.rule, 'names': g.names, 'meanings': g.meanings}
    ],
    'mingZhu': mingZhuByZhi,
    'shenZhu': shenZhuByZhi,
    'flow': {
      for (var z = 0; z < 12; z++) '$z': {'suiqian': suiqianOf(z), 'jiangqian': jiangqianOf(z)}
    },
    'laiyinMeaning': laiyinMeaning,
    'charts': charts,
  };
  File('../app/fixtures/gods.json').writeAsStringSync(jsonEncode(out));
  print('gods.json：${charts.length} 張盤');
}
