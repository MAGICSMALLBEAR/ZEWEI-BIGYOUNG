/// 離線城市表（assets/cities.json，約 2,000 個；tools/build_cities.py 產生）。
///
/// 每個城市有中文名、英文名、國家、經度與 IANA 時區；選了城市後，出生當日的 UTC 時差
/// （含歷史日光節約）由裝置的時區資料庫算（Android／iOS 原生，PWA 用瀏覽器 Intl）。
///
/// 命盤紀錄的 place 存成 `city:英文名,國家代碼,經度×100`，App 與 PWA 共用（備份互通）。
/// 搜尋規則與 mobile/cities.js 相同（app/fixtures/cities.json 對跑）。
library;

import 'dart:convert';

class City {
  const City(this.name, this.en, this.country, this.lon100, this.zone, this.cc);
  final String name, en, country, zone, cc;
  final int lon100;

  double get longitude => lon100 / 100;
  String get key => 'city:$en,$cc,$lon100';

  /// 顯示名稱：台灣城市只寫城市名，其他加國家
  String get label => cc == 'TW' ? name : '$name（$country）';

  /// 當成自訂出生地使用（與 library.places 同格式）
  Map<String, dynamic> get place => {
        'id': key,
        'name': label,
        'longitude': longitude,
        'zone': zone,
        'offsetMinutes': null,
      };
}

const Map<String, String> _latin = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a', 'ă': 'a', 'ą': 'a',
  'ç': 'c', 'ć': 'c', 'č': 'c', 'ď': 'd', 'đ': 'd',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ė': 'e', 'ę': 'e', 'ě': 'e',
  'ğ': 'g', 'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', 'ı': 'i', 'İ': 'i',
  'ł': 'l', 'ñ': 'n', 'ń': 'n', 'ň': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o', 'ő': 'o',
  'ř': 'r', 'ś': 's', 'š': 's', 'ş': 's', 'ș': 's', 'ß': 'ss', 'ť': 't', 'ț': 't', 'ţ': 't',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u', 'ů': 'u', 'ű': 'u',
  'ý': 'y', 'ÿ': 'y', 'ź': 'z', 'ż': 'z', 'ž': 'z',
  'ạ': 'a', 'ả': 'a', 'ấ': 'a', 'ầ': 'a', 'ậ': 'a', 'ắ': 'a', 'ằ': 'a', 'ặ': 'a',
  'ẹ': 'e', 'ế': 'e', 'ề': 'e', 'ệ': 'e', 'ị': 'i', 'ọ': 'o', 'ố': 'o', 'ồ': 'o', 'ộ': 'o',
  'ơ': 'o', 'ớ': 'o', 'ờ': 'o', 'ợ': 'o', 'ụ': 'u', 'ư': 'u', 'ứ': 'u', 'ừ': 'u', 'ự': 'u',
  'ḩ': 'h', 'ḑ': 'd', 'ẕ': 'z', 'ḏ': 'd', 'ḥ': 'h', 'ṭ': 't', 'ṣ': 's', 'ẓ': 'z',
};

/// 要去掉的字元：空白、連字號、撇號、句點、括號，以及組合用重音符號（U+0300–U+036F）
final RegExp _drop = RegExp(r"[\s\-'’‘`·.()（）̀-ͯ]");

/// 搜尋用的正規化：小寫、去重音、去空白與標點
String cityKey(String s) {
  final lower = s.toLowerCase();
  final out = StringBuffer();
  for (final r in lower.runes) {
    final ch = String.fromCharCode(r);
    out.write(_latin[ch] ?? ch);
  }
  return out.toString().replaceAll(_drop, '');
}

class CityTable {
  CityTable(this.cities) : byKey = {for (final c in cities) c.key: c};
  final List<City> cities;
  final Map<String, City> byKey;

  /// 啟動時載入一次，給同步查詢用（_customPlace 等）
  static CityTable? instance;

  static CityTable parse(String text) {
    final raw = jsonDecode(text) as Map<String, dynamic>;
    final zones = (raw['zones'] as List).cast<String>();
    return CityTable([
      for (final r in (raw['cities'] as List).cast<List>())
        City(r[0] as String, r[1] as String, r[2] as String, r[3] as int, zones[r[4] as int], r[5] as String),
    ]);
  }

  /// 依中文名、英文名、國家找；「城市, 國家」每一段都要符合。
  /// 排序：名稱完全相同 → 開頭相同 → 包含；同級台灣優先，其餘依人口（檔案順序）。
  /// [exclude] 是已在內建清單的名稱（例如台北），不重複列出。
  List<City> search(String query, {int limit = 30, Set<String> exclude = const {}}) {
    final parts = query.split(RegExp(r'[,，、/]')).map(cityKey).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return const [];
    final hits = <(int, int, City)>[];
    for (var i = 0; i < cities.length; i++) {
      final c = cities[i];
      if (c.cc == 'TW' && exclude.contains(c.name)) continue;
      final names = [cityKey(c.name), cityKey(c.en)];
      final keys = [...names, cityKey(c.country), c.cc.toLowerCase()];
      if (!parts.every((q) => keys.any((k) => k.contains(q)))) continue;
      final q0 = parts.first;
      final rank = names.contains(q0)
          ? 0
          : names.any((k) => k.startsWith(q0))
              ? 1
              : 2;
      hits.add((rank * 2 + (c.cc == 'TW' ? 0 : 1), i, c));
    }
    hits.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
    return [for (final h in hits.take(limit)) h.$3];
  }

  /// 命盤連結帶來的自訂地點：同名（或同英文名）且經度相差 0.01° 內就當同一個城市
  City? match(String name, double longitude) {
    for (final c in cities) {
      if ((c.longitude - longitude).abs() <= 0.01 && (c.label == name || c.name == name || c.en == name)) return c;
    }
    return null;
  }
}
