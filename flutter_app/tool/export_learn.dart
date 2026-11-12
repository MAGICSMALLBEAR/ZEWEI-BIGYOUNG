// 匯出學習功能對照資料給 PWA 對跑：AI 本地論斷與提問、Gemini 回應解析、教材全文搜尋
//   dart run tool/export_learn.dart   → ../app/fixtures/learn.json
import 'dart:convert';
import 'dart:io';
import '../lib/ai_assistant.dart';
import '../lib/search_index.dart';
import '../lib/ziwei.dart' as zw;

const births = [
  [1990, 7, 12, 4, 56, '男'], [1983, 11, 24, 15, 50, '女'], [1995, 12, 8, 0, 1, '女'],
  [2001, 6, 1, 9, 10, '女'], [1972, 1, 15, 23, 30, '男'],
];
const namings = [
  {'palaceFriend': '交友', 'palaceCareer': '官祿'},
  {'palaceFriend': '僕役', 'palaceCareer': '事業'},
];
final responses = <Map<String, dynamic>>[
  {'candidates': [{'content': {'parts': [{'text': '思考中', 'thought': true}, {'text': '答案一'}, {'text': '答案二'}]}, 'finishReason': 'STOP'}]},
  {'candidates': [{'content': {'parts': [{'text': '很長'}]}, 'finishReason': 'MAX_TOKENS'}]},
  {'candidates': [{'content': {'parts': <Object>[]}, 'finishReason': 'SAFETY'}]},
  {'promptFeedback': {'blockReason': 'OTHER'}},
  {},
];
const queries = ['七殺 命宮', '化忌', '火貪', '祿存', '官祿', '本命盤', '桃花 夫妻', 'xyz不存在', '紫微'];

Map<String, dynamic> load(String name) =>
    jsonDecode(File('assets/$name.json').readAsStringSync()) as Map<String, dynamic>;

void main() {
  final ai = <Map<String, dynamic>>[];
  for (final n in namings) {
    zw.PalaceNaming.apply(n);
    for (final b in births) {
      final c = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int, b[5] as String);
      ai.add({
        'input': b,
        'naming': n,
        'readings': AiAssistantEngine.generateLocalReadings(c),
        'prompt': AiAssistantEngine.buildPrompt(c, '我適合創業嗎？官祿宮怎麼看'),
      });
    }
  }
  zw.PalaceNaming.apply(const {});

  final index = searchIndexFrom(load('kb'), load('teachers'), load('patterns'), load('lectures'));
  final kinds = <String, int>{};
  for (final e in index) {
    for (final k in e.kinds) {
      kinds[k] = (kinds[k] ?? 0) + 1;
    }
  }
  final search = [
    for (final q in queries)
      () {
        final hits = index.where((e) => e.matches(q)).toList();
        return {
          'query': q,
          'count': hits.length,
          'byKind': {for (final k in ['課程', '星曜', '格局', '逐字稿']) k: hits.where((e) => e.kinds.contains(k)).length},
          'first': [for (final e in hits.take(15)) [e.title, e.source, e.kinds.toList()..sort(), e.video, e.time]],
        };
      }(),
  ];

  final out = File('../app/fixtures/learn.json');
  out.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'ai': ai,
    'responses': [for (final r in responses) {'json': r, 'text': AiAssistantEngine.responseText(r)}],
    'models': {for (final m in [null, '', '  ', 'models/gemini-2.5-flash', ' gemini-2.5-pro ']) '$m': AiAssistantEngine.normalizeModel(m)},
    'errors': {
      for (final e in ['{"error":{"code":404,"message":"models/x is not found"}}', '<html>502</html>', '{"error":"plain"}'])
        e: AiAssistantEngine.extractApiError(e)
    },
    'index': {'total': index.length, 'kinds': kinds},
    'search': search,
  }));
  stdout.writeln('${out.path}: ${ai.length} ai, ${index.length} index, ${search.length} queries');
}
