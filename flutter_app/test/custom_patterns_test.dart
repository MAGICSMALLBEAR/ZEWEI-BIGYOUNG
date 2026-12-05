import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/custom_patterns_ui.dart';
import 'package:ziwei/patterns.dart' as pt;
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('格局引擎支援 or/and/zhi 與自訂規則合併及 JSON 匯出入', () {
    final chart = zw.chartFromSolar(1992, 4, 6, 7, 34, '男');
    final customRule = {
      'id': 'custom_test_ming_zi',
      'name': '自訂命坐子見祿',
      'kind': '吉',
      'anchor': '*',
      'anchor_palace': ['命宮'],
      'cond': [
        {
          'and': [
            {'zhi': ['子']},
            {
              'or': [
                {'in': 'szz', 'any': ['化祿']},
                {'in': 'szz', 'any': ['左輔']},
              ],
            },
          ],
        },
      ],
      'reading': '測試自訂規則',
    };

    final jsonStr = pt.exportCustomRulesJson([customRule]);
    final parsed = pt.parseCustomRulesJson(jsonStr);
    expect(parsed.length, 1);
    expect(parsed.first['id'], 'custom_test_ming_zi');

    final base = {'groups': const <String, dynamic>{}, 'patterns': const <dynamic>[]};
    final merged = pt.mergePatternsData(base, parsed);
    final hits = pt.findPatterns(chart, merged);
    expect(hits.map((h) => h.id), ['custom_test_ming_zi']);

    // 停用規則會略過
    final disabledMerged = pt.mergePatternsData(base, parsed, disabled: {'custom_test_ming_zi'});
    // 自訂啟停用看 enabled 欄位或 id
    final off = [
      {...parsed.first, 'enabled': false}
    ];
    expect(pt.findPatterns(chart, pt.mergePatternsData(base, off)), isEmpty);
    expect(disabledMerged['patterns'], isNotNull);
  });

  testWidgets('CustomPatternsPage 顯示即時測試並可匯入規則', (tester) async {
    final chart = zw.chartFromSolar(1992, 4, 6, 7, 34, '男');
    List<Map<String, dynamic>>? savedRules;
    Set<String>? savedDisabled;
    await tester.pumpWidget(
      MaterialApp(
        home: CustomPatternsPage(
          basePatterns: const {
            'groups': {'祿': ['化祿', '祿存']},
            'patterns': [
              {
                'id': 'lu_feng_chong_po',
                'name': '祿逢沖破',
                'kind': '凶',
                'anchor': '@祿',
                'cond': [
                  {'in': 'szz', 'any': ['化忌', '地空', '地劫']}
                ],
                'reading': '測試說明',
                'source': {'teacher': '簡少年'},
              }
            ],
          },
          customRules: const [],
          disabledIds: const {},
          chart: chart,
          onSave: (r, d) async {
            savedRules = r;
            savedDisabled = d;
          },
        ),
      ),
    );
    expect(find.textContaining('目前命盤即時測試：共命中'), findsOneWidget);
    expect(find.textContaining('祿逢沖破'), findsWidgets);
    // 切換內建開關應觸發保存
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(savedRules, isEmpty);
    expect(savedDisabled, contains('lu_feng_chong_po'));
  });
}
