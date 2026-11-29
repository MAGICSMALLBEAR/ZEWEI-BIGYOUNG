import 'dart:math' as math;
import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:material_ui/material_ui.dart';
import 'arrow_style.dart';
import 'palace_tools.dart';
import 'self_hua_geometry.dart';
import 'ziwei.dart' as zw;

/// 宮位飛星（祿、權、科、忌）動態連線與自化標註畫布
class FlyingLinesPainter extends CustomPainter {
  final zw.Chart chart;
  final int sourceIndex;
  final Map<int, List<int>> grid;
  final double cellWidth;
  final double cellHeight;
  final bool isDark;

  /// 箭頭樣式與四化顏色（顯示設定）
  final ArrowStyle style;

  /// 不畫的四化（祿權科忌篩選）
  final Set<String> hiddenHua;

  /// 標籤要避開的區域（各宮宮名，見 [palaceNameZones]）
  final List<Rect> avoid;

  FlyingLinesPainter({
    this.style = const ArrowStyle(),
    this.hiddenHua = const {},
    this.avoid = const [],
    required this.chart,
    required this.sourceIndex,
    required this.grid,
    required this.cellWidth,
    required this.cellHeight,
    required this.isDark,
  });

  /// 預設四化顏色；實際顏色以 [style] 為準
  static const Map<String, Color> huaColors = defaultHuaColors;

  Rect _getPalaceRect(int palaceIndex) {
    final pos = grid[palaceIndex] ?? [0, 0];
    return Rect.fromLTWH(
      pos[0] * cellWidth,
      pos[1] * cellHeight,
      cellWidth,
      cellHeight,
    );
  }

  /// 宮格面向中宮那一側（角宮取內角），連線從這裡出入，不壓住星名
  Offset _anchor(int palaceIndex) {
    final pos = grid[palaceIndex] ?? [0, 0];
    final r = _getPalaceRect(palaceIndex);
    final inset = math.min(cellWidth, cellHeight) * 0.12;
    final x = pos[0] == 0
        ? r.right - inset
        : pos[0] == 3
            ? r.left + inset
            : r.center.dx;
    final y = pos[1] == 0
        ? r.bottom - inset
        : pos[1] == 3
            ? r.top + inset
            : r.center.dy;
    return Offset(x, y);
  }

  static Offset _bezier(Offset a, Offset c, Offset b, double t) => Offset(
        (1 - t) * (1 - t) * a.dx + 2 * (1 - t) * t * c.dx + t * t * b.dx,
        (1 - t) * (1 - t) * a.dy + 2 * (1 - t) * t * c.dy + t * t * b.dy,
      );

  /// 在候選位置中找第一個不與已放標籤重疊、且不出畫布的位置
  static Rect place(List<Offset> candidates, Size box, List<Rect> taken, Size canvas) {
    Rect at(Offset c) {
      final r = Rect.fromCenter(center: c, width: box.width, height: box.height);
      final dx = r.left < 1
          ? 1 - r.left
          : (r.right > canvas.width - 1 ? canvas.width - 1 - r.right : 0.0);
      final dy = r.top < 1
          ? 1 - r.top
          : (r.bottom > canvas.height - 1 ? canvas.height - 1 - r.bottom : 0.0);
      return r.translate(dx, dy);
    }

    bool hit(Rect r) => taken.any((t) => t.inflate(2).overlaps(r));
    for (final c in candidates) {
      final r = at(c);
      if (!hit(r)) return r;
    }
    // 候選點都撞到：從第一個候選點交替往下、往上找空位
    final first = at(candidates.first);
    for (var k = 1; k < 40; k++) {
      for (final sign in const [1.0, -1.0]) {
        final r = at(first.center + Offset(0, sign * k * (box.height * 0.5 + 2)));
        if (!hit(r)) return r;
      }
    }
    return first;
  }

  TextPainter _text(String s, double size) => TextPainter(
        text: TextSpan(
            text: s,
            style: TextStyle(
                color: Colors.white,
                fontSize: size,
                fontWeight: FontWeight.bold,
                fontFamily: 'PingFang TC',
                fontFamilyFallback: const ['Noto Sans TC', 'Microsoft JhengHei UI'])),
        textDirection: TextDirection.ltr,
      )..layout();

