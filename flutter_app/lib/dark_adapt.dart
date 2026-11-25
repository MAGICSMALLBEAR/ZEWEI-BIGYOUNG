// 深色模式換色：功能頁的顏色原本為淺色底設計，深色模式時保留色相、把亮度反轉，
// 淺底卡片變深底、深色字變淺色字；淺色模式原樣回傳，所以淺色畫面完全不變。
// 盤面、飛星箭頭、分享圖、畫筆另有自己的配色，不走這裡。
import 'package:flutter/painting.dart';

/// 目前是否深色模式（MaterialApp builder 依實際主題設定）
bool dkDark = false;

/// 依目前深淺色回傳可讀的顏色：淺色模式原樣，深色模式亮度反轉
Color dk(Color c) => dkDark ? dkFlip(c) : c;

/// 亮度反轉（保留色相與透明度）：白 → 深灰、深紅字 → 淺紅字；深底的飽和度略降，避免螢光感
Color dkFlip(Color c) {
  if (c.a == 0) return c;
  final h = HSLColor.fromColor(c);
  final l = 1 - 0.85 * h.lightness;
  final s = l < 0.3 ? h.saturation * 0.55 : h.saturation;
  return h.withLightness(l.clamp(0.0, 1.0)).withSaturation(s.clamp(0.0, 1.0)).toColor();
}
