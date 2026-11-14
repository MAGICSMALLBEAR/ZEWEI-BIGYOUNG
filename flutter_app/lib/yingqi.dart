/// 應期查詢：掃描未來 10 年（120 個流月），找出特定目標（結婚／買房／升職／投資等）
/// 對應宮位被本命／大限／流年／流月祿忌疊宮引動最強的年月，並附上判斷式依據。
library;

import 'yindong.dart' as yd;
import 'ziwei.dart' as zw;

class YingqiTarget {
  const YingqiTarget({
    required this.id,
    required this.label,
    required this.primaryPalace,
    required this.relatedPalaces,
    required this.direction,
    required this.description,
  });

  final String id;
  final String label;
  final String primaryPalace;
  final List<String> relatedPalaces;
  final String direction; // '吉' or '凶'
  final String description;
}

const List<YingqiTarget> defaultYingqiTargets = [
  YingqiTarget(
    id: 'marriage',
    label: '結婚／脫單感情',
    primaryPalace: '夫妻',
    relatedPalaces: ['福德', '命宮', '紅鸞'],
    direction: '吉',
    description: '聚焦夫妻宮與福德宮，尋找流年判斷式成立且流月祿權科、紅鸞天喜引動之年月',
  ),
  YingqiTarget(
    id: 'buy_house',
    label: '買房／置產搬遷',
    primaryPalace: '田宅',
    relatedPalaces: ['財帛', '遷移'],
    direction: '吉',
    description: '聚焦田宅宮與財帛宮，尋找庫位進祿與流月化祿引動置產之時機',
  ),
  YingqiTarget(
    id: 'promotion',
    label: '升職／跳槽求職',
    primaryPalace: '官祿',
    relatedPalaces: ['命宮', '遷移'],
    direction: '吉',
    description: '聚焦官祿宮與遷移／命宮，篩選權祿聚會與三代判斷式共振之強力年月',
  ),
  YingqiTarget(
    id: 'wealth',
    label: '正偏財／投資進財',
    primaryPalace: '財帛',
    relatedPalaces: ['田宅', '官祿'],
    direction: '吉',
    description: '聚焦財帛宮與田宅宮，標記疊祿、雙祿與流月進財引動之時期',
  ),
  YingqiTarget(
    id: 'exam',
    label: '考試／考證進修',
    primaryPalace: '官祿',
    relatedPalaces: ['父母', '命宮'],
    direction: '吉',
    description: '聚焦官祿與父母（文書）宮，尋找化科、化祿與昌曲會照之考運高峰',
  ),
  YingqiTarget(
    id: 'relocate',
    label: '遠行／外派遷移',
    primaryPalace: '遷移',
    relatedPalaces: ['命宮', '官祿'],
    direction: '吉',
    description: '聚焦遷移宮，查找流月引動驛動與出外見貴人之強月分',
  ),
  YingqiTarget(
    id: 'health_warn',
    label: '健康／破耗避險（忌引）',
    primaryPalace: '疾厄',
    relatedPalaces: ['命宮', '財帛'],
    direction: '凶',
    description: '反查忌星／雙忌引動疾厄或財帛最強之年月，提前作為保守避險與健檢提醒',
  ),
];

class YingqiHit {
  const YingqiHit({
    required this.year,
    required this.age,
    required this.month,
    required this.monthLabel,
    required this.score,
    required this.annualRuleScore,
    required this.direction,
    required this.targetPalace,
    required this.evidence,
    required this.caution,
  });

  final int year;
  final int age;
  final int month;
  final String monthLabel;
  final int score;
  final int annualRuleScore;
  final String direction;
  final String targetPalace;
  final List<String> evidence;
  final String? caution;
}

class YingqiReport {
  const YingqiReport({
    required this.targetLabel,
    required this.primaryPalace,
    required this.direction,
    required this.startYear,
    required this.yearsCount,
    required this.topMonths,
    required this.yearlyBest,
  });

  final String targetLabel;
  final String primaryPalace;
  final String direction;
  final int startYear;
  final int yearsCount;
  final List<YingqiHit> topMonths;
  final List<YingqiHit> yearlyBest; // 每年最強 1 個代表月
}

int _indexOfPalace(zw.Chart chart, String name) {
  for (var i = 0; i < 12; i++) {
    if (chart.palaces[i].name == name) return i;
  }
  return 0;
}

