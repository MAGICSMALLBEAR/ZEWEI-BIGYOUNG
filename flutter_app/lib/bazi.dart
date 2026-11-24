// 四柱與節氣：盤心顯示用。
//
// 兩種四柱並列：
// - 紫微四柱（extra.dart 的 pillars）：年月依農曆，與排盤及教材截圖（文墨天機）一致。
// - 八字四柱：年以立春、月以「節」交接（立春起寅月），日柱、時柱與紫微四柱相同。
// 節氣時刻用 ziwei.dart 的 VSOP87D 太陽視黃經＋章動＋光行差計算，時區與農曆換算相同（東八區），
// 與官方交節時刻比對（1990–2026 立春、二分二至）誤差在 1 分鐘內；
// 1600–1900 與 2100–2600 受地球自轉 ΔT 估算影響，誤差可能達數分鐘。
// 出生落在交節前後 [nearTermHours] 小時內仍提示可檢視交節前後比較。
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

/// 交節時刻精度與時區說明（依出生年代區分現代天文台對照與古今 ΔT 估算邊界）
String solarTermPrecisionNote(int year) => (year >= 1900 && year <= 2100)
    ? '時區：東八區 UTC+8（VSOP87D 太陽視黃經＋章動與光行差）；1900–2100 與天文台官方交節誤差約 ±1 分鐘。'
    : '時區：東八區 UTC+8（VSOP87D 太陽視黃經＋ΔT 分段推算）；此年代（$year 年）受地球自轉 ΔT 估算不確定性影響，交節誤差可能達數分鐘至十餘分鐘。';

/// 找出離 [birth] 最近的「節」（立春、驚蟄…小寒，即八字月柱／立春換年交接點）
({SolarTerm term, int signedMinutes, bool isLichun}) nearestJie(
    DateTime birth) {
  final jies = solarTermsAround(birth.year).where((t) => t.isJie).toList();
  SolarTerm best = jies.first;
  var bestAbs = birth.difference(best.at).inMinutes.abs();
  for (final t in jies.skip(1)) {
    final d = birth.difference(t.at).inMinutes.abs();
    if (d < bestAbs) {
      best = t;
      bestAbs = d;
    }
  }
  return (
    term: best,
    signedMinutes: birth.difference(best.at).inMinutes,
    isLichun: best.index == 21,
  );
}

String formatTermOffset(String termName, int signedMinutes) {
  final absMin = signedMinutes.abs();
  final days = absMin ~/ 1440;
  final hours = (absMin % 1440) ~/ 60;
  final mins = absMin % 60;
  final parts = <String>[
    if (days > 0) '$days 天',
    if (hours > 0) '$hours 小時',
    if (days == 0 && (mins > 0 || hours == 0)) '$mins 分鐘',
  ];
  if (signedMinutes == 0) return '正好落在$termName交節時刻';
  return '生於$termName交節${signedMinutes < 0 ? '前' : '後'} ${parts.join(' ')}';
}

/// 比較兩組四柱有哪些柱位發生變動
List<String> changedPillarLabels(
    List<(int, int)> before, List<(int, int)> after) {
  const labels = ['年柱', '月柱', '日柱', '時柱'];
  return [
    for (var i = 0; i < 4; i++)
      if (before[i] != after[i]) labels[i],
  ];
}

// ---------------------------------------------------------------- 十神、藏干、大運、日主強弱（八字整合；與 PWA bazi.js 同規則）
/// 天干五行：甲乙木、丙丁火、戊己土、庚辛金、壬癸水
const wuxingNames = ['木', '火', '土', '金', '水'];
int ganElement(int gan) => gan ~/ 2;

/// 地支五行：子水、丑土、寅卯木、辰土、巳午火、未土、申酉金、戌土、亥水
const zhiElements = [4, 2, 0, 0, 2, 1, 1, 2, 3, 3, 2, 4];

/// 干支字的五行索引（不是干支回傳 null）
int? charElement(String ch) {
  final g = zw.ganChars.indexOf(ch);
  if (g >= 0) return ganElement(g);
  final z = zw.zhiChars.indexOf(ch);
  return z >= 0 ? zhiElements[z] : null;
}

/// 地支藏干（依本氣、中氣、餘氣排列）
const List<List<int>> hiddenStems = [
  [9], [5, 9, 7], [0, 2, 4], [1], [4, 1, 9], [2, 4, 6], //
  [3, 5], [5, 3, 1], [6, 8, 4], [7], [4, 7, 3], [8, 0],
];

/// 十神全名與簡稱（順序：比肩、劫財、食神、傷官、偏財、正財、七殺、正官、偏印、正印）
const tenGodNames = ['比肩', '劫財', '食神', '傷官', '偏財', '正財', '七殺', '正官', '偏印', '正印'];
const tenGodShort = ['比', '劫', '食', '傷', '才', '財', '殺', '官', '梟', '印'];

/// [gan] 對日主 [day] 的十神索引：同我比劫、我生食傷、我剋財、剋我官殺、生我印；陰陽相同取前者
int tenGodIndex(int day, int gan) {
  final rel = (ganElement(gan) - ganElement(day) + 5) % 5;
  return rel * 2 + (day % 2 == gan % 2 ? 0 : 1);
}

String tenGodOf(int day, int gan) => tenGodShort[tenGodIndex(day, gan)];

/// 四柱天干十神（日柱為「主」）
List<String> stemTenGods(List<(int, int)> p) =>
    [for (var i = 0; i < 4; i++) i == 2 ? '主' : tenGodOf(p[2].$1, p[i].$1)];

