// 匯出一份 App 完整備份樣本給 PWA 對跑（PWA 能還原，再匯出時 App 獨有資料不遺失）：
//   dart run tool/export_backup.dart   → ../app/fixtures/app_backup.json
import 'dart:io';
import '../lib/library_data.dart';

void main() {
  final lib = LibraryData(
    records: [
      {
        'id': 'rec-app-1', 'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'year': 2026,
        'place': '台北', 'placeName': '台北', 'name': '王同學', 'relationship': '朋友', 'category': '朋友',
        'notes': '工作案例', 'tags': ['創業', '轉職'], 'savedAt': '2026-11-10T08:00:00Z',
        'school': {'geng': '陽武陰同', 'lateZi': '當日', 'leap': '本月'}, 'twinOrder': 2,
        'flow': {'month': 3, 'leap': false, 'day': 5, 'hour': 2}, 'centerNote': '{姓名} 問：換工作',
        'palaceNotes': {'命宮': '個性急，做事快', '官祿': '2024 換工作應驗'},
      },
      {
        'id': 'rec-app-2', 'date': '1983-11-24', 'time': '15:50', 'gender': '女', 'year': null,
        'place': '', 'placeName': '未校正', 'name': '簡講義 p106', 'category': '教材範例',
        'school': {'geng': '陽武同相', 'lateZi': '隔日', 'leap': '月中'},
      },
      // 與 PWA 本機同生辰、但 App 給了自己的 id
      {
        'id': 'rec-app-3', 'date': '2001-06-01', 'time': '09:10', 'gender': '女', 'year': 2026,
        'place': '', 'name': 'App 端名字', 'category': '家人',
      },
    ],
    settings: {
      'geng': '陽武陰同', 'lateZi': '當日', 'leap': '本月', 'leapRuleVersion': 2,
      'palaceLabelLayers': 2, 'showShensha': false, 'showTwelveGods': true,
      'customCategories': ['讀書會'], 'ttsRate': 1.25,
      'textScale': 1.15, 'fontKey': 'huninn', 'palaceFriend': '僕役', 'palaceCareer': '事業',
      'arrowStyle': {'width': 3.4, 'head': 'triangle', 'curved': true, 'halo': true, 'colors': {'祿': 0xFF107C41, '權': 0xFF7A209E, '科': 0xFF0078D4, '忌': 0xFFB3121B}},
      'centerLayout': [{'id': 'title', 'on': true}, {'id': 'custom', 'on': true}],
      'centerText': '大耕工作室 {今天}',
      'gemini_api_key': 'AIza-SHOULD-NOT-LEAK',
      'webdav': {'url': 'https://dav.example', 'user': 'me', 'pass': 'SHOULD-NOT-LEAK'},
    },
    learning: {
      'section:12:01:48': {'read': true, 'note': '筆記', 'favorite': true},
      'course:12': {'favorite': true},
    },
    events: [
      {'id': 'ev-1', 'year': 2020, 'profile': 'rec-app-1', 'title': '換工作', 'palace': '官祿', 'direction': '吉'},
    ],
    partners: [
      {'id': 'partner-1', 'date': '1992-03-03', 'time': '10:00', 'gender': '女', 'name': '合盤對象'},
    ],
    places: [
      {'id': 'place-1', 'name': '舊金山', 'longitude': -122.42, 'zone': 'America/Los_Angeles'},
    ],
    assessments: [
      {'id': 'as-1', 'profile': 'rec-app-1', 'zhi': '寅'},
    ],
    divinations: [
      {
        'id': 'div-app-1', 'time': '2026-11-01T10:00:00.000', 'topic': '事業工作', 'question': '要不要換工作',
        'number': 42, 'palace': '官祿宮（甲申）', 'category': '事業工作', 'group': '2026 換工作', 'tags': ['面試'],
        'notes': '', 'outcome': '未回饋',
      },
    ],
  );
  final out = File('../app/fixtures/app_backup.json');
  out.writeAsStringSync(lib.backup().replaceFirst(RegExp(r'"createdAt": "[^"]+"'), '"createdAt": "2026-11-12T00:00:00.000Z"'));
  stdout.writeln('${out.path}: ${lib.records.length} records');
}
