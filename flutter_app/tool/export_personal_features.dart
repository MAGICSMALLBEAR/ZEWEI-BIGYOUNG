import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../lib/app_controllers.dart';
import '../lib/chart_comparison_tools.dart';
import '../lib/library_data.dart';
import '../lib/personal_data.dart';
import '../lib/ziwei.dart' as zw;

// flutter test tool/export_personal_features.dart
void main() {
  test('輸出五項功能的跨端比對資料', () {
    final birth = DateTime.utc(1990, 7, 12, 4, 56);
    ChartView view(zw.School school) {
      final controller = ChartController();
      final value = controller.calculate(birth, '男', school, 1,
          year: 2026, month: 1, day: 5, hour: 3);
      controller.dispose();
      return value;
    }

    const original = zw.School();
    final cases = [
      for (final e in schoolComparisonOptions.entries)
        {
          'field': e.key,
          'school': zw.School.fromJson({
            ...original.toJson(),
            e.key: e.value.$2.firstWhere((v) => v != original.toJson()[e.key])
          }).toJson(),
          'differences': [
            for (final c in compareCharts(
                view(original),
                view(zw.School.fromJson({
                  ...original.toJson(),
                  e.key: e.value.$2
                      .firstWhere((v) => v != original.toJson()[e.key])
                }))))
              {
                'palace': c.palace,
                'field': c.field,
                'before': c.before,
                'after': c.after,
                if (c.index != null) 'index': c.index,
              }
          ],
        }
    ];
    final input = {
      'id': 'a',
      'date': '1990-07-12',
      'time': '04:56',
      'gender': '男',
      'place': '',
      'school': original.toJson()
    };
    final snapshot = {
      'id': 'snap-a',
      'profile': 'a',
      'createdAt': '2026-11-18T04:00:00.000Z',
      'question': '工作如何調整？',
      'answer': '先累積經驗 [T1]',
      'input': input,
      'school': original.toJson(),
      'model': 'test-model',
      'mode': '本命問答',
      'chartDoc': '虛構命盤文字',
      'refs': [
        {
          'id': 'T1',
          'teacher': '大耕',
          'title': '工作',
          'text': '虛構引用',
          'source': {'page': 1}
        }
      ],
      'review': {'status': '待驗證', 'note': '', 'eventIds': <String>[]}
    };
    final data = LibraryData(records: [
      {
        ...input,
        'name': '甲',
        'notes': '甲的筆記',
        'tags': ['家人']
      },
      {...input, 'id': 'b', 'name': '乙', 'notes': '乙的筆記'}
    ], settings: {
      'geng': original.geng
    }, snapshots: [
      snapshot
    ], events: [
      {
        'id': 'event-a',
        'profile': 'a',
        'year': 2026,
        'title': '新工作',
        'direction': '吉',
        'palace': '官祿'
      },
      {
        'id': 'event-b',
        'profile': 'b',
        'year': 2026,
        'title': '他人事件',
        'direction': '凶',
        'palace': '財帛'
      }
    ]);
    File('../app/fixtures/personal_features.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
      'birth': {'y': 1990, 'm': 7, 'd': 12, 'h': 4, 'mi': 56},
      'gender': '男',
      'flow': {'year': 2026, 'month': 1, 'day': 5, 'hour': 3},
      'school': original.toJson(),
      'cases': cases,
      'data': data.toJson(),
      'manifest': PersonalData.manifest(data),
      'subset': PersonalData.subset(data, {'a'}, includeNotes: false).toJson(),
      'boundary': boundaryClocks(DateTime.utc(1990, 1, 1, 0, 5),
              DateTime.utc(1989, 12, 31, 23, 55))
          .map((d) => d.toIso8601String())
          .toList(),
    }));
  });
}
