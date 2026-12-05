// 本機使用統計（與 mobile/usage_stats_test.mjs 共用 app/fixtures/usage_stats_cases.json）
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/usage_stats.dart';

void main() {
  test('記錄、排序與常用功能（與 PWA 同一份案例）', () {
    final fx = jsonDecode(File('../app/fixtures/usage_stats_cases.json').readAsStringSync()) as Map<String, dynamic>;
    Object? s = fx['initial'];
    final before = jsonEncode(fx['initial']);
    for (final step in (fx['steps'] as List).cast<List<dynamic>>()) {
      final p = (step[0] as String).split('-').map(int.parse).toList();
      s = UsageStats.record(s, step[1] as String, DateTime(p[0], p[1], p[2], 10));
    }
    expect(jsonEncode(fx['initial']), before, reason: '不改動傳入的統計');
    expect([for (final e in UsageStats.ranked(s)) [e.key, e.value['n'], e.value['first'], e.value['last']]], fx['ranked']);
    expect(UsageStats.top(s), fx['top']);
    expect(UsageStats.top(s, n: 2, minUses: 1), fx['top2min1']);
    expect(UsageStats.baseLabel('命盤庫（12）'), '命盤庫');
    expect(UsageStats.read(null), isEmpty);
  });
}
