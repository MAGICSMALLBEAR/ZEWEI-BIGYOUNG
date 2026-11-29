// 匯出自化箭頭位置給 PWA 對跑（mobile/self_hua_arrows_test.mjs）
//   dart run tool/export_self_hua_arrows.dart   → ../app/fixtures/self_hua_arrows.json
// 涵蓋：宮格邊緣短箭頭、向心跨中宮長線（含對宮互相向心）、祿權科忌篩選、設定值正規化。
import 'dart:convert';
import 'dart:io';
import '../lib/palace_tools.dart';
import '../lib/self_hua_geometry.dart';
import '../lib/ziwei.dart' as zw;

const grid = {
  5: [0, 0], 6: [1, 0], 7: [2, 0], 8: [3, 0],
  4: [0, 1], 9: [3, 1],
  3: [0, 2], 10: [3, 2],
  2: [0, 3], 1: [1, 3], 0: [2, 3], 11: [3, 3],
};

double r2(double v) => (v * 100).round() / 100;

void main() {
  // 挑幾張向心自化多、且有對宮互相向心的盤（逐日掃描，結果固定）
  final births = <List<Object>>[
    [1990, 7, 12, 4, 56, '男'],
  ];
  var d = DateTime.utc(1960, 1, 1);
  while (births.length < 4 && d.year < 2000) {
    for (final h in const [1, 9, 17]) {
      final c = zw.chartFromSolar(d.year, d.month, d.day, h, 30, d.day.isEven ? '男' : '女');
      final cp = selfHuaOf(c).where((s) => s.centripetal).toList();
      final mutual = cp.any((a) => cp.any((b) => b.palace == (a.palace + 6) % 12));
      if (cp.length >= 3 && mutual) {
        births.add([d.year, d.month, d.day, h, 30, d.day.isEven ? '男' : '女']);
        break;
      }
    }
    d = d.add(const Duration(days: 37));
  }
  final modes = [
    {'long': false, 'hidden': <String>[]},
    {'long': true, 'hidden': <String>[]},
    {'long': true, 'hidden': ['權', '科']},
    {'long': false, 'hidden': ['忌']},
  ];
  final cases = <Map<String, dynamic>>[];
  for (final b in births) {
    final c = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int, b[5] as String);
    for (final m in modes) {
      final arrows = selfHuaPoints(selfHuaOf(c), grid, 100, 125,
          longCentripetal: m['long'] as bool, hiddenHua: {...(m['hidden'] as List<String>)});
      cases.add({
        'birth': b,
        'long': m['long'],
        'hidden': m['hidden'],
        'arrows': [
          for (final a in arrows)
            [a.palace, a.hua, a.star, a.centripetal, a.long, r2(a.x1), r2(a.y1), r2(a.x2), r2(a.y2)]
        ],
      });
    }
  }
  final settings = [
    {},
    {'hiddenHua': ['忌', '祿', 'x', '祿']},
    {'hiddenHua': '權'},
    {'selfHuaLong': true},
    {'selfHuaLong': 'yes'},
  ];
  final f = File('../app/fixtures/self_hua_arrows.json');
  f.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'cases': cases,
    'settings': [
      for (final s in settings)
        {
          'in': s,
          'hiddenHua': [for (final h in const ['祿', '權', '科', '忌']) if (hiddenHuaOf(Map<String, dynamic>.from(s)).contains(h)) h],
          'selfHuaLong': selfHuaLongOf(Map<String, dynamic>.from(s)),
        }
    ],
  }));
  stdout.writeln('${f.path}: ${births.length} 張盤、${cases.length} 組');
}
