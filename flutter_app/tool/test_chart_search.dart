// 反查尋盤器驗證：dart run tool/test_chart_search.dart
import 'dart:convert';
import 'dart:io';
import '../lib/ziwei.dart' as zw;
import '../lib/patterns.dart' as pt;
import '../lib/chart_search.dart';

int fails = 0;
void expect(bool ok, String msg) {
  if (!ok) {
    fails++;
    print('FAIL $msg');
  }
}

void main() {
  final patterns = jsonDecode(File('assets/patterns.json').readAsStringSync())
      as Map<String, dynamic>;
  final sw = Stopwatch()..start();
  // 1. 紫微天府在寅，限 1990–1991
  final q1 = SearchQuery(criteria: const [
    SearchCriterion(type: 'starZhi', star: '紫微', zhi: zw.yin),
    SearchCriterion(type: 'starZhi', star: '天府', zhi: zw.yin),
  ], fromYear: 1990, toYear: 1991, limit: 100000);
  final r1 = runSearch(q1);
  print('紫府在寅 1990–1991：${r1.hits.length} 筆，掃 ${r1.scannedDays} 天，${sw.elapsedMilliseconds}ms');
  expect(r1.hits.isNotEmpty, '紫府在寅應有結果');
  // 每筆用 chartFromSolar 反驗（含 toLunar 一致性）
  for (final h in r1.hits) {
    final c = zw.chartFromSolar(h.y, h.m, h.d, h.hour, h.minute, '男');
    final ok = c.palaces[zw.yin].stars.contains('紫微') &&
        c.palaces[zw.yin].stars.contains('天府');
    expect(ok, '反驗失敗 ${h.dateText} ${h.hourText}');
    final l = zw.toLunar(h.y, h.m, h.d);
    expect(l.year == h.lunar.year && l.month == h.lunar.month && l.day == h.lunar.day && l.isLeap == h.lunar.isLeap,
        '農曆不一致 ${h.dateText}: $l vs ${h.lunar}');
  }
  // 漏查檢查：1990 全年逐日逐時辰暴力比對
  var brute = 0;
  for (var d = DateTime.utc(1990, 1, 1); d.year == 1990; d = d.add(const Duration(days: 1))) {
    for (var hz = 0; hz < 12; hz++) {
      final c = zw.chartFromSolar(d.year, d.month, d.day, hz == 0 ? 0 : hz * 2 - 1, 30, '男');
      if (c.palaces[zw.yin].stars.contains('紫微')) brute++;
    }
  }
  final r1b = runSearch(SearchQuery(criteria: const [
    SearchCriterion(type: 'starZhi', star: '紫微', zhi: zw.yin),
  ], fromYear: 1990, toYear: 1990, limit: 100000));
  expect(brute == r1b.hits.length, '1990 紫微在寅：暴力 $brute vs 搜尋 ${r1b.hits.length}');
  print('1990 紫微在寅：暴力 $brute／搜尋 ${r1b.hits.length}');

  // 2. 武曲化忌坐夫妻宮
  final r2 = runSearch(SearchQuery(criteria: const [
    SearchCriterion(type: 'hua', star: '武曲', hua: '忌', palace: '夫妻'),
  ], fromYear: 1980, toYear: 2000, limit: 20));
  print('武曲化忌坐夫妻：${r2.hits.length} 筆（上限 20，truncated=${r2.truncated}）');
  for (final h in r2.hits) {
    final c = zw.chartFromSolar(h.y, h.m, h.d, h.hour, h.minute, '男');
    final p = c.palaces.firstWhere((p) => p.name == '夫妻');
    expect(p.sihuaMarks['武曲'] == '忌', '武曲化忌反驗 ${h.dateText}');
    expect(c.yearGan == 8, '武曲化忌必為壬年');
  }

  // 3. 格局：火貪格在命宮
  final pid = ((patterns['patterns'] as List).firstWhere((p) => (p['name'] as String).startsWith('火貪')))['id'] as String;
  final r3 = runSearch(SearchQuery(criteria: [
    SearchCriterion(type: 'pattern', patternId: pid, palace: '命宮'),
  ], fromYear: 1985, toYear: 1990, limit: 30, patterns: patterns));
  print('火貪格在命宮：${r3.hits.length} 筆');
  expect(r3.hits.isNotEmpty, '火貪格應有結果');
  for (final h in r3.hits) {
    final c = zw.chartFromSolar(h.y, h.m, h.d, h.hour, h.minute, '男');
    final hit = pt.findPatterns(c, patterns).any((x) => x.id == pid && x.palace == '命宮');
    expect(hit, '火貪反驗 ${h.dateText} ${h.hourText}');
  }

  // 4. 不可能的條件：紫微與天府同時在子（紫府只同宮於寅申）
  final r4 = runSearch(SearchQuery(criteria: const [
    SearchCriterion(type: 'starZhi', star: '紫微', zhi: zw.zi),
    SearchCriterion(type: 'starZhi', star: '天府', zhi: zw.zi),
  ], fromYear: 2000, toYear: 2001));
  expect(r4.hits.isEmpty, '紫府在子應無結果');

  sw.stop();
  print('全部 ${sw.elapsedMilliseconds}ms');
  // 全範圍效能
  final sw2 = Stopwatch()..start();
  final r5 = runSearch(SearchQuery(criteria: const [
    SearchCriterion(type: 'starPalace', star: '七殺', palace: '命宮'),
    SearchCriterion(type: 'shen', palace: '官祿'),
  ], fromYear: 1920, toYear: 2040, limit: 1000000));
  print('1920–2040 七殺坐命＋身宮官祿：${r5.hits.length} 筆，${r5.scannedDays} 天，${sw2.elapsedMilliseconds}ms');
  if (fails == 0) {
    print('PASS 反查尋盤器測試全部通過');
  } else {
    print('$fails problems');
    exit(1);
  }
}
