import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/annotation.dart';
import 'package:ziwei/bazi.dart' as bz;
import 'package:ziwei/board_style.dart' show focusSet;
import 'package:ziwei/chart_type.dart';
import 'package:ziwei/dial_chart_ui.dart';
import 'package:ziwei/extra.dart' as ex;
import 'package:ziwei/flying_painter.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';
import 'package:ziwei/ziwei.dart' as zw;

import 'ui_helpers.dart';

const device = MethodChannel('tw.dageng.ziwei/device');
const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
late Directory directory;
LibraryData memoryData = LibraryData();
late WidgetTester activeTester;
final calls = <MethodCall>[];
String backupText = '';

Finder field(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label);
Future<void> settle(WidgetTester tester) async {
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pumpAndSettle();
}

Future<void> start(WidgetTester tester) async {
  activeTester = tester;
  await tester.binding.setSurfaceSize(const Size(430, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ZiweiApp(
    loadLibrary: () async => LibraryData.fromJson(
        jsonDecode(jsonEncode(memoryData.toJson())) as Map),
    saveLibrary: (data) async {
      memoryData =
          LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map);
    },
  ));
  for (var i = 0; i < 15; i++) {
    await settle(tester);
    if (find.text('財運').evaluate().isNotEmpty) break;
  }
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settle(tester);
}