  (Size, List<TextPainter>) _measure(List<(String, Color)> rows, double font) {
    final tps = [for (final r in rows) _text(r.$1, font)];
    final w = tps.fold<double>(0, (m, t) => math.max(m, t.width + 12));
    final h = tps.fold<double>(0, (m, t) => m + t.height + 5) + 2.0 * (tps.length - 1);
    return (Size(w, h), tps);
  }

  /// 一組上下堆疊的膠囊標籤：同一宮收到的多個四化合成一塊，不再互相壓字
  void _drawStack(Canvas canvas, Rect area, List<(String, Color)> rows,
      List<TextPainter> tps,
      {bool selfJi = false}) {
    if (selfJi) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(area.inflate(3), const Radius.circular(12)),
          Paint()..color = Colors.red.withValues(alpha: 0.35));
    }
    var y = area.top;
    for (var i = 0; i < rows.length; i++) {
      final tp = tps[i];
      final h = tp.height + 5;
      final rect =
          Rect.fromLTWH(area.center.dx - (tp.width + 12) / 2, y, tp.width + 12, h);
      final rr = RRect.fromRectAndRadius(rect, const Radius.circular(9));
      canvas.drawRRect(rr.shift(const Offset(1, 1)), Paint()..color = Colors.black26);
      canvas.drawRRect(rr, Paint()..color = rows[i].$2);
      canvas.drawRRect(
          rr,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1);
      tp.paint(canvas,
          Offset(rect.center.dx - tp.width / 2, rect.center.dy - tp.height / 2));
      y += h + 2;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (sourceIndex < 0 || sourceIndex >= 12) return;

    final marks = flyingFrom(chart, sourceIndex);
    final pSource = _anchor(sourceIndex);
    final sourceRect = _getPalaceRect(sourceIndex);
    // 宮名先佔位：飛出標籤與自化標籤都不蓋宮名
    final taken = <Rect>[...avoid];

    // 1. 發射源宮位的發光邊框
    canvas.drawRRect(
      RRect.fromRectAndRadius(sourceRect.deflate(2), const Radius.circular(4)),
      Paint()
        ..color = Colors.deepOrange.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );

    // 2. 飛出的四化：同一個目標宮合成一組，線條平均錯開，標籤合成一塊
    const order = ['祿', '權', '科', '忌'];
    int byHua(FlyingMark a, FlyingMark b) => order.indexOf(a.hua) - order.indexOf(b.hua);
    final byTarget = <int, List<FlyingMark>>{};
    for (final m in marks.where((m) => !m.self && !hiddenHua.contains(m.hua))) {
      byTarget.putIfAbsent(m.target, () => []).add(m);
    }
    final labels = <(List<Offset>, List<(String, Color)>)>[];
    for (final entry in byTarget.entries) {
      final group = entry.value..sort(byHua);
      final pTarget = _anchor(entry.key);
      final dx = pTarget.dx - pSource.dx, dy = pTarget.dy - pSource.dy;
      final len = math.sqrt(dx * dx + dy * dy);
      if (len < 1.0) continue;
      final nx = -dy / len, ny = dx / len;
      final mid = Offset((pSource.dx + pTarget.dx) / 2, (pSource.dy + pTarget.dy) / 2);
      final spread = math.min(22.0, len / 6);
      for (var i = 0; i < group.length; i++) {
        final mark = group[i];
        final color = style.color(mark.hua);
        final k = i - (group.length - 1) / 2;
        final Path path;
        final double angle;
        final Offset tip;
        if (style.curved) {
          final off = k * spread * 2;
          final cp = Offset(mid.dx + nx * off, mid.dy + ny * off);
          path = Path()
            ..moveTo(pSource.dx, pSource.dy)
            ..quadraticBezierTo(cp.dx, cp.dy, pTarget.dx, pTarget.dy);
          const t = 0.92;
          final dxt = 2 * (1 - t) * (cp.dx - pSource.dx) + 2 * t * (pTarget.dx - cp.dx);
          final dyt = 2 * (1 - t) * (cp.dy - pSource.dy) + 2 * t * (pTarget.dy - cp.dy);
          angle = math.atan2(dyt, dxt);
          tip = pTarget;
        } else {
          // 直線：同一目標的多條線平行錯開
          final shift = Offset(nx, ny) * (k * math.max(5.0, style.width * 2.4));
          path = Path()
            ..moveTo(pSource.dx + shift.dx, pSource.dy + shift.dy)
            ..lineTo(pTarget.dx + shift.dx, pTarget.dy + shift.dy);
          angle = math.atan2(dy, dx);
          tip = pTarget + shift;
        }
        if (style.halo) {
          canvas.drawPath(
              path,
              Paint()
                ..color = color.withValues(alpha: 0.3)
                ..style = PaintingStyle.stroke
                ..strokeWidth = style.width + 2.8
                ..strokeCap = StrokeCap.round);
        }
        canvas.drawPath(
            path,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = style.width
              ..strokeCap = StrokeCap.round);
        _drawArrowHead(canvas, tip, angle, color);
      }
      // 標籤候選位置：沿中線由中段往兩端找，再往法線兩側偏
      final normal = Offset(nx, ny) * (spread * 2 + 14);
      final onLine = [
        for (final t in const [0.55, 0.45, 0.65, 0.35, 0.75])
          _bezier(pSource, mid, pTarget, t),
      ];
      final beside = [
        for (final t in const [0.55, 0.4, 0.7])
          for (final side in const [1.0, -1.0])
            _bezier(pSource, mid, pTarget, t) + normal * side,
      ];
      // 相鄰宮位的短線：標籤放線旁，免得蓋住箭頭
      final short = len < math.min(cellWidth, cellHeight) * 1.2;
      final candidates = short ? [...beside, ...onLine] : [...onLine, ...beside];
      labels.add((
        candidates,
        [
          for (final m in group)
            ('${m.hua}・${m.star}', style.color(m.hua))
        ]
      ));
    }

    // 3. 自化：同宮多顆自化堆成一塊放宮格中段（不蓋主星），外框只畫一次（有自化忌時用紅框）
    final selfByTarget = <int, List<FlyingMark>>{};
    for (final m in marks.where((m) => m.self).toList()..sort(byHua)) {
      selfByTarget.putIfAbsent(m.target, () => []).add(m);
    }
    for (final entry in selfByTarget.entries) {
      final rect = _getPalaceRect(entry.key);
      final hasJi = entry.value.any((m) => m.hua == '忌');
      final color = hasJi ? style.color('忌') : style.color(entry.value.first.hua);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.deflate(4), const Radius.circular(6)),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = hasJi ? 3.0 : 2.0,
      );
      final rows = [
        for (final m in entry.value)
          ('⟲ 自化${m.hua}（${m.star}）', style.color(m.hua))
      ];
      final (box, tps) = _measure(rows, 10);
      final area =
          place([rect.center, rect.center + Offset(0, box.height)], box, taken, size);
      taken.add(area);
      _drawStack(canvas, area, rows, tps, selfJi: hasJi);
    }

    // 4. 飛出標籤最後畫，避開自化標籤與彼此
    for (final (candidates, rows) in labels) {
      final (box, tps) = _measure(rows, 10);
      final area = place(candidates, box, taken, size);
      taken.add(area);
      _drawStack(canvas, area, rows, tps);
    }
  }

  void _drawArrowHead(Canvas canvas, Offset point, double angle, Color color) =>
      drawArrowHead(canvas, point, angle, color, style);

  @override
  bool shouldRepaint(covariant FlyingLinesPainter oldDelegate) {
    return oldDelegate.sourceIndex != sourceIndex ||
        oldDelegate.chart != chart ||
        oldDelegate.cellWidth != cellWidth ||
        oldDelegate.cellHeight != cellHeight ||
        oldDelegate.isDark != isDark ||
        oldDelegate.style != style ||
        !setEquals(oldDelegate.hiddenHua, hiddenHua) ||
        !listEquals(oldDelegate.avoid, avoid);
  }
}

