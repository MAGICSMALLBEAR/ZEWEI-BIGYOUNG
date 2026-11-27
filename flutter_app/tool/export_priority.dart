/// 匯出 0.33.0 之後「AI 多輪對話、合盤 AI、定盤特徵與事件連動」的對照資料，給 PWA 對跑：
/// - 定盤特徵核對 evaluateTraits（12 項特徵 × 多張盤）
/// - AI 進階分析 buildAiInsights（來因、飛化、自化交感、疊宮、三代引動、筆記、事件）
/// - 合盤 AI 文本 buildSynastryAiDoc
/// - 首輪提問（含進階分析）與追問提問 buildFollowUpPrompt
///
/// 用法：dart run tool/export_priority.dart  → 寫入 ../app/fixtures/priority.json
library;

import 'dart:convert';
import 'dart:io';

import '../lib/ai_assistant.dart';
import '../lib/ai_context.dart';
import '../lib/extra.dart' as ex;
import '../lib/rectification.dart' as rect;
import '../lib/relation.dart' as rel;
import '../lib/ziwei.dart' as zw;

void main() {
  final overlayRules = jsonDecode(File('assets/overlay_rules.json').readAsStringSync()) as Map<String, dynamic>;
  const births = <List<Object>>[
    [1990, 7, 12, 4, 56, '男'],
    [1985, 3, 2, 23, 30, '女'],
    [1972, 11, 3, 13, 10, '男'],
    [2001, 5, 28, 8, 45, '女'],
    [1966, 3, 8, 6, 0, '男'],
    [1955, 10, 1, 18, 20, '女'],
  ];
  zw.Chart chartOf(List<Object> b) =>
      zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int, b[5] as String);
  final allTraits = [for (final o in rect.rectifyTraitOptions) o.id];

  // 1. 定盤特徵：每張盤、每個時辰
  final traits = <Map<String, Object?>>[];
  for (final b in births) {
    for (final hour in [0, 6, 12, 18]) {
      final c = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, hour, 30, b[5] as String);
      traits.add({
        'input': [b[0], b[1], b[2], hour, 30, b[5]],
        'rules': [
          for (final r in rect.evaluateTraits(c, allTraits)) {'rule': r.rule, 'ok': r.ok, 'detail': r.detail}
        ],
      });
    }
  }

  // 2. AI 進階分析與首輪／追問提問
  const notes = {'官祿': '今年準備轉調研發部門', '夫妻': '交往三年，論及婚嫁'};
  const events = [
    {'year': 2025, 'month': 6, 'palace': '官祿', 'direction': '吉', 'title': '獲得晉升', 'outcome': '應驗', 'notes': '考核優秀'},
    {'year': 2019, 'palace': '疾厄', 'direction': '凶', 'title': '住院開刀', 'outcome': '待驗證'},
    {'year': 2022, 'month': 11, 'palace': '財帛', 'direction': '凶', 'title': '投資虧損'},
  ];
  const questions = ['今年工作發展如何？', '感情什麼時候穩定', '整體個性'];
  final insights = <Map<String, Object?>>[];
  for (final b in births) {
    final c = chartOf(b);
    for (final q in questions) {
      for (final withOverlay in [true, false]) {
        final ov = withOverlay ? zw.overlay(c, 2026) : null;
        final text = buildAiInsights(c,
            overlay: ov,
            overlayRules: overlayRules,
            palaceNotes: withOverlay ? notes : null,
            events: withOverlay ? events : const [],
            question: q);
        insights.add({
          'input': b,
          'q': q,
          'overlay': withOverlay,
          'insights': text,
          'prompt': AiAssistantEngine.buildPrompt(c, q, null, null, text),
        });
      }
    }
  }
  final followUps = [for (final q in questions) {'q': q, 'prompt': AiAssistantEngine.buildFollowUpPrompt(q)}];

  // 3. 合盤 AI 文本
  final synastry = <Map<String, Object?>>[];
  for (var i = 0; i + 1 < births.length; i++) {
    final me = chartOf(births[i]), other = chartOf(births[i + 1]);
    synastry.add({
      'me': births[i],
      'other': births[i + 1],
      'doc': buildSynastryAiDoc(
          me: me,
          other: other,
          synastry: ex.synastry(me, other),
          deep: ex.synastryDeep(me, other, targetYear: 2026),
          meName: '甲方',
          otherName: '乙方',
          // 奇數組附上關係判讀（類型輪流），偶數組不附，兩種文本都對跑
          relation: i.isOdd ? rel.relationReport(me, other, rel.relationTypes[i % rel.relationTypes.length].id, year: 2026) : null),
      'relType': i.isOdd ? rel.relationTypes[i % rel.relationTypes.length].id : null,
    });
  }

  File('../app/fixtures/priority.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'traitIds': allTraits,
    'traits': traits,
    'notes': notes,
    'events': events,
    'insights': insights,
    'followUps': followUps,
    'synastry': synastry,
  }));
  stdout.writeln('priority.json：特徵 ${traits.length}、進階分析 ${insights.length}、追問 ${followUps.length}、合盤 ${synastry.length} 組');
}
