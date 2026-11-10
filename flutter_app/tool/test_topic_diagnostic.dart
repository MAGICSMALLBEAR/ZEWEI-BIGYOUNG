// flutter_app/tool/test_topic_diagnostic.dart
import 'dart:convert';
import 'dart:io';
import '../lib/topics.dart' as tp;
import '../lib/ziwei.dart' as zw;

void main() {
  print('=== 開始驗證主題式診斷報告引擎 ===');
  final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
  final topicsJson = File('assets/topics.json').readAsStringSync();
  final topicsData = jsonDecode(topicsJson) as Map<String, dynamic>;
  final patternsJson = File('assets/patterns.json').readAsStringSync();
  final patternsData = jsonDecode(patternsJson) as Map<String, dynamic>;

  // 1. 感情診斷
  final love = tp.topicReport(chart, 2026, 'love', topicsData, patternsData);
  assert(love.title == '感情');
  assert(love.palaces.isNotEmpty);
  assert(love.palaces.first.name == '夫妻');
  assert(love.palaces.first.steps.length == 3);
  print('PASS 感情診斷報告：${love.verdict}');

  // 2. 事業診斷
  final career = tp.topicReport(chart, 2026, 'career', topicsData, patternsData);
  assert(career.title == '事業');
  assert(career.palaces.first.name == '官祿');
  print('PASS 事業診斷報告：${career.verdict}');

  // 3. 財運診斷
  final wealth = tp.topicReport(chart, 2026, 'wealth', topicsData, patternsData);
  assert(wealth.title == '財運');
  assert(wealth.palaces.any((p) => p.name == '財帛'));
  assert(wealth.palaces.any((p) => p.name == '田宅'));
  print('PASS 財運診斷報告：${wealth.verdict}');

  // 4. 健康診斷
  final health = tp.topicReport(chart, 2026, 'health', topicsData, patternsData);
  assert(health.title == '健康');
  assert(health.palaces.first.name == '疾厄');
  print('PASS 健康診斷報告：${health.verdict}');

  print('----------------------------------------');
  print('PASS 主題式診斷報告引擎驗證全部通過！');
}
