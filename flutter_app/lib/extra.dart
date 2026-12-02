// 階段 8：真太陽時、四柱、合盤（太歲入卦）、定盤候選。對應 app/solar_time.py、app/synastry.py、mobile/extra.js。
import 'dart:math' as math;

import 'ziwei.dart' as zw;

typedef Ymd = (int, int, int);

List<(Ymd, Ymd)> _years(List<int> ys, int m1, int d1, int m2, int d2) =>
    [for (final y in ys) ((y, m1, d1), (y, m2, d2))];

final Map<String, List<(Ymd, Ymd)>> dstTable = {
  '台灣': [
    ((1946, 5, 15), (1946, 10, 1)),
    ((1947, 4, 15), (1947, 11, 1)),
    ..._years([1948, 1949, 1950, 1951], 5, 1, 10, 1),
    ((1952, 3, 1), (1952, 11, 1)),
    ..._years([1953, 1954], 4, 1, 11, 1),
    ..._years([1955, 1956, 1957, 1958, 1959], 4, 1, 10, 1),
    ..._years([1960, 1961], 6, 1, 10, 1),
    ..._years([1974, 1975], 4, 1, 10, 1),
    ((1979, 7, 1), (1979, 10, 1)),
  ],
  '中國': [
    ((1986, 5, 4), (1986, 9, 14)),
    ((1987, 4, 12), (1987, 9, 13)),
    ((1988, 4, 17), (1988, 9, 11)),
    ((1989, 4, 16), (1989, 9, 17)),
    ((1990, 4, 15), (1990, 9, 16)),
    ((1991, 4, 14), (1991, 9, 15)),
  ],
};

/// 出生地：經度、地區（決定時區與日光節約）
const Map<String, (double, String)> places = {
  '不校正經度（東經120°）': (120.0, ''),
  '基隆': (121.74, '台灣'),
  '台北': (121.56, '台灣'),
  '新北': (121.47, '台灣'),
  '桃園': (121.30, '台灣'),
  '新竹': (120.97, '台灣'),
  '苗栗': (120.82, '台灣'),
  '台中': (120.68, '台灣'),
  '彰化': (120.54, '台灣'),
  '南投': (120.69, '台灣'),
  '雲林': (120.53, '台灣'),
  '嘉義': (120.45, '台灣'),
  '台南': (120.21, '台灣'),
  '高雄': (120.31, '台灣'),
  '屏東': (120.49, '台灣'),
  '宜蘭': (121.75, '台灣'),
  '花蓮': (121.60, '台灣'),
  '台東': (121.15, '台灣'),
  '澎湖': (119.57, '台灣'),
  '金門': (118.32, '台灣'),
  '馬祖': (119.95, '台灣'),
  '香港': (114.17, ''),
  '澳門': (113.54, ''),
  '北京': (116.40, '中國'),
  '上海': (121.47, '中國'),
  '廣州': (113.26, '中國'),
  '深圳': (114.06, '中國'),
  '廈門': (118.09, '中國'),
  '福州': (119.30, '中國'),
  '成都': (104.07, '中國'),
  '重慶': (106.55, '中國'),
  '武漢': (114.31, '中國'),
  '西安': (108.94, '中國'),
  '烏魯木齊': (87.62, '中國'),
  '新加坡': (103.82, ''),
  '吉隆坡': (101.69, ''),
};

/// 出生地英文（含威妥瑪、舊式拼法）別名，供搜尋英文地名
const Map<String, List<String>> placeAliases = {
  '基隆': ['Keelung', 'Jilong'],
  '台北': ['Taipei'],
  '新北': ['New Taipei'],
  '桃園': ['Taoyuan'],
  '新竹': ['Hsinchu', 'Xinzhu'],
  '苗栗': ['Miaoli'],
  '台中': ['Taichung', 'Taizhong'],
  '彰化': ['Changhua', 'Zhanghua'],
  '南投': ['Nantou'],
  '雲林': ['Yunlin'],
  '嘉義': ['Chiayi', 'Jiayi'],
  '台南': ['Tainan'],
  '高雄': ['Kaohsiung', 'Gaoxiong'],
  '屏東': ['Pingtung', 'Pingdong'],
  '宜蘭': ['Yilan', 'Ilan'],
  '花蓮': ['Hualien', 'Hualian'],
  '台東': ['Taitung', 'Taidong'],
  '澎湖': ['Penghu', 'Pescadores'],
  '金門': ['Kinmen', 'Quemoy', 'Jinmen'],
  '馬祖': ['Matsu', 'Mazu'],
  '香港': ['Hong Kong', 'HK'],
  '澳門': ['Macau', 'Macao'],
  '北京': ['Beijing', 'Peking'],
  '上海': ['Shanghai'],
  '廣州': ['Guangzhou', 'Canton'],
  '深圳': ['Shenzhen'],
  '廈門': ['Xiamen', 'Amoy'],
  '福州': ['Fuzhou', 'Foochow'],
  '成都': ['Chengdu'],
  '重慶': ['Chongqing', 'Chungking'],
  '武漢': ['Wuhan'],
  '西安': ["Xi'an", 'Xian'],
  '烏魯木齊': ['Urumqi', 'Wulumuqi'],
  '新加坡': ['Singapore'],
  '吉隆坡': ['Kuala Lumpur', 'KL'],
};

