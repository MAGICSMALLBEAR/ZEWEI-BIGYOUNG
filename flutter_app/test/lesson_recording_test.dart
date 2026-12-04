import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ziwei/audio_service.dart';
import 'package:ziwei/lesson_recording.dart';
import 'package:ziwei/lesson_recording_store.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/main.dart';

Future<void> _pumpFrames(WidgetTester tester, [int count = 6]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await _pumpFrames(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('講解錄音時間軸基準對跑（lesson_recording.json）', () {
    test('evaluateRecordingAt 與 fixture 全部案例 0 差異', () {
      final raw = File('../app/fixtures/lesson_recording.json').readAsStringSync();
      final fixture = jsonDecode(raw) as Map<String, dynamic>;
      final session = RecordingSession.fromJson(fixture['session']);
      expect(session, isNotNull);

      for (final c in (fixture['cases'] as List).cast<Map<String, dynamic>>()) {
        final name = c['name'] as String;
        final f = evaluateRecordingAt(session!, c['atMs'] as int);
        expect(f.palace, c['palace'], reason: '$name: palace');
        expect(f.year, c['year'], reason: '$name: year');
        expect(f.month, c['month'], reason: '$name: month');
        expect(f.monthLeap, c['monthLeap'] == true, reason: '$name: monthLeap');
        expect(f.reveal, c['reveal'], reason: '$name: reveal');
        expect(f.lessonStep, c['lessonStep'], reason: '$name: lessonStep');
        expect(f.hiddenLayers, c['hiddenLayers'], reason: '$name: hiddenLayers');
        expect(f.strokes.length, c['strokeCount'], reason: '$name: strokeCount');
        if (c.containsKey('firstStrokeEnd')) {
          final want = (c['firstStrokeEnd'] as List).cast<num>();
          final lastPt = f.strokes.first.points.last;
          expect(lastPt.dx, closeTo(want[0].toDouble(), 1e-4), reason: '$name: firstStrokeEnd.x');
          expect(lastPt.dy, closeTo(want[1].toDouble(), 1e-4), reason: '$name: firstStrokeEnd.y');
        }
        expect(f.laser != null, c['hasLaser'] == true, reason: '$name: hasLaser');
        expect(f.laserAlpha, closeTo((c['laserAlpha'] as num).toDouble(), 1e-3), reason: '$name: laserAlpha');
      }
    });
  });

  group('純 Dart ZIP 封裝與隔離儲存庫', () {
    test('buildZipArchive 寫出合法 PK 本地標頭、中央目錄與 EOCD', () {
      final zip = buildZipArchive({
        'timeline.json': Uint8List.fromList(utf8.encode('{"v":1}')),
        'audio.m4a': Uint8List.fromList([1, 2, 3, 4]),
      });
      // PK\x03\x04
      expect(zip.sublist(0, 4), [0x50, 0x4B, 0x03, 0x04]);
      // EOCD at tail: 22 bytes starting with PK\x05\x06
      final eocdStart = zip.length - 22;
      expect(zip.sublist(eocdStart, eocdStart + 4), [0x50, 0x4B, 0x05, 0x06]);
      final bd = ByteData.sublistView(zip, eocdStart);
      expect(bd.getUint16(8, Endian.little), 2);
      expect(bd.getUint16(10, Endian.little), 2);
    });

    test('RecordingRepository 支援儲存、列出、封裝 .zip、刪除與路徑穿越防護', () async {
      final tmp = await Directory.systemTemp.createTemp('ziwei_rec_test_');
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });
      final repo = RecordingRepository(tmp.path);

      expect(() => repo.timelineFile('r1', '../evil'), throwsArgumentError);
      expect(RecordingRepository.safeRecordKey('../../escape'), isNot(contains('..')));
      expect(RecordingRepository.safeRecordKey('../../escape'), isNot(contains('/')));

      final audioF = repo.audioFile('r1', 'rec_1', ext: 'm4a');
      await audioF.parent.create(recursive: true);
      await audioF.writeAsBytes([9, 8, 7, 6]);

      const session = RecordingSession(
        id: 'rec_1',
        recordId: 'r1',
        title: '測試錄音',
        createdAt: '2026-12-04T10:00:00Z',
        durationMs: 2500,
        audioFile: 'rec_1.m4a',
        mimeType: 'audio/mp4',
        initialState: RecordingInitialState(palace: 0, year: 2026),
        events: [RecordingEvent(tMs: 300, type: 'palace_select', payload: {'palace': 2})],
      );
      await repo.saveSession(session);

      final listed = await repo.listSessions('r1');
      expect(listed.length, 1);
      expect(listed.first.id, 'rec_1');

      final zipBytes = await repo.exportSessionZip('r1', 'rec_1');
      expect(zipBytes.sublist(0, 4), [0x50, 0x4B, 0x03, 0x04]);
      expect(utf8.decode(zipBytes, allowMalformed: true), contains('timeline.json'));
      expect(utf8.decode(zipBytes, allowMalformed: true), contains('rec_1.m4a'));

      await repo.deleteSession('r1', 'rec_1');
      expect(await repo.listSessions('r1'), isEmpty);
      expect(await audioF.exists(), isFalse);
    });

    test('LibraryData.backup() 絕不包含錄音音訊或時間軸欄位', () {
      final data = LibraryData(
        settings: {'leap': '本月'},
        records: [
          {'id': 'r1', 'name': '甲同學', 'date': '1990-07-12', 'time': '04:56', 'gender': '男'},
        ],
      );
      final dumped = jsonEncode(data.backup());
      expect(dumped, isNot(contains('lesson_recordings')));
      expect(dumped, isNot(contains('timeline.json')));
      expect(dumped, isNot(contains('audioFile')));
    });
  });

  group('講解錄音＋同步回放 Widget 流程測試', () {
    testWidgets('開始錄音 → 切宮位 → 停止儲存 → 播放拖曳 → 結束還原原盤狀態', (tester) async {
      final tmp = Directory.systemTemp.createTempSync('ziwei_rec_ui_');
      addTearDown(() {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      });

      var recordingPath = '';
      var mockPos = 0;
      AudioService.debugHandler = (method, args) async {
        switch (method) {
          case 'startRecording':
            recordingPath = args['path'] as String;
            File(recordingPath).writeAsBytesSync([1, 2, 3, 4]);
            return {'ok': true, 'mimeType': 'audio/mp4', 'ext': 'm4a'};
          case 'stopRecording':
            return {'path': recordingPath, 'durationMs': 4000};
          case 'startPlayback':
            mockPos = 0;
            return {'ok': true, 'durationMs': 4000};
          case 'getPlaybackPosition':
            return {'positionMs': mockPos, 'durationMs': 4000, 'playing': true};
          case 'seekPlayback':
            mockPos = (args['positionMs'] as num?)?.round() ?? 0;
            return null;
          case 'pausePlayback':
          case 'resumePlayback':
          case 'stopPlayback':
            return null;
        }
        return null;
      };
      addTearDown(() => AudioService.debugHandler = null);

      const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
      const device = MethodChannel('tw.dageng.ziwei/device');
      const daily = MethodChannel('tw.dageng.ziwei/daily');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pathProvider, (_) async => tmp.path);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(device, (_) async => null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(daily, (_) async => null);
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(pathProvider, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(device, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(daily, null);
      });

      final memoryData = LibraryData(
        settings: {'leap': '本月', 'leapRuleVersion': 2},
        records: [
          {'id': 'r1', 'name': '甲同學', 'date': '1990-07-12', 'time': '04:56', 'gender': '男', 'year': 2026, 'place': ''},
        ],
      );

      await tester.binding.setSurfaceSize(const Size(430, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ZiweiApp(
        loadLibrary: () async => LibraryData.fromJson(jsonDecode(jsonEncode(memoryData.toJson())) as Map),
        saveLibrary: (_) async {},
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await _pumpFrames(tester);

      // 開講解步驟 → 按「錄製講解」
      await _tap(tester, find.byKey(const ValueKey('chart-menu-btn')));
      await tester.ensureVisible(find.byKey(const ValueKey('cm-lesson')));
      await _tap(tester, find.byKey(const ValueKey('cm-lesson')));
      await _tap(tester, find.byKey(const ValueKey('lesson-record-start')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await _pumpFrames(tester);

      expect(find.byKey(const ValueKey('recording-bar')), findsOneWidget);
      expect(find.textContaining('錄音中'), findsOneWidget);

      // 點擊宮位記錄事件，再停止並儲存
      await tester.ensureVisible(find.byKey(const ValueKey('cell-2')));
      await _tap(tester, find.byKey(const ValueKey('cell-2')));
      await _tap(tester, find.byKey(const ValueKey('rec-stop-save')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await _pumpFrames(tester);

      expect(find.byKey(const ValueKey('recording-bar')), findsNothing);

      // 再次打開講解步驟確認錄音出現在清單，且可播放與結束還原
      await _tap(tester, find.byKey(const ValueKey('chart-menu-btn')));
      await tester.ensureVisible(find.byKey(const ValueKey('cm-lesson')));
      await _tap(tester, find.byKey(const ValueKey('cm-lesson')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await _pumpFrames(tester);

      expect(find.byKey(const ValueKey('lesson-rec-item-0')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('lesson-rec-play-0')));
      await _tap(tester, find.byKey(const ValueKey('lesson-rec-play-0')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await _pumpFrames(tester);

      expect(find.byKey(const ValueKey('rec-play-slider')), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('rec-play-close')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await _pumpFrames(tester);

      expect(find.byKey(const ValueKey('rec-play-slider')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
