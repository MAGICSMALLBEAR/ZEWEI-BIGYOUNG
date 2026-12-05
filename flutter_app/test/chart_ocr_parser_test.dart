import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/ai_providers.dart';
import 'package:ziwei/chart_ocr_parser.dart';
import 'package:ziwei/chart_ocr_ui.dart';
import 'package:ziwei/image_prep.dart';
import 'package:ziwei/shensha.dart' as ss;
import 'package:ziwei/voice_birth_parser.dart';
import 'package:ziwei/ziwei.dart' as zw;

/// 用本 App 排盤後，仿他家軟體中宮的寫法產生文字
String centerText(int y, int m, int d, int h, int min, String g, {bool lunarGzOnly = false}) {
  final c = zw.chartFromSolar(y, m, d, h, min, g);
  final l = c.lunar;
  final lunarYear = lunarGzOnly ? '${c.yearGz}年' : '${l.year}年';
  final yy = c.yearGan.isEven ? '陽' : '陰';
  return '姓名：測試\n'
      '陽曆：$y年$m月$d日 ${h.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}\n'
      '農曆：$lunarYear${l.isLeap ? '閏' : ''}${ChartOcrParser.lunarMonthName(l.month)}${ChartOcrParser.lunarDayName(l.day)} ${zw.zhiChars[c.hourZhiIndex]}時\n'
      '$yy$g　${c.bureau}\n'
      '命主：${ss.mingZhu(c)}　身主：${ss.shenZhu(c)}\n'
      '命宮：${c.ming.gan}${c.ming.zhi}';
}