/// 地區英文名：輸入 Taiwan、China 可列出該地區城市
const Map<String, List<String>> regionAliases = {
  '台灣': ['Taiwan', 'ROC'],
  '中國': ['China', 'PRC'],
};

String _placeKey(String s) =>
    s.toLowerCase().replaceAll(RegExp(r"[\s\-'’·.]"), '');

/// 出生地是否符合搜尋字：中文名、英文別名、地區英文名皆可，忽略大小寫、空白與連字號；
/// 「Taipei, Taiwan」只要逗號前後任一段符合即可
bool placeMatches(String name, String query, {List<String> extra = const []}) {
  final parts = query
      .split(RegExp(r'[,，、/]'))
      .map(_placeKey)
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return true;
  final p = places[name];
  final keys = [
    name,
    ...?placeAliases[name],
    if (p != null) ...?regionAliases[p.$2],
    ...extra,
  ].map(_placeKey).toList();
  return parts.any((q) => keys.any((k) => k.contains(q)));
}

int _cmp(Ymd a, Ymd b) =>
    a.$1 != b.$1 ? a.$1 - b.$1 : (a.$2 != b.$2 ? a.$2 - b.$2 : a.$3 - b.$3);
double _rad(double d) => d * math.pi / 180;

/// 均時差（分）
double equationOfTime(DateTime utc) {
  final jd = utc.millisecondsSinceEpoch / 86400000 + 2440587.5;
  final t = (jd - 2451545.0) / 36525.0;
  final l0 = _rad(
      ((280.46646 + 36000.76983 * t + 0.0003032 * t * t) % 360 + 360) % 360);
  final m = _rad(357.52911 + 35999.05029 * t - 0.0001537 * t * t);
  final e = 0.016708634 - 0.000042037 * t - 0.0000001267 * t * t;
  final y =
      math.pow(math.tan(_rad(23.439291 - 0.0130042 * t) / 2), 2).toDouble();
  final eot = y * math.sin(2 * l0) -
      2 * e * math.sin(m) +
      4 * e * y * math.sin(m) * math.cos(2 * l0) -
      0.5 * y * y * math.sin(4 * l0) -
      1.25 * e * e * math.sin(2 * m);
  return eot * 180 / math.pi * 4;
}

double clockOffsetHours(DateTime c, String region) {
  final d = (c.year, c.month, c.day);
  if (region == '台灣' && _cmp(d, (1945, 9, 21)) < 0) return 9;
  for (final (a, b) in dstTable[region] ?? const <(Ymd, Ymd)>[]) {
    if (_cmp(a, d) <= 0 && _cmp(d, b) < 0) return 9;
  }
  return 8;
}

String dstStatus(DateTime c, String region) {
  final d = (c.year, c.month, c.day);
  if (region == '台灣' && _cmp(d, (1945, 9, 21)) < 0) return 'utc9';
  for (final (a, b) in dstTable[region] ?? const <(Ymd, Ymd)>[]) {
    if (_cmp(a, d) <= 0 && _cmp(d, b) < 0) return 'dst';
  }
  if (region == '中國' && _cmp((1988, 4, 10), d) <= 0 && _cmp(d, (1988, 4, 17)) < 0) {
    return 'cn_1988_edge';
  }
  return '';
}

String dstRegionForZone(String? zone) => switch (zone) {
      'Asia/Taipei' => '台灣',
      'Asia/Shanghai' || 'Asia/Urumqi' || 'Asia/Chongqing' || 'Asia/Harbin' || 'Asia/Kashgar' => '中國',
      _ => '',
    };

