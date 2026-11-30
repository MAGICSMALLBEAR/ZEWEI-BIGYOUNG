// 筆跡存檔競態：快速連續復原／重做、與其他存檔交錯時，最後落地的必須是最新筆跡，且不蓋掉別的變更
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/annotation.dart';
import 'package:ziwei/app_controllers.dart';
import 'package:ziwei/library_data.dart';

Stroke _dot(double x) => Stroke('pen', 0xFFD32F2F, 0.007, [Offset(x, x), Offset(x + 0.01, x)]);

/// 寫入很慢的假儲存：每次寫入要等測試手動放行，記下每次寫入的內容
class _SlowDisk {
  final writes = <LibraryData>[];
  final _gates = <Completer<void>>[];
  LibraryData? stored;

  Future<void> write(LibraryData d) async {
    final gate = Completer<void>();
    _gates.add(gate);
    await gate.future;
    writes.add(d);
    stored = d;
  }

  /// 放行目前卡住的所有寫入，直到沒有新的寫入排隊
  Future<void> drain() async {
    for (var i = 0; i < 50; i++) {
      await pumpEventQueue();
      final open = _gates.where((g) => !g.isCompleted).toList();
      if (open.isEmpty) return;
      for (final g in open) {
        g.complete();
      }
    }
  }
}

List<Stroke> _storedStrokes(LibraryData? d, String id) =>
    strokesOf(d?.records.firstWhere((r) => LibraryData.identity(r) == id));

void main() {
  const id = 'rec-1';
  LibraryData seed() => LibraryData.fromJson({
        'records': [
          {'id': id, 'name': '甲', 'date': '1990-07-12', 'time': '04:56', 'gender': '男'},
          {'id': 'rec-2', 'name': '乙', 'date': '1985-01-02', 'time': '10:00', 'gender': '女'},
        ],
      });

  Future<(LibraryController, _SlowDisk)> setup() async {
    final disk = _SlowDisk();
    final c = LibraryController(read: () async => seed(), write: disk.write);
    await c.load();
    return (c, disk);
  }

  Future<void> Function(String, AnnoDoc) writer(LibraryController c) => (rid, doc) => c.update((cur) {
        applyRecordAnnotations(cur.records, rid, doc, LibraryData.identity);
        return cur;
      });

  test('快速連續復原／重做：只寫第一次與最後一次，落地的是最後的筆跡', () async {
    final (c, disk) = await setup();
    final saver = AnnotationSaver(writer(c));
    final a = [_dot(0.1)], ab = [_dot(0.1), _dot(0.2)], abc = [_dot(0.1), _dot(0.2), _dot(0.3)];

    // 畫三筆、復原兩次、重做一次，全部在第一次寫入完成前發生
    final futures = [
      saver.save(id, AnnoDoc(a)),
      saver.save(id, AnnoDoc(ab)),
      saver.save(id, AnnoDoc(abc)),
      saver.save(id, AnnoDoc(ab)),
      saver.save(id, AnnoDoc(a)),
      saver.save(id, AnnoDoc(ab)),
    ];
    expect(saver.busy, isTrue);
    await disk.drain();
    await Future.wait(futures);

    expect(disk.writes, hasLength(2), reason: '第一次立即寫，其餘合併成一次');
    expect(_storedStrokes(disk.stored, id), hasLength(2));
    expect(_storedStrokes(c.data, id).map((s) => s.points.first.dx), [0.1, 0.2]);
    expect(saver.busy, isFalse);
  });

  test('筆跡存檔與其他命盤修改交錯：兩邊的變更都保留', () async {
    final (c, disk) = await setup();
    final saver = AnnotationSaver(writer(c));

    // 先排一筆筆跡，寫入還沒完成時，別處修改同一張盤的宮位筆記與另一張盤的名字
    final s1 = saver.save(id, AnnoDoc([_dot(0.1)]));
    final note = c.update((cur) {
      final i = cur.records.indexWhere((r) => LibraryData.identity(r) == id);
      cur.records[i] = {...cur.records[i], 'palaceNotes': {'命宮': '這一年換工作'}};
      return cur;
    });
    final rename = c.update((cur) {
      final i = cur.records.indexWhere((r) => LibraryData.identity(r) == 'rec-2');
      cur.records[i] = {...cur.records[i], 'name': '乙改'};
      return cur;
    });
    // 再補一筆筆跡
    final s2 = saver.save(id, AnnoDoc([_dot(0.1), _dot(0.2)]));
    await disk.drain();
    await Future.wait([s1, s2, note, rename]);

    final rec = disk.stored!.records.firstWhere((r) => LibraryData.identity(r) == id);
    expect(strokesOf(rec), hasLength(2), reason: '最新筆跡');
    expect((rec['palaceNotes'] as Map)['命宮'], '這一年換工作', reason: '筆跡存檔沒有蓋掉宮位筆記');
    expect(disk.stored!.records.firstWhere((r) => r['id'] == 'rec-2')['name'], '乙改');
  });

  test('清空筆跡會移除 annotations 欄位；找不到的盤不改動', () {
    final records = <Map<String, dynamic>>[
      {'id': id, 'annotations': annotationsJson([_dot(0.1)])},
    ];
    expect(applyRecordAnnotations(records, id, const AnnoDoc([]), LibraryData.identity), isTrue);
    expect(records.first.containsKey('annotations'), isFalse);
    // 沒有筆跡但有自訂圖層時仍要存（圖層名稱不能因為還沒畫就消失）
    expect(applyRecordAnnotations(records, id, const AnnoDoc([], [AnnoLayer('本命'), AnnoLayer('大限')]), LibraryData.identity), isTrue);
    expect(records.first['annotations'], {
      'v': 1,
      'strokes': [],
      'layers': [{'n': '本命'}, {'n': '大限'}],
    });
    expect(applyRecordAnnotations(records, 'missing', AnnoDoc([_dot(0.2)]), LibraryData.identity), isFalse);
  });

  test('寫入失敗後仍會繼續寫排隊中較新的筆跡', () async {
    var calls = 0;
    final written = <int>[];
    final gate = Completer<void>();
    final saver = AnnotationSaver((rid, doc) async {
      calls++;
      if (calls == 1) {
        await gate.future;
        throw StateError('disk full');
      }
      written.add(doc.strokes.length);
    });
    final f1 = saver.save(id, AnnoDoc([_dot(0.1)]));
    final f2 = saver.save(id, AnnoDoc([_dot(0.1), _dot(0.2)]));
    gate.complete();
    await Future.wait([f1, f2]);
    expect(written, [2]);
  });
}
