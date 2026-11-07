import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'palace_tools.dart';
import 'ziwei.dart' as zw;

/// 宮位飛星（祿、權、科、忌）動態連線與自化標註畫布
class FlyingLinesPainter extends CustomPainter {
  final zw.Chart chart;
  final int sourceIndex;
  final Map<int, List<int>> grid;
  final double cellWidth;
  final double cellHeight;
  final bool isDark;

  FlyingLinesPainter({
    required this.chart,
    required this.sourceIndex,
    required this.grid,
    required this.cellWidth,
    required this.cellHeight,
    required this.isDark,
  });

  static const Map<String, Color> huaColors = {
    '祿': Color(0xFF107C41), // 翠綠
    '權': Color(0xFF7A209E), // 雅紫
    '科': Color(0xFF0078D4), // 湛藍
    '忌': Color(0xFFD83B01), // 警示深紅
  };

  static const Map<String, double> huaOffsets = {
    '祿': 30.0,
    '權': 10.0,
    '科': -10.0,
    '忌': -30.0,
  };

  Offset _getPalaceCenter(int palaceIndex) {
    final pos = grid[palaceIndex] ?? [0, 0];
    return Offset(
      (pos[0] + 0.5) * cellWidth,
      (pos[1] + 0.5) * cellHeight,
    );
  }

  Rect _getPalaceRect(int palaceIndex) {
    final pos = grid[palaceIndex] ?? [0, 0];
    return Rect.fromLTWH(
      pos[0] * cellWidth,
      pos[1] * cellHeight,
      cellWidth,
      cellHeight,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (sourceIndex < 0 || sourceIndex >= 12) return;

    final marks = flyingFrom(chart, sourceIndex);
    final pSource = _getPalaceCenter(sourceIndex);
    final sourceRect = _getPalaceRect(sourceIndex);

    // 1. 繪製發射源宮位的發光邊框
    final sourceBorderPaint = Paint()
      ..color = Colors.deepOrange.withOpacity(0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(sourceRect.deflate(2), const Radius.circular(4)),
      sourceBorderPaint,
    );

    // 2. 依序繪製非自化的飛星連線（祿、權、科、忌）
    for (final mark in marks) {
      if (mark.self) continue; // 自化留到後面特別處理

      final color = huaColors[mark.hua] ?? Colors.black87;
      final pTarget = _getPalaceCenter(mark.target);
      final offsetDist = huaOffsets[mark.hua] ?? 0.0;

      // 計算貝茲曲線控制點
      final mid = Offset((pSource.dx + pTarget.dx) / 2, (pSource.dy + pTarget.dy) / 2);
      final dx = pTarget.dx - pSource.dx;
      final dy = pTarget.dy - pSource.dy;
      final len = math.sqrt(dx * dx + dy * dy);

      if (len < 1.0) continue;

      // 垂直法向量
      final nx = -dy / len;
      final ny = dx / len;
      final controlPoint = Offset(
        mid.dx + nx * offsetDist,
        mid.dy + ny * offsetDist,
      );

      // 起點與終點稍退縮以避免穿透文字
      final linePath = Path()
        ..moveTo(pSource.dx, pSource.dy)
        ..quadraticBezierTo(controlPoint.dx, controlPoint.dy, pTarget.dx, pTarget.dy);

      // 繪製半透明外暈光
      final haloPaint = Paint()
        ..color = color.withOpacity(0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(linePath, haloPaint);

      // 繪製主線條
      final linePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(linePath, linePaint);

      // 計算在靠近終點處的切線角度以繪製箭頭
      // 二階貝茲在 t 處的一階導數：B'(t) = 2(1-t)(P1-P0) + 2t(P2-P1)
      const t = 0.92;
      final dxt = 2 * (1 - t) * (controlPoint.dx - pSource.dx) + 2 * t * (pTarget.dx - controlPoint.dx);
      final dyt = 2 * (1 - t) * (controlPoint.dy - pSource.dy) + 2 * t * (pTarget.dy - controlPoint.dy);
      final angle = math.atan2(dyt, dxt);

      _drawArrowHead(canvas, pTarget, angle, color);

      // 在路徑中點偏終點繪製標籤膠囊（如「化祿·破軍」）
      const tLabel = 0.55;
      final lx = (1 - tLabel) * (1 - tLabel) * pSource.dx +
          2 * (1 - tLabel) * tLabel * controlPoint.dx +
          tLabel * tLabel * pTarget.dx;
      final ly = (1 - tLabel) * (1 - tLabel) * pSource.dy +
          2 * (1 - tLabel) * tLabel * controlPoint.dy +
          tLabel * tLabel * pTarget.dy;

      _drawBadge(
        canvas,
        Offset(lx, ly),
        '${mark.hua}・${mark.star}',
        color,
      );
    }

    // 3. 處理「自化」（特別是自化忌）
    for (final mark in marks.where((m) => m.self)) {
      final isJi = mark.hua == '忌';
      final color = isJi ? const Color(0xFFD83B01) : (huaColors[mark.hua] ?? Colors.purple);
      final palaceRect = _getPalaceRect(mark.target);

      // 自化忌：在該宮格外框繪製醒目紅色虛線/波紋警示
      final selfPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = isJi ? 3.0 : 2.0;

      // 宮格外圍醒目標記
      canvas.drawRRect(
        RRect.fromRectAndRadius(palaceRect.deflate(4), const Radius.circular(6)),
        selfPaint,
      );

      // 繪製自化迴旋弧線
      final center = _getPalaceCenter(mark.target);
      final arcRect = Rect.fromCircle(
        center: Offset(center.dx, palaceRect.top + 28),
        radius: 14,
      );
      final arcPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      canvas.drawArc(arcRect, 0.4, 4.8, false, arcPaint);

      // 自化標籤徽章
      final label = isJi
          ? '⟲ 自化忌（${mark.star}）'
          : '⟲ 自化${mark.hua}（${mark.star}）';
      _drawSelfBadge(
        canvas,
        Offset(center.dx, palaceRect.top + 28),
        label,
        color,
        isJi,
      );
    }
  }

  void _drawArrowHead(Canvas canvas, Offset point, double angle, Color color) {
    const arrowSize = 9.0;
    final path = Path();
    path.moveTo(point.dx, point.dy);
    path.lineTo(
      point.dx - arrowSize * math.cos(angle - 0.5),
      point.dy - arrowSize * math.sin(angle - 0.5),
    );
    path.lineTo(
      point.dx - (arrowSize * 0.6) * math.cos(angle),
      point.dy - (arrowSize * 0.6) * math.sin(angle),
    );
    path.lineTo(
      point.dx - arrowSize * math.cos(angle + 0.5),
      point.dy - arrowSize * math.sin(angle + 0.5),
    );
    path.close();

    final arrowPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, arrowPaint);
  }

  void _drawBadge(Canvas canvas, Offset center, String text, Color color) {
    final textSpan = TextSpan(
      text: text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    final paddingH = 6.0;
    final paddingV = 2.5;
    final rect = Rect.fromCenter(
      center: center,
      width: textPainter.width + paddingH * 2,
      height: textPainter.height + paddingV * 2,
    );

    // 陰影
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.translate(1, 1), const Radius.circular(10)),
      Paint()..color = Colors.black26,
    );

    // 膠囊本體
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()..color = color,
    );

