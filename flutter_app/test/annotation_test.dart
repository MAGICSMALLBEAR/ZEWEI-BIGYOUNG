// 畫筆標註資料格式與橡皮擦判定（與 PWA mobile/annotate_test.mjs 相同案例），
// 並與 PWA 讀同一份 app/fixtures/annotate.json 對跑：飛化箭頭、印章、文字字級與底色、圖層、雷射筆、選取、繪圖指令
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/annotation.dart';

Map<String, dynamic> _js(Stroke s) => {
      'k': s.kind,
      'c': s.hex,
      'w': s.width,
      'p': [
        for (final p in s.points) [p.dx, p.dy]
      ],
      't': s.text,
      'l': s.layer,
      if (s.size != null) 'f': s.size,
      if (s.bg) 'b': true,
      if (s.at != null) 'at': s.at,
      if (s.du != null) 'du': s.du,
    };
Map<String, dynamic> _jsLayer(AnnoLayer l) => {'n': l.name, 'h': l.hidden};
Map<String, dynamic> _geom(FlyGeom g) => {'x1': g.x1, 'y1': g.y1, 'x2': g.x2, 'y2': g.y2, 'mx': g.mx, 'my': g.my, 'r': g.r};
List<Stroke> _strokes(dynamic list) => [for (final e in list as List) Stroke.fromJson(e)!];
List<AnnoLayer> _layers(dynamic list) => [for (final e in list as List) AnnoLayer(e['n'] as String, e['h'] == true)];
Offset _pt(dynamic p) => Offset((p[0] as num).toDouble(), (p[1] as num).toDouble());