({String extraHint, String buttonLabel, bool? nextDst})? dstPrompt(
    DateTime clock, String region, bool? dstOverride) {
  final status = dstStatus(clock, region);
  if (status == 'dst') {
    if (dstOverride == false) {
      return (extraHint: '已略過夏令時（未扣 1 小時）', buttonLabel: '恢復自動夏令時', nextDst: null);
    }
    return (extraHint: '長輩／醫院口述若未撥鐘可改不扣除', buttonLabel: '當作未實施夏令時', nextDst: false);
  }
  if (status == 'cn_1988_edge') {
    if (dstOverride == true) {
      return (extraHint: '已按 1988/4/10 起算夏令時（−1 小時）', buttonLabel: '恢復 4/17 起算（自動）', nextDst: null);
    }
    return (
      extraHint: '⚠ 1988/4/10–16 中國部分軟體自 4/10 起算夏令時（本程式依 IANA 4/17 起算）',
      buttonLabel: '改按 4/10 夏令時（−1h）',
      nextDst: true,
    );
  }
  return null;
}

class SolarResult {
  SolarResult(this.time, this.dstMin, this.lonMin, this.eotMin);
  final DateTime time; // 真太陽時（鐘錶欄位，UTC 物件只當容器）
  final double dstMin, lonMin, eotMin;
}

/// 鐘錶時間 -> 真太陽時。clock 以 DateTime.utc 存放鐘錶欄位。
SolarResult trueSolar(DateTime clock,
    {double longitude = 120,
    String region = '',
    bool? dst,
    double? offsetHours}) {
  final off = offsetHours ??
      (dst == null ? clockOffsetHours(clock, region) : 8.0 + (dst ? 1 : 0));
  final c = DateTime.utc(
      clock.year, clock.month, clock.day, clock.hour, clock.minute);
  final dstMin = -(off - 8) * 60;
  final lonMin = (longitude - 120) * 4;
  final eotMin =
      equationOfTime(c.subtract(Duration(minutes: (off * 60).round())));
  final total = dstMin + lonMin + eotMin;
  final ms =
      ((c.millisecondsSinceEpoch + total * 60000) / 60000).floor() * 60000;
  return SolarResult(DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      dstMin, lonMin, eotMin);
}

/// 真太陽時校正步驟（N8；同 mobile/extra.js trueSolarSteps）。[clock] 鐘錶時間（UTC 欄位當容器）
/// 經度校正以「當地時區的標準經線」為準（UTC+8＝東經 120°），與 [trueSolar] 的時區差＋經度差合計相同。
List<String> trueSolarSteps(DateTime clock, double longitude, SolarResult r, {String place = ''}) {
  String two(int n) => n.toString().padLeft(2, '0');
  String f(double v) => '${v >= 0 ? '+' : '−'}${v.abs().toStringAsFixed(1)}';
  String hm(DateTime t) => '${two(t.hour)}:${two(t.minute)}';
  String deg(double d) => '${d >= 0 ? '東' : '西'}經 ${d.abs().toStringAsFixed(2)}°';
  final off = 8 - r.dstMin / 60;
  final m = (off * 60).round(), a = m.abs();
  final zone = 'UTC${m >= 0 ? '+' : '−'}${a ~/ 60}${a % 60 == 0 ? '' : ':${two(a % 60)}'}';
  final meridian = off * 15;
  final lonFix = r.dstMin + r.lonMin;
  final diff = longitude - meridian;
  const zhi = '子丑寅卯辰巳午未申酉戌亥';
  String hourZhi(DateTime t) => '${zhi[((t.hour + 1) ~/ 2) % 12]}時';
  final total = lonFix + r.eotMin;
  final day = r.time.day != clock.day ? '（${r.time.month}/${r.time.day}）' : '';
  return [
    '出生地鐘錶時間：${clock.year}-${two(clock.month)}-${two(clock.day)} ${hm(clock)}'
        '${place.isEmpty ? '' : '（$place）'}，當地時區 $zone（已含當年日光節約或歷史時區）',
    '經度校正：$zone 的標準經線是${deg(meridian)}，出生地${deg(longitude)}，'
        '偏${diff >= 0 ? '東' : '西'} ${diff.abs().toStringAsFixed(2)}°，每度 4 分 → ${f(lonFix)} 分',
    '均時差：地球軌道與地軸傾斜讓當天太陽比平均時間${r.eotMin >= 0 ? '快' : '慢'} ${r.eotMin.abs().toStringAsFixed(1)} 分 → ${f(r.eotMin)} 分',
    '合計 ${f(total)} 分：真太陽時 ${hm(r.time)}$day，屬${hourZhi(r.time)}'
        '${hourZhi(r.time) == hourZhi(clock) ? '（與鐘錶時間同一時辰）' : '（鐘錶時間是${hourZhi(clock)}，校正後換了時辰）'}',
  ];
}

