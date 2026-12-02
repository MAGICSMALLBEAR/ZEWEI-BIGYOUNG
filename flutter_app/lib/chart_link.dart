/// 命盤連結：把生辰、出生地、門派編成一段代碼，放進網址或 QR code，對方一開就排好盤。
///
/// 代碼＝UTF-8 JSON 的 base64url（不補 =）。JSON 欄位依固定順序，只放非預設值：
///   {"v":1,"d":"1990-07-12","t":"04:56","g":"男",
///    "p":"台北"                          內建出生地
///    "pl":{"n":"名稱","lon":1215654,"z":"Asia/Taipei"}  或 "o":480（自訂地點；經度 ×10000 取整）
///    "tw":2                              次胎
///    "s":{"lateZi":"當日",…}             與預設不同的門派設定（依 School 欄位順序）
///    "n":"姓名"                          使用者勾選才附上
///    "y":2026}                           流年
/// 連結：App 用 ziwei://chart#chart=<代碼>；PWA 用 <網頁網址>#chart=<代碼>。
/// 解析時接受整段連結、只有代碼、或夾在文字裡的連結。PWA 的 mobile/link.js 逐條對應。
library;

import 'dart:convert';

import 'ziwei.dart' as zw;

const appLinkBase = 'ziwei://chart';

const List<String> schoolKeys = [
  'geng',
  'wu',
  'ren',
  'gui',
  'lateZi',
  'leap',
  'huoLing',
  'kuiyue',
  'tianma',
  'xiaoxian',
  'shenshaRule',
  'yearSwitch',
  'flowStarLevel',
  'brightnessSchool',
  'chartMode',
  'childhood',
  'multipleBirthPalace',
  'customSihua',
];

/// 自訂出生地（不在內建清單）：名稱、經度，以及 IANA 時區或固定 UTC 時差（分鐘）
class LinkPlace {
  const LinkPlace(this.name, this.longitude, {this.zone, this.offsetMinutes});
  final String name;
  final double longitude;
  final String? zone;
  final int? offsetMinutes;
}

class ChartLink {
  const ChartLink({
    required this.date,
    required this.time,
    required this.gender,
    this.place = '',
    this.customPlace,
    this.dstOverride,
    this.twinOrder = 1,
    this.school = const {},
    this.name = '',
    this.year,
  });

  final String date, time, gender;

  /// 內建出生地鍵（ex.places）；空字串＝不校正或自訂地點
  final String place;
  final LinkPlace? customPlace;
  final bool? dstOverride;
  final int twinOrder;

  /// 與預設不同的門派設定
  final Map<String, String> school;
  final String name;
  final int? year;

  /// 完整門派設定（缺的鍵用預設值）
  zw.School get fullSchool {
    final d = const zw.School().toJson();
    return zw.School.fromJson({...d, ...school});
  }

  Map<String, dynamic> toJson() => {
        'v': 1,
        'd': date,
        't': time,
        'g': gender,
        if (place.isNotEmpty) 'p': place,
        if (customPlace != null)
          'pl': {
            'n': customPlace!.name,
            'lon': (customPlace!.longitude * 10000).round(),
            if (customPlace!.zone != null && customPlace!.zone!.isNotEmpty) 'z': customPlace!.zone,
            if (customPlace!.offsetMinutes != null) 'o': customPlace!.offsetMinutes,
          },
        if (twinOrder > 1) 'tw': twinOrder,
        if (dstOverride != null) 'dst': dstOverride,
        if (school.isNotEmpty) 's': {for (final k in schoolKeys) if (school[k] != null) k: school[k]},
        if (name.isNotEmpty) 'n': name,
        if (year != null) 'y': year,
      };

  String get code =>
      base64Url.encode(utf8.encode(jsonEncode(toJson()))).replaceAll('=', '');

  String link([String base = appLinkBase]) => '$base#chart=$code';

  /// 只留與預設不同的門派設定
  static Map<String, String> schoolDiff(Map<String, dynamic> school) {
    final d = const zw.School().toJson();
    final full = zw.School.fromJson({...d, ...school}).toJson();
    return {
      for (final k in schoolKeys)
        if (full[k] != null && full[k] != d[k]) k: '${full[k]}',
    };
  }
}

/// 從整段文字找出代碼並解析；不是命盤連結時丟 FormatException
ChartLink parseChartLink(String text) {
  final t = text.trim();
  final m = RegExp(r'chart=([A-Za-z0-9_-]+)').firstMatch(t);
  final code = m?.group(1) ?? (RegExp(r'^[A-Za-z0-9_-]{16,}$').hasMatch(t) ? t : null);
  if (code == null) throw const FormatException('找不到命盤代碼（連結裡應有 chart=…）');
  Object? raw;
  try {
    raw = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(code))));
  } catch (_) {
    throw const FormatException('命盤代碼不完整或已損壞');
  }
  if (raw is! Map || raw['v'] != 1) throw const FormatException('無法辨認的命盤連結版本');
  final d = raw['d'], tm = raw['t'], g = raw['g'];
  if (d is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(d)) {
    throw const FormatException('命盤連結的生日格式不正確');
  }
  final dt = DateTime.tryParse(d);
  if (dt == null || dt.year < 1600 || dt.year > 2600 || dt.toIso8601String().substring(0, 10) != d) {
    throw const FormatException('命盤連結的生日不存在或超出 1600–2600');
  }
  if (tm is! String || !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(tm)) {
    throw const FormatException('命盤連結的時間格式不正確');
  }
  if (g != '男' && g != '女') throw const FormatException('命盤連結的性別不正確');
  LinkPlace? custom;
  final pl = raw['pl'];
  if (pl is Map) {
    final lon = pl['lon'];
    if (pl['n'] is! String || lon is! int || lon.abs() > 1800000) {
      throw const FormatException('命盤連結的出生地不正確');
    }
    final o = pl['o'];
    custom = LinkPlace(pl['n'] as String, lon / 10000,
        zone: pl['z'] is String ? pl['z'] as String : null,
        offsetMinutes: o is int && o >= -720 && o <= 840 ? o : null);
    if (custom.zone == null && custom.offsetMinutes == null) {
      throw const FormatException('命盤連結的出生地缺少時區');
    }
  }
  final s = raw['s'];
  final y = raw['y'];
  if (raw['tw'] != null && (raw['tw'] is! int || raw['tw'] < 1 || raw['tw'] > 12)) {
    throw const FormatException('胎次需為 1–12');
  }
  return ChartLink(
    date: d,
    time: tm,
    gender: g as String,
    place: raw['p'] is String ? raw['p'] as String : '',
    customPlace: custom,
    dstOverride: raw['dst'] is bool ? raw['dst'] as bool : null,
    twinOrder: raw['tw'] is int && raw['tw'] >= 1 && raw['tw'] <= 12 ? raw['tw'] as int : 1,
    school: s is Map ? ChartLink.schoolDiff(Map<String, dynamic>.from(s)) : const {},
    name: raw['n'] is String ? (raw['n'] as String).trim() : '',
    year: y is int && y >= 1599 && y <= 2600 ? y : null,
  );
}
