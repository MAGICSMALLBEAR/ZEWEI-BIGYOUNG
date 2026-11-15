import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/similar_charts.dart';
import 'package:ziwei/similar_charts_ui.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  Map<String, dynamic> loadPatterns() {
    final raw = File('assets/patterns.json').readAsStringSync();
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  test('compareSimilarCharts finds matching main stars, patterns, dayun flow, and linked events', () {
    final pats = loadPatterns();
    final base = zw.chartFromSolar(1990, 5, 15, 10, 0, '男');
    final records = [
      // Exact twin/same hour in different year with same stars/direction or different records
      {
        'id': 'rec-same',
        'name': '同日不同性別控制組',
        'category': '研究案例',
        'date': '1990-05-15',
        'time': '10:30',
        'gender': '女',
      },
      {
        'id': 'rec-other',
        'name': '其他測試盤',
        'category': '朋友',
        'date': '1976-08-10',
        'time': '12:00',
        'gender': '男',
      },
      // Same exact solar day -> identical chart structure (distinct id)
      {
        'id': 'rec-identical',
        'name': '同盤參照',
        'category': '家人',
        'date': '1990-05-15',
        'time': '10:05',
        'gender': '男',
        'notes': '2026 年升職紀錄',
      },
    ];
    final events = [
      {
        'id': 'e1',
        'profile': 'rec-identical',
        'year': 2026,
        'month': 5,
        'palace': '官祿',
        'direction': '吉',
        'title': '升遷專案主管',
        'outcome': '應驗',
      },
    ];

    final matches = compareSimilarCharts(
      base,
      records,
      patterns: pats,
      events: events,
      excludeIdentity: '1990-05-15|10:00|男',
    );

    expect(matches, isNotEmpty);
    final top = matches.first;
    expect(top.label, contains('同盤參照'));
    expect(top.score, greaterThanOrEqualTo(75));
    expect(top.exactMingStars, isTrue);
    expect(top.sameDayunFlow, isTrue);
    expect(top.events.length, 1);
    expect(top.events.first['title'], '升遷專案主管');
  });

  testWidgets('SimilarChartsPage filters by category and loads selected record', (tester) async {
    final pats = loadPatterns();
    final base = zw.chartFromSolar(1990, 5, 15, 10, 0, '男');
    Map<String, dynamic>? loaded;

    await tester.pumpWidget(MaterialApp(
      home: SimilarChartsPage(
        baseChart: base,
        baseLabel: '基準本人',
        patterns: pats,
        records: const [
          {
            'id': 'rec-a',
            'name': '案例甲',
            'category': '朋友',
            'date': '1990-05-15',
            'time': '10:05',
            'gender': '男',
          },
        ],
        events: const [
          {
            'id': 'e1',
            'profile': 'rec-a',
            'year': 2025,
            'palace': '田宅',
            'direction': '吉',
            'title': '購入自住屋',
            'outcome': '應驗',
          },
        ],
        onLoadRecord: (r) => loaded = r,
      ),
    ));

    expect(find.text('相似命盤比對'), findsOneWidget);
    expect(find.textContaining('案例甲'), findsOneWidget);
    expect(find.textContaining('購入自住屋'), findsOneWidget);

    await tester.tap(find.text('有事件經歷'));
    await tester.pumpAndSettle();
    expect(find.textContaining('案例甲'), findsOneWidget);

    await tester.ensureVisible(find.text('載入此命盤').first);
    await tester.tap(find.text('載入此命盤').first);
    await tester.pumpAndSettle();
    expect(loaded?['id'], 'rec-a');
  });
}
