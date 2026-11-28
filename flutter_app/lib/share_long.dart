// 高解析長圖：上半高解析盤面（擷取盤面，含筆跡、歲數、方位、自化箭頭等顯示設定），下半整盤文字，
// 可加斜放的姓名生辰浮水印。版面同 PWA mobile/share.js buildLongOps。
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

class LongImageColors {
  const LongImageColors({required this.background, required this.text, required this.heading, required this.line, required this.muted});
  final Color background, text, heading, line, muted;
}

const longImageFooter = '紫微斗數　排盤／解讀';

/// 把 [board]（盤面截圖）與 [lines]（整盤文字）合成一張長圖 PNG；[watermark] 有值時斜放淡字鋪滿全圖
Future<Uint8List> composeLongImage(
  ui.Image board,
  List<String> lines, {
  required LongImageColors colors,
  String? watermark,
}) async {
  final w = board.width.toDouble();
  final pad = w * 0.045, fs = w * 0.019, lh = 1.62;
  final maxW = w - 2 * pad;

  TextPainter painter(String s, double size, Color color, {bool bold = false, double? width}) => TextPainter(
        text: TextSpan(
            text: s,
            style: TextStyle(fontSize: size, height: lh, color: color, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: width ?? maxW);

  // 先排版量高度
  final blocks = <(TextPainter?, double)>[]; // (文字, 這段前的空白)
  for (final raw in lines) {
    if (raw.trim().isEmpty) {
      blocks.add((null, fs * lh * 0.5));
      continue;
    }
    final head = raw.startsWith('【');
    blocks.add((painter(raw, head ? fs * 1.12 : fs, head ? colors.heading : colors.text, bold: head), 0));
  }
  final foot = painter(longImageFooter, w * 0.015, colors.muted);
  // 文字接在盤面截圖下方：盤面是螢幕擷取，高度不一定等於寬度（窄螢幕、直書版型都比較高）
  var y = board.height + pad * 0.4;
  final lineY = y;
  y += pad * 0.7;
  final placed = <(TextPainter, double)>[];
  for (final (tp, gap) in blocks) {
    y += gap;
    if (tp == null) continue;
    placed.add((tp, y));
    y += tp.height;
  }
  y += pad * 0.6;
  final footY = y;
  final h = (y + foot.height + pad).ceilToDouble();

  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, Rect.fromLTWH(0, 0, w, h));
  canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = colors.background);
  canvas.drawImage(board, Offset.zero, Paint());
  canvas.drawLine(Offset(pad, lineY), Offset(w - pad, lineY), Paint()
    ..color = colors.line
    ..strokeWidth = math.max(1, w / 900));
  for (final (tp, ty) in placed) {
    tp.paint(canvas, Offset(pad, ty));
  }
  foot.paint(canvas, Offset(w - pad - foot.width, footY));
  if (watermark != null && watermark.trim().isNotEmpty) {
    final wm = painter(watermark, w * 0.03, colors.heading.withValues(alpha: 0.08), bold: true, width: w * 2);
    var row = 0;
    for (var wy = w * 0.12; wy < h; wy += w * 0.32, row++) {
      for (var wx = (row % 2) * w * 0.27 + w * 0.1; wx < w; wx += w * 0.55) {
        canvas.save();
        canvas.translate(wx, wy);
        canvas.rotate(-math.pi / 7);
        wm.paint(canvas, Offset(-wm.width / 2, -wm.height / 2));
        canvas.restore();
      }
    }
  }
  final pic = rec.endRecording();
  final img = await pic.toImage(w.round(), h.round());
  try {
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('長圖轉檔失敗');
    return data.buffer.asUint8List();
  } finally {
    img.dispose();
    pic.dispose();
  }
}
