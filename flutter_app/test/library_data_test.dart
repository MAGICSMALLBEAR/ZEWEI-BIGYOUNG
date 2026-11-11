import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/library_data.dart';

Map<String, dynamic> sample([String id = 'a']) => {
      'id': id,
      'date': '1990-07-12',
      'time': '04:56',
      'gender': '男',
      'year': 2026,
      'place': '',
      'name': '王同學',
      'notes': '個人紀錄'
    };

void main() {
  test('完整備份保留命盤、門派、學習與事件，合併不覆蓋現有資料', () {
    final a = LibraryData(records: [
      sample()
    ], settings: {
      'lateZi': '當日'
    }, learning: {
      '12/01:48': {'read': true, 'note': '筆記'}
    }, events: [
      {
        'id': 'e',
        'year': 2024,
        'profile': 'a',
        'title': '工作',
        'palace': '官祿',
        'direction': '吉'
      }
    ]);
    final restored = LibraryData.parseBackup(a.backup());
    expect(restored.toJson(), a.toJson());
    final other = LibraryData(records: [
      {...sample(), 'name': '另一稱呼'},
      sample('b')
    ]);
    expect(a.merge(other).records.length, 2);
    expect(a.merge(other).records.first['name'], '王同學');
    expect(a.merge(other, overwrite: true).records.first['name'], '另一稱呼');
  });

  test('備份不含 Gemini API Key 與 WebDAV 密碼，還原時保留本機金鑰', () {
    final local = LibraryData(records: [sample()], settings: {
      'lateZi': '當日',
      'gemini_api_key': 'AIza-secret',
      'webdav': {'url': 'https://dav.example', 'user': 'me', 'pass': 'p@ss'},
    });
    final text = local.backup();
    expect(text, isNot(contains('AIza-secret')));
    expect(text, isNot(contains('p@ss')));
    // 本機設定本身不受影響（library.json 仍要存金鑰）
    expect(local.settings['gemini_api_key'], 'AIza-secret');
    expect(jsonEncode(local.toJson()), contains('p@ss'));

    final restored = LibraryData.parseBackup(text);
    expect(restored.settings['lateZi'], '當日');
    expect(restored.settings.containsKey('gemini_api_key'), isFalse);
    expect(restored.settings['webdav'], {'url': 'https://dav.example', 'user': 'me'});

    // 還原到另一份有金鑰的本機資料：門派跟著備份，金鑰與帳密留本機的
    final other = LibraryData(settings: {
      'lateZi': '隔日',
      'gemini_api_key': 'AIza-local',
      'webdav': {'url': 'https://mine', 'user': 'u', 'pass': 'local-pass'},
    });
    final merged = other.merge(restored);
    expect(merged.settings['lateZi'], '當日');
    expect(merged.settings['gemini_api_key'], 'AIza-local');
    expect((merged.settings['webdav'] as Map)['pass'], 'local-pass');

    // 本機沒有金鑰時，舊版（含金鑰的）備份仍可還原金鑰
    final legacy = LibraryData(settings: {'gemini_api_key': 'AIza-old'});
    expect(LibraryData().merge(legacy).settings['gemini_api_key'], 'AIza-old');
  });

  test('拒絕壞檔、未知版本與不存在的生日，不改動原物件', () {
    final a = LibraryData(records: [sample()]);
    final before = a.backup();
    for (final text in [
      '{',
      '{"schema":99}',
      jsonEncode([
        {...sample(), 'date': '2023-02-30'}
      ]),
      jsonEncode([
        {...sample(), 'time': '25:01'}
      ]),
      jsonEncode([
        {...sample(), 'gender': 4}
      ])
    ]) {
      expect(() => LibraryData.parseBackup(text), throwsFormatException);
    }
    expect(LibraryData.parseBackup(before).records, a.records);
  });

  test('舊 PWA 單盤與 history.json 可匯入，同生日不同編號可並存', () {
    expect(LibraryData.parseBackup(jsonEncode(sample())).records.single['date'],
        '1990-07-12');
    expect(LibraryData.parseBackup(jsonEncode([sample()])).records.length, 1);
    expect(
        LibraryData(records: [sample()])
            .merge(LibraryData(records: [sample('b')]))
            .records
            .length,
        2);
  });

  test('舊資料遷移及重開後保留，寫入時保存上一份', () async {
    final dir = await Directory.systemTemp.createTemp('ziwei-library-test-');
    addTearDown(() => dir.delete(recursive: true));
    await File('${dir.path}/history.json')
        .writeAsString(jsonEncode([sample()]));
    await File('${dir.path}/geng.txt').writeAsString('陽武陰同');
    final data = await LibraryData.load(dir.path);
    expect(data.settings['geng'], '陽武陰同');
    await data.save(dir.path);
    data.records.add(sample('b'));
    await data.save(dir.path);
    expect((await LibraryData.load(dir.path)).records.length, 2);
    expect(
        jsonDecode(await File('${dir.path}/library.previous.json')
                .readAsString())['records']
            .length,
        1);
  });
}
