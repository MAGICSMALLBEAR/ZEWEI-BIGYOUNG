/// 語音朗讀：Android TextToSpeech、iOS AVSpeechSynthesizer、Windows SAPI
/// （離線，用裝置已安裝的中文語音）。其他平台呼叫時回報不支援。
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class TtsService {
  TtsService._() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onDone') speaking.value = false;
    });
  }
  static final TtsService instance = TtsService._();

  static const _channel = MethodChannel('tw.dageng.ziwei/tts');

  /// 正在朗讀（按鈕依此切換「朗讀／停止」）
  final ValueNotifier<bool> speaking = ValueNotifier(false);

  /// 語速：0.8 慢、1.0 正常、1.25 快
  double rate = 1.0;

  static const rateOptions = [(0.8, '慢'), (1.0, '正常'), (1.25, '快')];

  /// 去掉不適合唸出來的符號：表情符號、Markdown 記號、括號裡的頁碼
  static String clean(String text) => text
      .replaceAll(RegExp(r'[\u{1F000}-\u{1FFFF}\u{2600}-\u{27BF}\u{FE0F}]', unicode: true), '')
      .replaceAll(RegExp(r'[*#`>_|⟲•・]'), ' ')
      .replaceAll(RegExp(r'（?[初進入]?[階門]?班\s*p\d+）?'), '')
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAll(RegExp(r'\n{2,}'), '\n')
      .trim();

  /// 回傳 null 表示成功開始朗讀，否則為錯誤訊息
  Future<String?> speak(String text, {double? rate, double? pitch}) async {
    final t = clean(text);
    if (t.isEmpty) return '沒有可朗讀的內容';
    try {
      final ok = await _channel.invokeMethod<bool>('speak', {
        'text': t,
        'language': 'zh-TW',
        'rate': rate ?? this.rate,
        'pitch': pitch ?? 1.0,
      });
      speaking.value = ok == true;
      return ok == true ? null : '朗讀未啟動';
    } on MissingPluginException {
      return '此平台尚未支援語音朗讀（支援 Android、iOS、Windows）';
    } on PlatformException catch (e) {
      speaking.value = false;
      return e.message ?? '語音朗讀失敗';
    }
  }

  Future<void> stop() async {
    speaking.value = false;
    try {
      await _channel.invokeMethod('stop');
    } catch (_) {}
  }
}

/// 朗讀／停止按鈕。text 於按下時才組字，內容永遠是最新的。
class SpeakButton extends StatelessWidget {
  const SpeakButton({super.key, required this.text, this.label});
  final String Function() text;
  final String? label;

  Future<void> _toggle(BuildContext context, bool on) async {
    final tts = TtsService.instance;
    if (on) {
      await tts.stop();
      return;
    }
    final err = await tts.speak(text());
    if (err != null && context.mounted) {
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: TtsService.instance.speaking,
        builder: (context, on, _) => label == null
            ? IconButton(
                tooltip: on ? '停止朗讀' : '語音朗讀',
                icon: Icon(on ? Icons.stop_circle_outlined : Icons.volume_up_outlined),
                onPressed: () => _toggle(context, on),
              )
            : TextButton.icon(
                icon: Icon(on ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
                    size: 18),
                label: Text(on ? '停止朗讀' : label!),
                onPressed: () => _toggle(context, on),
              ),
      );
}
