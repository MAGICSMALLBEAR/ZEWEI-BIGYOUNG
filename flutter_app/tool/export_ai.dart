// 匯出 AI 助教教材上下文的對照資料給 PWA 對跑：
//   dart run tool/export_ai.dart   → ../app/fixtures/ai_context.json
import 'dart:convert';
import 'dart:io';
import '../lib/ai_assistant.dart';
import '../lib/ai_context.dart';
import '../lib/ziwei.dart' as zw;

void main() {
  final kb = {
    for (final e in ((jsonDecode(File('assets/kb.json').readAsStringSync()) as Map)['entries'] as List)
        .cast<Map<String, dynamic>>())
      e['id'] as String: e
  };
  final teachers = ((jsonDecode(File('assets/teachers.json').readAsStringSync()) as Map)['entries'] as List)
      .cast<Map<String, dynamic>>();
  final patterns = jsonDecode(File('assets/patterns.json').readAsStringSync()) as Map<String, dynamic>;
  const births = [
    [1990, 7, 12, 4, 56, '男'],
    [1985, 2, 20, 23, 30, '女'],
    [1972, 11, 3, 13, 10, '男'],
    [2001, 5, 28, 8, 45, '女'],
    [1966, 3, 8, 6, 0, '男'],
  ];
  const questions = [
    '我適合創業嗎？官祿宮怎麼看',
    '今年感情會有對象嗎？',
    '我的財運如何，適合投資股票嗎',
    '最近壓力很大睡不好，身體要注意什麼',
    '和父母、兄弟的關係',
    '想出國工作，交友宮的貴人在哪',
    '整體個性',
  ];
  const answers = ['依據 [T1] 與 [T3]，你適合……（推論）\n引用：T1、T3', '沒有引用', 'T2、T12 與 T100、AT5 都要看'];
  final cases = [];
  for (final b in births) {
    final c = zw.chartFromSolar(b[0] as int, b[1] as int, b[2] as int, b[3] as int, b[4] as int, b[5] as String);
    for (final q in questions) {
      final ctx = buildAiContext(c, q, kb: kb, teachers: teachers, patterns: patterns);
      cases.add({
        'input': b,
        'q': q,
        'ctx': ctx.toJson(),
        'prompt': AiAssistantEngine.buildPrompt(c, q, ctx),
        'cited': [for (final a in answers) [for (final r in ctx.cited(a)) r.id]],
      });
    }
  }
  File('../app/fixtures/ai_context.json')
      .writeAsStringSync(const JsonEncoder.withIndent(' ').convert({'answers': answers, 'cases': cases}));
  stdout.writeln('AI 教材上下文 ${cases.length} 組');
}
