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
