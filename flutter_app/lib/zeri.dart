/// 擇日：依個人命盤，替指定事項挑流日與流時。
///
/// 做法：逐日排流日盤（大耕入門班 p021–022：斗君起流月、流月起流日、流日起流時），
/// 看流日（流時）天干的祿權科忌落在「該事項相關宮位」何處：
///   化祿入 +3、化權入 +2、化科入 +2、化忌入 −4、化忌沖（落對宮）−3；
///   日祿（時祿）入 +1、日羊陀（時羊陀）入 −1。
/// 第一個相關宮位為主宮，分數加倍。這是以四化吉凶為準的簡化評分，僅供參考，
/// 重大決定仍應配合本命、大限、流年整體判斷。
library;

import 'ziwei.dart' as zw;

class ZeriEvent {
  const ZeriEvent(this.key, this.label, this.palaces, this.note);
  final String key;
  final String label;
  final List<String> palaces; // 流日盤宮名，第一個為主宮
  final String note;
}

const List<ZeriEvent> zeriEvents = [
  ZeriEvent('contract', '簽約／投資', ['財帛', '官祿', '命宮'], '看流日財帛、官祿：錢與事業有祿權科、沒有忌沖為佳。'),
  ZeriEvent('job', '求職／面試', ['官祿', '命宮', '遷移'], '看流日官祿與命遷：表現受肯定、出外順利。'),
  ZeriEvent('exam', '考試／發表', ['官祿', '父母', '命宮'], '官祿為學業、父母為文書與考官，科權最利。'),
  ZeriEvent('money', '求財／收款', ['財帛', '田宅', '命宮'], '財帛進財、田宅為財庫，化祿入最佳。'),
  ZeriEvent('open', '開業／開工', ['官祿', '財帛', '田宅'], '事業、財源與店面（田宅）同看。'),
  ZeriEvent('move', '搬家／入宅', ['田宅', '命宮', '疾厄'], '田宅為家宅、疾厄為身體與住得舒不舒服。'),
  ZeriEvent('love', '約會／告白／求婚', ['夫妻', '命宮', '福德'], '夫妻為對象、福德為心情與享受。'),
  ZeriEvent('travel', '出行／旅遊', ['遷移', '命宮', '疾厄'], '遷移為外出、疾厄為身體平安。'),
  ZeriEvent('medical', '就醫／手術', ['疾厄', '命宮', '父母'], '疾厄為身體；忌入、忌沖疾厄的日子盡量避開。'),
];

final Map<String, ZeriEvent> zeriEventByKey = {for (final e in zeriEvents) e.key: e};

const Map<String, int> huaScore = {'祿': 3, '權': 2, '科': 2, '忌': -4};
const int jiClashScore = -3;

class ZeriHour {
  ZeriHour(this.hourZhi, this.score, this.reasons);
  final int hourZhi;
  final int score;
  final List<String> reasons;

  /// 時辰的鐘點範圍：子時 23–01、丑時 01–03…
  String get hourText {
    final a = (hourZhi * 2 + 23) % 24, b = (hourZhi * 2 + 1) % 24;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${zw.zhiChars[hourZhi]}時（${two(a)}–${two(b)}）';
  }
}

class ZeriDay {
  ZeriDay(this.y, this.m, this.d, this.lunar, this.period, this.score, this.reasons, this.hours);
  final int y, m, d;
  final zw.LunarDate lunar;
  final zw.Period period;
  final int score;
  final List<String> reasons;
  final List<ZeriHour> hours; // 依分數高低排序（同分依時辰序）

  String get dateText =>
      '$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';
  String get grade => zeriGrade(score);

  /// 最好的三個時辰（分數 > 0）
  List<ZeriHour> get bestHours => hours.where((h) => h.score > 0).take(3).toList();
}

String zeriGrade(int score) => score >= 6
    ? '大吉'
    : score >= 2
        ? '吉'
        : score > -2
            ? '平'
            : '凶';

int _starIndex(zw.Chart c, String star) =>
    c.palaces.indexWhere((p) => p.stars.contains(star));

