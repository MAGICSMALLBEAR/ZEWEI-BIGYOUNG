import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'arrow_style.dart';

/// 顯示設定裡的「飛星箭頭」區塊：預設樣式組、線寬、箭頭、弧線、光暈、四化顏色、即時預覽
class ArrowSettingsSection extends StatelessWidget {
  const ArrowSettingsSection({super.key, required this.onSave});

  final Future<void> Function(Map<String, dynamic> patch) onSave;

  static const _muted = TextStyle(fontSize: 11, color: Color(0xFF8A8378));
  static const _label = TextStyle(fontSize: 13);

  Future<void> _set(ArrowStyle s) async {
    arrowNotifier.value = s;
    await onSave({'arrowStyle': s.toJson()});
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ArrowStyle>(
        valueListenable: arrowNotifier,
        builder: (context, s, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 16),
          Row(children: [
            const Expanded(
                child: Text('宮干飛出箭頭', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
            TextButton(
                onPressed: s == const ArrowStyle() ? null : () => _set(const ArrowStyle()),
                child: const Text('恢復預設')),
          ]),
          Container(
            key: const ValueKey('arrow-preview'),
            height: 92,
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor),
              borderRadius: BorderRadius.circular(8),
            ),
            child: CustomPaint(painter: ArrowPreviewPainter(s), size: Size.infinite),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            for (final name in ArrowStyle.presets.keys)
              ChoiceChip(
                label: Text(name),
                selected: s.presetName == name,
                onSelected: (_) => _set(s.withPreset(name)),
              ),
          ]),
          const Text('樣式組只換線條與箭頭，顏色保留自己選的。', style: _muted),
          const SizedBox(height: 8),
          _row('線寬', SegmentedButton<double>(
            segments: [for (final (l, v) in lineWidthOptions) ButtonSegment(value: v, label: Text(l))],
            selected: {s.width},
            onSelectionChanged: (v) => _set(s.copyWith(width: v.first)),
          )),
          _row('箭頭', SegmentedButton<ArrowHead>(
            segments: [
              for (final e in arrowHeadLabels.entries) ButtonSegment(value: e.key, label: Text(e.value))
            ],
            selected: {s.head},
            onSelectionChanged: (v) => _set(s.copyWith(head: v.first)),
          )),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('弧線（關閉為直線）', style: _label),
            value: s.curved,
            onChanged: (v) => _set(s.copyWith(curved: v)),
          ),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('線條光暈', style: _label),
            value: s.halo,
            onChanged: (v) => _set(s.copyWith(halo: v)),
          ),
          Text(
              s.customColors
                  ? '四化顏色已自訂：盤面箭頭照下面選的顏色；按「恢復預設」改回跟著四化配色。'
                  : '四化顏色沒自訂時，盤面箭頭跟著「配色與深淺色」的四化配色（經典、色弱友善、單色）。',
              key: const ValueKey('arrow-color-note'),
              style: _muted),
          for (final hua in defaultHuaColors.keys) _colorRow(hua, s),
        ]),
      );

  Widget _row(String label, Widget child) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          SizedBox(width: 44, child: Text(label, style: _label)),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: child)),
        ]),
      );

  Widget _colorRow(String hua, ArrowStyle s) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 44,
              child: Text('化$hua',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: s.color(hua)))),
          Expanded(
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final c in huaPalette)
                InkWell(
                  key: ValueKey('color-$hua-${c.toARGB32()}'),
                  customBorder: const CircleBorder(),
                  onTap: () => _set(s.copyWith(colors: {...s.colors, hua: c})),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: s.color(hua) == c ? Colors.black87 : Colors.transparent, width: 2.5),
                    ),
                    child: s.color(hua) == c ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
                  ),
                ),
            ]),
          ),
        ]),
      );
}

/// 設定預覽：四條化祿權科忌的線
class ArrowPreviewPainter extends CustomPainter {
  ArrowPreviewPainter(this.style);
  final ArrowStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    const huas = ['祿', '權', '科', '忌'];
    for (var i = 0; i < huas.length; i++) {
      final color = style.color(huas[i]);
      final y = size.height * (i + 0.5) / huas.length;
      final a = Offset(52, y), b = Offset(size.width - 18, y);
      final path = Path()..moveTo(a.dx, a.dy);
      var angle = 0.0;
      if (style.curved) {
        final cp = Offset((a.dx + b.dx) / 2, y - 8);
        path.quadraticBezierTo(cp.dx, cp.dy, b.dx, b.dy);
        angle = math.atan2(b.dy - cp.dy, b.dx - cp.dx);
      } else {
        path.lineTo(b.dx, b.dy);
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
      drawArrowHead(canvas, b, angle, color, style);
      final tp = TextPainter(
        text: TextSpan(text: '化${huas[i]}', style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(8, y - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant ArrowPreviewPainter oldDelegate) => oldDelegate.style != style;
}
