import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'fortune_curve_engine.dart';
import 'ziwei.dart' as zw;

/// 人生大運起伏走勢圖頁面
class FortuneCurvePage extends StatefulWidget {
  final zw.Chart chart;
  final Function(int year)? onSelectYear;

  const FortuneCurvePage({
    super.key,
    required this.chart,
    this.onSelectYear,
  });

  @override
  State<FortuneCurvePage> createState() => _FortuneCurvePageState();
}

class _FortuneCurvePageState extends State<FortuneCurvePage> {
  late final LifeFortuneReport _report;
  bool _isDecadeView = true; // true = 大限走勢, false = 近年流年走勢
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _report = FortuneCurveEngine.evaluate(widget.chart);
    // 預設選中人生頂峰大限
    final peakIdx = _report.decadePoints.indexWhere((p) => p.isPeak);
    _selectedIndex = peakIdx != -1 ? peakIdx : 0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final points = _isDecadeView ? _report.decadePoints : _report.annualPoints;
    final currentPoint = points[_selectedIndex.clamp(0, points.length - 1)];

    return Scaffold(
      appBar: AppBar(
        title: const Text('一生大運起伏走勢圖'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 頂部大盤總覽卡片
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF2C2438), const Color(0xFF1E1A26)]
                      : [Colors.purple.shade50, Colors.amber.shade50],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: dk(Colors.purple.shade200)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.insights, color: dk(Colors.purple.shade700), size: 22),
                      const SizedBox(width: 8),
                      const Text(
                        '一生宏觀戰略佈局總結',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _report.lifeStrategySummary,
                    style: const TextStyle(fontSize: 12.5, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 維度切換 Segment
            Center(
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: true,
                    label: Text('一生十年大限走勢'),
                    icon: Icon(Icons.timeline, size: 16),
                  ),
                  ButtonSegment(
                    value: false,
                    label: Text('近十年逐年走勢'),
                    icon: Icon(Icons.calendar_view_week, size: 16),
                  ),
                ],
                selected: {_isDecadeView},
                onSelectionChanged: (set) {
                  setState(() {
                    _isDecadeView = set.first;
                    _selectedIndex = 0;
                  });
                },
              ),
            ),
            const SizedBox(height: 16),

            // 走勢圖 Canvas 卡片
            Container(
              height: 240,
              padding: const EdgeInsets.fromLTRB(10, 16, 10, 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A1A22) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: dk(Colors.grey.shade300)),
                boxShadow: const [
                  BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
                ],
              ),
              child: LayoutBuilder(
                builder: (ctx, constraints) {
                  return GestureDetector(
                    onTapDown: (details) {
                      final width = constraints.maxWidth;
                      final stepX = width / (points.length - 1);
                      final tapX = details.localPosition.dx;
                      final tappedIdx = (tapX / stepX).round().clamp(0, points.length - 1);
                      setState(() => _selectedIndex = tappedIdx);
                    },
                    child: CustomPaint(
                      size: Size(constraints.maxWidth, constraints.maxHeight),
                      painter: _FortuneChartPainter(
                        points: points,
                        selectedIndex: _selectedIndex,
                        isDark: isDark,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            // 所選節點詳細解讀卡片
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E28) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: currentPoint.isPeak
                      ? dk(Colors.amber.shade700)
                      : (currentPoint.isTrough ? dk(Colors.blue.shade600) : dk(Colors.grey.shade300)),
                  width: currentPoint.isPeak || currentPoint.isTrough ? 2.0 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: currentPoint.isPeak
                              ? dk(Colors.amber.shade700)
                              : (currentPoint.isTrough ? dk(Colors.blue.shade700) : theme.colorScheme.primary),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          currentPoint.label,
                          style: TextStyle(color: dk(Colors.white), fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          currentPoint.keyword,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: currentPoint.isPeak ? dk(Colors.amber.shade900) : null,
                          ),
                        ),
                      ),
                      Text(
                        '運勢指數：${currentPoint.score.toStringAsFixed(0)}分',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    currentPoint.stageName,
                    style: TextStyle(fontSize: 12, color: dk(Colors.black54)),
                  ),
                  if (currentPoint.highlights.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: currentPoint.highlights.map((h) {
                        final isGood = h.contains('祿') || h.contains('權') || h.contains('科');
                        return Chip(
                          label: Text(h, style: TextStyle(fontSize: 10, color: isGood ? dk(Colors.green.shade900) : dk(Colors.red.shade900))),
                          backgroundColor: isGood ? dk(Colors.green.shade50) : dk(Colors.red.shade50),
                          visualDensity: VisualDensity.compact,
                        );
                      }).toList(),
                    ),
                  ],
                  const Divider(height: 18),
                  Text(
                    currentPoint.advice,
                    style: const TextStyle(fontSize: 12.5, height: 1.5),
                  ),
                  const SizedBox(height: 12),
                  if (widget.onSelectYear != null)
                    FilledButton.icon(
                      icon: const Icon(Icons.tab, size: 16),
                      label: Text('一鍵套用至主命盤（${currentPoint.year}年）'),
                      onPressed: () {
                        widget.onSelectYear!(currentPoint.year);
                        Navigator.pop(context);
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FortuneChartPainter extends CustomPainter {
  final List<FortuneCurvePoint> points;
  final int selectedIndex;
  final bool isDark;

  _FortuneChartPainter({
    required this.points,
    required this.selectedIndex,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final w = size.width;
    final h = size.height - 30; // 底部留 30 給文字
    final stepX = w / (points.length - 1);

    // 垂直範圍：30~95 分
    const minScore = 25.0;
    const maxScore = 95.0;

    double getY(double score) {
      final norm = (score - minScore) / (maxScore - minScore);
      return (1.0 - norm) * h + 15;
    }

    // 1. 繪製平滑走勢路徑
    final path = Path();
    final fillPath = Path();

    final p0 = Offset(0, getY(points[0].score));
    path.moveTo(p0.dx, p0.dy);
    fillPath.moveTo(p0.dx, h);
    fillPath.lineTo(p0.dx, p0.dy);

    for (var i = 0; i < points.length - 1; i++) {
      final x1 = i * stepX;
      final y1 = getY(points[i].score);
      final x2 = (i + 1) * stepX;
      final y2 = getY(points[i + 1].score);

      final cx1 = x1 + (x2 - x1) / 2;
      final cy1 = y1;
      final cx2 = x1 + (x2 - x1) / 2;
      final cy2 = y2;

      path.cubicTo(cx1, cy1, cx2, cy2, x2, y2);
      fillPath.cubicTo(cx1, cy1, cx2, cy2, x2, y2);
    }

    fillPath.lineTo((points.length - 1) * stepX, h);
    fillPath.close();

    // 漸層背景
    final fillPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.purple.withValues(alpha: isDark ? 0.35 : 0.22),
          dk(Colors.purple).withValues(alpha: 0.0),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(fillPath, fillPaint);

    // 主線條
    final linePaint = Paint()
      ..color = dk(Colors.purple.shade600)
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, linePaint);

    // 2. 繪製各節點圓圈與標籤
    for (var i = 0; i < points.length; i++) {
      final pt = points[i];
      final x = i * stepX;
      final y = getY(pt.score);
      final isSel = i == selectedIndex;

      // 節點圓圈
      final dotPaint = Paint()
        ..color = pt.isPeak
            ? dk(Colors.amber.shade700)
            : (pt.isTrough ? dk(Colors.blue.shade700) : (isSel ? dk(Colors.purple) : dk(Colors.white)))
        ..style = PaintingStyle.fill;

      final borderPaint = Paint()
        ..color = isSel ? dk(Colors.amberAccent) : dk(Colors.purple.shade700)
        ..strokeWidth = isSel ? 3.0 : 1.8
        ..style = PaintingStyle.stroke;

      canvas.drawCircle(Offset(x, y), isSel ? 6.5 : 4.0, dotPaint);
      canvas.drawCircle(Offset(x, y), isSel ? 6.5 : 4.0, borderPaint);

      // 波峰圖標
      if (pt.isPeak) {
        _drawTag(canvas, Offset(x, y - 14), '🏆峰', dk(Colors.amber.shade900));
      } else if (pt.isTrough) {
        _drawTag(canvas, Offset(x, y + 14), '🛡️谷', dk(Colors.blue.shade900));
      }

      // X 軸底部標籤
      final labelText = pt.label.split(' ').first;
      final textSpan = TextSpan(
        text: labelText,
        style: TextStyle(
          color: isSel ? Colors.purple : (isDark ? Colors.white60 : Colors.black54),
          fontSize: 9.0,
          fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      )..layout();

      textPainter.paint(
        canvas,
        Offset(x - textPainter.width / 2, size.height - 20),
      );
    }
  }

  void _drawTag(Canvas canvas, Offset center, String text, Color color) {
    final textSpan = TextSpan(
      text: text,
      style: TextStyle(color: dk(Colors.white), fontSize: 8.5, fontWeight: FontWeight.bold),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    )..layout();

    final rect = Rect.fromCenter(
      center: center,
      width: textPainter.width + 6,
      height: textPainter.height + 4,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      Paint()..color = color,
    );
    textPainter.paint(
      canvas,
      Offset(center.dx - textPainter.width / 2, center.dy - textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _FortuneChartPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.isDark != isDark;
  }
}
