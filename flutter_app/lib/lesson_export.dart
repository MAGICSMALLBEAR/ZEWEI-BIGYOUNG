/// 講解步驟匯出講義：範圍裁切、隱私抬頭、A4 PDF 頁面與長圖講義（上限 8 步／12,000 px）。
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'annotation.dart';
import 'lesson.dart';
import 'pdf_image_builder.dart';
import 'share_long.dart';

/// 單張長圖安全上限（避免手機 GPU／Skia 紋理超過限制）
const int maxLongLessonSteps = 8;
const int maxLongLessonHeightPx = 12000;

/// 將 0-based 起訖索引（含端點）裁切至合法範圍；長圖模式下最多取 [maxLongLessonSteps] 步。
({int start, int end}) clampLessonExportRange(
  int total,
  int start,
  int end, {
  required bool isPdf,
}) {
  final cap = math.min(total, maxLessonSteps);
  if (cap <= 0) return (start: 0, end: -1);
  final s = start.clamp(0, cap - 1);
  var e = end.clamp(s, cap - 1);
  if (!isPdf && (e - s + 1) > maxLongLessonSteps) {
    e = s + maxLongLessonSteps - 1;
  }
  return (start: s, end: e);
}

/// 產生匯出檔名：`ziwei-lesson-YYYYMMDD[-anonymous].pdf|png`
String lessonExportFileName({required bool isPdf, required bool privacy, DateTime? now}) {
  final d = now ?? DateTime.now();
  String p2(int n) => n.toString().padLeft(2, '0');
  final ymd = '${d.year}${p2(d.month)}${p2(d.day)}';
  final anon = privacy ? '-anonymous' : '';
  final ext = isPdf ? 'pdf' : 'png';
  return 'ziwei-lesson-$ymd$anon.$ext';
}

/// 講義封面／抬頭文字（隱私遮罩時改「某君」並略去生辰）
String lessonExportHeader({
  required String name,
  required String birthSummary,
  required String schoolSummary,
  required bool privacy,
}) {
  final cleanName = name.trim();
  final title = privacy ? '某君・紫微斗數講解講義' : '${cleanName.isEmpty ? '命盤' : cleanName}・紫微斗數講解講義';
  final parts = <String>[
    if (!privacy && birthSummary.trim().isNotEmpty) birthSummary.trim(),
    if (schoolSummary.trim().isNotEmpty) schoolSummary.trim(),
  ];
  return parts.isEmpty ? title : '$title\n${parts.join('｜')}';
}

/// 檢查欲匯出的步驟範圍中，是否有步驟包含可見的手寫筆跡（供隱私警語判定）
bool lessonRangeHasStrokes(List<LessonStep> steps, List<Stroke> strokes, int start, int end) {
  if (strokes.isEmpty || steps.isEmpty || start > end) return false;
  final lo = start.clamp(0, steps.length - 1);
  final hi = end.clamp(lo, steps.length - 1);
  for (var i = lo; i <= hi; i++) {
    final hidden = steps[i].hidden.toSet();
    if (strokes.any((s) => !hidden.contains(s.layer))) return true;
  }
  return false;
}

TextPainter _tp(String text, double size, Color color,
    {bool bold = false, double? maxWidth, double height = 1.45, TextAlign align = TextAlign.left}) {
  final p = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: size,
        height: height,
        color: color,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      ),
    ),
    textDirection: TextDirection.ltr,
    textAlign: align,
  );
  if (maxWidth != null) {
    p.layout(maxWidth: maxWidth);
  } else {
    p.layout();
  }
  return p;
}