/// 某一層（流日或流時）對事項的分數與理由
(int, List<String>) zeriScore(zw.Chart chart, zw.Period p, ZeriEvent ev) {
  var score = 0;
  final reasons = <String>[];
  for (var k = 0; k < ev.palaces.length; k++) {
    final name = ev.palaces[k];
    final w = k == 0 ? 2 : 1;
    final i = p.names.entries.firstWhere((e) => e.value == name).key;
    final where = '${p.kind}${zw.pn(name)}（本命${zw.pn(chart.palaces[i].name)}）';
    for (final hua in const ['祿', '權', '科', '忌']) {
      final star = p.sihuaMap[hua]!;
      final at = _starIndex(chart, star);
      if (at == i) {
        final v = huaScore[hua]! * w;
        score += v;
        reasons.add('$where：$star化$hua入 ${v > 0 ? '+' : ''}$v');
        final b = chart.palaces[i].brightness[star] ?? '';
        if (hua != '忌' && (b == '廟' || b == '旺')) {
          score += 1;
          reasons.add('$where：$star$b助旺 +1');
        } else if (hua != '忌' && b == '陷') {
          score -= 1;
          reasons.add('$where：$star陷減力 -1');
        } else if (hua == '忌' && (b == '陷' || b == '不' || b == '閒')) {
          score -= 1;
          reasons.add('$where：$star$b化忌加重 -1');
        }
        final (wxRel, _) = zw.wuxingRelation(star, i);
        if (hua != '忌' && wxRel == '宮生星') {
          score += 1;
          reasons.add('$where：五行宮生$star +1');
        } else if (wxRel == '宮剋星') {
          score -= 1;
          reasons.add('$where：五行宮剋$star -1');
        }
      } else if (hua == '忌' && at == zw.opposite(i)) {
        final v = jiClashScore * w;
        score += v;
        reasons.add('$where：$star化忌沖 $v');
      }
    }
    for (final e in p.stars.entries) {
      if (e.value != i) continue;
      final v = (e.key.endsWith('祿') ? 1 : -1) * w;
      score += v;
      reasons.add('$where：${e.key}入 ${v > 0 ? '+' : ''}$v');
    }
  }
  return (score, reasons);
}

(int, int) _birthDayGz(zw.Chart chart) {
  final lateDay = (chart.school.lateZi == '隔日' && chart.hour == 23) ? 1 : 0;
  final gz = zw.dayGanzhiIndex(zw.jdFromYmd(chart.birthY, chart.birthM, chart.birthD, 0.0) + lateDay);
  return (gz % 10, gz % 12);
}

zw.Period? _safeDecadeOf(zw.Chart chart, int age) {
  for (final p in chart.palaces) {
    final dec = p.decade;
    if (dec != null && age >= dec[0] && age <= dec[1]) {
      return zw.decadeOf(chart, age);
    }
  }
  return null;
}

