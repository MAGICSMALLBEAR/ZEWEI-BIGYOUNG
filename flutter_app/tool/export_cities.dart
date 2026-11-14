// 匯出離線城市搜尋的對照資料給 PWA 對跑：
//   dart run tool/export_cities.dart   → ../app/fixtures/cities.json
import 'dart:convert';
import 'dart:io';
import '../lib/cities.dart';
import '../lib/extra.dart' as ex;

void main() {
  final t = CityTable.parse(File('assets/cities.json').readAsStringSync());
  const queries = [
    '台北', '台中', '高雄', 'Taipei', 'kaohsiung', '新', '香港', 'Hong Kong', '東京', 'tokyo',
    'Los Angeles', 'los angeles, us', 'losangeles', 'New York', '紐約', 'São Paulo', 'sao paulo',
    'Zürich', 'zurich', 'München', 'munchen', 'Paris', '巴黎', 'London', '倫敦', 'sydney, au',
    'Springfield', 'Springfield, US', 'kuala lumpur', '吉隆坡', '新加坡', 'Ho Chi Minh', 'Hà Nội',
    '美國', 'Japan', 'jp', 'us', 'xyzxyz', '', '  ', 'san', 'Saint', "Xi'an", '西安',
  ];
  final exclude = ex.places.keys.toSet();
  File('../app/fixtures/cities.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert({
    'count': t.cities.length,
    'search': [
      for (final q in queries) {'q': q, 'keys': [for (final c in t.search(q, exclude: exclude)) c.key]}
    ],
    'keys': [for (final q in ['City', 'É', "O'Hare", 'İstanbul', 'Ålesund', 'Đà Nẵng']) {'q': q, 'key': cityKey(q)}],
    'match': [
      for (final c in t.cities.take(40)) {'name': c.label, 'lon': c.longitude, 'key': t.match(c.label, c.longitude)?.key},
    ],
  }));
  stdout.writeln('城市 ${t.cities.length} 個、搜尋 ${queries.length} 組');
}
