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

/// 某國曆日的擇日結果
ZeriDay zeriDay(zw.Chart chart, String eventKey, int y, int m, int d) {
  final ev = zeriEventByKey[eventKey]!;
  final lunar = zw.toLunar(y, m, d);
  final (dp, _) = zw.dayPeriod(chart, lunar.year, lunar.month, lunar.day, leap: lunar.isLeap);
  final (score, reasons) = zeriScore(chart, dp, ev);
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
List<ZeriDay> zeriRange(zw.Chart chart, String eventKey, int y, int m, int d, int days) {
  final start = DateTime.utc(y, m, d);
  return [
    for (var k = 0; k < days; k++)
      () {
        final t = start.add(Duration(days: k));
        return zeriDay(chart, eventKey, t.year, t.month, t.day);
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
