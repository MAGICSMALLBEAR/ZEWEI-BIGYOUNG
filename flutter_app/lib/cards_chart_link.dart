/// 大耕紫微牌卡 ↔ 命盤連動：將抽到的 70 張牌卡（主星／雙星／空宮／輔星四化／雜曜／長生十二神）
/// 映射到目前排出的命盤宮位、星曜廟陷與本命／大限／流年／流月四化。
library;

import 'cards_data.dart';
import 'shensha.dart' as ss;
import 'ziwei.dart' as zw;

class CardPalaceMatch {
  const CardPalaceMatch({
    required this.palaceIndex,
    required this.title,
    required this.tags,
  });

  final int palaceIndex;
  final String title;
  final List<String> tags;
}

class CardChartLink {
  const CardChartLink({
    required this.matches,
    required this.summary,
  });

  final List<CardPalaceMatch> matches;
  final String summary;

  Set<int> get indices => {for (final m in matches) m.palaceIndex};
}

List<String> _sihuaTagsForStar(
  String star,
  zw.Chart chart,
  zw.Palace palace, {
  zw.Overlay? overlay,
  zw.Period? monthPeriod,
}) {
  final tags = <String>[];
  final br = palace.brightness[star];
  if (br != null && br.isNotEmpty) tags.add('亮度：$br');
  final natalMark = palace.sihuaMarks[star];
  if (natalMark != null) tags.add('生年化$natalMark');
  if (overlay != null) {
    for (final e in overlay.decade.sihuaMap.entries) {
      if (e.value == star) tags.add('大限化${e.key}');
    }
    for (final e in overlay.annual.sihuaMap.entries) {
      if (e.value == star) tags.add('流年化${e.key}');
    }
  }
  if (monthPeriod != null) {
    for (final e in monthPeriod.sihuaMap.entries) {
      if (e.value == star) tags.add('流月化${e.key}');
    }
  }
  return tags;
}

CardPalaceMatch _starMatch(
  String star,
  zw.Chart chart, {
  zw.Overlay? overlay,
  zw.Period? monthPeriod,
}) {
  final p = chart.palaces.firstWhere((q) => q.stars.contains(star),
      orElse: () => chart.palaces[chart.mingIndex]);
  final tags = _sihuaTagsForStar(star, chart, p,
      overlay: overlay, monthPeriod: monthPeriod);
  return CardPalaceMatch(
    palaceIndex: p.index,
    title: '$star落${zw.pn(p.name)}（${p.zhi}宮）',
    tags: tags,
  );
}

