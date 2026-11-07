import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'sihua_trace.dart';
import 'ziwei.dart' as zw;

/// 盤面多步連續四化追蹤鏈畫布（支援分步不同色彩、分步高亮、沖照虛線、序號徽章）
class SihuaTracePainter extends CustomPainter {
  final zw.Chart chart;
  final SihuaTraceResult traceResult;
  final int activeStep; // 0 表示顯示全部，> 0 表示高亮特定步驟
  final Map<int, List<int>> grid;
  final double cellWidth;
  final double cellHeight;
  final bool isDark;

  SihuaTracePainter({
    required this.chart,
    required this.traceResult,
    this.activeStep = 0,
    required this.grid,
    required this.cellWidth,
    required this.cellHeight,
    required this.isDark,
  });

  /// 各步驟專屬高辨識度色彩清單（避免全鏈同色造成視覺錯亂）
  static const List<Color> stepPalette = [
    Color(0xFF0078D4), // 第 ① 步：皇家湛藍
    Color(0xFF8E44AD), // 第 ② 步：葡萄雅紫
    Color(0xFFD35400), // 第 ③ 步：熾焰琥珀橙
    Color(0xFFC0392B), // 第 ④ 步：緋紅警戒
    Color(0xFF0F766E), // 第 ⑤ 步：松石青綠
    Color(0xFFB45309), // 第 ⑥ 步：古銅金棕
    Color(0xFF15803D), // 第 ⑦ 步：深翠綠
    Color(0xFF991B1B), // 第 ⑧ 步：暗酒紅
  ];

  static Color getStepColor(int stepIndex) {
    if (stepIndex <= 0) return const Color(0xFF0078D4);
    final idx = (stepIndex - 1) % stepPalette.length;
    return stepPalette[idx];
  }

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
    if (traceResult.steps.isEmpty) return;

    // 1. 繪製起點宮位外框（金色尊貴框）
    final startRect = _getPalaceRect(traceResult.initialPalace);
    final startPaint = Paint()
      ..color = Colors.amber.shade700
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    canvas.drawRRect(
      RRect.fromRectAndRadius(startRect.deflate(2), const Radius.circular(6)),
      startPaint,
    );

    // 2. 依序繪製每個步驟的連線（每步採用專屬色彩，徹底告別同色錯亂）
    for (final step in traceResult.steps) {
      final isCurrent = (activeStep == 0) || (step.stepIndex == activeStep);
      final opacity = isCurrent ? 1.0 : 0.22;
      final baseColor = getStepColor(step.stepIndex);
      final stepColor = baseColor.withOpacity(opacity);

      final pSource = _getPalaceCenter(step.sourcePalace);
      final pTarget = _getPalaceCenter(step.targetPalace);

      if (step.isSelf) {
        // 同宮自化
        final targetRect = _getPalaceRect(step.targetPalace);
        final selfPaint = Paint()
          ..color = stepColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = isCurrent ? 3.0 : 1.5;

        canvas.drawRRect(
          RRect.fromRectAndRadius(targetRect.deflate(5), const Radius.circular(8)),
          selfPaint,
        );

        _drawStepCircle(
          canvas,
          Offset(pTarget.dx, targetRect.top + 24),
          step.stepIndex,
          stepColor,
          isCurrent,
        );
        continue;
      }

      // 貝茲曲線控制點（不同步驟交錯曲率防止多步重疊）
      final mid = Offset((pSource.dx + pTarget.dx) / 2, (pSource.dy + pTarget.dy) / 2);
      final dx = pTarget.dx - pSource.dx;
      final dy = pTarget.dy - pSource.dy;
      final len = math.sqrt(dx * dx + dy * dy);

      if (len < 1.0) continue;

      final nx = -dy / len;
      final ny = dx / len;
      // 依步數交錯曲率
      final offsetDist = (step.stepIndex % 2 == 1 ? 26.0 : -26.0) + (step.stepIndex * 4.0);
      final controlPoint = Offset(
        mid.dx + nx * offsetDist,
        mid.dy + ny * offsetDist,
      );

      final linePath = Path()
        ..moveTo(pSource.dx, pSource.dy)
        ..quadraticBezierTo(controlPoint.dx, controlPoint.dy, pTarget.dx, pTarget.dy);

      // 當前焦點步繪製加寬外暈光
      if (isCurrent) {
        final haloPaint = Paint()
          ..color = stepColor.withOpacity(0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.0
          ..strokeCap = StrokeCap.round;
        canvas.drawPath(linePath, haloPaint);
      }

      // 主線條
      final linePaint = Paint()
        ..color = stepColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isCurrent ? 2.8 : 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(linePath, linePaint);

      // 箭頭
      const tArrow = 0.93;
      final dxt = 2 * (1 - tArrow) * (controlPoint.dx - pSource.dx) + 2 * tArrow * (pTarget.dx - controlPoint.dx);
      final dyt = 2 * (1 - tArrow) * (controlPoint.dy - pSource.dy) + 2 * tArrow * (pTarget.dy - controlPoint.dy);
      final angle = math.atan2(dyt, dxt);
      _drawArrow(canvas, pTarget, angle, stepColor, isCurrent);

      // 步驟序號圓標與星曜膠囊（採用該步專屬顏色）
      const tLabel = 0.52;
      final lx = (1 - tLabel) * (1 - tLabel) * pSource.dx +
          2 * (1 - tLabel) * tLabel * controlPoint.dx +
          tLabel * tLabel * pTarget.dx;
      final ly = (1 - tLabel) * (1 - tLabel) * pSource.dy +
          2 * (1 - tLabel) * tLabel * controlPoint.dy +
          tLabel * tLabel * pTarget.dy;

      _drawStepBadge(
        canvas,
        Offset(lx, ly),
        step.stepIndex,
        '${step.hua}・${step.star}',
        stepColor,
        isCurrent,
      );
    }

    // 3. 繪製最終受沖宮位之對沖虛線與警告標記（限忌轉忌且非自化）
    if (traceResult.hasClashWarning) {
      final isLastActive = (activeStep == 0) || (activeStep == traceResult.steps.length);
      if (isLastActive) {
        final pTarget = _getPalaceCenter(traceResult.finalPalace);
        final pClash = _getPalaceCenter(traceResult.finalClashPalace);
        _drawClashLine(canvas, pTarget, pClash);
      }
    }
  }

