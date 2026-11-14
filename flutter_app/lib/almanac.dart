/// 農民曆（黃曆）：當日宜忌、建除十二值日、黃道黑道（十二天神）、沖煞。
///
/// - 宜忌：assets/almanac.json（tools/build_almanac.py 取自 lunar-javascript 的 DAY_YI_JI，MIT），
///   以「月柱干支＋日柱干支」查表；月柱以「節」交接，交節當天就算新月（與 lunar-javascript 預設相同）
/// - 建除：日支對月建（建、除、滿、平、定、執、破、危、成、收、開、閉）
/// - 天神：依月支起，青龍、明堂、金匱、天德、玉堂、司命為黃道，其餘黑道
/// - 沖煞：日支所沖的生肖；煞方依日支三合（申子辰煞南、寅午戌煞北、巳酉丑煞東、亥卯未煞西）
/// 擇日結果旁並列，讓命盤四化評分與傳統黃曆可以一起看。PWA 的 mobile/almanac.js 逐條對應。
library;

import 'dart:convert';

import 'bazi.dart' as bz;
import 'ziwei.dart' as zw;

const List<String> zhiXingNames = ['建', '除', '滿', '平', '定', '執', '破', '危', '成', '收', '開', '閉'];
const List<String> tianShenNames = ['青龍', '明堂', '天刑', '朱雀', '金匱', '天德', '白虎', '玉堂', '天牢', '玄武', '司命', '勾陳'];
const Set<String> huangDao = {'青龍', '明堂', '金匱', '天德', '玉堂', '司命'};
const List<int> _tianShenOffset = [4, 2, 0, 10, 8, 6, 4, 2, 0, 10, 8, 6]; // 依月支（子丑寅…）
const List<String> shengXiao = ['鼠', '牛', '虎', '兔', '龍', '蛇', '馬', '羊', '猴', '雞', '狗', '豬'];
const List<String> _shaDir = ['南', '東', '北', '西'];

class AlmanacTable {
  AlmanacTable(this.names, this.none, this.table);
  final List<String> names;
  final String none, table;

  static AlmanacTable? instance;

  static AlmanacTable parse(String text) {
    final raw = jsonDecode(text) as Map<String, dynamic>;
    return AlmanacTable((raw['names'] as List).cast<String>(), raw['none'] as String, raw['table'] as String);
  }

  static String _hex(int n) => n.toRadixString(16).padLeft(2, '0').toUpperCase();

  /// 查表（逐字移植 lunar-javascript 的 getDayYi／getDayJi）
  List<String> _lookup(int monthJz, int dayJz, bool yi) {
    final day = _hex(dayJz), month = _hex(monthJz);
    final out = <String>[];
    var right = table;
    var index = right.indexOf('$day=');
    while (index > -1) {
      right = right.substring(index + 3);
      var left = right;
      if (left.contains('=')) left = left.substring(0, left.indexOf('=') - 2);
      final months = left.substring(0, left.indexOf(':'));
      var matched = false;
      for (var i = 0; i < months.length; i += 2) {
        if (months.substring(i, i + 2) == month) {
          matched = true;
          break;
        }
      }
      if (matched) {
        var codes = left.substring(left.indexOf(':') + 1);
        codes = yi ? codes.substring(0, codes.indexOf(',')) : codes.substring(codes.indexOf(',') + 1);
        for (var i = 0; i < codes.length; i += 2) {
          out.add(names[int.parse(codes.substring(i, i + 2), radix: 16)]);
        }
        break;
      }
      index = right.indexOf('$day=');
    }
    if (out.isEmpty) out.add(none);
    return out;
  }

  List<String> yi(int monthJz, int dayJz) => _lookup(monthJz, dayJz, true);
  List<String> ji(int monthJz, int dayJz) => _lookup(monthJz, dayJz, false);
}

class AlmanacDay {
  AlmanacDay({
    required this.monthGan,
    required this.monthZhi,
    required this.dayGan,
    required this.dayZhi,
    required this.yi,
    required this.ji,
  });
  final int monthGan, monthZhi, dayGan, dayZhi;
  final List<String> yi, ji;

