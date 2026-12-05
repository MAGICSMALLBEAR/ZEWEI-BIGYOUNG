// T3 實驗：把 Dart 排盤引擎編成 JS，給 tools/engine_js_bench.mjs 與 PWA 的 ziwei.js 對跑。
//   dart compile js -O2 -o build/engine_js/ziwei_dart.js tool/engine_js/entry.dart
// 只用到 lib/ziwei.dart（純 Dart，只依賴 dart:math），不含 Flutter。
import 'dart:convert';
import 'dart:js_interop';

import '../../lib/ziwei.dart';

@JS('ziweiDartChart')
external set _exportChart(JSFunction f);

/// 與 bench 腳本的 summary() 相同欄位：農曆、年干支、命身宮、五行局、紫微位置、十二宮
String chartSummary(int y, int m, int d, int h, int mi, String g) {
  final c = chartFromSolar(y, m, d, h, mi, g);
  return jsonEncode({
    'lunar': [c.lunar.year, c.lunar.month, c.lunar.day, c.lunar.isLeap],
    'yearGz': c.yearGz,
    'ming': c.mingIndex,
    'shen': c.shenIndex,
    'bureau': c.bureau,
    'ziwei': c.ziweiIndex,
    'palaces': [
      for (final p in c.palaces)
        {
          'name': p.name,
          'gan': p.gan,
          'stars': [...p.stars]..sort(),
          'sihua': p.sihuaMarks,
          'decade': p.decade,
          'brightness': p.brightness,
        },
    ],
  });
}

void main() {
  _exportChart = ((int y, int m, int d, int h, int mi, String g) => chartSummary(y, m, d, h, mi, g)).toJS;
}