/// 四柱地支藏干十神
List<List<String>> hiddenTenGods(List<(int, int)> p) =>
    [for (final x in p) [for (final g in hiddenStems[x.$2]) tenGodOf(p[2].$1, g)]];

/// 八字大運：陽年男、陰年女順行，反之逆行；起運以出生到下一個（順）或上一個（逆）「節」的時間，三天折一年
class BaziLuck {
  BaziLuck({
    required this.forward,
    required this.term,
    required this.minutes,
    required this.pillars,
    required this.lunarYear,
  });

  final bool forward;

  /// 計算起運用的節
  final SolarTerm term;

  /// 出生與該節相隔的分鐘數
  final int minutes;

  /// 十步大運干支（自月柱往後或往前推）
  final List<(int, int)> pillars;

  /// 出生農曆年（換算大運起始西元年用，與紫微流年虛歲同一套）
  final int lunarYear;

  // 一天＝四個月、一時辰＝十天：分鐘 × 120 ＝ 起運前的時間（以一年 360 天、一月 30 天計）
  int get years => minutes ~/ 4320;
  int get months => minutes % 4320 ~/ 360;
  int get days => minutes % 360 ~/ 12;

  /// 起運虛歲（實足年數＋1）
  int get startAge => years + 1;
  int ageAt(int step) => startAge + step * 10;
  int yearAt(int step) => lunarYear + ageAt(step) - 1;

  /// 虛歲 [age] 所在的大運（起運前或超過十步回傳 null）
  int? stepAtAge(int age) {
    if (age < startAge) return null;
    final i = (age - startAge) ~/ 10;
    return i < pillars.length ? i : null;
  }

  String get startText => '出生後 $years 年 $months 月 $days 天起運';
}

BaziLuck baziLuck(zw.Chart c) {
  final p = baziPillars(c);
  final forward = (p[0].$1 % 2 == 0) == (c.gender == '男');
  final birth = birthMoment(c);
  final jies = solarTermsAround(c.birthY).where((t) => t.isJie).toList();
  final term = forward
      ? jies.firstWhere((t) => t.at.isAfter(birth))
      : jies.lastWhere((t) => !t.at.isAfter(birth));
  final minutes = (forward ? term.at.difference(birth) : birth.difference(term.at)).inMinutes;
  final d = forward ? 1 : -1;
  return BaziLuck(
    forward: forward,
    term: term,
    minutes: minutes,
    lunarYear: c.lunar.year,
    pillars: [
      for (var k = 1; k <= 10; k++) (((p[1].$1 + d * k) % 10 + 10) % 10, ((p[1].$2 + d * k) % 12 + 12) % 12)
    ],
  );
}

/// 日主強弱（標準計分）：天干每字 10 分；地支年 10、月令 30、日 15、時 15，依藏干本氣／中氣／餘氣分配
/// （一藏干全歸本氣，兩藏干 7:3，三藏干 6:3:1）；比劫與印星（同我、生我）合計即日主得分，總分 100。
class DayStrength {
  DayStrength(this.score, this.parts, this.deLing);

  /// 日主得分（0–100，四捨五入）
  final int score;

  /// 各字的貢獻：(位置, 字, 十神簡稱, 得分×10)
  final List<(String, String, String, int)> parts;

  /// 月令本氣是否同我或生我（得令）
  final bool deLing;

  String get label => score >= 60
      ? '身強'
      : score >= 50
          ? '偏強'
          : score >= 40
              ? '偏弱'
              : '身弱';
}

const _branchWeights = [10, 30, 15, 15];
const _pillarNames = ['年', '月', '日', '時'];

List<int> _hiddenRatio(int n) => n == 1 ? const [10] : n == 2 ? const [7, 3] : const [6, 3, 1];

DayStrength dayStrength(zw.Chart c) {
  final p = baziPillars(c);
  final day = p[2].$1;
  bool ally(int g) {
    final rel = (ganElement(g) - ganElement(day) + 5) % 5;
    return rel == 0 || rel == 4;
  }

  final parts = <(String, String, String, int)>[];
  var tenths = 0;
  for (var i = 0; i < 4; i++) {
    if (i != 2) {
      final g = p[i].$1;
      final pts = ally(g) ? 100 : 0;
      tenths += pts;
      parts.add(('${_pillarNames[i]}干', zw.ganChars[g], tenGodOf(day, g), pts));
    }
    final hs = hiddenStems[p[i].$2];
    final ratio = _hiddenRatio(hs.length);
    for (var k = 0; k < hs.length; k++) {
      final pts = ally(hs[k]) ? _branchWeights[i] * ratio[k] : 0;
      tenths += pts;
      parts.add(('${_pillarNames[i]}支${zw.zhiChars[p[i].$2]}', zw.ganChars[hs[k]], tenGodOf(day, hs[k]), pts));
    }
  }
  return DayStrength((tenths + 5) ~/ 10, parts, ally(hiddenStems[p[1].$2].first));
}

/// 「戊土　身弱 36 分」
String dayStrengthText(zw.Chart c) {
  final p = baziPillars(c);
  final s = dayStrength(c);
  return '${zw.ganChars[p[2].$1]}${wuxingNames[ganElement(p[2].$1)]}　${s.label} ${s.score} 分';
}

/// 「8年1月4天起運・虛歲9・順行」（中宮放得下的短句）
String baziLuckText(zw.Chart c) {
  final l = baziLuck(c);
  return '${l.years}年${l.months}月${l.days}天起運・虛歲${l.startAge}・${l.forward ? '順' : '逆'}行';
}