  void _drawArrow(Canvas canvas, Offset point, double angle, Color color, bool isCurrent) {
    final size = isCurrent ? 10.0 : 7.0;
    final path = Path()
      ..moveTo(point.dx, point.dy)
      ..lineTo(
        point.dx - size * math.cos(angle - 0.5),
        point.dy - size * math.sin(angle - 0.5),
      )
      ..lineTo(
        point.dx - (size * 0.6) * math.cos(angle),
        point.dy - (size * 0.6) * math.sin(angle),
      )
      ..lineTo(
        point.dx - size * math.cos(angle + 0.5),
        point.dy - size * math.sin(angle + 0.5),
      )
      ..close();

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  void _drawStepBadge(
    Canvas canvas,
    Offset center,
    int stepNumber,
    String text,
    Color color,
    bool isCurrent,
  ) {
    final label = '⓪①②③④⑤⑥⑦⑧⑨'[stepNumber.clamp(0, 9)] + ' ' + text;
    final textSpan = TextSpan(
      text: label,
      style: TextStyle(
        color: Colors.white,
        fontSize: isCurrent ? 10.5 : 9.0,
        fontWeight: FontWeight.bold,
      ),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    final rect = Rect.fromCenter(
      center: center,
      width: textPainter.width + 12,
      height: textPainter.height + 6,
    );

    // 陰影
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.translate(1, 1), const Radius.circular(10)),
      Paint()..color = Colors.black38,
    );

    // 本體
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(10)),
      Paint()..color = color,
    );

    if (isCurrent) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(10)),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, center.dy - textPainter.height / 2),
    );
  }

  void _drawStepCircle(
    Canvas canvas,
    Offset center,
    int stepNumber,
    Color color,
    bool isCurrent,
  ) {
    final radius = isCurrent ? 12.0 : 9.0;
    canvas.drawCircle(center, radius, Paint()..color = color);
    if (isCurrent) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  void _drawClashLine(Canvas canvas, Offset pStart, Offset pClash) {
    // 繪製紅色虛線指向受沖宮位
    final clashPaint = Paint()
      ..color = const Color(0xFFD83B01)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final dx = pClash.dx - pStart.dx;
    final dy = pClash.dy - pStart.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist < 10) return;

    final dashLength = 6.0;
    final spaceLength = 4.0;
    var curDist = 0.0;
    while (curDist < dist) {
      final x1 = pStart.dx + (dx / dist) * curDist;
      final y1 = pStart.dy + (dy / dist) * curDist;
      final nextDist = math.min(curDist + dashLength, dist);
      final x2 = pStart.dx + (dx / dist) * nextDist;
      final y2 = pStart.dy + (dy / dist) * nextDist;
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), clashPaint);
      curDist += dashLength + spaceLength;
    }

    // 在受沖宮中心繪製受沖警示圖章
    final textSpan = const TextSpan(
      text: '💥 沖',
      style: TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.bold,
      ),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    final badgeRect = Rect.fromCenter(
      center: pClash,
      width: textPainter.width + 10,
      height: textPainter.height + 6,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(badgeRect, const Radius.circular(6)),
      Paint()..color = const Color(0xFFB3121B),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(badgeRect, const Radius.circular(6)),
      Paint()
        ..color = Colors.yellowAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    textPainter.paint(
      canvas,
      Offset(pClash.dx - textPainter.width / 2, pClash.dy - textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant SihuaTracePainter oldDelegate) {
    return oldDelegate.traceResult != traceResult ||
        oldDelegate.activeStep != activeStep ||
        oldDelegate.chart != chart ||
        oldDelegate.cellWidth != cellWidth ||
        oldDelegate.cellHeight != cellHeight ||
        oldDelegate.isDark != isDark;
  }
}
