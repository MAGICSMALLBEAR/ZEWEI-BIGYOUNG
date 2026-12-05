// 2026-11-17 四項擴充：童限算法切換、自訂星曜與亮度名稱、三胞胎以上手動立極、1600–2600 年排盤
// 三語言引擎對照在 app/fixtures/extend.json（tool/export_extend.dart；Python test_extend.py、JS extend_test.mjs）
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/chart_link.dart';
import 'package:ziwei/chart_text.dart';
import 'package:ziwei/display_names.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
LibraryData memoryData = LibraryData();
String? copied;

Future<void> settle(WidgetTester tester) async {
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await settle(tester);
}

Future<void> start(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(430, 1400));
  tester.view.physicalSize = const Size(430, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.binding.setSurfaceSize(null);
    tester.view.reset();
  });
  await tester.pumpWidget(ZiweiApp(
    loadLibrary: () async => LibraryData.fromJson(
        jsonDecode(jsonEncode(memoryData.toJson())) as Map),
    saveLibrary: (d) async => memoryData = d,
  ));
  for (var i = 0; i < 15 && find.text('財運').evaluate().isEmpty; i++) {
    await settle(tester);
  }
}

/// 關掉目前的底部面板（點面板上方的遮罩）
Future<void> closeSheet(WidgetTester tester) async {
  await tester.tapAt(const Offset(215, 20));
  await settle(tester);
}

