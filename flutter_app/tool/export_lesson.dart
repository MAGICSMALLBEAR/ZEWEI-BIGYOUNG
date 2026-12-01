// 匯出講解步驟（lessonSteps）對跑資料：讀檔正規化、存檔 JSON、摘要與講稿
//   dart run tool/export_lesson.dart   → ../app/fixtures/lesson.json（mobile/lesson_test.mjs 比對）
import 'dart:convert';
import 'dart:io';
import '../lib/lesson.dart';

const raws = <Object?>[
  null,
  'x',
  [],
  [
    {'note': '  先看命宮  ', 'palace': 6, 'year': 2026},
    {'note': '流年夫妻宮', 'palace': 4, 'year': 2026, 'month': 3, 'monthLeap': true, 'reveal': 2, 'hidden': [3, 1, 1, 9, -1, 'a']},
    'bad',
    {'palace': 12, 'year': 1500, 'month': 0, 'monthLeap': true, 'reveal': 5, 'hidden': 'x'},
    {'note': 3, 'reveal': 0},
  ],
];

const zhi = '子丑寅卯辰巳午未申酉戌亥';
String label(int i) => '第${i + 1}宮（${zhi[i]}）';

void main() {
  final cases = [
    for (final r in raws)
      () {
        final steps = lessonStepsOf(r);
        return {
          'raw': r,
          'json': [for (final s in steps) s.toJson()],
          'summary': [for (final s in steps) s.summary(label)],
          'script': lessonScript('測試命盤', steps, label),
        };
      }(),
  ];
  final long = [for (var i = 0; i < 70; i++) {'note': 'n$i'}];
  final f = File('../app/fixtures/lesson.json');
  f.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'cases': cases,
    'longCount': lessonStepsOf(long).length,
    'noteMax': LessonStep.fromJson({'note': 'a' * 2100})!.note.length,
  }));
  stdout.writeln('${f.path}: ${cases.length} cases');
}
