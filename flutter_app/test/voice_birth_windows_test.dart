// 語音生辰（Windows）：按麥克風把游標放進文字框並開啟系統語音輸入（Win+H），語音打進來的文字自動解析；台語提示不支援。
// 手機（非 Windows）仍走 recognizeSpeech。
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/voice_birth_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('tw.dageng.ziwei/device');
  final calls = <String>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'startVoiceTyping') return true;
      if (call.method == 'recognizeSpeech') return '民國七十九年七月十二日早上四點五十六分 男';
      return null;
    });
  });
  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

  Future<void> pump(WidgetTester tester, bool windows) async {
    await tester.binding.setSurfaceSize(const Size(600, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: VoiceBirthDialog(windowsVoiceTyping: windows))));
    await tester.pumpAndSettle();
  }

  testWidgets('Windows：麥克風開啟系統語音輸入，文字框取得焦點，打進來的文字自動解析', (tester) async {
    await pump(tester, true);
    expect(find.textContaining('開啟 Windows 語音輸入'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.mic).last);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(calls, ['startVoiceTyping']);
    expect(find.byKey(const ValueKey('vb-win-hint')), findsOneWidget);
    final field = tester.widget<TextField>(find.byKey(const ValueKey('vb-text')));
    expect(field.focusNode!.hasFocus, isTrue);
    // Windows 語音輸入直接改文字框內容（不一定觸發 onChanged）
    field.controller!.text = '民國七十九年七月十二日早上四點五十六分 男';
    await tester.pumpAndSettle();
    expect(find.text('生辰解析成功'), findsOneWidget);
  });

  testWidgets('Windows：選台語時提示不支援、不開語音輸入', (tester) async {
    await pump(tester, true);
    await tester.tap(find.widgetWithText(ChoiceChip, '台語'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.mic).last);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(find.textContaining('Windows 語音輸入不支援台語'), findsOneWidget);
  });

  testWidgets('手機：仍呼叫系統語音辨識', (tester) async {
    await pump(tester, false);
    await tester.tap(find.byIcon(Icons.mic).last);
    await tester.pumpAndSettle();
    expect(calls, ['recognizeSpeech']);
    expect(find.text('生辰解析成功'), findsOneWidget);
    expect(find.byKey(const ValueKey('vb-win-hint')), findsNothing);
  });
}
