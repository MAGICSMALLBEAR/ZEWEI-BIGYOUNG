// 匯出農民曆宜忌的對照資料給 PWA 對跑：
//   dart run tool/export_almanac.dart   → ../app/fixtures/almanac_days.json
import 'dart:convert';
import 'dart:io';
import '../lib/almanac.dart';

void main() {
  final t = AlmanacTable.parse(File('assets/almanac.json').readAsStringSync());
  final days = [];
  // 2024–2026 每天（含每個節氣交接日、2025 閏六月）
  final start = DateTime.utc(2024, 1, 1);
  for (var k = 0; k < 1096; k++) {
    final d = start.add(Duration(days: k));
    final a = almanacDay(t, d.year, d.month, d.day);
    days.add([
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
      a.toJson(),
    ]);
  }
  File('../app/fixtures/almanac_days.json').writeAsStringSync(jsonEncode({'days': days}));
  stdout.writeln('農民曆 ${days.length} 天');
}