  String get monthGz => '${zw.ganChars[monthGan]}${zw.zhiChars[monthZhi]}';
  String get dayGz => '${zw.ganChars[dayGan]}${zw.zhiChars[dayZhi]}';
  String get zhiXing => zhiXingNames[(dayZhi - monthZhi + 12) % 12];
  String get tianShen => tianShenNames[(dayZhi + _tianShenOffset[monthZhi]) % 12];
  bool get isHuangDao => huangDao.contains(tianShen);
  String get chong => '沖${shengXiao[(dayZhi + 6) % 12]}';
  String get sha => '煞${_shaDir[dayZhi % 4]}';

  /// 一行摘要：「壬辰日 成日 青龍黃道 沖狗 煞南」
  String get summary => '$dayGz日 $zhiXing日 $tianShen${isHuangDao ? '黃道' : '黑道'} $chong $sha';

  Map<String, dynamic> toJson() => {
        'month': monthGz,
        'day': dayGz,
        'zhiXing': zhiXing,
        'tianShen': tianShen,
        'huangDao': isHuangDao,
        'chong': chong,
        'sha': sha,
        'yi': yi,
        'ji': ji,
        'fit': {for (final k in almanacTerms.keys) k: almanacFit(this, k)},
      };
}

/// 擇日九種事項 → 農民曆對應的宜忌項目（任一項在「宜」就標黃曆宜、在「忌」就標黃曆忌）
const Map<String, List<String>> almanacTerms = {
  'contract': ['立券', '交易', '立券交易', '納財'],
  'job': ['赴任', '出行', '見貴'],
  'exam': ['入學', '習藝', '見貴'],
  'money': ['納財', '求財', '開市', '交易'],
  'open': ['開市', '開倉', '掛匾', '立券', '交易'],
  'move': ['移徙', '入宅', '安床', '安香'],
  'love': ['嫁娶', '訂盟', '納采', '會親友', '會友'],
  'travel': ['出行', '移徙'],
  'medical': ['求醫', '治病', '求醫療病', '針灸'],
};

/// 某事項在這天的黃曆：「宜」「忌」或空字串（兩邊都沒提到）；同時出現、或當天「諸事不宜」時以忌為準
String almanacFit(AlmanacDay a, String eventKey) {
  final terms = almanacTerms[eventKey] ?? const [];
  if (terms.any(a.ji.contains) || a.yi.contains('諸事不宜')) return '忌';
  if (terms.any(a.yi.contains)) return '宜';
  return '';
}

int _ymd(DateTime t) => t.year * 10000 + t.month * 100 + t.day;

/// 日柱六十甲子序（1949-10-01 為甲子日）
int dayJiazi(int y, int m, int d) =>
    (DateTime.utc(y, m, d).difference(DateTime.utc(1949, 10, 1)).inDays % 60 + 60) % 60;

/// 某日的月柱（以節交接、交節當天算新月）：(干, 支)
(int, int) monthPillarOfDay(int y, int m, int d) {
  final key = y * 10000 + m * 100 + d;
  final terms = bz.solarTermsAround(y);
  final jie = terms.lastWhere((t) => t.isJie && _ymd(t.at) <= key);
  final lichun = terms.lastWhere((t) => t.index == 21 && t.at.year == y);
  final year = key < _ymd(lichun.at) ? y - 1 : y;
  final yearGan = ((year - 4) % 10 + 10) % 10;
  final k = ((jie.longitude - 315) % 360 + 360) % 360 ~/ 30; // 0 = 寅月
  const wuhu = [2, 4, 6, 8, 0, 2, 4, 6, 8, 0];
  return ((wuhu[yearGan] + k) % 10, (2 + k) % 12);
}

AlmanacDay almanacDay(AlmanacTable t, int y, int m, int d) {
  final (mg, mz) = monthPillarOfDay(y, m, d);
  final dj = dayJiazi(y, m, d);
  final mj = zw.sexagenary(mg, mz);
  return AlmanacDay(
    monthGan: mg,
    monthZhi: mz,
    dayGan: dj % 10,
    dayZhi: dj % 12,
    yi: t.yi(mj, dj),
    ji: t.ji(mj, dj),
  );
}
