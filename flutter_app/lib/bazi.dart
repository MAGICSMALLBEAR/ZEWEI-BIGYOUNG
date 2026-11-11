// 四柱與節氣：盤心顯示用。
//
// 兩種四柱並列：
// - 紫微四柱（extra.dart 的 pillars）：年月依農曆，與排盤及教材截圖（文墨天機）一致。
// - 八字四柱：年以立春、月以「節」交接（立春起寅月），日柱、時柱與紫微四柱相同。
// 節氣時刻用 ziwei.dart 的太陽黃經計算，時區與農曆換算相同（東八區），
// 與官方交節時刻比對（1990–2025 立春、二分二至）誤差 3–8 分鐘、偏早，
// 所以出生落在交節前後 [nearTermHours] 小時內會提示月柱可能有誤差。
import 'extra.dart' as ex;
import 'ziwei.dart' as zw;

/// 依太陽黃經 0°、15°…345° 排列
const jieqiNames = [
  '春分', '清明', '穀雨', '立夏', '小滿', '芒種', //
  '夏至', '小暑', '大暑', '立秋', '處暑', '白露',
  '秋分', '寒露', '霜降', '立冬', '小雪', '大雪',
  '冬至', '小寒', '大寒', '立春', '雨水', '驚蟄',
];

const nearTermHours = 1;

class SolarTerm {
  SolarTerm(this.index, this.at);

  /// jieqiNames 的索引（黃經 / 15）
  final int index;

  /// 交節時刻（東八區，以 UTC 欄位存放牆上時間）
  final DateTime at;

  String get name => jieqiNames[index];
  int get longitude => index * 15;

  /// 「節」：立春、驚蟄…小寒，月柱在這些時刻交接
  bool get isJie => (longitude - 315) % 30 == 0;
}

DateTime _fromJd(double jd) {
  final d = zw.dateFromJd(jd);
  final minutes = (d['hours']! * 60).round();
  return DateTime.utc(d['y']!.toInt(), d['m']!.toInt(), d['d']!.toInt())
      .add(Duration(minutes: minutes));
}

final _cache = <int, List<SolarTerm>>{};

/// 某年 3 月春分起算的 24 個節氣（到隔年驚蟄）
List<SolarTerm> _termsFrom(int year) => _cache.putIfAbsent(year, () {
      final base = zw.jdFromYmd(year, 3, 20, 12);
      return [
        for (var i = 0; i < 24; i++)
          SolarTerm(i, _fromJd(zw.solarTermLocal(base + i * 365.2422 / 24, i * 15.0)))
      ];
    });

/// 涵蓋 [y-1 年春分, y+1 年驚蟄] 的節氣，依時間排序
List<SolarTerm> solarTermsAround(int y) =>
    [..._termsFrom(y - 1), ..._termsFrom(y), ..._termsFrom(y + 1)]
      ..sort((a, b) => a.at.compareTo(b.at));

class BirthTerm {
  BirthTerm(this.previous, this.next, this.birth);
  final SolarTerm previous, next;
  final DateTime birth;

  Duration get sincePrevious => birth.difference(previous.at);
  Duration get untilNext => next.at.difference(birth);

  /// 出生離最近的「節」（月柱交接點）不到 [nearTermHours] 小時
  bool get nearJie =>
      (previous.isJie && sincePrevious.inMinutes < nearTermHours * 60) ||
      (next.isJie && untilNext.inMinutes < nearTermHours * 60);
}

DateTime birthMoment(zw.Chart c) =>
    DateTime.utc(c.birthY, c.birthM, c.birthD, c.hour, c.minute);

BirthTerm birthTerm(zw.Chart c) {
  final birth = birthMoment(c);
  final terms = solarTermsAround(c.birthY);
  for (var i = terms.length - 1; i >= 0; i--) {
    if (!terms[i].at.isAfter(birth)) return BirthTerm(terms[i], terms[i + 1], birth);
  }
  throw StateError('找不到 ${c.birthY} 年的節氣');
}

const _wuhu = [2, 4, 6, 8, 0, 2, 4, 6, 8, 0]; // 五虎遁：年干 → 寅月天干

/// 八字四柱 [(干, 支)]：年以立春、月以節交接；日、時柱沿用紫微四柱
List<(int, int)> baziPillars(zw.Chart c) {
  final birth = birthMoment(c);
  final terms = solarTermsAround(c.birthY);
  final lichun = terms.lastWhere(
      (t) => t.index == 21 && t.at.year == c.birthY); // 立春
  final y = birth.isBefore(lichun.at) ? c.birthY - 1 : c.birthY;
  final yearGan = ((y - 4) % 10 + 10) % 10, yearZhi = ((y - 4) % 12 + 12) % 12;
  final jie = terms.lastWhere((t) => t.isJie && !t.at.isAfter(birth));
  final k = ((jie.longitude - 315) % 360 + 360) % 360 ~/ 30; // 0 = 寅月
  final ziwei = ex.pillars(c);
  return [
    (yearGan, yearZhi),
    ((_wuhu[yearGan] + k) % 10, (2 + k) % 12),
    ziwei[2],
    ziwei[3],
  ];
}

String gz((int, int) p) => '${zw.ganChars[p.$1]}${zw.zhiChars[p.$2]}';

String pillarsText(List<(int, int)> ps) => ps.map(gz).join(' ');

/// 六十甲子納音全名，每兩組干支一個（甲子乙丑海中金…）。
/// 最後一字的五行與 zw.nayin（排五行局用）相同。
const nayinNames = [
  '海中金', '爐中火', '大林木', '路旁土', '劍鋒金', //
  '山頭火', '澗下水', '城頭土', '白蠟金', '楊柳木',
  '泉中水', '屋上土', '霹靂火', '松柏木', '長流水',
  '沙中金', '山下火', '平地木', '壁上土', '金箔金',
  '覆燈火', '天河水', '大驛土', '釵釧金', '桑柘木',
  '大溪水', '沙中土', '天上火', '石榴木', '大海水',
];

String nayinName((int, int) p) => nayinNames[zw.sexagenary(p.$1, p.$2) ~/ 2];

String nayinText(List<(int, int)> ps) => ps.map(nayinName).join(' ');

String _md(DateTime t) =>
    '${t.month}/${t.day} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// 「生於小寒後 3 天 5 小時（1/5 23:10 交節）；距大寒 11 天」
String birthTermText(BirthTerm b) {
  String span(Duration d) {
    final days = d.inHours ~/ 24, hours = d.inHours % 24;
    if (days == 0) return '${hours == 0 ? '不到 1' : hours} 小時';
    return hours == 0 ? '$days 天' : '$days 天 $hours 小時';
  }

  return '生於${b.previous.name}後 ${span(b.sincePrevious)}'
      '（約 ${_md(b.previous.at)} 交節）；距${b.next.name} ${span(b.untilNext)}';
}