    // 白色細邊
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()
        ..color = Colors.white.withOpacity(0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, center.dy - textPainter.height / 2),
    );
  }

  void _drawSelfBadge(
      Canvas canvas, Offset center, String text, Color color, bool isJi) {
    final textSpan = TextSpan(
      text: text,
      style: TextStyle(
        color: Colors.white,
        fontSize: isJi ? 11 : 10,
        fontWeight: FontWeight.bold,
      ),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    final paddingH = isJi ? 8.0 : 6.0;
    final paddingV = isJi ? 4.0 : 3.0;
    final rect = Rect.fromCenter(
      center: center,
      width: textPainter.width + paddingH * 2,
      height: textPainter.height + paddingV * 2,
    );

    // 自化忌多一層高亮光暈
    if (isJi) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.inflate(3), const Radius.circular(12)),
        Paint()..color = Colors.red.withOpacity(0.35),
      );
    }

    // 陰影
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.translate(1, 1), const Radius.circular(10)),
      Paint()..color = Colors.black38,
    );

    // 膠囊本體
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()..color = color,
    );

    // 金邊或白邊
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()
        ..color = isJi ? Colors.yellowAccent : Colors.white70
        ..style = PaintingStyle.stroke
        ..strokeWidth = isJi ? 1.5 : 1.0,
    );

    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, center.dy - textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant FlyingLinesPainter oldDelegate) {
    return oldDelegate.sourceIndex != sourceIndex ||
        oldDelegate.chart != chart ||
        oldDelegate.cellWidth != cellWidth ||
        oldDelegate.cellHeight != cellHeight ||
        oldDelegate.isDark != isDark;
  }
}
