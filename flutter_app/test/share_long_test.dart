// 高解析長圖：合成高度、浮水印、隱私去掉生辰（文字行與 PWA chart_text.js longImageLines 同規則）
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/chart_text.dart' as ctext;
import 'package:ziwei/share_long.dart';
import 'package:ziwei/ziwei.dart' as zw;

Future<ui.Image> _board(int w, {int? height, Color color = const Color(0xFFFFFFFF)}) async {
  final h = height ?? w;
  final rec = ui.PictureRecorder();
  Canvas(rec).drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = color);
  return rec.endRecording().toImage(w, h);
}

int _pngHeight(List<int> b) => (b[20] << 24) | (b[21] << 16) | (b[22] << 8) | b[23];
int _pngWidth(List<int> b) => (b[16] << 24) | (b[17] << 16) | (b[18] << 8) | b[19];

void main() {
  test('隱私遮罩時去掉公曆、農曆、八字三行', () {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final text = ctext.chartText(c, footer: false);
    final full = ctext.longImageLines(text);
    final priv = ctext.longImageLines(text, privacy: true);
    expect(full.where((l) => l.startsWith('公曆：') || l.startsWith('農曆：') || l.startsWith('八字：')), hasLength(3));
    expect(priv, hasLength(full.length - 3));
    expect(priv.any((l) => RegExp(r'^(公曆|農曆|八字)：').hasMatch(l)), isFalse);
  });

  test('長圖：寬同盤面、高度含整盤文字', () async {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final lines = ctext.longImageLines(ctext.chartText(c, footer: false));
    const colors = LongImageColors(
        background: Color(0xFFFFFFFF), text: Color(0xFF222222), heading: Color(0xFF111111), line: Color(0xFF333333), muted: Color(0xFF999999));
    final board = await _board(600);
    final png = await composeLongImage(board, lines, colors: colors);
    final marked = await composeLongImage(board, lines, colors: colors, watermark: '測試君　1990-07-12 04:56 男');
    board.dispose();
    expect(png.sublist(1, 4), 'PNG'.codeUnits);
    expect(_pngWidth(png), 600);
    expect(_pngHeight(png), greaterThan(600 * 1.8));
    expect(_pngHeight(marked), _pngHeight(png), reason: '浮水印不改變尺寸');
    expect(marked, isNot(equals(png)), reason: '浮水印要畫上去');
  });

  test('長圖：盤面比寬還高時（窄螢幕、直書），文字接在盤面下方不疊進盤面', () async {
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final lines = ctext.longImageLines(ctext.chartText(c, footer: false));
    const colors = LongImageColors(
        background: Color(0xFFFFFFFF), text: Color(0xFF222222), heading: Color(0xFF111111), line: Color(0xFF333333), muted: Color(0xFF999999));
    final board = await _board(600, height: 900, color: const Color(0xFFFF0000));
    final png = await composeLongImage(board, lines, colors: colors);
    board.dispose();
    expect(_pngWidth(png), 600);
    final codec = await ui.instantiateImageCodec(png);
    final img = (await codec.getNextFrame()).image;
    final rgba = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    expect(img.height, greaterThan(900 + 200), reason: '高度要包含整塊盤面再加文字');
    var foreign = 0;
    for (var y = 0; y < 900; y++) {
      for (var x = 0; x < 600; x += 3) {
        final o = (y * 600 + x) * 4;
        if (rgba.getUint8(o) != 0xFF || rgba.getUint8(o + 1) != 0 || rgba.getUint8(o + 2) != 0) foreign++;
      }
    }
    img.dispose();
    expect(foreign, 0, reason: '盤面範圍內不應出現分隔線或文字');
  });
}
