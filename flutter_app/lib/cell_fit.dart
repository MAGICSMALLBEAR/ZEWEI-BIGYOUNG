/// 宮格放不下時的取捨規則（純計算，不碰畫面；量字寬由盤面負責）。
///
/// App 的宮格是固定大小，內容多時原本會：輔星超過格高 28% 直接截掉、神煞以「…」截斷、
/// 其餘整列縮小到看不清。改為依重要性決定放什麼，放不下的計入「+N」，點開可看全部。
///
/// 保留順序（高 → 低）：宮名列與運限宮名、主星（至少保留 80% 字級）、
/// 輔星（帶四化 → 六吉六煞與祿存天馬 → 其他雜曜）、流運星、神煞雜曜、十二神、流年歲數、小限歲數。
library;

import 'dart:math' as math;

import 'board_style.dart' show compactAuxStars;

/// 輔星的重要性：0 帶四化、1 六吉六煞與祿存天馬、2 其他雜曜（數字小者先保留）
int auxRank(String star, {required bool hasHua}) =>
    hasHua ? 0 : (compactAuxStars.contains(star) ? 1 : 2);

/// 依寬度模擬 Wrap 換行：一個項目不拆行；單一項目比整行寬時自己佔一行
int wrapLineCount(List<double> widths, double maxWidth, double spacing) {
  if (widths.isEmpty) return 0;
  var lines = 1;
  var used = 0.0;
  for (final w in widths) {
    final need = used == 0 ? w : used + spacing + w;
    if (used > 0 && need > maxWidth) {
      lines++;
      used = w;
    } else {
      used = need;
    }
  }
  return lines;
}

/// 在 maxLines 行內最多能放哪些項目：由 rank 大（不重要）、同 rank 由後往前刪，
/// 回傳保留項目的原始索引（維持原本排列順序）
List<int> fitWrap(List<double> widths, List<int> ranks, double maxWidth,
    double spacing, int maxLines) {
  final keep = [for (var i = 0; i < widths.length; i++) i];
  if (maxLines <= 0) return const [];
  // 刪除順序：rank 大者先，同 rank 由後往前
  final dropOrder = [...keep]
    ..sort((a, b) => ranks[a] != ranks[b] ? ranks[b] - ranks[a] : b - a);
  var d = 0;
  while (keep.isNotEmpty &&
      wrapLineCount([for (final i in keep) widths[i]], maxWidth, spacing) >
          maxLines) {
    keep.remove(dropOrder[d++]);
  }
  return keep;
}

/// 可整列省略的列（流運星、十二神、歲數）
class CellRow {
  const CellRow(this.key, this.height, this.items);
  final String key;
  final double height;

  /// 這列含幾個項目（隱藏時計入 +N）
  final int items;
}

class CellPlan {
  const CellPlan({
    required this.auxKeep,
    required this.shenshaKeep,
    required this.shenshaLines,
    required this.rows,
    required this.hidden,
  });

  /// 保留的輔星索引（原順序）
  final List<int> auxKeep;

  /// 保留的神煞索引與實際用到的行數
  final List<int> shenshaKeep;
  final int shenshaLines;

  /// 保留的整列 key
  final Set<String> rows;

  /// 放不下的項目數（顯示成 +N）
  final int hidden;

  bool get overflow => hidden > 0;
}

/// 決定一格要放什麼。
///
/// [avail] 宮格內可用高度；[fixed] 宮名列＋底部運限宮名／干支列的高度（一定顯示）；
/// [mainMin] 主星最少需要的高度；[width] 宮格內寬。
/// 輔星與神煞以 Wrap 排，各自給每個項目的寬度與行高；[shenshaMaxLines] 神煞最多幾行。
/// [rows] 依優先序排列的可省略列。
CellPlan planCell({
  required double avail,
  required double fixed,
  required double mainMin,
  required double width,
  required List<double> auxWidths,
  required List<int> auxRanks,
  required double auxLineHeight,
  double auxSpacing = 2.5,
  double auxRunSpacing = 1,
  List<double> shenshaWidths = const [],
  double shenshaLineHeight = 0,
  int shenshaMaxLines = 1,
  double shenshaSpacing = 3,
  List<CellRow> rows = const [],
}) {
  var rem = avail - fixed - mainMin;
  var hidden = 0;

  // 輔星：全放得下就全放；否則依重要性刪到放得下（至少給一行，主星再縮一點）
  var auxKeep = [for (var i = 0; i < auxWidths.length; i++) i];
  if (auxWidths.isNotEmpty) {
    final lineH = auxLineHeight + auxRunSpacing;
    final need = wrapLineCount(auxWidths, width, auxSpacing);
    final fitLines = math.max(1, ((rem + auxRunSpacing) / lineH).floor());
    if (need > fitLines) {
      auxKeep = fitWrap(auxWidths, auxRanks, width, auxSpacing, fitLines);
      hidden += auxWidths.length - auxKeep.length;
    }
    final used = wrapLineCount(
        [for (final i in auxKeep) auxWidths[i]], width, auxSpacing);
    rem -= used * lineH - auxRunSpacing;
  }

  // 神煞雜曜：最多 shenshaMaxLines 行，依原順序由後往前刪
  var ssKeep = [for (var i = 0; i < shenshaWidths.length; i++) i];
  var ssLines = 0;
  if (shenshaWidths.isNotEmpty) {
    final fitLines =
        math.min(shenshaMaxLines, (rem / shenshaLineHeight).floor());
    ssKeep = fitWrap(shenshaWidths, List.filled(shenshaWidths.length, 0), width,
        shenshaSpacing, fitLines);
    hidden += shenshaWidths.length - ssKeep.length;
    ssLines = wrapLineCount(
        [for (final i in ssKeep) shenshaWidths[i]], width, shenshaSpacing);
    rem -= ssLines * shenshaLineHeight;
  }

  // 其他列依優先序，放得下才放
  final kept = <String>{};
  for (final r in rows) {
    if (r.height <= rem + 0.01) {
      kept.add(r.key);
      rem -= r.height;
    } else {
      hidden += r.items;
    }
  }

  return CellPlan(
    auxKeep: auxKeep,
    shenshaKeep: ssKeep,
    shenshaLines: ssLines,
    rows: kept,
    hidden: hidden,
  );
}