/// 各宮宮名所在的區域（飛星標籤避開）：一般版型在宮格上緣靠右（宮名列），傳統直書版型在下緣靠左（宮名＋地支）。
/// [fontScale] 為盤面宮名字級倍率（顯示設定）。
List<Rect> palaceNameZones(Map<int, List<int>> grid, double cw, double ch,
    {bool traditional = false, double fontScale = 1}) {
  final font = 10 * fontScale;
  final h = font * 1.35 + 2;
  // 一般版型：宮名列靠右（含「・身」）；傳統版型：底列左側是運限宮名＋本命宮名＋地支，整列都留給宮名
  final w = traditional ? cw - 8 : math.min(cw - 8, font * 4.5 + 6);
  return [
    for (var i = 0; i < 12; i++)
      if (grid[i] case [final col, final row, ...])
        traditional
            ? Rect.fromLTWH(col * cw + 4, (row + 1) * ch - 4 - h, w, h)
            : Rect.fromLTWH((col + 1) * cw - 4 - w, row * ch + 4, w, h),
  ];
}

// ------------------------------------------------------------ 自化箭頭（盤面「自化」顯示方式）
/// 一支自化箭頭：從 [from] 指向 [to]
class SelfHuaArrow {
  const SelfHuaArrow(this.palace, this.hua, this.star, this.centripetal, this.from, this.to, {this.long = false});
  final int palace;
  final String hua, star;
  final bool centripetal;
  final Offset from, to;

