/// 自化箭頭的位置計算與相關設定（純 Dart，不依賴 Flutter）。
///
/// 盤面以 flying_painter.dart 的 [SelfHuaArrowPainter] 畫出；PWA mobile/flying.js selfHuaArrows 逐項對應，
/// 以 tool/export_self_hua_arrows.dart 產生的 app/fixtures/self_hua_arrows.json 對跑。
library;

import 'dart:math' as math;

import 'palace_tools.dart';

const List<String> _huaOrder = ['祿', '權', '科', '忌'];

/// 盤面隱藏的四化（星曜四化小標籤、自化箭頭與徽章、飛星連線）；預設全顯示。同 PWA prefs.js hiddenHuaOf
Set<String> hiddenHuaOf(Map<String, dynamic> settings) {
  final raw = settings['hiddenHua'];
  return {
    if (raw is List)
      for (final v in raw)
        if (_huaOrder.contains(v)) v as String,
  };
}

/// 向心自化畫成由對宮穿過中宮的長線（預設：宮格內緣短箭頭）。同 PWA prefs.js selfHuaLongOf
bool selfHuaLongOf(Map<String, dynamic> settings) => settings['selfHuaLong'] == true;

/// 一支自化箭頭：從 (x1, y1) 指向 (x2, y2)
class SelfHuaPoints {
  const SelfHuaPoints(this.palace, this.hua, this.star, this.centripetal, this.x1, this.y1, this.x2, this.y2,
      {this.long = false});
  final int palace;
  final String hua, star;
  final bool centripetal;
  final double x1, y1, x2, y2;

  /// 向心長線：由對宮內緣穿過中宮指進本宮
  final bool long;
}

/// 自化箭頭位置：方向一律「由盤心往外」——
/// 離心（本宮干化本宮星）畫在宮格外緣、往盤外指；向心（對宮干化入）畫在宮格內緣、由盤心指進宮內。
/// 角落宮走斜向；同一邊有多支時沿邊錯開 9。
/// [longCentripetal]：向心改畫長線——由對宮（化出的宮干所在）內緣穿過中宮，指進本宮內緣；
/// 同一組對宮的長線（兩邊互相向心時合併計算）沿宮格邊錯開 9（平行線）。
/// [hiddenHua]：不畫的四化（祿權科忌篩選）。
List<SelfHuaPoints> selfHuaPoints(List<SelfHua> list, Map<int, List<int>> grid, double cw, double ch,
    {bool longCentripetal = false, Set<String> hiddenHua = const {}}) {
  final all = list.where((h) => !hiddenHua.contains(h.hua)).toList();
  final out = <SelfHuaPoints>[];
  (double, double) dir(int i) {
    final pos = grid[i]!;
    return (pos[0] == 0 ? -1.0 : (pos[0] == 3 ? 1.0 : 0.0), pos[1] == 0 ? -1.0 : (pos[1] == 3 ? 1.0 : 0.0));
  }

  for (var i = 0; i < 12; i++) {
    final pos = grid[i]!;
    final (dx, dy) = dir(i);
    final len = math.sqrt(dx * dx + dy * dy);
    final ux = dx / len, uy = dy / len;
    final px = -uy, py = ux;
    final cx = (pos[0] + 0.5) * cw, cy = (pos[1] + 0.5) * ch;
    final hx = dx * cw / 2, hy = dy * ch / 2;
    for (final centripetal in longCentripetal ? const [false] : const [false, true]) {
      final items = all.where((h) => h.palace == i && h.centripetal == centripetal).toList();
      final ex = centripetal ? cx - hx : cx + hx, ey = centripetal ? cy - hy : cy + hy;
      for (var k = 0; k < items.length; k++) {
        final sh = (k - (items.length - 1) / 2) * 9;
        final bx = ex + px * sh, by = ey + py * sh;
        final a = centripetal ? -10.0 : -2.0, b = centripetal ? 2.0 : 10.0;
        out.add(SelfHuaPoints(i, items[k].hua, items[k].star, centripetal, bx + ux * a, by + uy * a, bx + ux * b, by + uy * b));
      }
    }
  }
  if (longCentripetal) {
    // 宮格面向盤心的內緣點；角宮的內角再沿對角線往宮內移 [inset]，錯開的線頭才不會跑出宮格
    (double, double) inner(int i, double inset) {
      final pos = grid[i]!;
      final (dx, dy) = dir(i);
      final k = dx != 0 && dy != 0 ? inset / math.sqrt2 : 0.0;
      return ((pos[0] + 0.5) * cw - dx * cw / 2 + dx * k, (pos[1] + 0.5) * ch - dy * ch / 2 + dy * k);
    }

    for (var a = 0; a < 6; a++) {
      final b = a + 6;
      final items = [
        for (final p in [a, b]) ...all.where((h) => h.centripetal && h.palace == p),
      ];
      if (items.isEmpty) continue;
      final inset = 4 + (items.length - 1) / 2 * 9;
      final (ax, ay) = inner(a, inset);
      final (bx, by) = inner(b, inset);
      // 錯開方向沿宮格邊（與短箭頭相同，取 a 宮往外方向的垂直向），兩端都留在宮緣上
      final (dax, day) = dir(a);
      final dal = math.sqrt(dax * dax + day * day);
      final px = -day / dal, py = dax / dal;
      for (var k = 0; k < items.length; k++) {
        final h = items[k];
        final sh = (k - (items.length - 1) / 2) * 9;
        final toA = h.palace == a;
        final sx = (toA ? bx : ax) + px * sh, sy = (toA ? by : ay) + py * sh;
        final ex = (toA ? ax : bx) + px * sh, ey = (toA ? ay : by) + py * sh;
        final vl = math.sqrt((ex - sx) * (ex - sx) + (ey - sy) * (ey - sy));
        final vx = (ex - sx) / vl, vy = (ey - sy) / vl;
        out.add(SelfHuaPoints(h.palace, h.hua, h.star, true, sx + vx * 3, sy + vy * 3, ex + vx * 2, ey + vy * 2,
            long: true));
      }
    }
  }
  return out;
}