/// 將單一步驟盤面與講稿繪製成 A4 比例的 RGB 頁面，供純 Dart PDF 建構器壓縮嵌入。
Future<PdfRgbPage> renderLessonPdfPage(
  ui.Image board, {
  required int stepIndex,
  required int totalSteps,
  required int pageNumber,
  required int totalPages,
  required String headerTitle,
  required String headerSubtitle,
  required String stepSummary,
  required String note,
  required LongImageColors colors,
  bool includeHeader = false,
  int pageW = 1240,
  int pageH = 1754,
}) async {
  final w = pageW.toDouble(), h = pageH.toDouble();
  final pad = w * 0.055;
  final innerW = w - pad * 2;
  var y = pad;

  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, Rect.fromLTWH(0, 0, w, h));
  canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = colors.background);

  if (includeHeader && headerTitle.isNotEmpty) {
    final ht = _tp(headerTitle, 32, colors.heading, bold: true, maxWidth: innerW);
    ht.paint(canvas, Offset(pad, y));
    y += ht.height + 6;
    if (headerSubtitle.isNotEmpty) {
      final hs = _tp(headerSubtitle, 20, colors.muted, maxWidth: innerW);
      hs.paint(canvas, Offset(pad, y));
      y += hs.height + 12;
    }
    canvas.drawLine(Offset(pad, y), Offset(w - pad, y), Paint()
      ..color = colors.line
      ..strokeWidth = 2);
    y += 18;
  }

  final titleTp = _tp('第 ${stepIndex + 1} 步（共 $totalSteps 步）', 28, colors.heading, bold: true, maxWidth: innerW);
  titleTp.paint(canvas, Offset(pad, y));
  y += titleTp.height + 6;

  final sumTp = _tp(stepSummary, 21, colors.muted, maxWidth: innerW);
  sumTp.paint(canvas, Offset(pad, y));
  y += sumTp.height + 14;

  // 盤面區：預留底部講稿與頁碼空間
  final footTp = _tp('紫微斗數講解講義 · 第 $pageNumber / $totalPages 頁', 18, colors.muted);
  final cleanNote = note.trim().isEmpty ? '（此步驟無文字講稿）' : note.trim();
  var noteFs = 23.0;
  var noteTp = _tp(cleanNote, noteFs, colors.text, maxWidth: innerW, height: 1.55);
  final minBoardH = h * 0.36;
  final footerTop = h - pad - footTp.height;
  final maxNoteH = math.max(120.0, footerTop - y - minBoardH - 36);
  while (noteTp.height > maxNoteH && noteFs > 15.0) {
    noteFs -= 1.5;
    noteTp = _tp(cleanNote, noteFs, colors.text, maxWidth: innerW, height: 1.48);
  }

  final availBoardH = math.max(120.0, footerTop - y - noteTp.height - 34);
  final aspect = board.width / math.max(1, board.height);
  var drawW = innerW;
  var drawH = drawW / aspect;
  if (drawH > availBoardH) {
    drawH = availBoardH;
    drawW = drawH * aspect;
  }
  final bx = pad + (innerW - drawW) / 2;
  canvas.drawImageRect(
    board,
    Rect.fromLTWH(0, 0, board.width.toDouble(), board.height.toDouble()),
    Rect.fromLTWH(bx, y, drawW, drawH),
    Paint()..filterQuality = FilterQuality.medium,
  );
  y += drawH + 18;

  canvas.drawLine(Offset(pad, y), Offset(w - pad, y), Paint()
    ..color = colors.line
    ..strokeWidth = 1.5);
  y += 12;
  noteTp.paint(canvas, Offset(pad, y));
  footTp.paint(canvas, Offset(w - pad - footTp.width, footerTop));

  final pic = rec.endRecording();
  final img = await pic.toImage(pageW, pageH);
  try {
    final byteData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (byteData == null) throw StateError('PDF 頁面影像轉檔失敗');
    final rgb = rgbaToRgb(
      byteData.buffer.asUint8List(),
      pageW,
      pageH,
      bgR: (colors.background.r * 255).round(),
      bgG: (colors.background.g * 255).round(),
      bgB: (colors.background.b * 255).round(),
    );
    return PdfRgbPage(width: pageW, height: pageH, rgbBytes: rgb);
  } finally {
    img.dispose();
    pic.dispose();
  }
}

