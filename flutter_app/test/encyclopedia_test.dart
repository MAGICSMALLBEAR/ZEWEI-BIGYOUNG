import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/encyclopedia.dart';
import 'package:ziwei/encyclopedia_ui.dart';
import 'package:ziwei/study_marks.dart';
import 'package:ziwei/ziwei.dart' as zw;

Map<String, dynamic> _readJson(String rel) =>
    jsonDecode(File(rel).readAsStringSync()) as Map<String, dynamic>;

void main() {
  late EncyclopediaData enc;
  late ClassicalTextsLibrary textsLib;
  late Map<String, dynamic> basePatterns;
  late List<Map<String, dynamic>> examples;

  setUpAll(() {
    enc = EncyclopediaData.fromJsonString(File('assets/classical_encyclopedia.json').readAsStringSync());
    textsLib = ClassicalTextsLibrary.fromJsonString(File('assets/classical_texts.json').readAsStringSync());
    basePatterns = _readJson('assets/patterns.json');
    examples = ((_readJson('assets/jian_examples.json')['examples']) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  });

  group('Encyclopedia data & engine', () {
    test('loads all 114 classical patterns with exact 11 chapter counts & 49 classic table entries', () {
      expect(enc.patterns.length, 114);
      expect(enc.chapters.length, 11);
      expect([for (final c in enc.chapters) c.count], [11, 2, 37, 2, 2, 5, 17, 7, 8, 22, 1]);
      final indices = enc.patterns.map((p) => p.index).toSet();
      expect(indices.length, 114);
      expect(indices.containsAll(List.generate(114, (i) => i + 1)), isTrue);

      for (final ch in enc.chapters) {
        final actual = enc.patterns.where((p) => p.chapter == ch.id).length;
        expect(actual, ch.count, reason: 'Chapter ${ch.id} count mismatch');
      }

      final knownPatternIds = {
        for (final p in (basePatterns['patterns'] as List)) (p as Map)['id'] as String,
      };
      for (final cp in enc.patterns) {
        final isUnreachableNew =
            cp.classicTable?.strictStatus == 'unreachable' && cp.id != 'cai_yin_jia_yin';
        if (isUnreachableNew || cp.classicTable?.unit == '運限') continue;
        if (cp.patternId != null) {
          expect(knownPatternIds.contains(cp.patternId), isTrue,
              reason: '${cp.id} references unknown patternId ${cp.patternId}');
        } else {
          expect(cp.rule, isNotNull, reason: '${cp.id} needs either patternId or rule');
        }
      }

      final tableGroups = enc.groupByClassicTable();
      expect(tableGroups.length, 4);
      expect([for (final g in tableGroups) g.patterns.length], [6, 27, 8, 8]);
      expect(textsLib.books.length, 3);
      expect(textsLib.totalParagraphs, 39);
      expect(findClassicalParagraph(textsLib, 'qs-tw-1')?.book.slug, 'quanshu');
      expect(searchClassicalTexts(textsLib, '石中隱玉'), isNotEmpty);
    });

    test('matches patterns on charts and 60 jian examples without throwing', () {
      final samples = examplesFromJson(examples, const zw.School());
      expect(samples.length, 60);
      for (final s in samples) {
        final hits = matchClassicalPatterns(s.chart, enc, basePatterns, includeBorrowed: true);
        expect(hits, isA<List<ClassicalMatchHit>>());
        expect(hits.any((h) => h.pattern.classicTable?.unit == '運限'), isFalse);
      }
      final stats = patternFrequencyStats(samples, enc, basePatterns);
      expect(stats.length, 114);
      expect(stats.first.count >= stats.last.count, isTrue);
    });

    test('search, grouping by chapter/star, StudyMarks, South/North, and verification notes', () {
      expect(enc.search('石中隱玉').map((e) => e.id), contains('shi_zhong_yin_yu'));
      expect(enc.groupByChapter().length, 11);

      final byStar = enc.groupByStar();
      final totalGrouped = byStar.fold<int>(0, (s, g) => s + g.patterns.length);
      expect(totalGrouped >= 114, isTrue);

      final p = enc.byId('shi_zhong_yin_yu')!;
      final learning = <String, dynamic>{};
      final text = patternFullText(p);
      final hl = StudyMarks.highlight(text, classicBookKey, p.index, p.original, 0, 'yellow', '好格局');
      learning[hl.key] = hl.value;
      expect(classicMarksFor(learning, p.index).length, 1);
      expect(allClassicMarks(learning, enc).length, 1);

      final sampleChart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
      final sn = analyzeSouthNorth(sampleChart, enc, basePatterns);
      expect(sn.laiyinPalace, isNotEmpty);
      expect(sn.natalHuaRows.length, 4);
      expect(sn.mingBrightnessSummary, isNotEmpty);

      final samples = examplesFromJson(examples, const zw.School());
      final vr = verifyClassicalPattern(p, samples, enc, basePatterns, const []);
      expect(vr.totalSamples, 60);
      expect(vr.rate, closeTo(vr.matchedCount / 60, 1e-9));

      learning[theoryNoteKey(p.id)] = buildTheoryNoteValue(p.id, '高度應驗', '實測驗證筆記');
      final note = readTheoryNote(learning, p.id);
      expect(note?['verdict'], '高度應驗');
      expect(note?['note'], '實測驗證筆記');
    });
  });

  group('Encyclopedia Hub Widget flows', () {
    testWidgets('hub renders 3 tabs, navigates 92 classics search/toggle/highlight, south-north, stats & verification',
        (tester) async {
      final learning = <String, dynamic>{};
      final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');

      await tester.pumpWidget(
        MaterialApp(
          home: EncyclopediaHubPage(
            encyclopedia: enc,
            classicalTexts: textsLib,
            basePatterns: basePatterns,
            teachers: const [],
            examples: examples,
            records: const [],
            events: const [],
            learning: () => learning,
            onSaveLearning: () async {},
            chart: chart,
            chartOfRecord: (_) => null,
            onLoadInput: (_) {},
            onFocusPalace: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Three tabs visible
      expect(find.text('小百科'), findsOneWidget);
      expect(find.text('統計'), findsOneWidget);
      expect(find.text('學理驗證'), findsOneWidget);
      expect(find.text('紫微斗數—古書格局'), findsOneWidget);
      expect(find.text('古籍原典閱讀'), findsOneWidget);
      expect(find.text('本盤〈定雜局〉運限格（大限／流年）'), findsOneWidget);
      final listScroll = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.text('紫微斗數—初探南派・北派'),
        200,
        scrollable: listScroll,
      );
      expect(find.text('紫微斗數—初識命盤'), findsOneWidget);
      expect(find.text('紫微斗數—初探南派・北派'), findsOneWidget);

      // Scroll back up cleanly so 古籍原典閱讀 & 古書格局 are visible
      await tester.scrollUntilVisible(
        find.text('紫微斗數—古書格局'),
        -200,
        scrollable: listScroll,
      );

      // Open 古籍原典閱讀 & test search / jump
      await tester.tap(find.text('古籍原典閱讀'));
      await tester.pumpAndSettle();
      expect(find.textContaining('全書'), findsAtLeastNWidgets(1));
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open Classics 114 page & switch to 四張格表 mode
      await tester.tap(find.text('紫微斗數—古書格局'));
      await tester.pumpAndSettle();
      expect(find.text('古書'), findsOneWidget);
      expect(find.text('主星'), findsOneWidget);
      expect(find.text('四張格表'), findsOneWidget);

      await tester.tap(find.text('四張格表'));
      await tester.pumpAndSettle();
      expect(find.textContaining('定富局'), findsAtLeastNWidgets(1));

      // Switch to 主星 mode then back to 古書
      await tester.tap(find.text('主星'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('古書'));
      await tester.pumpAndSettle();

      // Search for 石中隱玉 and open detail
      await tester.enterText(find.byType(TextField), '石中隱玉');
      await tester.pumpAndSettle();
      await tester.tap(find.text('石中隱玉').last);
      await tester.pumpAndSettle();
      expect(find.text('古書原文'), findsOneWidget);
      expect(find.text('白話翻譯'), findsOneWidget);
      expect(find.text('查看古籍原文出處'), findsOneWidget);

      // Tap sourceRef jump button and verify highlighted source paragraph
      await tester.ensureVisible(find.text('查看古籍原文出處'));
      await tester.tap(find.text('查看古籍原文出處'));
      await tester.pumpAndSettle();
      expect(find.text('目前出處'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Add a highlight
      await tester.ensureVisible(find.text('＋新增劃線'));
      await tester.tap(find.text('＋新增劃線'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('儲存'));
      await tester.pumpAndSettle();
      expect(allClassicMarks(learning, enc).length, 1);

      // Go back to Classics then Hub, and open South/North page
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('紫微斗數—初探南派・北派'),
        200,
        scrollable: listScroll,
      );
      await tester.tap(find.text('紫微斗數—初探南派・北派'));
      await tester.pumpAndSettle();
      expect(find.text('兩大系統'), findsAtLeastNWidgets(1));
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Switch to 統計 and 學理驗證 tabs
      await tester.tap(find.text('統計'));
      await tester.pumpAndSettle();
      expect(find.textContaining('114 古書格局'), findsAtLeastNWidgets(1));

      await tester.tap(find.text('學理驗證'));
      await tester.pumpAndSettle();
      expect(find.text('儲存驗證結論'), findsOneWidget);
    });
  });
}