void main() {
  group('ChartOcrParser 欄位讀取', () {
    test('典型中宮文字：國曆、農曆、時辰、性別、五行局、命主身主', () {
      final r = ChartOcrParser.parse(centerText(1990, 7, 12, 4, 56, '男'));
      expect(r.solar!.value, DateTime(1990, 7, 12));
      expect(r.clock!.value, (4, 56));
      expect(r.hourZhi!.value, 2); // 寅
      expect(r.gender!.value, '男');
      expect(r.gender!.inferred, isFalse);
      expect(r.yinYang, '陽');
      expect(r.lunar!.value.year, 1990);
      expect(r.bureau, isNotNull);
      expect(r.mingZhu, isNotNull);
      expect(r.shenZhu, isNotNull);
      expect(r.mingZhi, isNotNull);
      expect(r.name, '測試');
    });

    test('全形數字、簡體字與民國年', () {
      final r = ChartOcrParser.parse('国历：民国７９年７月１２日　０４：５６　坤造');
      expect(r.solar!.value, DateTime(1990, 7, 12));
      expect(r.clock!.value, (4, 56));
      expect(r.gender!.value, '女');
    });

    test('宮名「子女」不會讓性別被判成女', () {
      final r = ChartOcrParser.parse('國曆 1990/7/12 04:56 乾造\n子女宮 天機 太陰\n夫妻宮');
      expect(r.gender!.value, '男');
      final none = ChartOcrParser.parse('國曆 1990/7/12 04:56\n子女宮 天機');
      expect(none.gender, isNull, reason: '只有宮名裡的女字，不能推測性別');
    });

    test('性別寫法互相矛盾時不猜', () {
      final r = ChartOcrParser.parse('國曆 1990/7/12 乾造 女命');
      expect(r.gender, isNull);
      expect(r.notes.join(), contains('矛盾'));
    });

    test('「太陽」「太陰」後面接男女字不算陰陽男女', () {
      final r = ChartOcrParser.parse('國曆 1990/7/12 太陰女');
      expect(r.yinYang, isNull);
    });

    test('只有時辰沒有分鐘；已誤認為巳、戍誤認為戌', () {
      expect(ChartOcrParser.parse('農曆 1990年五月二十日 已時').hourZhi!.value, 5);
      expect(ChartOcrParser.parse('農曆 1990年五月二十日 戍時').hourZhi!.value, 10);
      final r = ChartOcrParser.parse('農曆 1990年五月二十日 晚子時');
      expect(r.hourZhi!.value, 0);
      expect(r.lateZi, isTrue);
    });

    test('農曆寫法：正月、冬月、臘月、初十、廿三、閏月、干支年', () {
      OcrLunar l(String s) => ChartOcrParser.parse(s).lunar!.value;
      expect(l('農曆 1990年正月初十').month, 1);
      expect(l('農曆 1990年正月初十').day, 10);
      expect(l('農曆 1990年冬月廿三').month, 11);
      expect(l('農曆 1990年冬月廿三').day, 23);
      expect(l('農曆 1990年臘月三十').day, 30);
      final leap = l('農曆 庚午年閏五月十五日');
      expect(leap.leap, isTrue);
      expect(leap.year, isNull);
      expect(leap.yearGz, '庚午');
      expect(l('農曆：79年5月20日').year, 1990);
    });

    test('五行局數字寫法與無效局', () {
      expect(ChartOcrParser.parse('國曆 1990/7/12 水2局').bureau, '水二局');
      final bad = ChartOcrParser.parse('國曆 1990/7/12 水三局');
      expect(bad.bureau, isNull);
      expect(bad.notes.join(), contains('不是有效的五行局'));
    });
  });

  group('ChartOcrResolver 換算與驗證', () {
    test('完整中宮文字：國農曆相符、盤面驗證通過', () {
      final res = ChartOcrResolver.resolve(ChartOcrParser.parse(centerText(1990, 7, 12, 4, 56, '男')));
      expect(res.ready, isTrue);
      expect(res.hasErrors, isFalse, reason: res.checks.map((c) => c.message).join('\n'));
      expect(res.verified, isTrue);
      expect(res.date, DateTime(1990, 7, 12));
      expect((res.hour, res.minute), (4, 56));
    });

    test('多組生日來回驗證都通過', () {
      for (final (y, m, d, h, g) in [(1985, 10, 28, 15, '女'), (2001, 2, 3, 9, '男'), (1977, 12, 31, 0, '女'), (1966, 4, 18, 21, '男')]) {
        final res = ChartOcrResolver.resolve(ChartOcrParser.parse(centerText(y, m, d, h, 30, g)));
        expect(res.verified, isTrue, reason: '$y-$m-$d $h:30 $g\n${res.checks.map((c) => c.message).join('\n')}');
        expect(res.hasErrors, isFalse);
      }
    });

    test('國曆數字看錯：國農曆對不上會報錯', () {
      final text = centerText(1990, 7, 12, 4, 56, '男').replaceFirst('1990年7月12日', '1990年7月13日');
      final res = ChartOcrResolver.resolve(ChartOcrParser.parse(text));
      expect(res.hasErrors, isTrue);
      expect(res.checks.any((c) => c.title == '國農曆驗算' && c.level == OcrCheckLevel.error), isTrue);
    });

    test('只有干支年的農曆：依國曆定年', () {
      final res = ChartOcrResolver.resolve(ChartOcrParser.parse(centerText(1990, 7, 12, 4, 56, '男', lunarGzOnly: true)));
      expect(res.hasErrors, isFalse, reason: res.checks.map((c) => c.message).join('\n'));
      expect(res.checks.any((c) => c.message.contains('推定為 1990 年')), isTrue);
    });

    test('只有干支年、沒有國曆：無法定年要報錯', () {
      final res = ChartOcrResolver.resolve(ChartOcrParser.parse('農曆 庚午年五月二十日 寅時 乾造'));
      expect(res.date, isNull);
      expect(res.hasErrors, isTrue);
    });

    test('只有農曆：換算國曆', () {
      final res = ChartOcrResolver.resolve(ChartOcrParser.parse('農曆 1990年五月二十日 寅時 乾造'));
      final l = zw.toLunar(res.date!.year, res.date!.month, res.date!.day);
      expect((l.year, l.month, l.day), (1990, 5, 20));
      expect(res.hour, 4);
      expect(res.checks.any((c) => c.message.contains('只辨識到寅時')), isTrue);
    });

    test('時間與時辰不一致：採用截圖的時辰並提示', () {
      final res = ChartOcrResolver.resolve(ChartOcrParser.parse('國曆 1990/7/12 15:42 申時 女命'));
      expect((res.hour, res.minute), (15, 42), reason: '15:42 屬申時，一致時保留原時間');
      final res2 = ChartOcrResolver.resolve(ChartOcrParser.parse('國曆 1990/7/12 15:42 (酉時) 女命'));
      expect(res2.hour, 18);
      expect(res2.checks.any((c) => c.level == OcrCheckLevel.warn && c.message.contains('真太陽時')), isTrue);
    });

    test('單寫子時排當天 0 點，晚子時排 23 點', () {
      expect(ChartOcrResolver.resolve(ChartOcrParser.parse('國曆 1990/7/12 子時 男命')).hour, 0);
      expect(ChartOcrResolver.resolve(ChartOcrParser.parse('國曆 1990/7/12 晚子時 男命')).hour, 23);
    });

    test('不存在的閏月要報錯', () {
      final noLeap = [for (var m = 1; m <= 12; m++) m].firstWhere((m) => zw.leapMonthOf(1990) != m);
      final res = ChartOcrResolver.resolve(
          ChartOcrParser.parse('農曆 1990年閏$noLeap月初一 寅時 男命'));
      expect(res.checks.any((c) => c.title == '閏月' && c.level == OcrCheckLevel.error), isTrue);
    });

    test('沒有性別、沒有時辰：不填預設值', () {
      final res = ChartOcrResolver.resolve(ChartOcrParser.parse('國曆 1990/7/12'));
      expect(res.gender, isNull);
      expect(res.hour, isNull);
      expect(res.ready, isFalse);
      final picked = ChartOcrResolver.resolve(ChartOcrParser.parse('國曆 1990/7/12'), genderOverride: '女', hourZhiOverride: 3);
      expect(picked.ready, isTrue);
      expect(picked.hour, 6);
    });

    test('沒寫時辰時依盤面反推', () {
      final full = centerText(1990, 7, 12, 4, 56, '男');
      final noHour = full.replaceFirst(RegExp(r' \d\d:\d\d'), '').replaceFirst(RegExp(r' .時'), '');
      final r = ChartOcrParser.parse(noHour);
      expect(r.clock, isNull);
      expect(r.hourZhi, isNull);
      final res = ChartOcrResolver.resolve(r);
      expect(res.candidateZhi, contains(2));
    });

    test('時辰看錯：盤面不符並列出相符時辰', () {
      final text = centerText(1990, 7, 12, 4, 56, '男').replaceFirst('04:56', '08:56').replaceFirst('寅時', '辰時');
      final res = ChartOcrResolver.resolve(ChartOcrParser.parse(text));
      expect(res.verified, isFalse);
      expect(res.candidateZhi, contains(2));
      expect(res.checks.any((c) => c.title == '時辰反推'), isTrue);
    });

    test('門派差異：他家換年用立春時可辨識出來', () {
      // 2023 年正月初一（1/22）在立春（2/4）之前：1/30 出生兩種換年規則的年干支不同
      const school = zw.School(yearSwitch: '立春');
      final c = zw.chartFromSolar(2023, 1, 30, 10, 0, '男', school: school);
      expect(zw.chartFromSolar(2023, 1, 30, 10, 0, '男').yearGz, isNot(c.yearGz));
      final text = '國曆 2023/1/30 10:00 男命 ${c.yearGz}年 ${c.bureau} 命主：${ss.mingZhu(c)} 身主：${ss.shenZhu(c)}';
      final res = ChartOcrResolver.resolve(ChartOcrParser.parse(text));
      expect(res.verified, isFalse);
      expect(res.checks.any((x) => x.title == '門派差異' && x.message.contains('立春')), isTrue,
          reason: res.checks.map((x) => x.message).join('\n'));
      expect(ChartOcrResolver.resolve(ChartOcrParser.parse(text), school: school).verified, isTrue);
    });

    test('截圖漏了「閏」字：警告但不當成看錯', () {
      // 1990/7/12 是農曆閏五月二十
      final res = ChartOcrResolver.resolve(ChartOcrParser.parse('陽曆 1990/7/12 04:56 農曆 庚午年五月二十日 寅時 乾造'));
      final c = res.checks.firstWhere((x) => x.title == '國農曆驗算');
      expect(c.level, OcrCheckLevel.warn);
      expect(c.message, contains('少了「閏」字'));
      expect(res.date, DateTime(1990, 7, 12));
    });

    test('對話框範例文字與本 App 排盤一致', () {
      final res = ChartOcrResolver.resolve(ChartOcrParser.parse(ChartOcrImportDialog.sample));
      expect(res.verified, isTrue, reason: res.checks.map((x) => x.message).join('\n'));
      expect(res.hasErrors, isFalse);
    });
  });

  group('VoiceBirthParser 修正', () {
    test('「子女」不會被判成女', () {
      expect(VoiceBirthParser.parse('民國79年7月12日早上4點 我是看子女宮', preferredLang: 'zh').gender, '男');
    });

    test('單說子時排 0 點，夜子時排 23 點', () {
      expect(VoiceBirthParser.parse('1990年7月12日子時 男', preferredLang: 'zh').hour, 0);
      expect(VoiceBirthParser.parse('1990年7月12日夜子時 男', preferredLang: 'zh').hour, 23);
    });

    test('農曆閏月依閏月換算', () {
      final y = [for (var y = 1990; y < 2010; y++) y].firstWhere((y) => zw.leapMonthOf(y) != null);
      final m = zw.leapMonthOf(y)!;
      final res = VoiceBirthParser.parse('農曆$y年閏$m月初五 早上8點 女', preferredLang: 'zh');
      expect(DateTime(res.year!, res.month!, res.day!), zw.solarFromLunar(y, m, 5, leap: true));
    });
  });

  group('ChartOcrImportDialog', () {
    testWidgets('貼上範例、套用後回傳核對過的生辰', (tester) async {
      ChartOcrOutput? out;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => out = await ChartOcrImportDialog.show(context),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final apply = find.byKey(const ValueKey('ocr-apply'));
      expect(tester.widget<FilledButton>(apply).onPressed, isNull, reason: '沒有文字時不能套用');
      await tester.tap(find.text('範例'));
      await tester.pumpAndSettle();
      expect(find.textContaining('盤面驗證'), findsOneWidget);
      expect(find.text('套用排盤'), findsOneWidget);
      await tester.tap(apply);
      await tester.pumpAndSettle();
      expect(out, isNotNull);
      expect(out!.date, DateTime(1990, 7, 12));
      expect((out!.time.hour, out!.time.minute), (4, 56));
      expect(out!.gender, '男');
      expect(out!.name, '範例');
      expect(out!.verified, isTrue);
    });

    testWidgets('沒寫性別時要手動選才能套用', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ChartOcrImportDialog(initialText: '國曆 1990/7/12 04:56'))));
      await tester.pumpAndSettle();
      final apply = find.byKey(const ValueKey('ocr-apply'));
      expect(tester.widget<FilledButton>(apply).onPressed, isNull);
      await tester.ensureVisible(find.byKey(const ValueKey('ocr-gender-女')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('ocr-gender-女')));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);
    });
  });

  group('AI 看圖辨識', () {
    /// 仿 AI 看完截圖回傳的 JSON：中宮文字＋十二宮主星
    String aiJson(zw.Chart c, {String center = '', Map<int, List<String>> override = const {}}) => jsonEncode({
          'center': center,
          'palaces': [
            for (final p in c.palaces)
              {
                'branch': p.zhi,
                'name': p.index == c.mingIndex ? '命宮' : (p.index == c.shenIndex ? '${p.name}・身' : '${p.name}宮'),
                'stars': override[p.index] ?? p.stars.where(zw.mainStars.contains).toList(),
              }
          ],
          'unreadable': '',
        });

    Future<Uint8List> pngOf(int w, int h) async {
      final rec = ui.PictureRecorder();
      Canvas(rec).drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = const Color(0xFF336699));
      final im = await rec.endRecording().toImage(w, h);
      final bytes = (await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      im.dispose();
      return bytes;
    }

    test('解析 AI JSON：容許 ```json 包裝、只留十四主星、命宮與身宮位置、簡體字', () {
      final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      final raw = '以下是結果：\n```json\n${aiJson(c, center: '阳历：1990年7月12日 04:56')}\n```';
      final ai = ChartOcrParser.parseAiJson(raw);
      expect(ai.center, '阳历：1990年7月12日 04:56', reason: 'AI 照抄的文字原樣保留給使用者看');
      expect(ChartOcrParser.parse(ai.center).solar!.value, DateTime(1990, 7, 12));
      expect(ai.palaceMainStars, hasLength(12));
      expect(ai.palaceMainStars.values.fold<int>(0, (n, l) => n + l.length), 14);
      expect(ai.mingZhi, c.mingIndex);
      expect(ai.shenZhi, c.shenIndex);
      expect(ai.notes, isEmpty);
      final extra = ChartOcrParser.parseAiJson(jsonEncode({
        'center': '',
        'palaces': [
          {'branch': '庚辰', 'name': '兄弟', 'stars': ['七殺', '火星', '紫微']},
          {'branch': '辰', 'name': '重複', 'stars': ['天機']},
          {'branch': '？', 'name': '看不出', 'stars': ['天同']},
        ],
        'unreadable': '右下角模糊',
      }));
      expect(extra.palaceMainStars, isEmpty, reason: '同一地支兩格的不比對；看不出地支的不列');
      expect(extra.notes.join(), contains('同一個地支'));
      expect(extra.notes.join(), contains('右下角模糊'));
      expect(() => ChartOcrParser.parseAiJson('抱歉，我看不懂'), throwsFormatException);
    });

    test('各宮主星與本 App 排盤一致時驗證通過；看錯一宮就報出哪一宮', () {
      final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      const text = '國曆 1990/7/12 04:56 乾造';
      final ok = ChartOcrResolver.resolve(ChartOcrParser.parse(text).withAi(ChartOcrParser.parseAiJson(aiJson(c))));
      expect(ok.verified, isTrue, reason: ok.checks.map((x) => x.message).join('\n'));
      expect(ok.checks.firstWhere((x) => x.title == '盤面驗證').message, contains('各宮主星'));
      final wrongIdx = c.palaces.firstWhere((p) => p.stars.any(zw.mainStars.contains)).index;
      final bad = ChartOcrResolver.resolve(ChartOcrParser.parse(text)
          .withAi(ChartOcrParser.parseAiJson(aiJson(c, override: {wrongIdx: ['天梁', '天機']}))));
      expect(bad.verified, isFalse);
      expect(bad.checks.any((x) => x.message.contains('${zw.zhiChars[wrongIdx]}宮主星')), isTrue);
    });

    test('只有日期與性別、沒寫時辰：靠十二宮主星反推出時辰', () {
      final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      final res = ChartOcrResolver.resolve(
          ChartOcrParser.parse('國曆 1990/7/12 乾造').withAi(ChartOcrParser.parseAiJson(aiJson(c))));
      expect(res.candidateZhi, contains(2), reason: res.checks.map((x) => x.message).join('\n'));
      if (res.candidateZhi.length == 1) {
        expect(zw.hourZhi(res.hour!), 2);
        expect(res.ready, isTrue);
      }
    });

    test('圖片前處理：長邊縮到 1600 以內、重新編碼成 PNG；壞檔丟出 FormatException', () async {
      final img = await prepareImageForAi(await pngOf(3200, 1000));
      expect((img.width, img.height), (1600, 500));
      expect(img.png.sublist(1, 4), 'PNG'.codeUnits);
      expect(img.aiImage.mimeType, 'image/png');
      await expectLater(prepareImageForAi(Uint8List.fromList([1, 2, 3])), throwsFormatException);
    });

    testWidgets('對話框：選截圖 → 用 Claude 辨識 → 填入文字、各宮主星驗證 → 套用', (tester) async {
      final c = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      final png = (await tester.runAsync(() => pngOf(400, 600)))!;
      AiRequest? sent;
      AiProviders.debugTransport = (r) async {
        sent = r;
        return (200, jsonEncode({
          'content': [
            {'type': 'text', 'text': aiJson(c, center: '姓名：截圖君\n陽曆：1990年7月12日 04:56\n陽男')}
          ],
          'stop_reason': 'end_turn',
        }));
      };
      addTearDown(() => AiProviders.debugTransport = null);
      ChartOcrOutput? out;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => out = await showDialog<ChartOcrOutput>(
                context: context,
                builder: (_) => ChartOcrImportDialog(
                  ai: AiSettings(provider: aiProviderById('anthropic'), apiKey: 'sk-ant-test'),
                  pickImage: () async => png,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('ocr-pick-image')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ocr-thumb')), findsOneWidget);
      expect(find.textContaining('Anthropic Claude（claude-opus-5-5）'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('ocr-ai')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(sent, isNotNull);
      final body = jsonDecode(sent!.body!) as Map;
      final content = (body['messages'] as List).single['content'] as List;
      expect(content.first['type'], 'image');
      expect(content.first['source']['media_type'], 'image/png');
      expect(content.last['text'], chartAiPrompt);
      expect(find.textContaining('AI 讀到 12 宮、14 顆主星'), findsOneWidget);
      expect(tester.widget<TextField>(find.byKey(const ValueKey('ocr-text'))).controller!.text, contains('截圖君'));
      final apply = find.byKey(const ValueKey('ocr-apply'));
      await tester.ensureVisible(apply);
      await tester.tap(apply);
      await tester.pumpAndSettle();
      expect(out, isNotNull);
      expect((out!.date, out!.time.hour, out!.gender, out!.verified), (DateTime(1990, 7, 12), 4, '男', true));
    });

    testWidgets('對話框：沒設定 AI 服務時提示先設定，不送出', (tester) async {
      var called = false;
      AiProviders.debugTransport = (r) async {
        called = true;
        return (200, '{}');
      };
      addTearDown(() => AiProviders.debugTransport = null);
      final png = (await tester.runAsync(() => pngOf(10, 10)))!;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: ChartOcrImportDialog(pickImage: () async => png))));
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('ocr-pick-image')));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();
      expect(find.textContaining('還沒設定 AI 服務'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('ocr-ai')));
      await tester.pumpAndSettle();
      expect(called, isFalse);
      expect(find.text('請先到「AI 助教 → AI 智能問答」設定 AI 服務與金鑰'), findsOneWidget);
    });
  });
}
