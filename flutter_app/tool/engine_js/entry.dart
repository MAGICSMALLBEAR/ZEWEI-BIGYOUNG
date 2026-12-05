// Dart 排盤引擎編成 JS 給 PWA 用（T3）。產物 mobile/ziwei_dart.js 由 tools/build_engine_js.py 產生：
//   python tools/build_engine_js.py          # dart compile js -O2 → mobile/ziwei_dart.js（檔頭記原始碼雜湊）
// 只用到 lib/ziwei.dart（純 Dart，只依賴 dart:math），不含 Flutter。
// 匯出兩個全域函式：
//   ziweiDartEngine(requestJson) → 完整命盤 JSON，形狀與 mobile/ziwei.js chartFromSolar／chartFromLunar 相同
//                                  （轉接層 mobile/ziwei_compiled.js 使用；錯誤回 {"error": 訊息}）
//   ziweiDartChart(y, m, d, h, mi, g) → 命盤摘要（tools/engine_js_bench.mjs 比對速度與結果用）
import 'dart:convert';
import 'dart:js_interop';

import '../../lib/ziwei.dart';

@JS('ziweiDartChart')
external set _exportChart(JSFunction f);

@JS('ziweiDartEngine')
external set _exportEngine(JSFunction f);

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

/// 命盤轉成 mobile/ziwei.js 的物件形狀（birthSolar、birthTime、lunar 由轉接層依呼叫端傳入的物件補上）
Map<String, Object?> chartToJs(Chart c) => {
      'lunar': {'year': c.lunar.year, 'month': c.lunar.month, 'day': c.lunar.day, 'isLeap': c.lunar.isLeap},
      'gender': c.gender,
      'yearGan': c.yearGan,
      'yearZhi': c.yearZhi,
      'hourZhi': c.hourZhiIndex,
      'mingIndex': c.mingIndex,
      'origMingIndex': c.origMingIndex,
      'shenIndex': c.shenIndex,
      'bureau': c.bureau,
      'ziweiIndex': c.ziweiIndex,
      'palaces': [
        for (final p in c.palaces)
          {
            'index': p.index,
            'zhi': p.zhi,
            'gan': p.gan,
            'name': p.name,
            'stars': p.stars,
            'sihua': p.sihuaMarks,
            'brightness': p.brightness,
            'decade': p.decade,
          },
      ],
      'dayunDirection': c.dayunDirection,
      'geng': c.geng,
      'school': c.school.toJson(),
      'twinOrder': c.twinOrder,
      'month': c.month,
    };

/// 請求：{y, m, d, h, mi, gender, school, twinOrder, lunar?}；有 lunar 時走 chartFromLunar
String engineCall(String requestJson) {
  try {
    final r = jsonDecode(requestJson) as Map<String, dynamic>;
    int n(String k) => (r[k] as num).toInt();
    final school = School.fromJson((r['school'] as Map?)?.cast<String, dynamic>() ?? const {});
    final twin = (r['twinOrder'] as num?)?.toInt() ?? 1;
    final gender = r['gender'] as String;
    final lun = r['lunar'] as Map<String, dynamic>?;
    final chart = lun == null
        ? chartFromSolar(n('y'), n('m'), n('d'), n('h'), n('mi'), gender, school: school, twinOrder: twin)
        : chartFromLunar(n('y'), n('m'), n('d'), n('h'), n('mi'), gender,
            LunarDate((lun['year'] as num).toInt(), (lun['month'] as num).toInt(), (lun['day'] as num).toInt(), lun['isLeap'] == true),
            school: school, twinOrder: twin);
    return jsonEncode({'chart': chartToJs(chart)});
  } on ArgumentError catch (e) {
    return jsonEncode({'error': '${e.message}'});
  } catch (e) {
    return jsonEncode({'error': '$e'});
  }
}

void main() {
  _exportChart = ((int y, int m, int d, int h, int mi, String g) => chartSummary(y, m, d, h, mi, g)).toJS;
  _exportEngine = ((String req) => engineCall(req)).toJS;
}