Future<String> copyChartText(WidgetTester tester) async {
  copied = null;
  await openTool(tester, '複製命盤給 AI');
  expect(copied, isNotNull);
  return copied!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    rootBundle.clear();
    DisplayNames.values = {};
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pathProvider, (call) async => '.');
    m.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
  });
  tearDown(() {
    DisplayNames.values = {};
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(pathProvider, null);
    m.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('童限算法', () {
    test('小限模式：起運前取小限宮位、不起四化與流曜；入大限後與全書相同', () {
      final quan = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      final xiao = zw.chartFromSolar(1990, 7, 12, 4, 56, '男',
          school: const zw.School(childhood: '小限'));
      final t = zw.tongxianOf(xiao, 2)!;
      expect(t.kind, '童限');
      expect(t.label, '起運前小限 虛歲2');
      expect(t.mingIndex, zw.xiaoxian(xiao, 2).mingIndex);
      expect(t.sihuaMap, isEmpty);
      expect(t.stars, isEmpty);
      expect(zw.tongxianOf(quan, 2)!.sihuaMap, isNotEmpty);
      final start = xiao.palaces
          .where((p) => p.decade != null)
          .map((p) => p.decade![0])
          .reduce((a, b) => a < b ? a : b);
      expect(zw.tongxianOf(xiao, start), isNull);
      expect(zw.overlay(xiao, 1990 + start + 5).decade.label,
          zw.overlay(quan, 1990 + start + 5).decade.label);
      expect(chartText(xiao), contains('起運前算法：小限'));
      expect(chartText(quan), isNot(contains('起運前算法')));
    });

    test('門派設定存檔、讀檔與連結都帶著；不認得的值退回全書童限', () {
      const s = zw.School(childhood: '小限', multipleBirthPalace: '夫妻');
      expect(zw.School.fromJson(s.toJson()), s);
      expect(
          zw.School.fromJson({'childhood': '亂填', 'multipleBirthPalace': '不存在'})
              .isDefault,
          isTrue);
      final link = ChartLink(
          date: '1990-07-12',
          time: '04:56',
          gender: '男',
          place: '北京',
          dstOverride: false,
          twinOrder: 5,
          school: ChartLink.schoolDiff(s.toJson()));
      final back = parseChartLink(link.link());
      expect(back.twinOrder, 5);
      expect(back.dstOverride, isFalse);
      expect(back.fullSchool, s);
      expect(LibraryData.record({'date': '1988-06-01', 'time': '12:00', 'gender': '男', 'place': '北京', 'dstOverride': false})['dstOverride'], isFalse);
    });

    testWidgets('門派設定切到「小限」後，命盤文字標出起運前算法', (tester) async {
      await start(tester);
      await tap(tester, find.byTooltip('門派設定'));
      expect(find.text('起運前童限算法'), findsOneWidget);
      await tap(tester, find.text('小限'));
      expect(memoryData.settings['childhood'], '小限');
      await closeSheet(tester);
      expect(await copyChartText(tester), contains('起運前算法：小限'));
    });
  });

  group('三胞胎以上', () {
    test('第 3 胎起依指定的原盤宮位立命；次胎仍是遷移；胎次只接受 1–12', () {
      final base = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      zw.Chart nth(int n, String palace) =>
          zw.chartFromSolar(1990, 7, 12, 4, 56, '男',
              school: zw.School(multipleBirthPalace: palace), twinOrder: n);
      final fuqiAt = base.palaces.indexWhere((p) => p.name == '夫妻');
      expect(nth(3, '夫妻').mingIndex, fuqiAt);
      expect(nth(3, '命宮').mingIndex, base.mingIndex);
      expect(nth(2, '夫妻').mingIndex, (base.mingIndex + 6) % 12);
      // 星曜不動、身宮地支不動
      expect(nth(4, '遷移').palaces.map((p) => p.stars.join()).toList(),
          base.palaces.map((p) => p.stars.join()).toList());
      expect(nth(4, '遷移').shenIndex, base.shenIndex);
      expect(chartText(nth(3, '夫妻')), contains('多胞胎：第 3 胎，原盤夫妻立極（手動指定）'));
      expect(() => zw.chartFromSolar(1990, 7, 12, 4, 56, '男', twinOrder: 13),
          throwsArgumentError);
      final rec = {'date': '1990-07-12', 'time': '04:56', 'gender': '男'};
      expect(LibraryData.record({...rec, 'twinOrder': 12})['twinOrder'], 12);
      expect(() => LibraryData.record({...rec, 'twinOrder': 13}),
          throwsFormatException);
    });

    testWidgets('生辰表單選第 3 胎後出現立極宮位選單；選夫妻後命盤跟著換', (tester) async {
      memoryData.records.add({
        'id': 'first',
        'name': '長胎',
        'date': '1990-07-12',
        'time': '04:56',
        'gender': '男',
        'place': '',
        'twinOrder': 1
      });
      await start(tester);
      // 換胎次前原盤夫妻宮的地支，換成「原盤夫妻立命」後就是命宮
      final before = await copyChartText(tester);
      final fuqiZhi =
          RegExp(r'^夫妻宮（.(.)）', multiLine: true).firstMatch(before)!.group(1);
      await openBirthForm(tester);
      expect(find.byKey(const ValueKey('multiple-birth-palace')), findsNothing);
      await tap(tester, find.byKey(const ValueKey('birth-order')));
      await tap(tester, find.text('第 3 胎（手動立極）').last);
      expect(
          find.byKey(const ValueKey('multiple-birth-palace')), findsOneWidget);
      await tap(tester, find.byKey(const ValueKey('multiple-birth-palace')));
      await tap(tester, find.text('原盤夫妻立命').last);
      final text = await copyChartText(tester);
      expect(text, contains('多胞胎：第 3 胎，原盤夫妻立極（手動指定）'));
      expect(text, contains('命宮：$fuqiZhi；'));
      await openTool(tester, '儲存命盤');
      await tap(tester, find.text('確定儲存'));
      expect(memoryData.records.length, 2);
      expect(memoryData.records.map((r) => r['twinOrder']).toSet(), {1, 3});
      expect(memoryData.records.map((r) => r['id']).toSet().length, 2);
    });
  });

  group('1600–2600 年', () {
    testWidgets('開啟古人命盤會把超出壽限的今年改回出生年，仍可保存', (tester) async {
      memoryData.records.add({
        'id': 'ancient',
        'name': '古例',
        'date': '1600-01-01',
        'time': '12:00',
        'gender': '男',
        'place': '',
        'year': 2026
      });
      await start(tester);
      await openTool(tester, '命盤庫（');
      await tap(tester, find.text('古例'));
      final text = await copyChartText(tester);
      expect(text, contains('公曆：1600-01-01'));
      expect(text, contains('【運限】1599年'));
      expect(tester.takeException(), isNull);
      expect(
          LibraryData.record({
            'date': '1600-01-01',
            'time': '12:00',
            'gender': '男',
            'year': 1599
          })['year'],
          1599);
    });

    test('引擎拒絕國曆超界與不存在日期，不讓 DateTime 自動改成別天', () {
      for (final d in [
        [1599, 12, 31],
        [2601, 1, 1],
        [1700, 2, 29],
        [2600, 2, 30]
      ]) {
        expect(() => zw.chartFromSolar(d[0], d[1], d[2], 12, 0, '男'),
            throwsArgumentError);
      }
    });

    test('命盤庫、連結、事件接受 1600–2600，超出範圍拒絕；命盤文字註明曆法', () {
      final rec = {'time': '12:00', 'gender': '女'};
      expect(LibraryData.record({...rec, 'date': '1600-01-01'})['date'],
          '1600-01-01');
      expect(LibraryData.record({...rec, 'date': '2600-12-31'})['date'],
          '2600-12-31');
      expect(() => LibraryData.record({...rec, 'date': '1599-12-31'}),
          throwsFormatException);
      expect(() => LibraryData.record({...rec, 'date': '2601-01-01'}),
          throwsFormatException);
      expect(
          parseChartLink(const ChartLink(
                      date: '1700-03-01', time: '00:30', gender: '女')
                  .link())
              .date,
          '1700-03-01');
      expect(
          () => parseChartLink(
              const ChartLink(date: '2601-01-01', time: '00:30', gender: '女')
                  .link()),
          throwsFormatException);
      final old = zw.chartFromSolar(1700, 3, 1, 0, 30, '女');
      expect(chartText(old), contains('曆法：前推格里曆、UTC+8 現代農曆回推'));
      expect(chartText(zw.chartFromSolar(1990, 7, 12, 4, 56, '男')),
          isNot(contains('曆法：')));
      // 農曆→國曆在擴充年代可來回
      final s = zw.solarFromLunar(1700, 1, 1);
      final back = zw.chartFromSolar(s.year, s.month, s.day, 12, 0, '男').lunar;
      expect([back.year, back.month, back.day], [1700, 1, 1]);
    });
  });

  group('自訂星曜與亮度名稱', () {
    test('兩組「病符」分開存；別名只換顯示，命盤文字寫「別名〔原名〕」，排盤結果不變', () {
      final before = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      DisplayNames.apply({
        'displayNames': {
          'boshi:病符': '病氣',
          'suiqian:病符': '病',
          'brightness:廟': '入廟',
          'brightness:旺': '一二三四五六七八九'
        }
      });
      expect(DisplayNames.name('boshi', '病符'), '病氣');
      expect(DisplayNames.name('suiqian', '病符'), '病');
      expect(DisplayNames.name('brightness', '旺'), '旺'); // 超過 8 字不收
      final after = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      expect(after.palaces.map((p) => p.brightness).toList(),
          before.palaces.map((p) => p.brightness).toList());
      expect(chartText(after), contains('七殺(入廟〔廟〕)'));
    });

    testWidgets('顯示設定改亮度名稱並儲存：設定寫入、盤面與命盤文字跟著換；恢復預設清空', (tester) async {
      await start(tester);
      await openTool(tester, '顯示設定');
      await tap(tester, find.text('亮度分級'));
      await tester.enterText(find.widgetWithText(TextFormField, '廟'), '入廟');
      await tap(tester, find.text('儲存名稱並預覽'));
      expect(memoryData.settings['displayNames'], {'brightness:廟': '入廟'});
      await closeSheet(tester);
      expect(find.textContaining('入廟', findRichText: true), findsWidgets);
      expect(await copyChartText(tester), contains('(入廟〔廟〕)'));
      await openTool(tester, '顯示設定');
      await tap(tester, find.text('恢復全部預設名稱'));
      expect(memoryData.settings['displayNames'], isEmpty);
    });
  });
}