bool nearHourBoundary(int h, int mi, [int margin = 10]) {
  final x = h * 60 + mi;
  for (var b = 60; b <= 1380; b += 120) {
    if ((x - b).abs() < margin ||
        (x + 1440 - b).abs() < margin ||
        (x - 1440 - b).abs() < margin) {
      return true;
    }
  }
  return false;
}

// ------------------------------------------------------------ 四柱、合盤、定盤
const _wuhu = [2, 4, 6, 8, 0, 2, 4, 6, 8, 0];
const _hua = ['祿', '權', '科', '忌'];
const _levels = ['年', '月', '日', '時'];

/// 命盤所用四柱 [(干, 支)]：年月依農曆、日柱依西曆日（晚子時算隔日）、時柱五鼠遁
List<(int, int)> pillars(zw.Chart c) {
  final mNo = c.lunar.month;
  final days = DateTime.utc(c.birthY, c.birthM, c.birthD)
          .difference(DateTime.utc(1949, 10, 1))
          .inDays +
      (c.hour == 23 && c.school.lateZi == '隔日' ? 1 : 0);
  final dz = ((days % 60) + 60) % 60;
  final day = (dz % 10, dz % 12);
  return [
    (c.yearGan, c.yearZhi),
    ((_wuhu[c.yearGan] + mNo - 1) % 10, (2 + mNo - 1) % 12),
    day,
    (((day.$1 % 5) * 2 + c.hourZhiIndex) % 10, c.hourZhiIndex),
  ];
}

class Synastry {
  Synastry(this.level, this.gan, this.zhi, this.palace, this.palaceStars,
      this.sihua);
  final String level, gan, zhi, palace;
  final List<String> palaceStars;
  final List<(String, String, String)> sihua; // (化, 星, 我的宮名)

  Map<String, dynamic> toJson() => {
        'level': level,
        'gan': gan,
        'zhi': zhi,
        'palace': palace,
        'palace_stars': palaceStars,
        'sihua': [
          for (final s in sihua) [s.$1, s.$2, s.$3]
        ],
      };
}

Synastry synastry(zw.Chart me, zw.Chart other) {
  final a = pillars(me), b = pillars(other);
  var k = 3;
  for (var i = 0; i < 4; i++) {
    if (a[i] != b[i]) {
      k = i;
      break;
    }
  }
  final (gan, zhi) = b[k];
  final palace = me.palaces[zhi];
  final quad = zw.sihuaQuad(gan, me.geng, me.school);
  return Synastry(
    _levels[k],
    zw.ganChars[gan],
    zw.zhiChars[zhi],
    palace.name,
    palace.stars.where(zw.mainStars.contains).toList(),
    [
      for (var i = 0; i < 4; i++)
        (
          _hua[i],
          quad[i],
          me.palaces
                  .where((p) => p.stars.contains(quad[i]))
                  .map((p) => p.name)
                  .firstOrNull ??
              ''
        ),
    ],
  );
}

class Candidate {
  Candidate(this.zhi, this.ming, this.mingStars, this.shen, this.bureau,
      this.parents, this.siblings);
  final String zhi, ming, shen, bureau;
  final List<String> mingStars, parents, siblings;

  Map<String, dynamic> toJson() => {
        'zhi': zhi,
        'ming': ming,
        'ming_stars': mingStars,
        'shen': shen,
        'bureau': bureau,
        'parents': parents,
        'siblings': siblings,
      };
}

