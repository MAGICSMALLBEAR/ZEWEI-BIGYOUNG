// 畫筆標註資料格式與橡皮擦判定（與 PWA mobile/annotate_test.mjs 相同案例）
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/annotation.dart';

void main() {
  final strokes = [
    const Stroke('pen', 0xFFD32F2F, 0.007, [Offset(0.1, 0.1), Offset(0.2, 0.1), Offset(0.3, 0.12)]),
    const Stroke('rect', 0xFF1565C0, 0.004, [Offset(0.5, 0.5), Offset(0.7, 0.6)]),
    const Stroke('oval', 0xFF2E7D32, 0.004, [Offset(0.1, 0.6), Offset(0.3, 0.8)]),
    const Stroke('text', 0xFF212121, 0.007, [Offset(0.6, 0.2)], '換工作'),
    const Stroke('arrow', 0xFFEF6C00, 0.012, [Offset(0.8, 0.8), Offset(0.95, 0.95)]),
  ];

  test('橡皮擦：與 PWA 同一組點的判定結果相同', () {
    const cases = <(Offset, int?)>[
      (Offset(0.2, 0.105), 0), (Offset(0.6, 0.5), 1), (Offset(0.5, 0.55), 1), (Offset(0.6, 0.55), null),
      (Offset(0.2, 0.6), 2), (Offset(0.2, 0.7), null), (Offset(0.62, 0.21), 3), (Offset(0.9, 0.9), 4), (Offset(0.05, 0.95), null),
    ];
    for (final (p, want) in cases) {
      expect(hitStroke(strokes, p, 1.25), want, reason: '$p');
    }
  });

  test('存讀往返：四捨五入到 4 位、顏色小寫、壞筆略過', () {
    final json = annotationsJson([const Stroke('pen', 0xFFD32F2F, 0.0071234, [Offset(0.123456, 0.5), Offset(0.2, 0.25)])]);
    expect(json, {
      'v': 1,
      'strokes': [
        {'k': 'pen', 'c': '#d32f2f', 'w': 0.0071, 'p': [[0.1235, 0.5], [0.2, 0.25]]}
      ]
    });
    final back = strokesOf({'annotations': json});
    expect(back.single.color, 0xFFD32F2F);
    expect(back.single.points.first, const Offset(0.1235, 0.5));
    final bad = strokesOf({
      'annotations': {
        'v': 1,
        'strokes': [
          {'k': 'erase', 'c': '#000000', 'w': 0.004, 'p': [[0, 0]]},
          {'k': 'pen', 'c': 'red', 'w': 0.004, 'p': [[0, 0]]},
          {'k': 'text', 'c': '#000000', 'w': 0.004, 'p': [[0, 0]], 't': '  '},
          {'k': 'line', 'c': '#000000', 'w': 0.5, 'p': [[0, 0], [1, 1]]},
          {'k': 'line', 'c': '#000000', 'w': 0.004, 'p': [[0, 0], [1, 'x']]},
          {'k': 'line', 'c': '#000000', 'w': 0.004, 'p': [[0, 0], [9, 1]]},
        ]
      }
    });
    expect(bad.length, 1);
    expect(bad.single.points.last.dx, 1.2, reason: '座標夾在 -0.2–1.2');
    expect(strokesOf(null), isEmpty);
    expect(annotationsError({'strokes': 'x'}), isNotNull);
    expect(annotationsError(annotationsJson(strokes)), isNull);
  });

  test('控制器：新增、刪除、清除與復原重做，每次變動都通知存檔', () {
    final c = AnnotationController();
    final saved = <int>[];
    c.onChanged = (s) => saved.add(s.length);
    c.add(strokes[0]);
    c.add(strokes[1]);
    c.removeAt(0);
    expect(c.strokes, [strokes[1]]);
    c.clear();
    expect(c.strokes, isEmpty);
    c.undo();
    expect(c.strokes, [strokes[1]]);
    c.undo(); // 回到刪除第一筆之前
    expect(c.strokes, [strokes[0], strokes[1]]);
    c.undo(); // 回到只有第一筆
    expect(c.strokes, [strokes[0]]);
    c.redo();
    expect(c.strokes, [strokes[0], strokes[1]]);
    expect(saved, [1, 2, 1, 0, 1, 2, 1, 2]);
    expect(c.canRedo, isTrue);
    c.set(editing: true, visible: false);
    expect(c.visible, isTrue, reason: '畫筆模式一定顯示筆跡');
  });
}