/// 深度比較；數字容許 0.011（基準檔的像素位置四捨五入到小數 2 位）
void _same(dynamic got, dynamic want, String path) {
  if (want is num && got is num) {
    expect((got - want).abs() <= 0.011, isTrue, reason: '$path：$got ≠ $want');
  } else if (want is List) {
    expect(got, isA<List>(), reason: path);
    expect((got as List).length, want.length, reason: '$path 長度');
    for (var i = 0; i < want.length; i++) {
      _same(got[i], want[i], '$path[$i]');
    }
  } else if (want is Map) {
    expect(got, isA<Map>(), reason: path);
    expect((got as Map).keys.toSet(), want.keys.toSet(), reason: '$path 欄位');
    for (final k in want.keys) {
      _same(got[k], want[k], '$path.$k');
    }
  } else {
    expect(got, want, reason: path);
  }
}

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
    c.onChanged = (d) => saved.add(d.strokes.length);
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

  test('抽稀與總點數上限（與 PWA annotate_test.mjs 同值）', () {
    final pts = [
      for (var i = 0; i < 40; i++) Offset(0.1 + i * 0.01, 0.5 + ((i * i * 7) % 13 - 6) * 0.0003 + (i >= 20 ? (i - 20) * 0.004 : 0))
    ];
    final kept = simplifyPoints(pts).map(pts.indexOf).toList();
    expect(kept, [0, 1, 2, 3, 6, 10, 11, 12, 13, 14, 15, 16, 20, 23, 24, 25, 26, 27, 28, 29, 32, 36, 37, 38, 39]);
    expect(simplifyPoints(const [Offset(0, 0), Offset(0.5, 0.0005), Offset(1, 0)]), hasLength(2));
    expect(simplifyPoints(const [Offset(0, 0), Offset(0.5, 0.01), Offset(1, 0)]), hasLength(3));
    final line = Stroke('pen', 0xFFD32F2F, 0.007, [for (var i = 0; i < 100; i++) Offset(i / 100, 0.3)]);
    expect(finishStroke(line).points, hasLength(2));
    expect(finishStroke(Stroke('line', 0xFFD32F2F, 0.007, line.points)).points, hasLength(100));
    final big = [for (var k = 0; k < 10; k++) Stroke('pen', 0xFFD32F2F, 0.007, List.filled(2000, const Offset(0.5, 0.5)))];
    expect(totalPoints(big), 20000);
    const dot = Stroke('text', 0xFF212121, 0.007, [Offset(0, 0)], 'x');
    expect(canAddStroke(big, dot), isFalse);
    expect(canAddStroke(big.sublist(0, 9), line), isTrue);
    expect(canAddStroke(List.filled(400, line), line), isFalse);

    // 到上限時不加、顯示提示；復原後提示消失
    final c = AnnotationController()..loadSilently(big);
    c.add(dot);
    expect(c.strokes, hasLength(10));
    expect(c.limitHit, isTrue);
    c.removeAt(0);
    expect(c.limitHit, isFalse);
    c.add(line);
    expect(c.strokes.last.points, hasLength(2), reason: '收筆抽稀');
  });

  group('與 PWA 對跑 app/fixtures/annotate.json', () {
    final fx = jsonDecode(File('../app/fixtures/annotate.json').readAsStringSync()) as Map<String, dynamic>;
    final rich = _strokes(fx['rich']);
    final layers3 = _layers(fx['layers3']);

    test('讀檔正規化（新欄位、不合格的飛化與印章、雷射筆不存檔）', () {
      for (final c in fx['strokeOf'] as List) {
        final s = Stroke.fromJson(c['in']);
        if (c['out'] == null) {
          expect(s, isNull, reason: '${c['in']}');
        } else {
          _same(_js(s!), c['out'], '${c['in']}');
        }
      }
    });

    test('命盤紀錄讀寫與圖層', () {
      for (final c in fx['docOf'] as List) {
        final d = docOf(c['in'] as Map?);
        _same({'strokes': d.strokes.map(_js).toList(), 'layers': d.layers.map(_jsLayer).toList()}, c['out'], 'docOf');
        _same(annotationsJson(d.strokes, d.layers), c['json'], 'toJson');
      }
    });

    test('圖層操作', () {
      var d = AnnoDoc(rich);
      final steps = <String, AnnoDoc Function(AnnoDoc)>{
        '起始': (x) => x,
        '加大限': (x) => addAnnoLayer(x, '大限'),
        '加空白名稱': (x) => addAnnoLayer(x, '   '),
        '改名': (x) => renameAnnoLayer(x, 2, '流年流年流年流年流年流年'),
        '隱藏第二層': (x) => setAnnoLayerHidden(x, 1, true),
        '刪第二層': (x) => deleteAnnoLayer(x, 1),
        '刪超出': (x) => deleteAnnoLayer(x, 5),
        '刪第一層': (x) => deleteAnnoLayer(x, 0),
        '只剩一層不刪': (x) => deleteAnnoLayer(x, 0),
        '加滿': (x) {
          var y = x;
          for (var i = 0; i < 7; i++) {
            y = addAnnoLayer(y, suggestLayerName(y.layers));
          }
          return y;
        },
      };
      final want = fx['layerSteps'] as List;
      expect(want.map((e) => e['step']), steps.keys);
      var i = 0;
      for (final f in steps.values) {
        d = f(d);
        _same(annotationsJson(d.strokes, d.layers), want[i]['json'], '${want[i]['step']}');
        expect(suggestLayerName(d.layers), want[i]['suggest']);
        i++;
      }
    });

    test('宮格吸附、飛化箭頭位置、雷射筆淡出、序號、平移、字寬', () {
      for (final c in fx['palaceCell'] as List) {
        final got = palaceCell(_pt(c['p']));
        _same(got == null ? null : [got.$1, got.$2], c['out'], 'palaceCell ${c['p']}');
      }
      for (final c in fx['snapFly'] as List) {
        final got = snapFly(_pt(c['a']), _pt(c['b']));
        _same(got?.map((o) => [o.dx, o.dy]).toList(), c['out'], 'snapFly ${c['a']}');
      }
      final flies = [
        for (final s in rich.where((s) => s.kind == 'fly')) flyGeom(s, 400, 500),
        flyGeom(const Stroke('fly', 0, 0.007, [Offset(0.875, 0.125), Offset(0.875, 0.125)], '祿'), 360, 360),
        flyGeom(const Stroke('fly', 0, 0.007, [Offset(0.125, 0.375), Offset(0.875, 0.375)], '祿'), 800, 600),
      ];
      _same(flies.map(_geom).toList(), fx['flyGeom'], 'flyGeom');
      for (final c in fx['laserAlpha'] as List) {
        _same(laserAlpha(c[0] as int), c[1], 'laserAlpha ${c[0]}');
      }
      const stamps = [
        Stroke('stamp', 0, 0.007, [Offset.zero], '99'),
        Stroke('stamp', 0, 0.007, [Offset.zero], '7'),
      ];
      expect([
        nextStampNumber(const [], 0),
        nextStampNumber(rich, 0),
        nextStampNumber(rich, 1),
        nextStampNumber(rich, 2),
        nextStampNumber(stamps, 0),
      ], fx['nextStampNumber']);
      _same([
        _js(translateStroke(rich[0], 0.1, -0.05)),
        _js(translateStroke(rich[3], 1, 1)),
        _js(translateStroke(rich[5], 0.2, 0.2)),
        _js(translateStroke(rich[8], -0.5, 0)),
      ], fx['translate'], 'translate');
      for (final c in fx['textEm'] as List) {
        _same(textEm(c[0] as String), c[1], 'textEm ${c[0]}');
      }
    });

    test('點選與橡皮擦（含隱藏圖層）', () {
      for (final c in fx['hit'] as List) {
        final p = _pt(c['p']);
        expect(hitStroke(rich, p, 1.25), c['all'], reason: '${c['p']}');
        expect(hitStroke(rich, p, 1.25, layers: layers3), c['layered'], reason: '${c['p']} 分圖層');
      }
    });

    test('繪圖指令（App 畫布與 PWA SVG、分享圖同一組）', () {
      const laser = [
        Stroke('laser', 0xFFD32F2F, 0.007, [Offset(0.2, 0.2), Offset(0.3, 0.25), Offset(0.4, 0.2)]),
        Stroke('laser', 0xFFD32F2F, 0.007, [Offset(0.6, 0.6)]),
      ];
      final got = {
        '全部': annotationOps(rich, 400, 500),
        '隱藏大限、選取第 6 筆': annotationOps(rich, 400, 500, layers: layers3, selected: 6),
        '選取隱藏中的筆不畫框': annotationOps(rich, 400, 500, layers: layers3, selected: 9),
        '畫到一半＋雷射筆淡出': annotationOps(strokes.sublist(0, 1), 300, 360,
            preview: const Stroke('arrow', 0xFF000000, 0.007, [Offset(0.1, 0.1), Offset(0.4, 0.3)]),
            laser: laser,
            laserAlpha: 0.5),
        '雷射筆畫到一半': annotationOps(const [], 300, 360,
            preview: const Stroke('laser', 0xFF1565C0, 0.004, [Offset(0.1, 0.1), Offset(0.2, 0.2)])),
        '雷射筆已淡完': annotationOps(const [], 300, 360,
            laser: const [Stroke('laser', 0xFF1565C0, 0.004, [Offset(0.1, 0.1), Offset(0.2, 0.2)])], laserAlpha: 0),
      };
      final want = fx['ops'] as List;
      expect(want.map((e) => e['name']), got.keys);
      for (final c in want) {
        _same(got[c['name']], c['ops'], '${c['name']}');
      }
    });

    test('筆跡回放時間軸與影格指令與 PWA 逐值一致', () {
      final rp = fx['replay'] as Map<String, dynamic>;
      final rpStrokes = _strokes(rp['strokes']);
      final rpLayers = _layers(rp['layers']);

      final t0 = nextStrokeTiming(const [], 'pen', 1000, 1450);
      final t1 = nextStrokeTiming([const Stroke('pen', 0, 0.007, [Offset.zero], '', 0, null, false, 0, 450)], 'line', 2000, 2320, prevUpMs: 1450);
      final t2 = nextStrokeTiming([const Stroke('pen', 0, 0.007, [Offset.zero], '', 0, null, false, 0, 450)], 'text', 99000, 99000, prevUpMs: 1450);
      final t3 = nextStrokeTiming([const Stroke('pen', 0, 0.007, [Offset.zero], '', 0, null, false, 200, 300)], 'stamp', 5000, 5050);
      final gotTiming = [
        {'at': t0.at, 'du': t0.du},
        {'at': t1.at, 'du': t1.du},
        {'at': t2.at, 'du': t2.du},
        {'at': t3.at, 'du': t3.du},
      ];
      _same(gotTiming, rp['timingCases'], 'timingCases');

      final tlAll = buildReplayTimeline(rpStrokes, layers: rpLayers);
      final tlOnly = buildReplayTimeline(rpStrokes, layers: rpLayers, onlyLayers: const {2});
      _same({
        'totalMs': tlAll.totalMs,
        'spans': [for (final it in tlAll.items) [it.startMs, it.endMs]],
        'staticCount': tlAll.staticStrokes.length,
      }, rp['tlAll'], 'tlAll');
      _same({
        'totalMs': tlOnly.totalMs,
        'spans': [for (final it in tlOnly.items) [it.startMs, it.endMs]],
        'staticCount': tlOnly.staticStrokes.length,
      }, rp['tlOnly'], 'tlOnly');

      for (final f in rp['frames'] as List) {
        final ms = (f['ms'] as num).toInt();
        _same(replayOps(rpStrokes, 400, 500, ms, layers: rpLayers), f['ops'], 'frame@$ms');
      }
      for (final f in rp['onlyFrames'] as List) {
        final ms = (f['ms'] as num).toInt();
        _same(replayOps(rpStrokes, 400, 500, ms, layers: rpLayers, onlyLayers: const {2}), f['ops'], 'onlyFrame@$ms');
      }
    });
  });

  test('AnnotationController 回放控制：播放、暫停、倍速、單步、圖層限定與結束', () {
    final c = AnnotationController()
      ..loadSilently([
        const Stroke('pen', 0xFFD32F2F, 0.007, [Offset(0.1, 0.1), Offset(0.3, 0.1)], '', 0, null, false, 0, 400),
        const Stroke('line', 0xFF1565C0, 0.007, [Offset(0.2, 0.2), Offset(0.5, 0.5)], '', 1, null, false, 600, 300),
      ], const [
        AnnoLayer('底層'),
        AnnoLayer('新增層'),
      ]);
    expect(c.canReplay, isTrue);
    c.startReplay();
    expect(c.replaying, isTrue);
    expect(c.replayPlaying, isTrue);
    expect(c.replayCount, 2);
    expect(c.replayTotalMs, 900);

    c.setReplaySpeed(2.0);
    c.tickReplay(100);
    expect(c.replayMs, 200);
    expect(c.replayIndex, 1);

    c.stepReplay(1);
    expect(c.replayPlaying, isFalse);
    expect(c.replayMs, 400);
    c.stepReplay(1);
    expect(c.replayMs, 900);
    c.stepReplay(-1);
    expect(c.replayMs, 400);

    c.toggleReplayPlay();
    expect(c.replayPlaying, isTrue);
    c.tickReplay(300);
    expect(c.replayMs, 900);
    expect(c.replayPlaying, isFalse, reason: '播到結尾自動暫停');

    c.restartReplay();
    expect(c.replayMs, 0);
    expect(c.replayPlaying, isTrue);

    c.startReplay(onlyLayers: const {1});
    expect(c.replayCount, 1);
    expect(c.replayTimeline.staticStrokes, hasLength(1));

    c.stopReplay();
    expect(c.replaying, isFalse);
  });
}
