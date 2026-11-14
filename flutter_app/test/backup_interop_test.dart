// 完整備份與 PWA 互通：PWA 匯出的檔（app/fixtures/pwa_backup.json，由 mobile/backup_test.mjs 產生）App 能還原
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/ziwei.dart' as zw;

void main() {
  final text = File('../app/fixtures/pwa_backup.json').readAsStringSync();

  test('App 能解析 PWA 匯出的完整備份，欄位對得上', () {
    final lib = LibraryData.parseBackup(text);
    expect(lib.records.length, 3);
    final r1 = lib.records.firstWhere((r) => r['id'] == 'rec-app-1');
    expect(zw.School.fromJson(Map<String, dynamic>.from(r1['school'] as Map)).lateZi, '當日');
    expect(r1['twinOrder'], 2);
    expect(r1['year'], 2026);
    expect((r1['flow'] as Map)['day'], 5);
    expect(r1['centerNote'], '{姓名} 問：換工作');
    expect((r1['palaceNotes'] as Map)['官祿'], '2024 換工作應驗');
    expect(r1.containsKey('saved') || r1.containsKey('twin'), isFalse);
    // PWA 本機那筆（同生辰）用 App 的 id 回來
    final r3 = lib.records.firstWhere((r) => r['date'] == '2001-06-01');
    expect(r3['id'], 'rec-app-3');
    expect(r3['name'], 'PWA 名字');
    expect((r3['palaceNotes'] as Map)['夫妻'], 'PWA 寫的夫妻宮筆記');
    expect(r3['school'], isA<Map>());

    expect(lib.divinations.map((d) => d['id']), containsAll(['div-app-1', 'div-pwa-1']));
    expect(lib.learning.keys, containsAll(['section:12:01:48', 'section:13:02:00']));
    expect(lib.events.single['id'], 'ev-1');
    expect(lib.places.single['name'], '舊金山');
    expect(lib.partners.length, 1);
    expect(lib.assessments.length, 1);

    final s = lib.settings;
    expect(s['geng'], '陽武陰同');
    expect(s['textScale'], 1.15);
    expect(s['palaceCareer'], '事業');
    expect(s['palaceLabelLayers'], 2);
    expect(s['showShensha'], false);
    expect(s['ttsRate'], 1.25);
    expect(s['customCategories'], containsAll(['讀書會', '家人']));
    expect(s.containsKey('gemini_api_key'), isFalse);
    expect(text.contains('SHOULD-NOT-LEAK'), isFalse);
  });

  test('還原到已有資料的 App：同編號保留本機、App 獨有資料不重複', () {
    final local = LibraryData(records: [
      {'id': 'rec-app-1', 'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'name': '本機名字'},
    ], events: [
      {'id': 'ev-1', 'year': 2020, 'profile': 'rec-app-1', 'title': '換工作', 'palace': '官祿', 'direction': '吉'},
    ], settings: {'gemini_api_key': 'AIza-local'});
    final merged = local.merge(LibraryData.parseBackup(text));
    expect(merged.records.length, 3);
    expect(merged.records.firstWhere((r) => r['id'] == 'rec-app-1')['name'], '本機名字');
    expect(merged.events.length, 1);
    expect(merged.settings['gemini_api_key'], 'AIza-local');
    expect(merged.settings['textScale'], 1.15);
  });
}