/// 十二時辰定盤候選（各時辰取代表鐘點 0、2、4…22 點）
List<Candidate> rectify(int y, int m, int d, String gender,
        [String geng = zw.defaultGeng, zw.School school = const zw.School()]) =>
    [
      for (var z = 0; z < 12; z++)
        () {
          final c = zw.chartFromSolar(y, m, d, z * 2, 0, gender,
              geng: geng, school: school);
          List<String> mains(String n) => c.palaces
              .firstWhere((p) => p.name == n)
              .stars
              .where(zw.mainStars.contains)
              .toList();
          return Candidate(
              zw.zhiChars[z],
              zw.zhiChars[c.mingIndex],
              mains('命宮'),
              c.palaces[c.shenIndex].name,
              c.bureau,
              mains('父母'),
              mains('兄弟'));
        }(),
    ];

const List<String> _crossFlyPalaces = ['命宮', '夫妻', '財帛', '官祿', '福德', '交友'];
const Set<String> _coreCrossTargets = {'命宮', '夫妻', '財帛', '官祿'};
const String _wxCycle = '木火土金水';

// 命宮三方（命、財、官）星系格：17,280 張盤統計只有 7 種主星組合（規劃文件 1.2）；殺破狼、機月同梁見大耕入門班 p70
const List<String> _spl = ['七殺', '破軍', '貪狼'];
const List<String> _zflwx = ['紫微', '天府', '廉貞', '武曲', '天相'];
const List<String> _jytl = ['天機', '太陰', '天同', '天梁'];
const Map<String, String> systemFamily = {
  '殺破狼': '開創型',
  '紫府廉武相': '經營型',
  '機月同梁': '穩定型',
  '巨日': '混合型',
  '機巨同': '混合型',
  '日月梁': '混合型',
};

class MingSystem {
  const MingSystem(this.name, this.family, this.stars);
  final String name, family;
  final List<String> stars;
  Map<String, dynamic> toJson() => {'name': name, 'family': family, 'stars': stars};
}

MingSystem mingSystem(zw.Chart c) {
  final stars = <String>[];
  for (final o in [0, 4, 8]) {
    for (final s in c.palaces[(c.mingIndex + o) % 12].stars) {
      if (zw.mainStars.contains(s) && !stars.contains(s)) stars.add(s);
    }
  }
  var name = '其他';
  if (_spl.every(stars.contains)) {
    name = '殺破狼';
  } else if (stars.every(_zflwx.contains)) {
    name = '紫府廉武相';
  } else if (stars.every(_jytl.contains)) {
    name = '機月同梁';
  } else if (stars.contains('巨門') && stars.contains('太陽')) {
    name = '巨日';
  } else if (stars.contains('巨門')) {
    name = '機巨同';
  } else if (stars.contains('太陽')) {
    name = '日月梁';
  }
  return MingSystem(name, systemFamily[name] ?? '混合型', stars);
}

/// 兩人星系格的對照說明
String systemMatch(MingSystem a, MingSystem b) {
  if (a.name == b.name) return '同為${a.name}，步調與價值觀接近';
  if (a.family == b.family && a.family != '混合型') return '同為${a.family}（${a.name}、${b.name}），步調與價值觀接近';
  final fs = {a.family, b.family};
  if (fs.length == 2 && fs.contains('開創型') && fs.contains('穩定型')) {
    return '${a.name}配${b.name}：一動一靜，互補也容易互相看不慣';
  }
  return '${a.name}配${b.name}：氣質不同，可以分工';
}

class CrossFlyItem {
  const CrossFlyItem(this.hua, this.star, this.toPalace, this.clashPalace);
  final String hua;
  final String star;
  final String toPalace;
  final String clashPalace;

  Map<String, dynamic> toJson() => {
        'hua': hua,
        'star': star,
        'to_palace': toPalace,
        'clash_palace': clashPalace,
      };
}

class CrossFlyPalace {
  const CrossFlyPalace(this.fromPalace, this.gan, this.items);
  final String fromPalace;
  final String gan;
  final List<CrossFlyItem> items;

  Map<String, dynamic> toJson() => {
        'from_palace': fromPalace,
        'gan': gan,
        'items': [for (final x in items) x.toJson()],
      };
}

class StarMatchResult {
  const StarMatchResult({
    required this.meStars,
    required this.otherStars,
    required this.meBorrowed,
    required this.otherBorrowed,
    required this.meGroup,
    required this.otherGroup,
    required this.wuxingRelation,
    required this.summary,
    required this.bonus,
  });

  final List<String> meStars;
  final List<String> otherStars;
  final bool meBorrowed;
  final bool otherBorrowed;
  final String meGroup;
  final String otherGroup;
  final String wuxingRelation;
  final String summary;
  final int bonus;
}

