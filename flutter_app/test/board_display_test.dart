// 盤面顯示：每宮流年／小限虛歲、外圍方位、精簡度預設（與 PWA ziwei.js、app.js 同規則；預期值由 node 產生）
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/board_style.dart';
import 'package:ziwei/flying_painter.dart';
import 'package:ziwei/palace_tools.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  test('每宮流年虛歲：虛歲 a 落在生年支＋(a−1) 的宮', () {
    final c = zw.chartFromSolar(1958, 3, 12, 8, 20, '男'); // 戊戌年
    final a = zw.annualAgesByPalace(c);
    expect(a[5], [8, 20, 32, 44, 56, 68], reason: '巳宮');
    expect(a[10], [1, 13, 25, 37, 49, 61], reason: '戌宮＝生年支');
    expect(a.expand((e) => e).length, zw.palaceAgeLimit);
  });

  test('每宮小限虛歲：依年支三合起宮，男順女逆', () {
    final m = zw.chartFromSolar(1958, 3, 12, 8, 20, '男'); // 寅午戌年辰宮起，男順
    expect(zw.xiaoxianAgesByPalace(m)[4], [1, 13, 25, 37, 49, 61]);
    expect(zw.xiaoxianAgesByPalace(m)[5], [2, 14, 26, 38, 50, 62]);
    expect(zw.xiaoxianAgesByPalace(m)[11], [8, 20, 32, 44, 56, 68]);
    final f = zw.chartFromSolar(1985, 11, 3, 22, 10, '女'); // 巳酉丑年未宮起，女逆
    final x = zw.xiaoxianAgesByPalace(f);
    expect(x[7], [1, 13, 25, 37, 49, 61]);
    expect(x[6], [2, 14, 26, 38, 50, 62]);
    expect(x[8], [12, 24, 36, 48, 60, 72]);
    for (var age = 1; age <= zw.palaceAgeLimit; age++) {
      expect(x[zw.xiaoxian(f, age).mingIndex], contains(age));
    }
  });

  test('方位：上南下北、左東右西，角落宮依主方向', () {
    expect(palaceDirections[6], '正南方');
    expect(palaceDirections[0], '正北方');
    expect([for (var z = 0; z < 12; z++) directionSide(z)], [
      'bottom', 'bottom', 'left', 'left', 'left', 'top', //
      'top', 'top', 'right', 'right', 'right', 'bottom',
    ]);
  });

  test('精簡度：只有完整盤開啟每宮歲數與方位', () {
    for (final k in boardDensities.keys) {
      final p = densityPreset(k);
      expect(p['showPalaceAges'], k == 'full', reason: k);
      expect(p['showDirections'], k == 'full', reason: k);
    }
  });

  test('盤面字級：不認得的部分或倍率退回標準', () {
    expect(boardFontOf({}), {for (final k in boardFontParts.keys) k: 1.0});
    final f = boardFontOf({
      'boardFont': {'main': 1.3, 'aux': 2, 'gods': 'x', 'bogus': 1.3}
    });
    expect(f['main'], 1.3);
    expect(f['aux'], 1.0);
    expect(f['gods'], 1.0);
    expect(f.keys, boardFontParts.keys);
  });

  test('雜曜分組：名稱組各處隱藏，其他乙級雜曜只管宮格輔星', () {
    final h = hiddenStarGroupsOf({
      'hiddenStarGroups': ['jiangqian', 'misc', 'bogus']
    });
    expect(h, {'jiangqian', 'misc'});
    expect(starHidden('咸池', h, auxStar: true), isTrue);
    expect(starHidden('華蓋', h), isTrue);
    expect(starHidden('紅鸞', h, auxStar: true), isTrue);
    expect(starHidden('紅鸞', h), isFalse, reason: '神煞雜曜列不歸「其他乙級雜曜」管');
    expect(starHidden('文昌', h, auxStar: true), isFalse, reason: '六吉六煞保留');
    expect(starHidden('天德', h), isFalse);
    expect(starHidden('天德', {'tiande'}), isTrue);
  });

  test('盤面模式：三合＝完整盤、自化＝箭頭、教學＝精簡加大字', () {
    final s = boardModePreset('sanhe');
    expect(s['boardDensity'], 'full');
    expect(s['showPalaceAges'], isTrue);
    expect(s['selfHuaDisplay'], 'badge');
    final z = boardModePreset('zihua');
    expect(z['selfHuaDisplay'], 'arrow');
    expect(z['showTwelveGods'], isFalse);
    expect(z['hiddenStarGroups'], ['misc']);
    final t = boardModePreset('teach');
    expect(t['boardDensity'], 'compact');
    expect(boardFontOf(t)['main'], 1.3);
    expect(boardModeOf(t), 'teach');
    expect(boardModeOf({'boardMode': 'x'}), isNull);
    expect(selfHuaDisplayOf({}), 'badge');
    expect(boardLayoutOf({}), 'classic');
    expect(boardLayoutOf({'boardLayout': 'traditional'}), 'traditional');
    expect(boardLayoutOf({'boardLayout': 'unknown'}), 'classic');
  });

  test('自化箭頭：離心在外緣往外、向心在內緣往內，角落斜向', () {
    const grid = {
      5: [0, 0], 6: [1, 0], 7: [2, 0], 8: [3, 0],
      4: [0, 1], 9: [3, 1],
      3: [0, 2], 10: [3, 2],
      2: [0, 3], 1: [1, 3], 0: [2, 3], 11: [3, 3],
    };
    final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final arrows = selfHuaArrows(c, grid, 100, 125);
    expect(arrows.length, selfHuaOf(c).length);
    for (final a in arrows) {
      final pos = grid[a.palace]!;
      final rect = Rect.fromLTWH(pos[0] * 100.0, pos[1] * 125.0, 100, 125);
      const boardCenter = Offset(200, 250);
      // 一律由盤心往外指
      expect((a.to - boardCenter).distance, greaterThan((a.from - boardCenter).distance), reason: '${a.palace} ${a.star}');
      // 離心箭頭的頭在宮格外；向心箭頭的頭在宮格內
      expect(rect.contains(a.to), a.centripetal, reason: '${a.palace} ${a.star} ${a.centripetal}');
    }
  });

  test('向心長線：由對宮內緣穿過中宮指進本宮；祿權科忌篩選與設定正規化', () {
    const grid = {
      5: [0, 0], 6: [1, 0], 7: [2, 0], 8: [3, 0],
      4: [0, 1], 9: [3, 1],
      3: [0, 2], 10: [3, 2],
      2: [0, 3], 1: [1, 3], 0: [2, 3], 11: [3, 3],
    };
    const boardCenter = Offset(200, 250);
    var longSeen = 0;
    for (var y = 1960; y < 2000; y += 3) {
      final c = zw.chartFromSolar(y, (y % 12) + 1, 10, (y * 7) % 24, 30, y.isEven ? '男' : '女');
      final all = selfHuaOf(c);
      final arrows = selfHuaArrows(c, grid, 100, 125, longCentripetal: true);
      expect(arrows.length, all.length);
      for (final a in arrows.where((a) => a.centripetal)) {
        expect(a.long, isTrue);
        longSeen++;
        final pos = grid[a.palace]!, opp = grid[(a.palace + 6) % 12]!;
        final rect = Rect.fromLTWH(pos[0] * 100.0, pos[1] * 125.0, 100, 125);
        final oppRect = Rect.fromLTWH(opp[0] * 100.0, opp[1] * 125.0, 100, 125);
        expect(rect.contains(a.to), isTrue, reason: '箭頭進本宮 ${a.palace} ${a.star}');
        expect(oppRect.inflate(4).contains(a.from), isTrue, reason: '從對宮出發 ${a.palace} ${a.star}');
        // 線段經過盤心附近（錯開最多數支 × 9）
        final d = a.to - a.from;
        final t = ((boardCenter - a.from).dx * d.dx + (boardCenter - a.from).dy * d.dy) / (d.distance * d.distance);
        final nearest = a.from + d * t;
        expect((nearest - boardCenter).distance, lessThan(30), reason: '穿過中宮 ${a.palace}');
      }
      for (final a in arrows.where((a) => !a.centripetal)) {
        expect(a.long, isFalse);
      }
      final noJi = selfHuaArrows(c, grid, 100, 125, longCentripetal: true, hiddenHua: {'忌', '祿'});
      expect(noJi.map((a) => a.hua).toSet().intersection({'忌', '祿'}), isEmpty);
      expect(noJi.length, all.where((h) => h.hua != '忌' && h.hua != '祿').length);
    }
    expect(longSeen, greaterThan(5));
    expect(hiddenHuaOf({}), isEmpty);
    expect(hiddenHuaOf({'hiddenHua': ['科', 'x', '祿']}), {'科', '祿'});
    expect(selfHuaLongOf({'selfHuaLong': true}), isTrue);
    expect(selfHuaLongOf({'selfHuaLong': 'true'}), isFalse);
  });
}
