// 深色換色 App／PWA 對跑：dkFlip 結果寫成 app/fixtures/dark_flip.json，由 mobile/dark_flip_test.mjs 比對 dark_flip.js
// 這個測試同時確認 fixture 與目前的 dkFlip 一致（不一致就失敗，請設 ZIWEI_WRITE_FIXTURE=1 重寫）
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/dark_adapt.dart';

const _samples = [
  0xFFFFFFFF, 0xFF000000, 0xFFF7F3EA, 0xFF8A8378, 0xFF6B3FA0, 0xFFB3261E, 0xFF2E7D32, 0xFFFFD54F,
  0xFF1565C0, 0xFFFBF8F3, 0xFF333333, 0xFF808080, 0xFFE6E1D8, 0xFF5D4037, 0xFFC5A059, 0xFF00897B,
];

void main() {
  test('dkFlip 對照表', () {
    final rows = [
      for (final v in _samples)
        () {
          final c = dkFlip(Color(v));
          int ch(double x) => (x * 255).round();
          return [v & 0xFFFFFF, [ch(c.r), ch(c.g), ch(c.b)]];
        }(),
    ];
    final f = File('../app/fixtures/dark_flip.json');
    final text = const JsonEncoder.withIndent(' ').convert({'samples': rows});
    if (Platform.environment['ZIWEI_WRITE_FIXTURE'] == '1' || !f.existsSync()) f.writeAsStringSync('$text\n');
    expect(jsonDecode(f.readAsStringSync()), jsonDecode(text));
  });
}
