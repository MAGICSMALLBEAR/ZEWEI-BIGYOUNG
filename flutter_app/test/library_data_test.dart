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