(int, List<String>) _applyAdvancedZeri(
    zw.Chart chart, zw.LunarDate lunar, zw.Period dp, ZeriEvent ev, int baseScore, List<String> baseReasons) {
  var score = baseScore;
  final reasons = [...baseReasons];

  // 1. 生年地支（生肖）沖合
  final dayZhi = dp.zhi;
  final dayGan = dp.gan;
  final yz = chart.yearZhi;
  if (dayZhi == zw.opposite(yz)) {
    score -= 3;
    reasons.add('避沖：當日${zw.zhiChars[dayZhi]}沖命主生年生肖${zw.zhiChars[yz]}（歲破日忌大事） -3');
  } else if (zw.anhe(yz) == dayZhi) {
    score += 1;
    reasons.add('合太歲：當日${zw.zhiChars[dayZhi]}與生年${zw.zhiChars[yz]}六合 +1');
  } else if (zw.sanhe(yz).contains(dayZhi)) {
    score += 1;
    reasons.add('三合日：當日${zw.zhiChars[dayZhi]}與生年${zw.zhiChars[yz]}三合 +1');
  }

  // 2. 出生日柱沖合（含天剋地沖）
  final (bGan, bZhi) = _birthDayGz(chart);
  if (dayZhi == zw.opposite(bZhi)) {
    if ((bGan - dayGan).abs() == 6) {
      score -= 4;
      reasons.add('避沖：當日天剋地沖出生日柱（${zw.ganChars[bGan]}${zw.zhiChars[bZhi]}） -4');
    } else {
      score -= 2;
      reasons.add('避沖：當日${zw.zhiChars[dayZhi]}沖出生日支${zw.zhiChars[bZhi]} -2');
    }
  } else if (zw.anhe(bZhi) == dayZhi) {
    score += 1;
    reasons.add('日柱六合：當日${zw.zhiChars[dayZhi]}與出生日支${zw.zhiChars[bZhi]}六合 +1');
  }

  // 3. 連動流年／大限護持與化忌警示（對照本日事象主宮）
  final mainIdx = dp.names.entries.firstWhere((e) => e.value == ev.palaces.first).key;
  final mainLabel = zw.pn(ev.palaces.first);
  final age = lunar.year - chart.lunar.year + 1;
  final layers = <zw.Period>[
    if (_safeDecadeOf(chart, age) case final dec?) dec,
    zw.yearPeriod(lunar.year, geng: chart.geng, school: chart.school),
  ];
  for (final layer in layers) {
    for (final hua in const ['祿', '權', '科', '忌']) {
      final star = layer.sihuaMap[hua]!;
      final at = _starIndex(chart, star);
      if (at == mainIdx) {
        if (hua == '祿') {
          score += 2;
          reasons.add('${layer.kind}連動：$star化祿護持流日$mainLabel +2');
        } else if (hua == '權' || hua == '科') {
          score += 1;
          reasons.add('${layer.kind}連動：$star化$hua照應流日$mainLabel +1');
        } else {
          score -= 2;
          reasons.add('${layer.kind}警示：$star化忌入流日$mainLabel -2');
        }
      } else if (hua == '忌' && at == zw.opposite(mainIdx)) {
        score -= 2;
        reasons.add('${layer.kind}警示：$star化忌沖流日$mainLabel -2');
      }
    }
  }

  return (score, reasons);
}

/// 某國曆日的擇日結果
ZeriDay zeriDay(zw.Chart chart, String eventKey, int y, int m, int d, {bool advanced = false}) {
  final ev = zeriEventByKey[eventKey]!;
  final lunar = zw.toLunar(y, m, d);
  final (dp, _) = zw.dayPeriod(chart, lunar.year, lunar.month, lunar.day, leap: lunar.isLeap);
  var (score, reasons) = zeriScore(chart, dp, ev);
  if (advanced) {
    (score, reasons) = _applyAdvancedZeri(chart, lunar, dp, ev, score, reasons);
  }
  final hours = [
    for (var hz = 0; hz < 12; hz++)
      () {
        final (s, r) = zeriScore(chart, zw.hourPeriod(chart, dp, hz), ev);
        return ZeriHour(hz, s, r);
      }(),
  ]..sort((a, b) => a.score != b.score ? b.score - a.score : a.hourZhi - b.hourZhi);
  return ZeriDay(y, m, d, lunar, dp, score, reasons, hours);
}

/// 自 (y, m, d) 起連續 [days] 天的擇日結果（依日期排序）
List<ZeriDay> zeriRange(zw.Chart chart, String eventKey, int y, int m, int d, int days, {bool advanced = false}) {
  final start = DateTime.utc(y, m, d);
  return [
    for (var k = 0; k < days; k++)
      () {
        final t = start.add(Duration(days: k));
        return zeriDay(chart, eventKey, t.year, t.month, t.day, advanced: advanced);
      }(),
  ];
}

/// 依分數挑前 [n] 名（同分取較早的日子）
List<ZeriDay> zeriBest(List<ZeriDay> days, [int n = 10]) =>
    ([...days]..sort((a, b) => a.score != b.score
            ? b.score - a.score
            : a.dateText.compareTo(b.dateText)))
        .take(n)
        .toList();
