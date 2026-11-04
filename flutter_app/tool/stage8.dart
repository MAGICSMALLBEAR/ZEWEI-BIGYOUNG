/// 階段 8 對跑：Dart（lib/extra.dart）vs Python（app/fixtures/stage8.json）
///
/// 用法：dart run tool/stage8.dart
library;

import 'dart:convert';
import 'dart:io';

import '../lib/extra.dart';
import '../lib/ziwei.dart';

DateTime parse(String s) {
  final d = DateTime.parse(s);
  return DateTime.utc(d.year, d.month, d.day, d.hour, d.minute);
}

String fmt(DateTime t) => '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-'
    '${t.day.toString().padLeft(2, '0')}T${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

Chart chartOf(String dt, String g) {
  final t = parse(dt);
  return chartFromSolar(t.year, t.month, t.day, t.hour, t.minute, g);
}

void main() {
  final f = jsonDecode(File('../app/fixtures/stage8.json').readAsStringSync()) as Map<String, dynamic>;
  final problems = <String>[];
  for (final s in (f['solar'] as List).cast<Map<String, dynamic>>()) {
    final (lon, region) = places[s['place']]!;
    final r = trueSolar(parse(s['clock'] as String), longitude: lon, region: region);
    if (fmt(r.time) != s['true']) problems.add('solar ${s['clock']} ${s['place']}: ${fmt(r.time)} != ${s['true']}');
    if ((r.eotMin - (s['eot'] as num)).abs() > 1e-3) problems.add('eot ${s['clock']}: ${r.eotMin}');
  }
  for (final p in (f['pillars'] as List).cast<Map<String, dynamic>>()) {
    final got = pillars(chartOf(p['dt'] as String, p['gender'] as String))
        .map((x) => '${ganChars[x.$1]}${zhiChars[x.$2]}')
        .join();
    if (got != p['pillars']) problems.add('pillars ${p['dt']}: $got != ${p['pillars']}');
  }
  for (final s in (f['synastry'] as List).cast<Map<String, dynamic>>()) {
    final me = (s['me'] as List).cast<String>(), other = (s['other'] as List).cast<String>();
    final got = jsonEncode(synastry(chartOf(me[0], me[1]), chartOf(other[0], other[1])).toJson());
    if (got != jsonEncode(s['result'])) problems.add('synastry $me x $other: $got');
  }
  final rc = f['rectify'] as Map<String, dynamic>;
  final d = DateTime.parse(rc['date'] as String);
  final got = jsonEncode([for (final c in rectify(d.year, d.month, d.day, rc['gender'] as String)) c.toJson()]);
  if (got != jsonEncode(rc['result'])) problems.add('rectify 不一致');
  if (!nearHourBoundary(20, 55) || nearHourBoundary(20, 0)) problems.add('時辰邊界');

  print('${problems.isEmpty ? 'PASS' : 'FAIL'}  ${problems.length} problems / '
      '${(f['solar'] as List).length} solar / ${(f['synastry'] as List).length} synastry');
  for (final p in problems) {
    print(' - $p');
  }
  exit(problems.isEmpty ? 0 : 1);
}