CardChartLink linkCardToChart(
  ZiweiCard card,
  zw.Chart chart, {
  zw.Overlay? overlay,
  zw.Period? monthPeriod,
}) {
  final id = card.id;

  // 1. 四化牌（aux.化祿／化權／化科／化忌）
  if (id.startsWith('aux.化') && id.length == 6) {
    final mark = id.substring(5);
    final matches = <CardPalaceMatch>[];
    final natalStar = chart.sihuaMap[mark];
    if (natalStar != null) {
      final p = chart.palaces.firstWhere((q) => q.stars.contains(natalStar));
      matches.add(CardPalaceMatch(
        palaceIndex: p.index,
        title: '生年化$mark：$natalStar 落 ${zw.pn(p.name)}（${p.zhi}宮）',
        tags: _sihuaTagsForStar(natalStar, chart, p,
            overlay: overlay, monthPeriod: monthPeriod),
      ));
    }
    if (overlay != null) {
      final decStar = overlay.decade.sihuaMap[mark];
      if (decStar != null) {
        final p = chart.palaces.firstWhere((q) => q.stars.contains(decStar));
        matches.add(CardPalaceMatch(
          palaceIndex: p.index,
          title: '大限化$mark：$decStar 落 ${zw.pn(p.name)}（${p.zhi}宮）',
          tags: ['大限引動'],
        ));
      }
      final annStar = overlay.annual.sihuaMap[mark];
      if (annStar != null) {
        final p = chart.palaces.firstWhere((q) => q.stars.contains(annStar));
        matches.add(CardPalaceMatch(
          palaceIndex: p.index,
          title: '${overlay.year} 流年化$mark：$annStar 落 ${zw.pn(p.name)}（${p.zhi}宮）',
          tags: ['流年引動'],
        ));
      }
    }
    if (monthPeriod != null) {
      final monStar = monthPeriod.sihuaMap[mark];
      if (monStar != null) {
        final p = chart.palaces.firstWhere((q) => q.stars.contains(monStar));
        matches.add(CardPalaceMatch(
          palaceIndex: p.index,
          title: '流月化$mark：$monStar 落 ${zw.pn(p.name)}（${p.zhi}宮）',
          tags: ['流月引動'],
        ));
      }
    }
    return CardChartLink(
      matches: matches,
      summary: matches.isEmpty ? '本盤查無對應化$mark' : matches.map((m) => m.title).join('；'),
    );
  }

  // 2. 空宮牌
  if (id == 'main.空宮') {
    final empties = [
      for (final p in chart.palaces)
        if (!p.stars.any(zw.mainStars.contains)) p,
    ];
    final matches = [
      for (final p in empties)
        CardPalaceMatch(
          palaceIndex: p.index,
          title: '${zw.pn(p.name)}（${p.zhi}宮）空宮',
          tags: [
            '借對宮：${zw.pn(chart.palaces[zw.opposite(p.index)].name)}（${chart.palaces[zw.opposite(p.index)].stars.where(zw.mainStars.contains).join('、')}）'
          ],
        ),
    ];
    return CardChartLink(
      matches: matches,
      summary: matches.isEmpty
          ? '本命盤十二宮皆有正曜（無空宮）'
          : '空宮落於 ${matches.map((m) => zw.pn(chart.palaces[m.palaceIndex].name)).join('、')}',
    );
  }

  // 3. 主星雙星組合（如 main.紫微天府）
  if (id.startsWith('main.')) {
    final body = id.substring(5);
    if (body.length == 4) {
      final s1 = body.substring(0, 2);
      final s2 = body.substring(2, 4);
      final same = chart.palaces
          .where((p) => p.stars.contains(s1) && p.stars.contains(s2))
          .toList();
      if (same.isNotEmpty) {
        final p = same.first;
        final tags = [
          ..._sihuaTagsForStar(s1, chart, p, overlay: overlay, monthPeriod: monthPeriod).map((t) => '$s1·$t'),
          ..._sihuaTagsForStar(s2, chart, p, overlay: overlay, monthPeriod: monthPeriod).map((t) => '$s2·$t'),
        ];
        final m = CardPalaceMatch(
          palaceIndex: p.index,
          title: '$s1・$s2同坐 ${zw.pn(p.name)}（${p.zhi}宮）',
          tags: tags,
        );
        return CardChartLink(matches: [m], summary: m.title);
      }
      final m1 = _starMatch(s1, chart, overlay: overlay, monthPeriod: monthPeriod);
      final m2 = _starMatch(s2, chart, overlay: overlay, monthPeriod: monthPeriod);
      return CardChartLink(
        matches: [m1, m2],
        summary: '本盤兩星分宮：${m1.title}；${m2.title}',
      );
    }
    final m = _starMatch(body, chart, overlay: overlay, monthPeriod: monthPeriod);
    return CardChartLink(matches: [m], summary: m.title);
  }

  // 4. 輔星複合牌或雜曜
  if (id == 'aux.空劫') {
    final m1 = _starMatch('地空', chart, overlay: overlay, monthPeriod: monthPeriod);
    final m2 = _starMatch('地劫', chart, overlay: overlay, monthPeriod: monthPeriod);
    return CardChartLink(matches: [m1, m2], summary: '${m1.title}；${m2.title}');
  }
  if (id == 'aux.紅鸞天喜') {
    final m1 = _starMatch('紅鸞', chart, overlay: overlay, monthPeriod: monthPeriod);
    final m2 = _starMatch('天喜', chart, overlay: overlay, monthPeriod: monthPeriod);
    return CardChartLink(matches: [m1, m2], summary: '${m1.title}；${m2.title}');
  }
  if (id == 'aux.陰煞') {
    final idx = ss.shenshaOf(chart)['陰煞'];
    if (idx != null) {
      final p = chart.palaces[idx];
      final m = CardPalaceMatch(
        palaceIndex: idx,
        title: '陰煞落 ${zw.pn(p.name)}（${p.zhi}宮）',
        tags: const ['生月系雜曜'],
      );
      return CardChartLink(matches: [m], summary: m.title);
    }
  }
  if (id.startsWith('aux.')) {
    final star = id.substring(4);
    final m = _starMatch(star, chart, overlay: overlay, monthPeriod: monthPeriod);
    return CardChartLink(matches: [m], summary: m.title);
  }

  // 5. 長生十二神（life.長生 .. life.養）
  if (id.startsWith('life.')) {
    final stage = id.substring(5);
    final ring = ss.twelveGodsOf(chart)['changsheng'] ?? const <String>[];
    final idx = ring.indexOf(stage);
    if (idx >= 0) {
      final p = chart.palaces[idx];
      final m = CardPalaceMatch(
        palaceIndex: idx,
        title: '長生十二神【$stage】落 ${zw.pn(p.name)}（${p.zhi}宮）',
        tags: [chart.bureau, if (p.decade != null) '大限 ${p.decade![0]}-${p.decade![1]}歲'],
      );
      return CardChartLink(matches: [m], summary: m.title);
    }
  }

  return const CardChartLink(matches: [], summary: '未對應到命盤宮位');
}
