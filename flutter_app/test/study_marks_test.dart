// 講義書籤劃線、影片筆記：與 PWA mobile/study_marks_test.mjs 同一份 app/fixtures/study_marks.json 對跑
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/organizer.dart';
import 'package:ziwei/research_tools.dart';
import 'package:ziwei/study_marks.dart';

Map<String, dynamic>? _loc(MarkLocation l) =>
    l.status == 'changed' ? {'status': 'changed'} : {'status': l.status, 'start': l.start, 'end': l.end};

List _entry(MarkEntry e) => [e.key, e.value];

void main() {
  final fx = jsonDecode(File('../app/fixtures/study_marks.json').readAsStringSync()) as Map<String, dynamic>;
  final now = DateTime.utc(2026, 11, 26, 8), later = DateTime.utc(2026, 11, 27, 8);

  test('找回劃線位置與分段兩端相同', () {
    for (final c in fx['locate'] as List) {
      expect(_loc(StudyMarks.locate(c['text'], c['quote'], c['hint'])), c['out'], reason: '${c['quote']}@${c['hint']}');
    }
    for (final c in fx['segments'] as List) {
      final out = StudyMarks.segments(c['text'], (c['marks'] as List).cast<Map>());
      expect([for (final s in out) [s.text, s.color]], c['out']);
    }
  });

  test('時間解析與顯示兩端相同', () {
    for (final c in fx['parseTime'] as List) {
      expect(StudyMarks.parseTime(c[0] as String?), c[1], reason: '${c[0]}');
    }
    for (final c in fx['formatTime'] as List) {
      expect(StudyMarks.formatTime(c[0] as int), c[1]);
    }
  });

  test('格式檢查兩端相同（含複習卡仍走原檢查）', () {
    for (final c in fx['valid'] as List) {
      expect(StudyMarks.validEntry(c['key'], c['value']), c['out'], reason: '${c['key']} ${jsonEncode(c['value'])}');
      expect(ResearchTools.validLearningEntry(c['key'], c['value']), c['learning'], reason: c['key']);
    }
  });

  test('排序、合併、跨資料搜尋兩端相同', () {
    final o = fx['order'] as Map;
    final l = o['learning'] as Map;
    List<String> keys(List<MarkEntry> rows) => [for (final r in rows) r.key];
    expect(keys(StudyMarks.marksOf(l, 'ch7-8', 12)), o['marksOf']);
    expect(keys(StudyMarks.allMarks(l)), o['allMarks']);
    expect(keys(StudyMarks.videoNotes(l)), o['videoNotes']);
    expect(keys(StudyMarks.videoNotes(l, 19)), o['videoNotes19']);

    final m = fx['merge'] as Map;
    expect(Organizer.canonical(ResearchTools.mergeLearning(m['local'], m['incoming'], false)), Organizer.canonical(m['keep']));
    expect(Organizer.canonical(ResearchTools.mergeLearning(m['local'], m['incoming'], true)), Organizer.canonical(m['over']));

    for (final c in fx['search'] as List) {
      final e = StudyMarks.searchEntry(c['key'], c['value']);
      expect(e == null ? null : {'title': e.title, 'text': e.text, 'source': e.source}, c['out'], reason: c['key']);
    }
    expect(StudyMarks.asText(l), fx['asText']);
    final index = Organizer.index({'learning': l}, materials: [], labels: {'section:19:10:10': '第 12 節 10:10'});
    expect([for (final r in index) [r['kind'], r['id'], r['title'], r['text'], (r['row'] as Map)['source']]], fx['index']);
  });

  test('命盤庫 JSON 往返保留書籤劃線與墓碑；格式錯的擋下', () {
    final l = Map<String, dynamic>.from((fx['order'] as Map)['learning'] as Map)..remove('lecture-mark:ch7-8:12:bad');
    final lib = LibraryData(records: [], learning: l);
    final back = LibraryData.fromJson(jsonDecode(jsonEncode(lib.toJson())) as Map<String, dynamic>);
    expect(Organizer.canonical(back.learning), Organizer.canonical(l));
    final bad = {...lib.toJson(), 'learning': {...l, 'video-note:19:x': {'episode': 19, 'seconds': -1, 'note': 'x', 'updatedAt': '2026-11-26T08:00:00.000Z'}}};
    expect(() => LibraryData.fromJson(jsonDecode(jsonEncode(bad)) as Map<String, dynamic>),
        throwsA(isA<FormatException>().having((e) => e.message, 'message', '講義書籤或影片筆記格式不正確')));
  });

  test('新增、刪除與錯誤訊息兩端相同', () {
    final c = fx['create'] as Map;
    const page = '化忌的解方\n忌星不怕，怕的是不知道。化忌在命宮，要先看三方四正。\n化忌在命宮時，三方有祿可解。';
    expect(_entry(StudyMarks.bookmark('ch7-8', 12, '  重看這頁 ', now: now)), c['bookmark']);
    expect(_entry(StudyMarks.bookmark('ch7-8', 12, '   ', now: now)), c['bookmarkEmpty']);
    expect(_entry(StudyMarks.highlight(page, 'ch7-8', 12, ' 化忌在命宮 ', page.lastIndexOf('化忌在命宮'), 'pink', ' 第二處 ', now: now, id: 'h1')),
        c['highlight']);
    expect(_entry(StudyMarks.highlight(page, 'ch7-8', 12, '化忌在命宮', 0, 'purple', '', now: now, id: 'h2')), c['highlightNear']);
    expect(_entry(StudyMarks.videoNote(19, 610, ' 化忌在命 ', now: now, id: 'v1')), c['videoNote']);
    final t = now.toIso8601String();
    expect(
        StudyMarks.removed({'kind': 'highlight', 'book': 'ch7-8', 'page': 12, 'quote': '化忌', 'start': 3, 'color': 'yellow', 'note': '筆記', 'updatedAt': t},
            now: later),
        c['removedHighlight']);
    expect(StudyMarks.removed({'kind': 'bookmark', 'book': 'ch7-8', 'page': 12, 'note': 'x', 'updatedAt': t}, now: later), c['removedBookmark']);
    expect(StudyMarks.removed({'episode': 19, 'seconds': 610, 'note': 'x', 'updatedAt': t}, now: later), c['removedVideo']);

    String? err(void Function() f) {
      try {
        f();
        return null;
      } on FormatException catch (e) {
        return e.message;
      }
    }

    expect([
      err(() => StudyMarks.highlight(page, 'ch7-8', 12, '   ', 0, 'yellow', '', now: now, id: 'e')),
      err(() => StudyMarks.highlight(page, 'ch7-8', 12, '沒有這段', 0, 'yellow', '', now: now, id: 'e')),
      err(() => StudyMarks.highlight(page, 'ch7-8', 12, '化' * 301, 0, 'yellow', '', now: now, id: 'e')),
      err(() => StudyMarks.videoNote(19, 10, '  ', now: now, id: 'e')),
      err(() => StudyMarks.videoNote(19, 36001, 'x', now: now, id: 'e')),
    ], fx['errors']);
  });
}