class DecadeSyncSide {
  const DecadeSyncSide({
    required this.age,
    required this.decadeLabel,
    required this.palace,
    required this.ganZhi,
    required this.crossHits,
  });

  final int age;
  final String decadeLabel;
  final String palace;
  final String ganZhi;
  final List<String> crossHits;
}

class DecadeSyncResult {
  const DecadeSyncResult({
    required this.year,
    required this.me,
    required this.other,
    required this.note,
  });

  final int year;
  final DecadeSyncSide me;
  final DecadeSyncSide other;
  final String note;
}

class SynastryDeepResult {
  const SynastryDeepResult({
    required this.aToB,
    required this.bToA,
    required this.aCrossHighlights,
    required this.bCrossHighlights,
    required this.starMatch,
    required this.decadeSync,
    required this.compositeScore,
  });

  final List<CrossFlyPalace> aToB;
  final List<CrossFlyPalace> bToA;
  final List<String> aCrossHighlights;
  final List<String> bCrossHighlights;
  final StarMatchResult starMatch;
  final DecadeSyncResult decadeSync;
  final int compositeScore;
}

(List<String>, bool) _effectiveMingMains(zw.Chart c) {
  final own = c.palaces[c.mingIndex].stars.where(zw.mainStars.contains).toList();
  if (own.isNotEmpty) return (own, false);
  final opp = c.palaces[zw.opposite(c.mingIndex)].stars
      .where(zw.mainStars.contains)
      .toList();
  return (opp, true);
}

List<CrossFlyPalace> _crossFly(
    zw.Chart src, zw.Chart dst, String dirLabel, List<String> highlights) {
  final out = <CrossFlyPalace>[];
  for (final pName in _crossFlyPalaces) {
    final p = src.palaces.firstWhere((x) => x.name == pName);
    final ganIdx = zw.ganChars.indexOf(p.gan);
    final quad = zw.sihuaQuad(ganIdx, src.geng, src.school);
    final items = <CrossFlyItem>[];
    for (var i = 0; i < 4; i++) {
      final hua = _hua[i];
      final star = quad[i];
      final ti = dst.palaces.indexWhere((q) => q.stars.contains(star));
      final toPalace = ti >= 0 ? dst.palaces[ti].name : '';
      final clash =
          (hua == '忌' && ti >= 0) ? dst.palaces[zw.opposite(ti)].name : '';
      items.add(CrossFlyItem(hua, star, toPalace, clash));
      final coreHit = _coreCrossTargets.contains(toPalace) ||
          (clash.isNotEmpty && _coreCrossTargets.contains(clash));
      if (coreHit && (hua == '祿' || hua == '忌')) {
        final clashText = clash.isNotEmpty ? '（沖${zw.pn(clash)}）' : '';
        highlights.add(
            '$dirLabel ${zw.pn(pName)}(${p.gan}) 化$hua($star)→${zw.pn(toPalace)}$clashText');
      }
    }
    out.add(CrossFlyPalace(pName, p.gan, items));
  }
  return out;
}

zw.Period _safeDecadeOf(zw.Chart chart, int age) {
  final decs = chart.palaces
      .where((p) => p.decade != null)
      .toList()
    ..sort((a, b) => a.decade![0].compareTo(b.decade![0]));
  for (final p in decs) {
    if (age >= p.decade![0] && age <= p.decade![1]) {
      return zw.decadeOf(chart, age);
    }
  }
  final fallback = age < decs.first.decade![0] ? decs.first : decs.last;
  return zw.decadeOf(chart, fallback.decade![0]);
}

DecadeSyncSide _decadeSide(
    zw.Chart src, zw.Chart dst, int year, String otherLabel) {
  final age = year - src.lunar.year + 1;
  final dec = _safeDecadeOf(src, age);
  final natalName = src.palaces[dec.zhi].name;
  final crossHits = <String>[];
  for (final hua in _hua) {
    final star = dec.sihuaMap[hua]!;
    final ti = dst.palaces.indexWhere((q) => q.stars.contains(star));
    if (ti < 0) continue;
    final toP = dst.palaces[ti].name;
    final clash = hua == '忌' ? dst.palaces[zw.opposite(ti)].name : '';
    if (_coreCrossTargets.contains(toP) ||
        (clash.isNotEmpty && _coreCrossTargets.contains(clash)) ||
        hua == '祿' ||
        hua == '忌') {
      crossHits.add(
          '化$hua($star)→$otherLabel${zw.pn(toP)}${clash.isEmpty ? '' : '沖${zw.pn(clash)}'}');
    }
  }
  return DecadeSyncSide(
    age: age,
    decadeLabel: dec.label,
    palace: natalName,
    ganZhi: '${zw.ganChars[dec.gan]}${zw.zhiChars[dec.zhi]}',
    crossHits: crossHits,
  );
}