Future<LibraryData> stored() async =>
    LibraryData.fromJson(jsonDecode(jsonEncode(memoryData.toJson())) as Map);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    rootBundle.clear();
    calls.clear();
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2});
    directory = await Directory.systemTemp.createTemp('ziwei-feature-ui-');
    backupText = LibraryData(records: [
      {
        'id': 'imported',
        'name': '乙同學',
        'date': '1992-03-01',
        'time': '10:00',
        'gender': '女',
        'year': 2026,
        'place': ''
      }
    ]).backup();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, (call) async => directory.path);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(device, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'readBackup':
          return backupText;
        case 'saveText':
        case 'savePdf':
        case 'playVideo':
        case 'chooseVideoFolder':
          return true;
        case 'timeZones':
          return ['Asia/Taipei', 'America/New_York', 'Europe/London'];
        case 'timeZoneOffset':
          return -240;
        case 'searchCities':
          return [
            {
              'name': 'New York · United States',
              'longitude': -74.006,
              'latitude': 40.71,
              'country': 'US'
            }
          ];
      }
      return null;
    });
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProvider, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(device, null);
    await directory.delete(recursive: true);
  });

  testWidgets('命盤姓名分類備註、搜尋、備份與合併還原可操作', (tester) async {
    await start(tester);
    await openTool(tester, '命盤庫（');
    await tap(tester, find.text('儲存目前命盤'));
    await tester.enterText(field('姓名／稱呼 *'), '甲同學');
    await tester.enterText(field('關係（選填）'), '朋友');
    await tester.enterText(field('分類名稱 *'), '測試');
    await tester.enterText(field('備註事項（選填）'), '工作案例');
    await tap(tester, find.text('確定儲存'));
    expect((await stored()).records.single['name'], '甲同學');
    expect((await stored()).records.single['notes'], '工作案例');
    await tap(tester, find.text('匯出完整備份'));
    final exported =
        calls.lastWhere((c) => c.method == 'saveText').arguments as Map;
    expect(
        LibraryData.parseBackup(exported['text'] as String)
            .records
            .single['category'],
        '測試');
    await tap(tester, find.text('選檔還原'));
    expect(find.text('還原預覽'), findsOneWidget);
    await tap(tester, find.text('確認合併還原'));
    expect((await stored()).records.length, 2);
    await tester.enterText(field('搜尋姓名、關係、分類、標籤、備註或生日'), '乙同學');
    await settle(tester);
    expect(
        find.descendant(of: find.byType(ListTile), matching: find.text('乙同學')),
        findsOneWidget);
    expect(find.text('甲同學'), findsNothing);
    backupText = '{';
    await tap(tester, find.text('選檔還原'));
    expect((await stored()).records.length, 2);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('農曆輸入可選閏月並對應正確國曆', (tester) async {
    await start(tester);
    await openBirthForm(tester);
    await tap(tester, find.text('農曆輸入'));
    await tester.enterText(field('農曆年（1599–2600）'), '2023');
    await settle(tester);
    // 生辰表單也有胎次的 DropdownButton<int>，只找農曆對話框裡的
    final inDialog = find.descendant(of: find.byType(AlertDialog), matching: find.byType(DropdownButton<int>));
    await tap(tester, inDialog.first);
    await tap(tester, find.text('2 月').last);
    await tap(tester, find.byType(CheckboxListTile));
    await tap(tester, inDialog.last);
    await tap(tester, find.text('20 日').last);
    expect(find.textContaining('2023-04-10'), findsOneWidget);
    await tap(tester, find.text('套用生日'));
    expect(find.text('2023-04-10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('全文搜尋定位分節，收藏、已讀、筆記與播放時間會保留', (tester) async {
    await start(tester);
    await tap(tester, find.byTooltip('教材全文搜尋'));
    await tester.enterText(field('搜尋星曜、宮位、課程或逐字稿'), '合作 陌生人');
    await settle(tester);
    await tap(tester, find.textContaining('合作對象：太歲入卦與適用前提').first);
    await tap(tester, find.text('標記已讀').first);
    await tap(tester, find.byTooltip('收藏分節').first);
    await tap(tester, find.text('筆記').first);
    await tester.enterText(field('我的筆記'), '先確認是否長期熟識');
    await tap(tester, find.text('儲存'));
    final row = (await stored()).learning['section:26:33:24'] as Map;
    expect(row['read'], isTrue);
    expect(row['favorite'], isTrue);
    expect(row['note'], '先確認是否長期熟識');
    await tap(tester, find.text('播放 33:24').first);
    final played =
        calls.lastWhere((c) => c.method == 'playVideo').arguments as Map;
    expect(played['episode'], 26);
    expect(played['seconds'], 2004);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('事件式定盤可儲存事件並列出候選證據', (tester) async {
    await start(tester);
    await openTool(tester, '定盤');
    await tap(tester, find.text('以人生事件驗證時辰'));
    await tap(tester, find.text('新增事件'));
    await tester.enterText(field('事件名稱'), '工作轉換');
    await tester.enterText(field('發生年份'), '2016');
    await tap(tester, find.text('儲存'));
    expect((await stored()).events.single['year'], 2016);
    await tap(tester, find.text('比較候選時辰'));
    for (var i = 0; i < 12 && find.text('時辰候選與事件證據').evaluate().isEmpty; i++) {
      await settle(tester);
    }
    expect(find.text('時辰候選與事件證據'), findsOneWidget);
    expect(find.byType(ExpansionTile), findsNWidgets(13));
    await tap(tester, find.byType(ExpansionTile).first);
    expect(find.textContaining('三代論'), findsWidgets);
    await tap(tester, find.text('儲存這份判讀').first);
    await tester.enterText(field('判斷依據與待查事項'), '待核對實際工作年份');
    await tap(tester, find.text('儲存'));
    expect((await stored()).assessments.single['note'], '待核對實際工作年份');
    Navigator.of(tester.element(find.text('時辰候選與事件證據'))).pop();
    await settle(tester);
    Navigator.of(tester.element(find.text('定盤：人生事件驗證'))).pop();
    await settle(tester);
    await openTool(tester, '命盤庫（');
    await tap(tester, find.text('儲存目前命盤'));
    await tester.enterText(field('姓名／稱呼 *'), '事件案例');
    await tap(tester, find.text('確定儲存'));
    final saved = await stored();
    expect(saved.events.single['profile'], saved.records.single['id']);
    expect(saved.assessments.single['profile'], saved.records.single['id']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('雙向合盤、飛星與轉宮介面可操作', (tester) async {
    await start(tester);
    await openTool(tester, '合盤');
    await tap(tester, find.text('帶入我的盤'));
    expect(find.text('雙盤並排（可左右滑動）'), findsOneWidget);
    expect(find.text('反向：我在對方盤中的位置'), findsOneWidget);
    expect(find.textContaining('對方年柱 己巳'), findsOneWidget);
    Navigator.of(tester.element(find.text('合盤（太歲入卦）'))).pop();
    await settle(tester);
    await openTool(tester, '飛星');
    expect(find.text('飛出：本宮起的四化'), findsOneWidget);
    expect(find.textContaining('化祿：太陽'), findsOneWidget);
    expect(find.textContaining('→ 兄弟'), findsWidgets);
    await tap(tester, find.text('清除飛星與自化高亮'));
    // 0.42.0 起選單的「轉宮」改為「六親借宮立極」；轉宮查詢改由宮位詳情的「以此宮轉宮」進入
    await tester.longPress(find.text('父母').first); // 長按宮位開詳情
    await settle(tester);
    await tap(tester, find.text('以此宮轉宮'));
    expect(find.textContaining('父母之疾厄'), findsOneWidget);
    await tap(tester, find.text('在盤面標示位置'));
    expect(find.textContaining('標示：'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('本盤格局總覽：吉凶分組、宮位篩選並跳到宮位詳情', (tester) async {
    await start(tester);
    await openTool(tester, '本盤格局總覽');
    expect(find.text('本盤格局總覽'), findsOneWidget);
    expect(find.textContaining('吉格（'), findsOneWidget);
    expect(find.textContaining('凶格（'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('po-kind-凶')));
    expect(find.textContaining('吉格（'), findsNothing);
    expect(find.textContaining('凶格（'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('po-kind-all')));
    final palaceChip = find.byWidgetPredicate((w) => w is FilterChip && '${w.key}'.contains('po-palace-')).first;
    await tap(tester, palaceChip);
    final before = find.text('看這一宮').evaluate().length;
    expect(before, greaterThan(0));
    await tap(tester, find.text('看這一宮').first);
    expect(find.text('本盤格局總覽'), findsNothing);
    expect(find.textContaining('宮干飛星／自化'), findsOneWidget); // 已開宮位詳情
    expect(tester.takeException(), isNull);
  });

  testWidgets('全部格局一覽：成立條件文字、出處、本盤成立與未成立篩選、搜尋（N8）', (tester) async {
    await start(tester);
    await openTool(tester, '本盤格局總覽');
    expect(find.text('成立條件（全部符合才算）'), findsWidgets, reason: '總覽每條格局附成立條件');
    await tap(tester, find.byKey(const ValueKey('po-catalog')));
    expect(find.text('全部格局一覽'), findsOneWidget);
    Iterable<String> statuses() => find
        .byWidgetPredicate((w) => w is Text && '${w.key}'.contains('pc-status-'))
        .evaluate()
        .map((e) => (e.widget as Text).data ?? '');
    final all = statuses().length;
    expect(all, greaterThanOrEqualTo(68));
    await tap(tester, find.byKey(const ValueKey('pc-hit')));
    expect(statuses(), isNotEmpty);
    expect(statuses().every((t) => t.startsWith('✓ 本盤成立：')), isTrue);
    final hit = statuses().length;
    await tap(tester, find.byKey(const ValueKey('pc-miss')));
    expect(statuses().every((t) => t == '本盤未成立' || t.startsWith('已停用')), isTrue);
    expect(statuses().length, all - hit);
    await tap(tester, find.byKey(const ValueKey('pc-all')));
    await tester.enterText(find.byKey(const ValueKey('pc-search')), '祿逢沖破');
    await tester.pump();
    expect(find.byKey(const ValueKey('pc-item-lu_feng_chong_po')), findsOneWidget);
    expect(statuses().length, 1);
    expect(find.text('・三方四正有沖破（化忌、地空、地劫任一）'), findsOneWidget);
    expect(find.textContaining('ch11-26'), findsWidgets, reason: '列出講義出處');
    expect(tester.takeException(), isNull);
  });

  testWidgets('真太陽時校正步驟：有出生地時提示旁可看逐步換算（N8）', (tester) async {
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2}, records: [
      {'id': 'r1', 'name': '台北盤', 'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'year': 2026, 'place': '台北'}
    ]);
    await start(tester);
    expect(find.byKey(const ValueKey('solar-steps-btn')), findsNothing, reason: '沒選出生地時沒有步驟');
    await openTool(tester, '命盤庫（');
    await tap(tester, find.textContaining('台北盤').first);
    expect(find.byKey(const ValueKey('solar-steps-btn')), findsWidgets);
    await tap(tester, find.byKey(const ValueKey('solar-steps-btn')).first);
    expect(find.text('真太陽時怎麼算'), findsOneWidget);
    expect(find.textContaining('1. 出生地鐘錶時間：1990-07-12 04:56（台北），當地時區 UTC+8'), findsOneWidget);
    expect(find.textContaining('UTC+8 的標準經線是東經 120.00°'), findsOneWidget);
    expect(find.textContaining('均時差：'), findsOneWidget);
    expect(find.textContaining('真太陽時 04:56，屬寅時（與鐘錶時間同一時辰）'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('夏令時一鍵切換與中國 1988-04-10..16 分歧週提醒', (tester) async {
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2}, records: [
      {'id': 'dst1', 'name': '北京夏令', 'date': '1988-06-01', 'time': '12:00', 'gender': '男', 'place': '北京'},
      {'id': 'dst2', 'name': '北京邊界', 'date': '1988-04-12', 'time': '12:00', 'gender': '男', 'place': '北京'},
    ]);
    await start(tester);
    await openTool(tester, '命盤庫（');
    await tap(tester, find.textContaining('北京夏令').first);
    expect(find.textContaining('日光節約 −60.0'), findsWidgets);
    expect(find.byKey(const ValueKey('dst-toggle-btn')), findsWidgets);
    await tap(tester, find.byKey(const ValueKey('dst-toggle-btn')).first);
    expect(find.textContaining('已略過夏令時'), findsWidgets);
    expect(find.textContaining('日光節約'), findsNothing);
    await tap(tester, find.byKey(const ValueKey('dst-toggle-btn')).first);
    expect(find.textContaining('日光節約 −60.0'), findsWidgets);

    await openTool(tester, '命盤庫（');
    await tap(tester, find.textContaining('北京邊界').first);
    expect(find.textContaining('1988/4/10–16'), findsWidgets);
    await tap(tester, find.byKey(const ValueKey('dst-toggle-btn')).first);
    expect(find.textContaining('日光節約 −60.0'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('功能選單：分析分段、跨組找功能、轉宮查詢與完整報告入口', (tester) async {
    await start(tester);
    await tap(tester, find.text('分析').last);
    expect(find.text('🔀 飛星與宮位'), findsOneWidget);
    expect(find.text('⏱ 時辰與定盤'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('tool-search')), '備份');
    await settle(tester);
    expect(find.textContaining('找到 4 項'), findsOneWidget);
    for (final t in ['備份狀態', '完整備份', '密碼加密備份', '還原備份']) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
    expect(find.textContaining('我的・💾 備份與還原'), findsWidgets);
    await tester.enterText(find.byKey(const ValueKey('tool-search')), '轉宮');
    await settle(tester);
    expect(find.text('六親借宮立極'), findsOneWidget);
    await tap(tester, find.text('轉宮查詢'));
    expect(find.textContaining('父母之疾厄'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('完整報告匯出：預選目前命盤並勾選全部主題', (tester) async {
    await start(tester);
    await openTool(tester, '儲存命盤');
    await tester.enterText(field('姓名／稱呼 *'), '報告測試');
    await tap(tester, find.text('確定儲存'));
    await openTool(tester, '完整報告匯出');
    final topicCount = ((jsonDecode(File('assets/topics.json').readAsStringSync()) as Map)['topics'] as List).length;
    expect(find.text('自選章節整合報告'), findsWidgets);
    expect(find.text('流年主題（已選 $topicCount 項）'), findsOneWidget, reason: '完整報告應預先勾選全部主題');
    expect(find.textContaining('報告測試'), findsWidgets, reason: '應預選目前命盤');
    expect(tester.takeException(), isNull);
  });

  testWidgets('自訂出生地可保存並校正，報告匯出會傳完整內容', (tester) async {
    await start(tester);
    await openBirthForm(tester);
    await tap(tester, find.text('搜尋／自訂出生地'));
    await tap(tester, find.text('手動新增出生地'));
    await tester.enterText(field('名稱'), '紐約');
    await tester.enterText(field('經度（東經正數、西經負數）'), '-74.006');
    await tester.enterText(field('手動 UTC 時差（小時，可留空）'), '-4');
    await tap(tester, find.text('儲存出生地'));
    expect((await stored()).places.single['offsetMinutes'], -240);
    Navigator.of(tester.element(find.text('出生地搜尋與自訂'))).pop();
    await settle(tester);
    expect(find.textContaining('時區校正'), findsOneWidget);
    await tap(tester, find.text('財運'));
    await tap(tester, find.text('匯出文字'));
    final text =
        calls.lastWhere((c) => c.method == 'saveText').arguments as Map;
    expect(text['mime'], 'text/plain');
    expect(text['text'], contains('流年財帛'));
    expect(text['text'], contains('本命財帛'));
    await tap(tester, find.text('儲存 PDF'));
    final pdf = calls.lastWhere((c) => c.method == 'savePdf').arguments as Map;
    expect(pdf['name'], 'ziwei-wealth-2026.pdf');
    expect(pdf['text'], contains('門派'));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('摘要列有儲存鈕，分類可自建並記住', (tester) async {
    await start(tester);
    expect(find.text('儲存'), findsOneWidget);
    await tap(tester, find.text('儲存'));
    await tester.enterText(field('姓名／稱呼 *'), '乙');
    await tap(tester, find.text('新增分類'));
    await tester.enterText(find.byType(TextField).last, '讀書會');
    await tap(tester, find.text('建立'));
    await tap(tester, find.text('確定儲存'));
    final saved = await stored();
    expect(saved.records.single['category'], '讀書會');
    expect(saved.settings['customCategories'], ['讀書會']);
    expect(find.text('已存'), findsOneWidget);
    // 已存過再按：編輯同一筆，不會多一筆
    await tap(tester, find.text('已存'));
    expect(find.text('讀書會'), findsWidgets);
    expect(find.text('伴侶'), findsOneWidget);
    await tap(tester, find.text('確定儲存'));
    expect((await stored()).records.length, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('占卦紀錄可存分類、組別、標籤並篩選', (tester) async {
    await start(tester);
    await openTool(tester, '紫微占卦');
    await tester.enterText(find.byKey(const ValueKey('zg-question')), '這筆投資會賺嗎');
    await tap(tester, find.byKey(const ValueKey('zg-topic-income')));
    await tap(tester, find.byKey(const ValueKey('zg-zodiac-兔')));
    await tap(tester, find.byKey(const ValueKey('zg-cast')));
    await settle(tester);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('zg-save')), 300, scrollable: find.byType(Scrollable).first);
    await settle(tester);
    await tap(tester, find.byKey(const ValueKey('zg-save')));
    await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('投資求財')));
    await tap(tester, find.text('新增組別'));
    await tester.enterText(find.byType(TextField).last, '2026 換工作');
    await tap(tester, find.text('建立'));
    await tester.enterText(field('新增標籤'), '面試, 重要');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);
    await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('應驗')));
    await tap(tester, find.text('確定儲存'));
    final d = (await stored()).divinations.single;
    expect(d['category'], '投資求財');
    expect(d['group'], '2026 換工作');
    expect(d['tags'], ['面試', '重要']);
    expect(d['outcome'], '應驗');
    expect(d['v'], 2);
    expect(d['method'], 'zodiac');
    expect(d['input'], '兔');
    expect(d['topicId'], 'income');
    expect((await stored()).settings['divinationGroups'], ['2026 換工作']);
    expect(find.text('已存入占卦紀錄（點此修改）'), findsOneWidget);
    await tap(tester, find.byTooltip('占卦紀錄庫'));
    expect(find.text('占卦紀錄庫（1）'), findsOneWidget);
    expect(find.text('2026 換工作（1）'), findsOneWidget);
    expect(find.textContaining('應驗率 100%'), findsOneWidget);
    await tap(tester, find.text('#面試'));
    expect(find.text('共 1 筆・已回饋 1 筆，應驗率 100%'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '找不到的字');
    await settle(tester);
    expect(find.text('沒有符合條件的紀錄'), findsOneWidget);
    expect(LibraryData.parseBackup((await stored()).backup()).divinations.length, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('出生地搜尋可輸入英文地名', (tester) async {
    expect(ex.placeMatches('高雄', 'Kaohsiung'), isTrue);
    expect(ex.placeMatches('台北', 'TAI PEI'), isTrue);
    expect(ex.placeMatches('西安', "Xi'an"), isTrue);
    expect(ex.placeMatches('香港', 'Hong Kong, China'), isTrue);
    expect(ex.placeMatches('台中', 'Taiwan'), isTrue);
    expect(ex.placeMatches('北京', 'Taiwan'), isFalse);
    await start(tester);
    await openBirthForm(tester);
    await tap(tester, find.text('搜尋／自訂出生地'));
    await tester.enterText(field('城市名稱（中文或英文，可加國家）'), 'kaohsiung');
    await settle(tester);
    final tiles = find.byType(ListTile);
    expect(find.descendant(of: tiles, matching: find.text('高雄')), findsOneWidget);
    expect(find.descendant(of: tiles, matching: find.text('台北')), findsNothing);
    await tap(tester, find.descendant(of: tiles, matching: find.text('高雄')));
    expect(find.textContaining('高雄'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('載入自訂時區的命盤會取得出生當日時差後重新排盤', (tester) async {
    final previousErrorHandler = FlutterError.onError;
    FlutterErrorDetails? captured;
    FlutterError.onError = (details) {
      captured = details;
      previousErrorHandler?.call(details);
    };
    memoryData = LibraryData.fromJson({
      'places': [
        {
          'id': 'ny',
          'name': '紐約',
          'longitude': -74.006,
          'zone': 'America/New_York'
        }
      ],
      'records': [
        {
          'id': 'ny-profile',
          'name': '紐約案例',
          'date': '1990-07-12',
          'time': '12:00',
          'gender': '男',
          'place': 'ny'
        }
      ],
    });
    await start(tester);
    await openTool(tester, '命盤庫（');
    await tap(tester, find.text('紐約案例'));
    final request =
        calls.lastWhere((c) => c.method == 'timeZoneOffset').arguments as Map;
    expect(request['zone'], 'America/New_York');
    expect(request['year'], 1990);
    expect(request['month'], 7);
    expect(request['day'], 12);
    expect(request['hour'], 12);
    expect(find.textContaining('真太陽時'), findsOneWidget);
    expect(find.textContaining('時區校正'), findsOneWidget);
    expect(find.textContaining('時區無法計算'), findsNothing);
    final error = tester.takeException();
    FlutterError.onError = previousErrorHandler;
    expect(error, isNull, reason: captured?.toString());
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('盤面：每宮歲數與方位開關、完整盤預設開啟、全螢幕看盤', (tester) async {
    await start(tester);
    expect(find.byKey(const ValueKey('ages-流年-0')), findsNothing);
    expect(find.byKey(const ValueKey('dir-6')), findsNothing);
    await tap(tester, find.byTooltip('門派設定'));
    await tap(tester, find.byKey(const ValueKey('palace-ages-switch')));
    expect(memoryData.settings['showPalaceAges'], isTrue);
    expect(memoryData.settings['showDirections'], isNot(isTrue));
    await tap(tester, find.descendant(of: find.byKey(const ValueKey('board-density')), matching: find.text('完整')));
    expect(memoryData.settings['showDirections'], isTrue);
    Navigator.of(tester.element(find.text('門派設定'))).pop();
    await settle(tester);
    expect(find.byKey(const ValueKey('ages-流年-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('ages-小限-11')), findsOneWidget);
    expect(find.text('正南方'), findsOneWidget);
    expect(find.text('東\n偏\n北'), findsOneWidget);

    await tap(tester, find.byKey(const ValueKey('board-fullscreen-btn')));
    expect(find.byKey(const ValueKey('board-fullscreen')), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('正南方'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('board-fullscreen-btn')));
    expect(find.byKey(const ValueKey('board-fullscreen')), findsNothing);
    expect(find.byType(AppBar), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('盤面模式一鍵切換、自化箭頭、顯示設定分頁（盤面字級、雜曜分組、自化顯示）', (tester) async {
    await start(tester);
    final mode = find.byKey(const ValueKey('board-mode'));
    await tap(tester, find.descendant(of: mode, matching: find.text('自化')));
    expect(memoryData.settings['boardMode'], 'zihua');
    expect(memoryData.settings['selfHuaDisplay'], 'arrow');
    expect(find.byKey(const ValueKey('self-hua-arrows')), findsOneWidget);
    expect(find.byKey(const ValueKey('self-hua-legend')), findsOneWidget);
    expect(find.textContaining('自化忌'), findsNothing, reason: '箭頭模式不再標宮名旁徽章');
    await tap(tester, find.descendant(of: mode, matching: find.text('教學')));
    expect(find.byKey(const ValueKey('self-hua-arrows')), findsNothing);
    expect((memoryData.settings['boardFont'] as Map)['main'], 1.3);
    await tap(tester, find.descendant(of: mode, matching: find.text('三合')));
    expect(memoryData.settings['showPalaceAges'], isTrue);
    expect(find.byKey(const ValueKey('ages-流年-0')), findsOneWidget);

    await openTool(tester, '顯示設定');
    await tap(tester, find.byKey(const ValueKey('ds-tab-font')));
    await tap(tester, find.descendant(of: find.byKey(const ValueKey('board-font-main')), matching: find.text('大')));
    expect((memoryData.settings['boardFont'] as Map)['main'], 1.15);
    await tap(tester, find.byKey(const ValueKey('ds-tab-items')));
    await tap(tester, find.byKey(const ValueKey('star-group-misc')));
    expect(memoryData.settings['hiddenStarGroups'], ['misc']);
    await tap(tester, find.byKey(const ValueKey('ds-tab-hua')));
    await tap(tester, find.descendant(of: find.byKey(const ValueKey('self-hua-display')), matching: find.text('宮格邊緣箭頭')));
    expect(memoryData.settings['selfHuaDisplay'], 'arrow');
    await tap(tester, find.byKey(const ValueKey('self-hua-style-badge')));
    expect(memoryData.settings['selfHuaBadgeStyle'], 'badge');
    await tap(tester, find.byKey(const ValueKey('ds-tab-rules')));
    expect(find.byKey(const ValueKey('ds-open-school')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('八字整合：中宮起運與日主、大限分頁的八字大運、命盤資料十神藏干大運', (tester) async {
    await start(tester);
    final l = bz.baziLuck(zw.chartFromSolar(1990, 7, 12, 4, 56, '男'));
    expect(find.text(bz.baziLuckText(zw.chartFromSolar(1990, 7, 12, 4, 56, '男'))), findsOneWidget, reason: '中宮起運');
    expect(find.text(bz.dayStrengthText(zw.chartFromSolar(1990, 7, 12, 4, 56, '男'))), findsOneWidget, reason: '中宮日主強弱');
    expect(find.byKey(const ValueKey('bazi-luck-row')), findsNothing);
    await periodTab(tester, '大限');
    await settle(tester);
    expect(find.byKey(const ValueKey('bazi-luck-row')), findsOneWidget);
    expect(find.byKey(const ValueKey('bazi-luck-9')), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('bazi-luck-2')));
    expect(find.text('${l.yearAt(2)}'), findsWidgets, reason: '點大運跳到該步起始年');

    await tap(tester, find.text('紫微斗數命盤'));
    for (final k in ['十神', '藏干', '起運', '大運', '日主']) {
      expect(find.text(k), findsWidgets, reason: k);
    }
    expect(find.textContaining('計分：'), findsOneWidget);
    expect(find.textContaining('${bz.gz(l.pillars[0])} ${l.ageAt(0)}・'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('雙人看盤：從分析選單開啟，左邊是目前命盤、右邊從命盤庫選', (tester) async {
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2}, records: [
      {'id': 'r1', 'name': '乙同學', 'date': '1992-03-01', 'time': '10:00', 'gender': '女', 'year': 2026, 'place': ''}
    ]);
    await start(tester);
    await openTool(tester, '雙人看盤');
    expect(find.byKey(const ValueKey('dual-board-0')), findsOneWidget);
    expect(find.text('目前命盤'), findsWidgets);
    await tap(tester, find.byKey(const ValueKey('dual-pick-1')));
    await tap(tester, find.text('乙同學'));
    await tester.scrollUntilVisible(find.byKey(const ValueKey('dual-board-1')), 300);
    expect(find.byKey(const ValueKey('dual-board-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('宮位飛入與人物入盤：從分析選單開啟，加入的對象與人物存進命盤庫設定', (tester) async {
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2}, records: [
      {'id': 'r1', 'name': '乙同學', 'date': '1992-03-01', 'time': '10:00', 'gender': '女', 'year': 2026, 'place': '', 'relationship': '配偶'}
    ]);
    await start(tester);
    await openTool(tester, '宮位飛入');
    expect(find.text('宮位飛入'), findsWidgets);
    await tap(tester, find.byKey(const ValueKey('cross-add')));
    await tap(tester, find.byKey(const ValueKey('rel-pick-r1')));
    await tap(tester, find.byKey(const ValueKey('rel-pick-done')));
    expect(find.text('乙同學（伴侶）'), findsOneWidget);
    expect(memoryData.settings['relationCrossTargets'], ['r1']);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await openTool(tester, '人物入盤');
    expect(find.byKey(const ValueKey('people-board')), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('people-add')));
    await tap(tester, find.byKey(const ValueKey('rel-pick-r1')));
    await tap(tester, find.byKey(const ValueKey('rel-pick-done')));
    expect(find.byKey(const ValueKey('people-chip-r1')), findsOneWidget);
    final people = memoryData.settings['relationPeople'] as Map;
    expect(people.values.single, ['r1']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('畫筆標註：未存檔先畫、存檔後帶入，畫線框文字、擦除、復原，筆跡隨命盤存並在雙人看盤顯示', (tester) async {
    await start(tester);
    List annos() =>
        ((memoryData.records.firstOrNull?['annotations'] as Map?)?['strokes'] as List?) ?? const [];
    final layer = find.byKey(const ValueKey('annotation-input'));
    expect(layer, findsNothing);
    // 畫筆／縮放列在盤面下方，不壓在宮格上
    final boardRect = tester.getRect(find.byKey(const ValueKey('board-zoom')));
    for (final k in ['board-draw-btn', 'zoom-in', 'zoom-out', 'board-fullscreen-btn']) {
      expect(tester.getRect(find.byKey(ValueKey(k))).top, greaterThanOrEqualTo(boardRect.bottom), reason: '$k 不應壓在宮格上');
    }
    await tap(tester, find.byKey(const ValueKey('board-draw-btn')));
    expect(find.byKey(const ValueKey('annotation-toolbar')), findsOneWidget);
    expect(find.textContaining('這張盤還沒儲存'), findsOneWidget);
    await tester.ensureVisible(layer);
    await tester.timedDrag(layer, const Offset(80, 30), const Duration(milliseconds: 300));
    await settle(tester);

    // 儲存命盤後，未存檔時畫的那一筆寫進紀錄
    await openTool(tester, '儲存命盤');
    await tester.enterText(field('姓名／稱呼 *'), '畫筆測試');
    await tap(tester, find.text('確定儲存'));
    await settle(tester);
    expect(annos().length, 1);
    expect((annos().single as Map)['k'], 'pen');

    if (find.byKey(const ValueKey('annotation-toolbar')).evaluate().isEmpty) {
      await tap(tester, find.byKey(const ValueKey('board-draw-btn')));
    }
    await tap(tester, find.byKey(const ValueKey('anno-tool-rect')));
    await tester.ensureVisible(layer);
    await tester.timedDrag(layer, const Offset(60, 60), const Duration(milliseconds: 300));
    await settle(tester);
    expect(annos().map((e) => (e as Map)['k']), ['pen', 'rect']);

    await tap(tester, find.byKey(const ValueKey('anno-tool-text')));
    await tester.ensureVisible(layer);
    await tester.tap(layer);
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('anno-text-field')), '換工作');
    await tap(tester, find.byKey(const ValueKey('anno-text-ok')));
    expect((annos().last as Map)['t'], '換工作');

    await tap(tester, find.byKey(const ValueKey('anno-undo')));
    expect(annos().length, 2, reason: '復原拿掉文字');
    await tap(tester, find.byKey(const ValueKey('anno-redo')));
    expect(annos().length, 3);

    // 橡皮擦：點在盤面中央，擦掉最上層的那一筆（文字也從中央起寫）
    await tap(tester, find.byKey(const ValueKey('anno-tool-erase')));
    await tester.ensureVisible(layer);
    await tester.tap(layer);
    await settle(tester);
    expect(annos().map((e) => (e as Map)['k']), ['pen', 'rect']);

    await tap(tester, find.byKey(const ValueKey('anno-done')));
    expect(find.byKey(const ValueKey('annotation-toolbar')), findsNothing);
    expect(find.byKey(const ValueKey('annotation-input')), findsNothing, reason: '結束畫筆後回到點宮位');
    await tap(tester, find.byKey(const ValueKey('board-anno-visible')));
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget, reason: '筆跡可隱藏（分享圖也不帶）');
    await tap(tester, find.byKey(const ValueKey('board-anno-visible')));

    await openTool(tester, '雙人看盤');
    expect(find.byKey(const ValueKey('dual-annotations')), findsOneWidget, reason: '雙人看盤顯示已存筆跡');
    expect(tester.takeException(), isNull);
  });

  testWidgets('畫筆進階：飛化箭頭吸附宮位、印章序號、文字字級底色、雷射筆不存檔、選取移動改色、圖層、只用觸控筆', (tester) async {
    await start(tester);
    Map? annoMap() => memoryData.records.firstOrNull?['annotations'] as Map?;
    List annos() => (annoMap()?['strokes'] as List?) ?? const [];
    await tap(tester, find.byKey(const ValueKey('board-draw-btn')));
    await openTool(tester, '儲存命盤');
    await tester.enterText(field('姓名／稱呼 *'), '畫筆進階');
    await tap(tester, find.text('確定儲存'));
    await settle(tester);
    // 等「已儲存」提示收起，不擋住畫筆鍵
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    if (find.byKey(const ValueKey('annotation-toolbar')).evaluate().isEmpty) {
      await tap(tester, find.byKey(const ValueKey('board-draw-btn')));
    }
    final layer = find.byKey(const ValueKey('annotation-input'));
    Future<Offset> cell(int c, int r) async {
      await tester.ensureVisible(layer);
      await tester.pump();
      final rc = tester.getRect(layer);
      return rc.topLeft + Offset(rc.width * (c + 0.5) / 4, rc.height * (r + 0.5) / 4);
    }

    // 飛化箭頭：選「忌」，從左上宮拖到右下宮，吸附在兩宮中心、顏色跟四化
    await tap(tester, find.byKey(const ValueKey('anno-tool-fly')));
    await tap(tester, find.byKey(const ValueKey('anno-hua-忌')));
    var from = await cell(0, 0);
    await tester.timedDragFrom(from + const Offset(6, 4), (await cell(3, 3)) - from, const Duration(milliseconds: 300));
    await settle(tester);
    final fly = annos().last as Map;
    expect([fly['k'], fly['t'], fly['c']], ['fly', '忌', '#d83b01']);
    expect(fly['p'], [[0.125, 0.125], [0.875, 0.875]]);
    // 從中宮開始拉不成立
    from = await cell(1, 1);
    await tester.timedDragFrom(from, const Offset(80, 0), const Duration(milliseconds: 300));
    await settle(tester);
    expect(annos(), hasLength(1));

    // 印章：序號自動遞增，也可換成符號
    await tap(tester, find.byKey(const ValueKey('anno-tool-stamp')));
    await tester.tapAt(await cell(1, 0));
    await settle(tester);
    await tester.tapAt(await cell(2, 0));
    await settle(tester);
    expect(annos().where((e) => e['k'] == 'stamp').map((e) => e['t']), ['1', '2']);
    await tap(tester, find.byKey(const ValueKey('anno-stamp-✓')));
    await tester.tapAt(await cell(3, 0));
    await settle(tester);
    expect((annos().last as Map)['t'], '✓');

    // 文字：特大字＋底色
    await tap(tester, find.byKey(const ValueKey('anno-tool-text')));
    await tap(tester, find.byKey(const ValueKey('anno-size-特大')));
    await tester.tapAt(await cell(0, 1));
    await settle(tester);
    await tester.enterText(find.byKey(const ValueKey('anno-text-field')), '重點');
    await tap(tester, find.byKey(const ValueKey('anno-text-ok')));
    final txt = annos().last as Map;
    expect([txt['t'], txt['f'], txt['b']], ['重點', 0.07, true]);

    // 雷射筆：畫完看得到、不存檔，約 2 秒後淡掉
    final before = annos().length;
    await tap(tester, find.byKey(const ValueKey('anno-tool-laser')));
    await tester.timedDragFrom(await cell(0, 2), const Offset(60, 20), const Duration(milliseconds: 200));
    await tester.pump();
    AnnotationPainter painter() => tester
        .widget<CustomPaint>(find.descendant(of: layer, matching: find.byType(CustomPaint)))
        .painter as AnnotationPainter;
    expect(painter().laser, hasLength(1));
    expect(painter().laserAlpha, 1);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(painter().laserAlpha, inExclusiveRange(0, 1), reason: '停留 1.2 秒後開始淡出');
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    expect(painter().laser, isEmpty);
    expect(annos(), hasLength(before), reason: '雷射筆不存檔');

    // 選取：拖曳序號 1 往下移、改顏色、刪除
    await tap(tester, find.byKey(const ValueKey('anno-tool-select')));
    final idx = annos().indexWhere((e) => e['t'] == '1');
    final y0 = ((annos()[idx]['p'] as List).first as List)[1] as num;
    await tester.timedDragFrom(await cell(1, 0), const Offset(0, 40), const Duration(milliseconds: 300));
    await settle(tester);
    expect(((annos()[idx]['p'] as List).first as List)[1] as num, greaterThan(y0), reason: '拖曳移動');
    expect(find.byKey(const ValueKey('anno-sel-delete')), findsOneWidget);
    await tap(tester, find.byKey(ValueKey('anno-color-${annotationColors[1].toRadixString(16)}')));
    expect(annos()[idx]['c'], '#1565c0', reason: '選取後改顏色');
    await tap(tester, find.byKey(const ValueKey('anno-sel-delete')));
    expect(annos().where((e) => e['t'] == '1'), isEmpty);

    // 圖層：新增「流年」，新筆畫在這一層；隱藏、刪除（連同該層筆跡）
    await tap(tester, find.byKey(const ValueKey('anno-layer-add')));
    await tester.enterText(find.byKey(const ValueKey('anno-layer-name')), '流年');
    await tap(tester, find.byKey(const ValueKey('anno-layer-name-ok')));
    expect(annoMap()!['layers'], [{'n': '圖層 1'}, {'n': '流年'}]);
    await tap(tester, find.byKey(const ValueKey('anno-tool-rect')));
    await tester.timedDragFrom(await cell(3, 1), const Offset(30, 30), const Duration(milliseconds: 300));
    await settle(tester);
    expect((annos().last as Map)['l'], 1);
    await tap(tester, find.byKey(const ValueKey('anno-layer-eye-1')));
    expect(annoMap()!['layers'], [{'n': '圖層 1'}, {'n': '流年', 'h': true}]);
    await tap(tester, find.byKey(const ValueKey('anno-layer-delete')));
    await tap(tester, find.byKey(const ValueKey('anno-layer-delete-ok')));
    expect(annoMap()!.containsKey('layers'), isFalse);
    expect(annos().where((e) => e['l'] == 1), isEmpty);

    // 只用觸控筆：手指拖曳不畫，觸控筆才畫；設定存在本機
    await tap(tester, find.byKey(const ValueKey('anno-stylus')));
    expect(memoryData.settings['annoStylusOnly'], isTrue);
    await tap(tester, find.byKey(const ValueKey('anno-tool-pen')));
    final n0 = annos().length;
    await tester.timedDragFrom(await cell(0, 3), const Offset(60, -20), const Duration(milliseconds: 300));
    await settle(tester);
    expect(annos(), hasLength(n0), reason: '手指不畫線');
    final g = await tester.startGesture(await cell(0, 3), kind: PointerDeviceKind.stylus);
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(10, -3));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await settle(tester);
    expect(annos(), hasLength(n0 + 1), reason: '觸控筆畫線');
    expect(LibraryData.shareableSettings(memoryData.settings).containsKey('annoStylusOnly'), isFalse, reason: '不跟著備份');
    await tap(tester, find.byKey(const ValueKey('anno-stylus')));
    expect(memoryData.settings['annoStylusOnly'], isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('畫筆標註：分享視窗可選帶筆跡，未存檔切換到不同已存盤不外洩', (tester) async {
    memoryData = LibraryData(
      settings: {'leap': '本月', 'leapRuleVersion': 2},
      records: [
        {'id': 'empty-rec', 'name': '空盤測試', 'date': '1992-03-01', 'time': '10:00', 'gender': '女', 'year': 2026, 'place': ''},
      ],
    );
    await start(tester);
    await tap(tester, find.byKey(const ValueKey('board-draw-btn')));
    final layer = find.byKey(const ValueKey('annotation-input'));
    await tester.ensureVisible(layer);
    await tester.timedDrag(layer, const Offset(80, 30), const Duration(milliseconds: 300));
    await settle(tester);
    await tap(tester, find.byKey(const ValueKey('anno-done')));

    await openTool(tester, '分享命盤圖');
    expect(find.byKey(const ValueKey('share-with-annotations')), findsOneWidget);
    expect(find.byKey(const ValueKey('share-anno-privacy-hint')), findsNothing);
    // 隱私遮罩＋附上筆跡：提示手寫內容不會被遮住
    await tap(tester, find.text('隱私遮罩模式'));
    expect(find.byKey(const ValueKey('share-anno-privacy-hint')), findsOneWidget);
    // 高解析長圖：也可帶筆跡；隱私遮罩時浮水印停用
    await tap(tester, find.text('高解析長圖'));
    expect(find.byKey(const ValueKey('share-with-annotations')), findsOneWidget);
    expect(find.byKey(const ValueKey('share-anno-privacy-hint')), findsOneWidget);
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('share-watermark'))).onChanged, isNull);
    await tap(tester, find.text('隱私遮罩模式'));
    expect(find.byKey(const ValueKey('share-anno-privacy-hint')), findsNothing);
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('share-watermark'))).onChanged, isNotNull);
    await tap(tester, find.byKey(const ValueKey('share-with-annotations')));
    expect(tester.widget<SwitchListTile>(find.byKey(const ValueKey('share-with-annotations'))).value, isFalse);
    await tap(tester, find.text('取消'));

    await openTool(tester, '命盤庫（');
    await tap(tester, find.text('空盤測試'));
    final emptyRec = (await stored()).records.firstWhere((r) => r['id'] == 'empty-rec');
    expect(emptyRec['annotations'], isNull);
    expect(find.byKey(const ValueKey('board-anno-visible')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('影片播放回傳秒數並自動帶入記一筆', (tester) async {
    Object videoReply = {'played': true, 'seconds': 215, 'wantNote': true};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(device, (call) async {
      calls.add(call);
      if (call.method == 'playVideo') return videoReply;
      return null;
    });
    await start(tester);
    await openTool(tester, '課程');
    await tap(tester, find.textContaining('第 12 節').first);
    await settle(tester);
    await tap(tester, find.textContaining('播放 ').first);
    expect(find.text('第 12 集　記一筆'), findsOneWidget);
    expect(find.text('03:35'), findsOneWidget);
    await tap(tester, find.text('取消'));

    videoReply = {'played': true, 'seconds': 405, 'wantNote': false};
    await tap(tester, find.textContaining('播放 ').first);
    expect(find.text('第 12 集　記一筆'), findsNothing);
    await tap(tester, find.text('記一筆').first);
    expect(find.text('06:45'), findsOneWidget);
    await tap(tester, find.text('取消'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('盤面版型可切換為傳統直書並記住設定', (tester) async {
    await start(tester);
    final bar = find.byKey(const ValueKey('board-layout-bar'));
    expect(bar, findsOneWidget);
    await tap(tester, find.descendant(of: bar, matching: find.text('傳統')));
    expect(memoryData.settings['boardLayout'], 'traditional');
    expect(find.byKey(const ValueKey('trad-cell-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('trad-cell-11')), findsOneWidget);
    expect(find.byKey(const ValueKey('trad-center-legend')), findsOneWidget);
    expect(find.byKey(const ValueKey('center-bazi')), findsOneWidget);
    expect(find.textContaining('流年:'), findsWidgets);
    expect(find.textContaining('小限:'), findsWidgets);
    expect(find.text('身宮'), findsOneWidget);

    await tap(tester, find.descendant(of: bar, matching: find.text('現代')));
    expect(memoryData.settings['boardLayout'], 'classic');
    expect(find.byKey(const ValueKey('trad-cell-0')), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('命盤選單：盤式、格局數、匿名、快速定位；圖層開關寫入設定', (tester) async {
    await start(tester);
    // 圖層：左右、昌曲、生年寫進 hiddenStarGroups，再點還原
    for (final k in ['zuoyou', 'changqu', 'birthHua']) {
      await tap(tester, find.byKey(ValueKey('layer-$k')));
    }
    expect((memoryData.settings['hiddenStarGroups'] as List).toSet(), {'birthHua', 'changqu', 'zuoyou'});
    expect(find.text('左輔'), findsNothing);
    expect(find.text('文昌'), findsNothing);
    for (final k in ['zuoyou', 'changqu', 'birthHua']) {
      await tap(tester, find.byKey(ValueKey('layer-$k')));
    }
    expect(memoryData.settings['hiddenStarGroups'], isEmpty);
    await tap(tester, find.byKey(const ValueKey('layer-selfHua')));
    expect(memoryData.settings['selfHuaDisplay'], 'arrow');
    await tap(tester, find.byKey(const ValueKey('layer-selfHua')));
    expect(memoryData.settings['selfHuaDisplay'], 'badge');

    await tap(tester, find.byKey(const ValueKey('chart-menu-btn')));
    expect(find.text('命盤截圖'), findsOneWidget);
    expect(find.text('另存為新命例'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d+ 格$')), findsOneWidget);
    await tap(tester, find.descendant(of: find.byKey(const ValueKey('cm-chart-mode')), matching: find.text('地盤')));
    expect(memoryData.settings['chartMode'], '地盤');
    await tap(tester, find.descendant(of: find.byKey(const ValueKey('cm-chart-mode')), matching: find.text('天盤')));
    expect(memoryData.settings['chartMode'], '天盤');
    await tester.ensureVisible(find.byKey(const ValueKey('cm-privacy')));
    await tap(tester, find.byKey(const ValueKey('cm-privacy')));
    expect(find.text('****-**-**'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('cm-privacy')));
    await tester.ensureVisible(find.byKey(const ValueKey('cm-jump-1')));
    await tap(tester, find.byKey(const ValueKey('cm-jump-1')));
    final now = DateTime.now();
    final l = zw.toLunar(now.year, now.month, now.day);
    expect(find.text('${l.isLeap ? '閏' : ''}${l.month}月'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
  testWidgets('撥盤：換年干、命宮、生月即時重排，找同盤型可載入，還原回原盤', (tester) async {
    await start(tester);
    expect(find.text('1990-07-12'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('dial-btn')));
    final panel = find.byKey(const ValueKey('dial-panel'));
    expect(panel, findsOneWidget);
    String label() => (tester.widget<DialPanel>(find.byType(DialPanel))).type.label;
    expect(label(), startsWith('庚午年・男'));
    await tap(tester, find.byKey(const ValueKey('dial-gan-7'))); // 辛
    expect(label(), startsWith('辛未年・男'));
    expect(find.text('1990-07-12'), findsNothing);
    await tap(tester, find.byKey(const ValueKey('dial-zhi-5'))); // 巳
    await tap(tester, find.byKey(const ValueKey('dial-month-5')));
    await tap(tester, find.byKey(const ValueKey('dial-ming-10'))); // 命宮戌
    final t = tester.widget<DialPanel>(find.byType(DialPanel)).type;
    expect(t.mingIndex, 10);
    expect(t.month, 5);
    expect(t.hourZhi, 8); // 五月命宮戌 → 申時
    // 只在這個局排得到的紫微位置可點；點一個可點的
    final z = ChartType.ziweiDays(t.bureau).keys.firstWhere((k) => k != t.ziweiIndex);
    await tap(tester, find.byKey(ValueKey('dial-ziwei-$z')));
    expect(tester.widget<DialPanel>(find.byType(DialPanel)).type.ziweiIndex, z);

    await tap(tester, find.byKey(const ValueKey('dial-find-same')));
    final count = tester.widget<Text>(find.byKey(const ValueKey('same-count'))).data!;
    expect(RegExp(r'共 (\d+) 筆').firstMatch(count)!.group(1), isNot('0'));
    expect(find.textContaining('（目前的盤）'), findsOneWidget);
    final before = tester.widget<DialPanel>(find.byType(DialPanel)).type;
    await tap(tester, find.byType(ListTile).at(1));
    expect(tester.widget<DialPanel>(find.byType(DialPanel)).type, before); // 載入同盤型的另一筆，盤型不變

    await tap(tester, find.byKey(const ValueKey('dial-restore')));
    expect(find.byKey(const ValueKey('dial-panel')), findsNothing);
    expect(find.text('1990-07-12'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('共盤：命盤選單、撥盤面板、命盤庫與找同盤型都標出同盤型的人', (tester) async {
    final t = ChartType.of(zw.chartFromSolar(1990, 7, 12, 4, 56, '男')); // 預設生辰
    final hits = findSameType(t, fromYear: 1900, toYear: 2100).where((h) => h.dateText != '1990-07-12').take(2).toList();
    String hm(h) => '${h.hour.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}';
    memoryData = LibraryData(settings: {'leapRuleVersion': 2}, records: [
      for (var i = 0; i < 2; i++)
        {'id': 's$i', 'name': i == 0 ? '共盤甲' : '共盤乙', 'date': hits[i].dateText, 'time': hm(hits[i]), 'gender': '男', 'place': ''},
      {'id': 'x', 'name': '不同盤', 'date': '1970-01-01', 'time': '12:00', 'gender': '男', 'place': ''},
      {'id': 'u', 'name': '時辰不詳', 'date': hits[0].dateText, 'time': hm(hits[0]), 'gender': '男', 'place': '', 'hourUnknown': true},
    ]);
    await start(tester);
    expect(find.text('1990-07-12'), findsOneWidget);

    await tap(tester, find.byKey(const ValueKey('chart-menu-btn')));
    expect(find.descendant(of: find.byKey(const ValueKey('cm-shared')), matching: find.text('2 人')), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('cm-shared')));
    expect(find.byKey(const ValueKey('shared-s0')), findsOneWidget);
    expect(find.byKey(const ValueKey('shared-s1')), findsOneWidget);
    expect(find.byKey(const ValueKey('shared-x')), findsNothing);
    expect(find.byKey(const ValueKey('shared-u')), findsNothing); // 時辰不詳不列入
    expect(find.textContaining(RegExp('三台八座恩光天貴(也相同|不同)')), findsNWidgets(2));
    await tap(tester, find.byKey(const ValueKey('shared-find-births')));
    expect(find.textContaining('★ 共盤甲'), findsOneWidget);
    expect(find.textContaining('★ 共盤乙'), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const ValueKey('same-count')))).pop();
    await settle(tester);

    await tap(tester, find.byKey(const ValueKey('dial-btn')));
    expect(find.text('命盤庫共盤 2 人'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('dial-shared')));
    await tap(tester, find.byKey(const ValueKey('shared-s1')));
    expect(find.text(hits[1].dateText), findsWidgets); // 載入共盤乙
    await tap(tester, find.byKey(const ValueKey('dial-close')));

    await openTool(tester, '命盤庫（');
    expect(find.byKey(const ValueKey('rec-shared-s0')), findsOneWidget);
    expect(find.byKey(const ValueKey('rec-shared-s1')), findsOneWidget);
    expect(find.byKey(const ValueKey('rec-shared-x')), findsNothing);
    expect(find.text('共盤 2'), findsNWidgets(2));
    expect(find.text('只看共盤（1 組）'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('rec-shared-only')));
    expect(find.text('不同盤'), findsNothing);
    expect(find.text('共盤甲'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('rec-shared-only')));
    expect(find.text('不同盤'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('rec-shared-s0')));
    expect(find.byKey(const ValueKey('rec-type-filter')), findsOneWidget);
    expect(find.textContaining('盤型：${t.label}'), findsOneWidget);
    expect(find.text('不同盤'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('四化篩選與向心長線：盤旁切換寫入設定，自化箭頭與星曜四化標籤跟著變', (tester) async {
    await start(tester);
    SelfHuaArrowPainter? painter() {
      final f = find.descendant(of: find.byKey(const ValueKey('self-hua-arrows')), matching: find.byType(CustomPaint));
      return f.evaluate().isEmpty ? null : tester.widget<CustomPaint>(f.first).painter as SelfHuaArrowPainter?;
    }

    expect(find.byKey(const ValueKey('hua-filter-忌')), findsOneWidget);
    // 自化箭頭關閉時不出現「向心長線」
    if (painter() == null) await tap(tester, find.byKey(const ValueKey('layer-selfHua')));
    expect(painter(), isNotNull);
    expect(find.byKey(const ValueKey('layer-selfHuaLong')), findsOneWidget);
    expect(painter()!.longCentripetal, isFalse);
    await tap(tester, find.byKey(const ValueKey('layer-selfHuaLong')));
    expect(memoryData.settings['selfHuaLong'], isTrue);
    expect(painter()!.longCentripetal, isTrue);
    expect(find.text('自化：往外離心；向心由對宮穿過中宮'), findsOneWidget);

    // 盤面上的「忌」字（星曜四化小標籤；盤旁「忌」篩選鈕本身恆有一個）
    int jiCount() => find.text('忌', findRichText: true).evaluate().length;
    final before = jiCount();
    expect(before, greaterThan(1));
    await tap(tester, find.byKey(const ValueKey('hua-filter-忌')));
    await tap(tester, find.byKey(const ValueKey('hua-filter-權')));
    expect(memoryData.settings['hiddenHua'], ['權', '忌']);
    expect(painter()!.hiddenHua, {'權', '忌'});
    expect(jiCount(), lessThan(before));
    await tap(tester, find.byKey(const ValueKey('hua-filter-忌')));
    await tap(tester, find.byKey(const ValueKey('hua-filter-權')));
    expect(memoryData.settings['hiddenHua'], isEmpty);

    await tap(tester, find.byKey(const ValueKey('layer-selfHua'))); // 改回徽章
    expect(find.byKey(const ValueKey('layer-selfHuaLong')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('投影上課模式：全螢幕、自動遮生辰、可只顯示歲數，離開後恢復', (tester) async {
    await start(tester);
    Finder has(String t) => find.textContaining(t, findRichText: true);
    expect(has('1990-07-12  04:56'), findsWidgets);
    await tap(tester, find.byKey(const ValueKey('chart-menu-btn')));
    await tester.ensureVisible(find.byKey(const ValueKey('cm-projector')));
    await tap(tester, find.byKey(const ValueKey('cm-projector')));
    expect(find.byKey(const ValueKey('board-fullscreen')), findsOneWidget);
    expect(find.byKey(const ValueKey('projector-bar')), findsOneWidget);
    expect(has('1990-07-12'), findsNothing);
    expect(has('****-**-**'), findsWidgets);
    expect(has('虛歲'), findsWidgets); // 流年一行本來就有虛歲
    final ageRowsBefore = has('年齡').evaluate().length;
    await tap(tester, find.byKey(const ValueKey('projector-age-only')));
    expect(memoryData.settings['projectorAgeOnly'], isTrue);
    expect(has('****-**-**'), findsNothing);
    expect(has('年齡').evaluate().length, greaterThan(ageRowsBefore));
    await tap(tester, find.byKey(const ValueKey('projector-exit')));
    expect(find.byKey(const ValueKey('board-fullscreen')), findsNothing);
    expect(find.byKey(const ValueKey('projector-bar')), findsNothing);
    expect(has('1990-07-12  04:56'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('逐步揭露盤面：宮名→主星→四化→輔煞→運限，可上一步、全部打開與結束', (tester) async {
    await start(tester);
    final cells = find.byWidgetPredicate((w) => w is Positioned && '${w.key}'.startsWith("[<'cell-"));
    int onBoard(String t) => find.descendant(of: cells, matching: find.textContaining(t, findRichText: true)).evaluate().length;
    expect(cells, findsNWidgets(12));
    expect(onBoard('紫微'), greaterThan(0));
    await tap(tester, find.byKey(const ValueKey('chart-menu-btn')));
    await tester.ensureVisible(find.byKey(const ValueKey('cm-reveal')));
    await tap(tester, find.byKey(const ValueKey('cm-reveal')));
    expect(find.byKey(const ValueKey('reveal-bar')), findsOneWidget);
    expect(find.text('逐步揭露 1/5・宮名'), findsOneWidget);
    expect(onBoard('命宮'), greaterThan(0));
    expect(onBoard('紫微'), 0);
    expect(onBoard('空宮'), 0);
    expect(onBoard('祿存'), 0);
    await tap(tester, find.byKey(const ValueKey('reveal-next')));
    expect(onBoard('紫微'), greaterThan(0));
    expect(onBoard('忌'), 0);
    await tap(tester, find.byKey(const ValueKey('reveal-next')));
    expect(find.text('逐步揭露 3/5・四化'), findsOneWidget);
    expect(onBoard('忌'), greaterThan(0));
    expect(onBoard('祿存'), 0);
    await tap(tester, find.byKey(const ValueKey('reveal-next')));
    expect(onBoard('祿存'), greaterThan(0));
    await tap(tester, find.byKey(const ValueKey('reveal-prev')));
    expect(onBoard('祿存'), 0);
    await tap(tester, find.byKey(const ValueKey('reveal-all')));
    expect(find.text('逐步揭露 5/5・運限'), findsOneWidget);
    expect(onBoard('祿存'), greaterThan(0));
    await tap(tester, find.byKey(const ValueKey('reveal-end')));
    expect(find.byKey(const ValueKey('reveal-bar')), findsNothing);
    expect(onBoard('紫微'), greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('自訂十干四化：門派設定逐干改祿權科忌，盤面重排，可恢復預設', (tester) async {
    await start(tester);
    await tap(tester, find.byTooltip('門派設定'));
    final row = find.byKey(const ValueKey('custom-sihua-庚'));
    await tester.ensureVisible(row);
    expect(find.descendant(of: row, matching: find.text('太陽祿、武曲權、天同科、天相忌')), findsOneWidget);
    await tap(tester, row);
    await tap(tester, find.byKey(const ValueKey('custom-sihua-pick-2')));
    await tap(tester, find.text('太陰').last);
    await tap(tester, find.byKey(const ValueKey('custom-sihua-pick-3')));
    await tap(tester, find.text('天同').last);
    await tap(tester, find.byKey(const ValueKey('custom-sihua-save')));
    expect(memoryData.settings['customSihua'], '庚:太陽,武曲,太陰,天同');
    expect(find.descendant(of: row, matching: find.text('太陽祿、武曲權、太陰科、天同忌')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('已自訂')), findsOneWidget);
    // 四顆星重複時不能套用
    await tap(tester, row);
    await tap(tester, find.byKey(const ValueKey('custom-sihua-pick-0')));
    await tap(tester, find.text('武曲').last);
    expect(find.text('四顆星不能重複'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('custom-sihua-save'))).onPressed, isNull);
    await tap(tester, find.byKey(const ValueKey('custom-sihua-reset')));
    expect(memoryData.settings['customSihua'], '');
    expect(find.descendant(of: row, matching: find.text('太陽祿、武曲權、天同科、天相忌')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('講解步驟：記下目前畫面、開始講解逐步切換、結束，步驟存在命盤紀錄', (tester) async {
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2}, records: [
      {
        'id': 'r1', 'name': '甲同學', 'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'year': 2026, 'place': '',
        'lessonSteps': [
          {'note': '先看命宮', 'palace': 6, 'year': 2026},
          {'note': '只看主星', 'palace': 2, 'year': 2025, 'reveal': 1},
        ],
      }
    ]);
    await start(tester);
    final cells = find.byWidgetPredicate((w) => w is Positioned && '${w.key}'.startsWith("[<'cell-"));
    int onBoard(String t) => find.descendant(of: cells, matching: find.textContaining(t, findRichText: true)).evaluate().length;
    List steps() => memoryData.records.single['lessonSteps'] as List;

    await tap(tester, find.byKey(const ValueKey('chart-menu-btn')));
    await tester.ensureVisible(find.byKey(const ValueKey('cm-lesson')));
    expect(find.descendant(of: find.byKey(const ValueKey('cm-lesson')), matching: find.text('2 步')), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('cm-lesson')));
    expect(find.byKey(const ValueKey('lesson-step-1')), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('lesson-add')));
    await tester.enterText(find.byKey(const ValueKey('lesson-note-field')), '第三步講稿');
    await tap(tester, find.byKey(const ValueKey('lesson-note-ok')));
    expect(steps().length, 3);
    expect((steps().last as Map)['note'], '第三步講稿');
    expect(find.byKey(const ValueKey('lesson-step-2')), findsOneWidget);

    await tap(tester, find.byKey(const ValueKey('lesson-play')));
    expect(find.byKey(const ValueKey('lesson-bar')), findsOneWidget);
    expect(find.text('講解 1/3'), findsOneWidget);
    expect(find.text('先看命宮'), findsOneWidget);
    expect(onBoard('祿存'), greaterThan(0));
    await tap(tester, find.byKey(const ValueKey('lesson-next')));
    expect(find.text('講解 2/3'), findsOneWidget);
    expect(find.text('只看主星'), findsOneWidget);
    expect(onBoard('紫微'), greaterThan(0));
    expect(onBoard('祿存'), 0, reason: '這一步揭露到主星');
    expect(find.byKey(const ValueKey('reveal-bar')), findsNothing, reason: '講解中不另顯示揭露列');
    await tap(tester, find.byKey(const ValueKey('lesson-prev')));
    expect(find.text('講解 1/3'), findsOneWidget);
    expect(onBoard('祿存'), greaterThan(0));
    await tap(tester, find.byKey(const ValueKey('lesson-end')));
    expect(find.byKey(const ValueKey('lesson-bar')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('筆跡回放與講解步驟自動回放新圖層開關', (tester) async {
    memoryData = LibraryData(settings: {'leap': '本月', 'leapRuleVersion': 2}, records: [
      {
        'id': 'r1',
        'name': '甲同學',
        'date': '1990-07-12',
        'time': '04:56',
        'gender': '男',
        'year': 2026,
        'place': '',
        'annotations': {
          'v': 1,
          'layers': [
            {'n': '圖層 1'},
            {'n': '大限', 'h': true},
          ],
          'strokes': [
            {'k': 'pen', 'c': '#d32f2f', 'w': 0.007, 'p': [[0.1, 0.1], [0.3, 0.3]], 'at': 0, 'du': 300},
            {'k': 'line', 'c': '#1565c0', 'w': 0.007, 'p': [[0.2, 0.2], [0.8, 0.2]], 'l': 1, 'at': 400, 'du': 300},
          ],
        },
        'lessonSteps': [
          {'note': '第一步只看圖層1', 'palace': 6, 'year': 2026, 'hidden': [1]},
          {'note': '第二步打開大限圖層', 'palace': 2, 'year': 2026, 'hidden': []},
        ],
      }
    ]);
    await start(tester);
    await openTool(tester, '命盤庫（');
    await tap(tester, find.text('甲同學'));
    ScaffoldMessenger.of(tester.element(find.byKey(const ValueKey('board-draw-btn')))).clearSnackBars();
    await tester.pumpAndSettle();

    // 1. 直接從盤面工具列啟動筆跡回放
    await tap(tester, find.byKey(const ValueKey('board-anno-replay')));
    expect(find.byKey(const ValueKey('anno-replay-bar')), findsOneWidget);
    expect(find.byKey(const ValueKey('anno-replay-status')), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('anno-replay-prev')));
    expect(find.textContaining('0/1 筆'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('anno-replay-next')));
    expect(find.textContaining('1/1 筆'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('anno-replay-close')));
    expect(find.byKey(const ValueKey('anno-replay-bar')), findsNothing);

    // 2. 開啟「切步時自動回放新圖層筆跡」後播放講解步驟
    await tap(tester, find.byKey(const ValueKey('chart-menu-btn')));
    await tester.ensureVisible(find.byKey(const ValueKey('cm-lesson')));
    await tap(tester, find.byKey(const ValueKey('cm-lesson')));
    await tap(tester, find.byKey(const ValueKey('lesson-auto-replay')));
    expect(memoryData.settings['lessonAutoReplay'], isTrue);
    await tap(tester, find.byKey(const ValueKey('lesson-play')));
    expect(find.byKey(const ValueKey('anno-replay-bar')), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('lesson-next')));
    // 第二步只新打開圖層 1（共 1 筆動畫筆跡），原本圖層 0 維持靜態底圖
    expect(find.byKey(const ValueKey('anno-replay-bar')), findsOneWidget);
    expect(find.textContaining('/1 筆'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('lesson-end')));
    expect(find.byKey(const ValueKey('anno-replay-bar')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('聚焦遮罩：開啟後點宮位，本宮、三方四正、夾宮、暗合以外的宮調暗', (tester) async {
    await start(tester);
    // 宮格內最外層的 Opacity（調暗用）
    int dimmed() => [
          for (var i = 0; i < 12; i++)
            if (tester
                    .widget<Opacity>(find.descendant(of: find.byKey(ValueKey('cell-$i')), matching: find.byType(Opacity)).first)
                    .opacity <
                1)
              i
        ].length;

    expect(find.byKey(const ValueKey('layer-focus')), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('cell-2')));
    expect(dimmed(), 0, reason: '聚焦遮罩預設關閉');
    await tap(tester, find.byKey(const ValueKey('layer-focus')));
    expect(memoryData.settings['focusMask'], isTrue);
    expect(dimmed(), 12 - focusSet(2).length);
    expect(focusSet(2), {2, 8, 6, 10, 1, 3, 11}); // 寅：本宮、對宮申、三方午戌、夾宮丑卯、暗合亥
    await tap(tester, find.byKey(const ValueKey('layer-focus')));
    expect(memoryData.settings['focusMask'], isFalse);
    expect(dimmed(), 0);
    expect(tester.takeException(), isNull);
  });
}
