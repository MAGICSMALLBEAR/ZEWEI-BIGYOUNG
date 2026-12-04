/// 純 Dart 圖片嵌入 PDF 1.4 建構器（零外部套件）。
/// 以 FlateDecode（zlib）壓縮 RGB 影像並寫入標準 PDF xref／trailer，
/// 讓 Flutter Canvas 繪製的中文與罕用字 100% 沿用 App 內建字型、無缺字亂碼。
library;

import 'dart:convert';
import 'dart:io' show zlib;
import 'dart:typed_data';

class PdfRgbPage {
  const PdfRgbPage({
    required this.width,
    required this.height,
    required this.rgbBytes,
    this.pageWidthPt = 595.0,
    this.pageHeightPt = 842.0,
  });

  final int width;
  final int height;
  final Uint8List rgbBytes;
  final double pageWidthPt;
  final double pageHeightPt;
}

/// 將 [rgba]（每像素 4 位元組 R, G, B, A）依不透明底色混合轉為 RGB 位元組陣列。
Uint8List rgbaToRgb(
  Uint8List rgba,
  int width,
  int height, {
  int bgR = 255,
  int bgG = 255,
  int bgB = 255,
}) {
  final count = width * height;
  if (rgba.length < count * 4) {
    throw ArgumentError('RGBA 資料長度不足：需要 ${count * 4}，實際 ${rgba.length}');
  }
  final out = Uint8List(count * 3);
  for (var i = 0, j = 0; i < count; i++, j += 3) {
    final k = i * 4;
    final a = rgba[k + 3];
    if (a == 255) {
      out[j] = rgba[k];
      out[j + 1] = rgba[k + 1];
      out[j + 2] = rgba[k + 2];
    } else if (a == 0) {
      out[j] = bgR;
      out[j + 1] = bgG;
      out[j + 2] = bgB;
    } else {
      final inv = 255 - a;
      out[j] = (rgba[k] * a + bgR * inv + 127) ~/ 255;
      out[j + 1] = (rgba[k + 1] * a + bgG * inv + 127) ~/ 255;
      out[j + 2] = (rgba[k + 2] * a + bgB * inv + 127) ~/ 255;
    }
  }
  return out;
}

String _fmtNum(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

/// 將一或多頁 RGB 影像組裝成標準 PDF 1.4 位元組資料。
Uint8List buildImagePdf(List<PdfRgbPage> pages) {
  if (pages.isEmpty) throw ArgumentError('PDF 至少需要一頁');
  for (var i = 0; i < pages.length; i++) {
    final p = pages[i];
    if (p.width <= 0 || p.height <= 0) {
      throw ArgumentError('第 ${i + 1} 頁寬高必須大於 0');
    }
    final need = p.width * p.height * 3;
    if (p.rgbBytes.length != need) {
      throw ArgumentError('第 ${i + 1} 頁 RGB 長度應為 $need，實際 ${p.rgbBytes.length}');
    }
  }

  final buf = BytesBuilder(copy: false);
  void addAscii(String s) => buf.add(latin1.encode(s));

  // PDF header＋二進位標記位元組
  buf.add(const [0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x34, 0x0A, 0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);

  final totalObjs = 2 + pages.length * 3;
  final offsets = List<int>.filled(totalObjs + 1, 0);

  void startObj(int id) {
    offsets[id] = buf.length;
    addAscii('$id 0 obj\n');
  }

  void endObj() => addAscii('\nendobj\n');

  final pageObjIds = [for (var i = 0; i < pages.length; i++) 3 + i * 3];

  // 1: Catalog
  startObj(1);
  addAscii('<< /Type /Catalog /Pages 2 0 R >>');
  endObj();

  // 2: Pages
  startObj(2);
  addAscii('<< /Type /Pages /Kids [${pageObjIds.map((id) => '$id 0 R').join(' ')}] /Count ${pages.length} >>');
  endObj();

  for (var i = 0; i < pages.length; i++) {
    final p = pages[i];
    final pageId = 3 + i * 3;
    final imgId = pageId + 1;
    final contentId = pageId + 2;
    final wPt = _fmtNum(p.pageWidthPt);
    final hPt = _fmtNum(p.pageHeightPt);

    // Page object
    startObj(pageId);
    addAscii(
      '<< /Type /Page /Parent 2 0 R '
      '/MediaBox [0 0 $wPt $hPt] '
      '/Resources << /XObject << /Im1 $imgId 0 R >> >> '
      '/Contents $contentId 0 R >>',
    );
    endObj();

    // Image XObject
    final compressedImg = Uint8List.fromList(zlib.encode(p.rgbBytes));
    startObj(imgId);
    addAscii(
      '<< /Type /XObject /Subtype /Image '
      '/Width ${p.width} /Height ${p.height} '
      '/ColorSpace /DeviceRGB /BitsPerComponent 8 '
      '/Filter /FlateDecode /Length ${compressedImg.length} >>\nstream\n',
    );
    buf.add(compressedImg);
    addAscii('\nendstream');
    endObj();

    // Content stream
    final streamBytes = latin1.encode('q $wPt 0 0 $hPt 0 0 cm /Im1 Do Q');
    startObj(contentId);
    addAscii('<< /Length ${streamBytes.length} >>\nstream\n');
    buf.add(streamBytes);
    addAscii('\nendstream');
    endObj();
  }

  final xrefOffset = buf.length;
  addAscii('xref\n0 ${totalObjs + 1}\n');
  addAscii('0000000000 65535 f \r\n');
  for (var id = 1; id <= totalObjs; id++) {
    addAscii('${offsets[id].toString().padLeft(10, '0')} 00000 n \r\n');
  }
  addAscii('trailer\n<< /Size ${totalObjs + 1} /Root 1 0 R >>\nstartxref\n$xrefOffset\n%%EOF\n');
  return buf.toBytes();
}