/// 將最多 [maxLongLessonSteps] 步合成一張長圖講義 PNG（總高限制於 [maxLongLessonHeightPx] 內）。
Future<Uint8List> composeLessonLongImage(
  List<({ui.Image board, int stepIndex, String summary, String note})> items, {
  required String headerTitle,
  required String headerSubtitle,
  required LongImageColors colors,
  int targetWidth = 1080,
}) async {
  if (items.isEmpty) throw ArgumentError('長圖講義至少需要一步');
  final capped = items.take(maxLongLessonSteps).toList();
  final w = targetWidth.toDouble();
  final pad = w * 0.045;
  final innerW = w - pad * 2;

  final headTitle = _tp(headerTitle, w * 0.028, colors.heading, bold: true, maxWidth: innerW);
  final headSub = headerSubtitle.isNotEmpty ? _tp(headerSubtitle, w * 0.017, colors.muted, maxWidth: innerW) : null;
  final foot = _tp('紫微斗數講解講義（共 ${capped.length} 步）', w * 0.015, colors.muted);

  final laid = <({
    ui.Image board,
    TextPainter title,
    TextPainter summary,
    TextPainter? note,
    double drawW,
    double drawH,
  })>[];

  var totalH = pad + headTitle.height + (headSub != null ? headSub.height + 8 : 0) + 24;
  for (final it in capped) {
    final title = _tp('第 ${it.stepIndex + 1} 步', w * 0.024, colors.heading, bold: true, maxWidth: innerW);
    final summary = _tp(it.summary, w * 0.017, colors.muted, maxWidth: innerW);
    final note = it.note.trim().isNotEmpty ? _tp(it.note.trim(), w * 0.020, colors.text, maxWidth: innerW, height: 1.5) : null;
    final aspect = it.board.width / math.max(1, it.board.height);
    final drawW = innerW;
    final drawH = drawW / aspect;
    laid.add((board: it.board, title: title, summary: summary, note: note, drawW: drawW, drawH: drawH));
    totalH += title.height + 4 + summary.height + 10 + drawH + 10 + (note != null ? note.height + 12 : 0) + 22;
  }
  totalH += foot.height + pad;

  final scale = totalH > maxLongLessonHeightPx ? maxLongLessonHeightPx / totalH : 1.0;
  final outW = math.max(1, (w * scale).round());
  final outH = math.max(1, (totalH * scale).round());

  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()));
  canvas.scale(scale, scale);
  canvas.drawRect(Rect.fromLTWH(0, 0, w, totalH), Paint()..color = colors.background);

  var y = pad;
  headTitle.paint(canvas, Offset(pad, y));
  y += headTitle.height + 6;
  if (headSub != null) {
    headSub.paint(canvas, Offset(pad, y));
    y += headSub.height + 10;
  }
  canvas.drawLine(Offset(pad, y), Offset(w - pad, y), Paint()
    ..color = colors.line
    ..strokeWidth = 2);
  y += 18;

  for (var idx = 0; idx < laid.length; idx++) {
    final item = laid[idx];
    item.title.paint(canvas, Offset(pad, y));
    y += item.title.height + 4;
    item.summary.paint(canvas, Offset(pad, y));
    y += item.summary.height + 10;
    canvas.drawImageRect(
      item.board,
      Rect.fromLTWH(0, 0, item.board.width.toDouble(), item.board.height.toDouble()),
      Rect.fromLTWH(pad, y, item.drawW, item.drawH),
      Paint()..filterQuality = FilterQuality.medium,
    );
    y += item.drawH + 10;
    if (item.note != null) {
      item.note!.paint(canvas, Offset(pad, y));
      y += item.note!.height + 12;
    }
    if (idx < laid.length - 1) {
      canvas.drawLine(Offset(pad, y), Offset(w - pad, y), Paint()
        ..color = colors.line
        ..strokeWidth = 1);
    }
    y += 22;
  }
  foot.paint(canvas, Offset(w - pad - foot.width, y));

  final pic = rec.endRecording();
  final img = await pic.toImage(outW, outH);
  try {
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('長圖講義轉檔失敗');
    return data.buffer.asUint8List();
  } finally {
    img.dispose();
    pic.dispose();
  }
}