/// 合盤進階：雙向宮干交叉飛星＋忌沖判定、主星五行／型態配對、指定年份大限同步對照。
SynastryDeepResult synastryDeep(zw.Chart me, zw.Chart other, {int? targetYear}) {
  final year = targetYear ?? DateTime.now().year;
  final aHighlights = <String>[];
  final bHighlights = <String>[];
  final aToB = _crossFly(me, other, '我方', aHighlights);
  final bToA = _crossFly(other, me, '對方', bHighlights);

  final (meMains, meBorrowed) = _effectiveMingMains(me);
  final (otherMains, otherBorrowed) = _effectiveMingMains(other);
  final meSys = mingSystem(me), otherSys = mingSystem(other);
  final meGroup = meSys.name;
  final otherGroup = otherSys.name;
  final e1 = meMains.isNotEmpty ? zw.starElement(meMains.first) : '';
  final e2 = otherMains.isNotEmpty ? zw.starElement(otherMains.first) : '';
  final i1 = e1.isEmpty ? -1 : _wxCycle.indexOf(e1);
  final i2 = e2.isEmpty ? -1 : _wxCycle.indexOf(e2);

  var wxRel = '中性';
  var wxBonus = 0;
  if (i1 >= 0 && i2 >= 0) {
    if (i1 == i2) {
      wxRel = '同氣($e1)';
      wxBonus = 5;
    } else if ((i1 + 1) % 5 == i2 || (i2 + 1) % 5 == i1) {
      wxRel = '五行相生($e1・$e2)';
      wxBonus = 8;
    } else {
      wxRel = '五行相剋($e1・$e2)';
      wxBonus = -4;
    }
  }
  final groupDesc = systemMatch(meSys, otherSys);
  final starMatch = StarMatchResult(
    meStars: meMains,
    otherStars: otherMains,
    meBorrowed: meBorrowed,
    otherBorrowed: otherBorrowed,
    meGroup: meGroup,
    otherGroup: otherGroup,
    wuxingRelation: wxRel,
    summary: '$wxRel；$groupDesc',
    bonus: wxBonus,
  );

  final meDec = _decadeSide(me, other, year, '對方');
  final otherDec = _decadeSide(other, me, year, '我方');
  final syncNote = meDec.palace == otherDec.palace
      ? '$year 年雙方同走「本命${zw.pn(meDec.palace)}」大限，課題與步調高度重疊'
      : '$year 年我方走${zw.pn(meDec.palace)}（${meDec.ganZhi}）、對方走${zw.pn(otherDec.palace)}（${otherDec.ganZhi}）';
  final decadeSync = DecadeSyncResult(
    year: year,
    me: meDec,
    other: otherDec,
    note: syncNote,
  );

  var netCross = 0;
  for (final p in [...aToB, ...bToA]) {
    for (final it in p.items) {
      if (_coreCrossTargets.contains(it.toPalace)) {
        if (it.hua == '祿') netCross += 2;
        if (it.hua == '科') netCross += 1;
        if (it.hua == '忌') netCross -= 3;
      }
      if (it.clashPalace.isNotEmpty && _coreCrossTargets.contains(it.clashPalace)) {
        netCross -= 2;
      }
    }
  }
  final baseForward = synastry(me, other);
  final baseBack = synastry(other, me);
  var base = 64 + wxBonus + netCross;
  for (final (hua, _, palace) in [...baseForward.sihua, ...baseBack.sihua]) {
    if (!_coreCrossTargets.contains(palace)) continue;
    if (hua == '祿') base += 3;
    if (hua == '科') base += 2;
    if (hua == '忌') base -= 4;
  }

  return SynastryDeepResult(
    aToB: aToB,
    bToA: bToA,
    aCrossHighlights: aHighlights,
    bCrossHighlights: bHighlights,
    starMatch: starMatch,
    decadeSync: decadeSync,
    compositeScore: base.clamp(20, 99),
  );
}