  /// 向心長線：由對宮內緣穿過中宮指進本宮
  final bool long;
}

/// 自化箭頭位置（計算見 self_hua_geometry.dart selfHuaPoints）
List<SelfHuaArrow> selfHuaArrows(zw.Chart chart, Map<int, List<int>> grid, double cw, double ch,
        {bool longCentripetal = false, Set<String> hiddenHua = const {}}) =>
    [
      for (final p in selfHuaPoints(selfHuaOf(chart), grid, cw, ch,
          longCentripetal: longCentripetal, hiddenHua: hiddenHua))
        SelfHuaArrow(p.palace, p.hua, p.star, p.centripetal, Offset(p.x1, p.y1), Offset(p.x2, p.y2), long: p.long),
    ];

class SelfHuaArrowPainter extends CustomPainter {
  SelfHuaArrowPainter({
    required this.chart,
    required this.grid,
    required this.cellWidth,
    required this.cellHeight,
    this.style = const ArrowStyle(),
    this.longCentripetal = false,
    this.hiddenHua = const {},
  });
  final zw.Chart chart;
  final Map<int, List<int>> grid;
  final double cellWidth, cellHeight;
  final ArrowStyle style;
  final bool longCentripetal;
  final Set<String> hiddenHua;

  @override
  void paint(Canvas canvas, Size size) {
    for (final a in selfHuaArrows(chart, grid, cellWidth, cellHeight,
        longCentripetal: longCentripetal, hiddenHua: hiddenHua)) {
      // 長線穿過中宮：略透明，不完全蓋住中宮文字
      final color = a.long ? style.color(a.hua).withValues(alpha: 0.78) : style.color(a.hua);
      final paint = Paint()
        ..color = color
        ..strokeWidth = a.long ? 1.6 : 1.8
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(a.from, a.to, paint);
      final d = a.to - a.from;
      final u = d / d.distance;
      final n = Offset(-u.dy, u.dx);
      final head = Path()
        ..moveTo(a.to.dx + u.dx * 2, a.to.dy + u.dy * 2)
        ..lineTo(a.to.dx - u.dx * 4 + n.dx * 3.2, a.to.dy - u.dy * 4 + n.dy * 3.2)
        ..lineTo(a.to.dx - u.dx * 4 - n.dx * 3.2, a.to.dy - u.dy * 4 - n.dy * 3.2)
        ..close();
      canvas.drawPath(head, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(SelfHuaArrowPainter old) =>
      old.chart != chart ||
      old.cellWidth != cellWidth ||
      old.cellHeight != cellHeight ||
      old.style != style ||
      old.longCentripetal != longCentripetal ||
      !setEquals(old.hiddenHua, hiddenHua);
}
