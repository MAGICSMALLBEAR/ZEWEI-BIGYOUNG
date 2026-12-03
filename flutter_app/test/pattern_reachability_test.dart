import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/encyclopedia.dart';
import 'package:ziwei/patterns.dart' as pat;
import 'package:ziwei/ziwei.dart' as zw;

int _starPalace(zw.Chart ch, String star) {
  for (final p in ch.palaces) {
    if (p.stars.contains(star)) return p.index;
  }
  throw StateError('找不到星曜：$star');
}

List<List<String>> _overlayBoard(zw.Chart ch, List<int> extraStems) {
  final baseBoard = pat.boardOf(ch, includeBorrowed: true);
  final board = [for (final col in baseBoard) List<String>.from(col)];
  const marks = ['祿', '權', '科', '忌'];
  final pos = <String, int>{
    for (final p in ch.palaces)
      for (final s in p.stars) s: p.index,
  };
  for (final st in extraStems) {
    final q = ch.sihuaQuadFor(st);
    for (var i = 0; i < 4; i++) {
      final idx = pos[q[i]];
      if (idx != null) {
        board[idx].addAll(['化${marks[i]}', '${q[i]}化${marks[i]}']);
      }
    }
  }
  return board;
}

void main() {
  test('49 classic-table entries, 7 astronomical invariants, full rule reachability & bi-directional texts', () {
    final encJson = jsonDecode(File('assets/classical_encyclopedia.json').readAsStringSync())
        as Map<String, dynamic>;
    final enc = EncyclopediaData.fromJson(encJson);
    final texts = ClassicalTextsLibrary.fromJsonString(
        File('assets/classical_texts.json').readAsStringSync());
    final basePat = jsonDecode(File('assets/patterns.json').readAsStringSync())
        as Map<String, dynamic>;

    // 1. 四張格表 49 條完整性＋6 條幾何無解無死規則
    final expectedTables = <String, List<int>>{
      '定富局': List.generate(6, (i) => i + 1),
      '定貴局': List.generate(27, (i) => i + 1),
      '定貧賤局': List.generate(8, (i) => i + 1),
      '定雜局': List.generate(8, (i) => i + 1),
    };
    final gotTables = <String, List<int>>{for (final k in expectedTables.keys) k: []};
    final unreachableIds = <String>[];
    for (final cp in enc.patterns) {
      final ct = cp.classicTable;
      if (ct == null) continue;
      gotTables[ct.table]!.add(ct.no);
      if (ct.strictStatus == 'unreachable') {
        unreachableIds.add(cp.id);
        expect(ct.geometryWhy, isNotNull);
        expect(ct.geometryWhy, isNotEmpty);
        if (cp.id != 'cai_yin_jia_yin') {
          expect(cp.rule, isNull);
          expect(cp.patternId, isNull);
        }
      }
    }
    for (final e in expectedTables.entries) {
      final got = List<int>.from(gotTables[e.key]!)..sort();
      expect(got, e.value, reason: '${e.key} numbers mismatch');
    }
    expect(unreachableIds.length, 6);

    // 2. 古籍原文庫 3 書 39 段＋雙向溯源
    expect(texts.books.length, 3);
    expect(texts.totalParagraphs, 39);
    final patIds = {for (final p in enc.patterns) p.id};
    expect(patIds.length, 114);
    for (final p in enc.patterns) {
      expect(p.sourceRef, isNotNull, reason: '${p.id} missing sourceRef');
      final hit = findClassicalParagraph(texts, p.sourceRef!);
      expect(hit, isNotNull, reason: '${p.id} invalid sourceRef ${p.sourceRef}');
      expect(hit!.paragraph.patternIds, contains(p.id));
    }
    for (final b in texts.books) {
      for (final c in b.chapters) {
        for (final para in c.paragraphs) {
          for (final pid in para.patternIds) {
            expect(patIds, contains(pid), reason: '${para.id} references unknown pattern $pid');
          }
        }
      }
    }

    // 3. 天文幾何不變量＋全規則可達性
    final baseIds = [for (final p in (basePat['patterns'] as List)) (p as Map)['id'] as String];
    final baseHits = <String, int>{for (final id in baseIds) id: 0};

    final synth = buildClassicalRuleDataset(enc, basePat);
    final synthIds = [for (final p in (synth['patterns'] as List)) (p as Map)['id'] as String];
    final classicalHits = <String, int>{for (final id in synthIds) id: 0};

    const muKu = {zw.chou, zw.chen, zw.wei, zw.xu};
    var dzTotalHits = 0;

    for (var y = 1984; y < 1996; y++) {
      for (var m = 1; m <= 12; m++) {
        for (var hz = 0; hz < 12; hz++) {
          final h = (hz * 2) % 24;
          final gender = (y + m + hz) % 2 == 0 ? '男' : '女';
          final ch = zw.chartFromSolar(y, m, 15, h, 30, gender);

          final ziweiI = ch.ziweiIndex;
          final tianfuI = _starPalace(ch, '天府');
          final qishaI = _starPalace(ch, '七殺');
          final wuquI = _starPalace(ch, '武曲');
          final taiyangI = _starPalace(ch, '太陽');
          final taiyinI = _starPalace(ch, '太陰');
          final zuofuI = _starPalace(ch, '左輔');
          final youbiI = _starPalace(ch, '右弼');
          final wcI = _starPalace(ch, '文昌');
          final wqI = _starPalace(ch, '文曲');
          final lcI = _starPalace(ch, '祿存');
          final qyI = _starPalace(ch, '擎羊');
          final tlI = _starPalace(ch, '陀羅');

          expect((ziweiI + tianfuI) % 12, 4);
          if (ziweiI == zw.wu) {
            expect((tianfuI, qishaI, wuquI), (zw.xu, zw.chen, zw.yin));
          }
          expect((taiyangI + taiyinI) % 12, 2);
          expect(taiyangI == taiyinI, taiyangI == zw.chou || taiyangI == zw.wei);
          if (taiyangI == zw.wu) expect(taiyinI, zw.shen);
          expect((zuofuI + youbiI) % 12, 2);
          expect((wcI + wqI) % 12, 2);
          expect(muKu.contains(lcI), isFalse);
          expect(qyI, (lcI + 1) % 12);
          expect(tlI, (lcI - 1 + 12) % 12);
          expect(ch.mingIndex == ch.shenIndex, ch.hourZhiIndex == zw.zi || ch.hourZhiIndex == zw.wu);

          final marks = [
            for (final p in ch.palaces) ...p.sihuaMarks.values,
          ];
          expect(marks.length, 4);
          expect(marks.toSet(), {'祿', '權', '科', '忌'});

          for (final h in pat.findPatterns(ch, basePat, null, true)) {
            baseHits[h.id] = (baseHits[h.id] ?? 0) + 1;
          }
          for (final h in pat.findPatterns(ch, synth, null, true)) {
            classicalHits[h.id] = (classicalHits[h.id] ?? 0) + 1;
          }
        }
      }
    }

    // 補測運限四化疊盤（大限＋流年兩層，供「雙忌夾」「雙忌夾忌」驗證無死規則）
    for (final dt in const [
      (1990, 7, 12, 4, 56, '男'),
      (1985, 2, 19, 23, 15, '女'),
      (1978, 11, 8, 14, 10, '男'),
    ]) {
      final sample = zw.chartFromSolar(dt.$1, dt.$2, dt.$3, dt.$4, dt.$5, dt.$6);
      for (var s1 = 0; s1 < 10; s1++) {
        for (var s2 = s1; s2 < 10; s2++) {
          final ov = _overlayBoard(sample, [s1, s2]);
          for (final h in pat.findPatterns(sample, basePat, ov, true)) {
            baseHits[h.id] = (baseHits[h.id] ?? 0) + 1;
          }
          for (final h in pat.findPatterns(sample, synth, ov, true)) {
            classicalHits[h.id] = (classicalHits[h.id] ?? 0) + 1;
          }
        }
      }
    }

    final deadBase = [for (final e in baseHits.entries) if (e.value == 0) e.key];
    final deadClassical = [for (final e in classicalHits.entries) if (e.value == 0) e.key];
    expect(deadBase, isEmpty, reason: 'Unreachable base rules: $deadBase');
    expect(deadClassical, isEmpty, reason: 'Unreachable classical rules: $deadClassical');

    // 4. 〈定雜局〉運限引擎在多張樣本盤觸發
    for (final dt in const [
      (1990, 7, 12, 4, 56, '男'),
      (1985, 2, 19, 23, 15, '女'),
      (1978, 11, 8, 14, 10, '男'),
      (1995, 8, 22, 6, 30, '女'),
    ]) {
      final c = zw.chartFromSolar(dt.$1, dt.$2, dt.$3, dt.$4, dt.$5, dt.$6);
      final hits = detectDingZa(c);
      dzTotalHits += hits.length;
      final ageFiltered = detectDingZa(c, age: 25);
      for (final ah in ageFiltered) {
        if (ah.unit == '大限') {
          expect(25 >= ah.startAge! && 25 <= ah.endAge!, isTrue);
        } else {
          expect(25 == ah.startAge || 25 == ah.endAge, isTrue);
        }
      }
    }
    expect(dzTotalHits, greaterThan(0));
  });
}
