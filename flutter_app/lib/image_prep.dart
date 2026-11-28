/// 送給 AI 看圖前的處理：縮小到長邊 [maxEdge] 像素以內並重新編碼成 PNG。
/// 重新編碼會一併去掉照片裡的拍攝位置（GPS）等中繼資料；縮小可減少上傳量（各家 AI 也會自行縮到約 1500 像素）。
library;

import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'ai_providers.dart';

class PreparedImage {
  const PreparedImage(this.png, this.width, this.height);
  final Uint8List png;
  final int width, height;
  AiImage get aiImage => AiImage('image/png', base64Encode(png));
}

Future<PreparedImage> prepareImageForAi(Uint8List bytes, {int maxEdge = 1600, int maxBytes = 3500000}) async {
  ui.ImageDescriptor desc;
  try {
    desc = await ui.ImageDescriptor.encoded(await ui.ImmutableBuffer.fromUint8List(bytes));
  } catch (_) {
    throw const FormatException('無法讀取這張圖片（請用 PNG 或 JPEG 截圖）');
  }
  try {
    var edge = maxEdge;
    while (true) {
      final scale = desc.width >= desc.height ? edge / desc.width : edge / desc.height;
      final w = scale < 1 ? (desc.width * scale).round() : desc.width;
      final h = scale < 1 ? (desc.height * scale).round() : desc.height;
      final codec = await desc.instantiateCodec(targetWidth: w, targetHeight: h);
      final frame = await codec.getNextFrame();
      codec.dispose();
      try {
        final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw const FormatException('圖片轉檔失敗');
        final png = data.buffer.asUint8List();
        // 太大（相片雜訊多時 PNG 很大）就再縮一次
        if (png.length > maxBytes && edge > 900) {
          edge = (edge * 0.75).round();
          continue;
        }
        return PreparedImage(png, w, h);
      } finally {
        frame.image.dispose();
      }
    }
  } finally {
    desc.dispose();
  }
}