int _indexOfStar(zw.Chart chart, String star) {
  for (var i = 0; i < 12; i++) {
    if (chart.palaces[i].stars.contains(star)) return i;
  }
  return -1;
}

YingqiReport scanYingqi(
  zw.Chart chart, {
  required int startYear,
  int yearsCount = 10,
  YingqiTarget? target,
  String? customPalace,
  String? customDirection,
  int limit = 24,
}) {
  final primary = customPalace ?? target?.primaryPalace ?? '夫妻';
  final related = customPalace != null
      ? const <String>[]
      : (target?.relatedPalaces ?? const <String>[]);
  final dir = customDirection ?? target?.direction ?? '吉';
  final label = customPalace != null
      ? '${zw.pn(primary)}（$dir引動）'
      : (target?.label ?? zw.pn(primary));

  final targetIdx = _indexOfPalace(chart, primary);
  final oppIdx = zw.opposite(targetIdx);
  final szzSet = zw.sanfangSizheng(targetIdx).toSet();
  final relSet = {
    for (final rp in related)
      if (zw.palaceNames.contains(rp)) _indexOfPalace(chart, rp),
  };

  final allHits = <YingqiHit>[];
  final yearlyBest = <YingqiHit>[];

  for (var dy = 0; dy < yearsCount; dy++) {
    final y = startYear + dy;
    if (y < chart.birthY || y > 2100) continue;
    final ov = zw.overlay(chart, y);
    final tc = yd.topicCheck(chart, y, primary, dir);
    final annOverview = yd.yearOverview(chart, y);

    final annEv = <String>[];
    final okRules = tc.rules.where((r) => r.ok).toList();
    if (okRules.isNotEmpty) {
      annEv.add(
          '$y 流年三代判斷式 ${tc.score}/4（${okRules.map((r) => r.rule).join('、')}）');
    }
    for (final st in annOverview.stacks) {
      if (st.index == targetIdx || st.index == oppIdx) {
        if ((dir == '吉' && st.kind.contains('祿')) ||
            (dir == '凶' && st.kind.contains('忌'))) {
          annEv.add(
              '本年 ${st.kind} 落${st.index == targetIdx ? zw.pn(primary) : '對宮'}（${st.items.join('、')}）');
        }
      }
    }

    // 本命／大限／流年化祿＆化忌落點
    final layerLu = <(String, int, String)>[];
    final layerJi = <(String, int, String)>[];
    for (final entry in chart.sihuaMap.entries) {
      final idx = _indexOfStar(chart, entry.value);
      if (idx >= 0) {
        if (entry.key == '祿') layerLu.add(('生年', idx, entry.value));
        if (entry.key == '忌') layerJi.add(('生年', idx, entry.value));
      }
    }
    for (final (lbl, per) in [('大限', ov.decade), ('流年', ov.annual)]) {
      final ls = per.sihuaMap['祿'];
      final js = per.sihuaMap['忌'];
      if (ls != null) {
        final idx = _indexOfStar(chart, ls);
        if (idx >= 0) layerLu.add((lbl, idx, ls));
      }
      if (js != null) {
        final idx = _indexOfStar(chart, js);
        if (idx >= 0) layerJi.add((lbl, idx, js));
      }
    }

    YingqiHit? bestOfYear;
    for (var m = 1; m <= 12; m++) {
      final mp = zw.monthPeriod(chart, y, m);
      var score = tc.score * 2;
      final ev = <String>[...annEv];
      String? caution;

      // 1. 流月命宮
      if (mp.mingIndex == targetIdx) {
        score += 3;
        ev.add('流月命宮踏入${zw.pn(primary)}');
      } else if (mp.mingIndex == oppIdx) {
        score += 2;
        ev.add('流月命宮對拱${zw.pn(primary)}');
      } else if (szzSet.contains(mp.mingIndex)) {
        score += 1;
      }

      // 2. 流月四化
      final mLu = mp.sihuaMap['祿'] ?? '';
      final mQuan = mp.sihuaMap['權'] ?? '';
      final mKe = mp.sihuaMap['科'] ?? '';
      final mJi = mp.sihuaMap['忌'] ?? '';
      final mLuIdx = _indexOfStar(chart, mLu);
      final mQuanIdx = _indexOfStar(chart, mQuan);
      final mKeIdx = _indexOfStar(chart, mKe);
      final mJiIdx = _indexOfStar(chart, mJi);

      if (dir == '吉') {
        if (mLuIdx == targetIdx) {
          score += 5;
          ev.add('流月化祿（$mLu）直入${zw.pn(primary)}');
        } else if (mLuIdx == oppIdx) {
          score += 4;
          ev.add('流月化祿（$mLu）照入${zw.pn(primary)}');
        } else if (szzSet.contains(mLuIdx)) {
          score += 2;
          ev.add('流月化祿（$mLu）入三方');
        } else if (relSet.contains(mLuIdx)) {
          score += 2;
          ev.add('流月化祿（$mLu）引動相關宮位（${zw.pn(chart.palaces[mLuIdx].name)}）');
        }

        if (mQuanIdx == targetIdx || mQuanIdx == oppIdx) {
          score += 2;
          ev.add('流月化權（$mQuan）加會${zw.pn(primary)}');
        }
        if (mKeIdx == targetIdx || mKeIdx == oppIdx) {
          score += 2;
          ev.add('流月化科（$mKe）照拂${zw.pn(primary)}');
        }

        // 多層疊祿統計
        final luLayersOnTarget = [
          for (final (l, idx, st) in layerLu)
            if (idx == targetIdx || idx == oppIdx) '$l祿($st)',
          if (mLuIdx == targetIdx || mLuIdx == oppIdx) '流月祿($mLu)',
        ];
        if (luLayersOnTarget.length >= 2) {
          score += luLayersOnTarget.length + 1;
          ev.add('多層疊祿共振：${luLayersOnTarget.join('＋')}');
        }

        if (target?.id == 'marriage' || related.contains('紅鸞')) {
          final luanIdx = _indexOfStar(chart, '紅鸞');
          if (mLuIdx == luanIdx || mp.mingIndex == luanIdx) {
            score += 2;
            ev.add('流月觸動紅鸞星動');
          }
        }

        // 若流月化忌直接沖入目標宮，扣分並註明
        if (mJiIdx == targetIdx || mJiIdx == oppIdx) {
          score -= 2;
          caution = '同時見流月化忌（$mJi）入本對宮，防事成前後生變數或口舌';
        }
      } else {
        // 凶（化忌引動／避險）
        if (mJiIdx == targetIdx) {
          score += 5;
          ev.add('流月化忌（$mJi）直入${zw.pn(primary)}');
        } else if (mJiIdx == oppIdx) {
          score += 4;
          ev.add('流月化忌（$mJi）對沖${zw.pn(primary)}');
        } else if (szzSet.contains(mJiIdx)) {
          score += 2;
          ev.add('流月化忌（$mJi）入三方');
        } else if (relSet.contains(mJiIdx)) {
          score += 2;
          ev.add('流月化忌（$mJi）引動相關宮位（${zw.pn(chart.palaces[mJiIdx].name)}）');
        }

        final jiLayersOnTarget = [
          for (final (l, idx, st) in layerJi)
            if (idx == targetIdx || idx == oppIdx) '$l忌($st)',
          if (mJiIdx == targetIdx || mJiIdx == oppIdx) '流月忌($mJi)',
        ];
        if (jiLayersOnTarget.length >= 2) {
          score += jiLayersOnTarget.length + 2;
          ev.add('多層疊忌警示：${jiLayersOnTarget.join('＋')}');
        }
        if (mLuIdx == targetIdx || mLuIdx == oppIdx) {
          score -= 1;
          caution = '同時有流月化祿（$mLu）調候緩衝';
        }
      }

      if (ev.isEmpty) continue;
      final hit = YingqiHit(
        year: y,
        age: ov.age,
        month: m,
        monthLabel: mp.label,
        score: score,
        annualRuleScore: tc.score,
        direction: dir,
        targetPalace: primary,
        evidence: ev,
        caution: caution,
      );
      allHits.add(hit);
      if (bestOfYear == null || hit.score > bestOfYear.score) {
        bestOfYear = hit;
      }
    }
    if (bestOfYear != null) yearlyBest.add(bestOfYear);
  }

  allHits.sort((a, b) {
    final sc = b.score.compareTo(a.score);
    if (sc != 0) return sc;
    final yc = a.year.compareTo(b.year);
    return yc != 0 ? yc : a.month.compareTo(b.month);
  });

  return YingqiReport(
    targetLabel: label,
    primaryPalace: primary,
    direction: dir,
    startYear: startYear,
    yearsCount: yearsCount,
    topMonths: allHits.take(limit).toList(),
    yearlyBest: yearlyBest,
  );
}
