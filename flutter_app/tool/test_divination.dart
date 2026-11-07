import '../lib/divination_engine.dart';

void main() {
  print('=== 開始驗證簡少年紫微占卜（紫卦速斷）計算引擎 ===');
  final problems = <String>[];

  // 測試 1: 7 種主題起卦
  for (final topic in DivinationTopic.values) {
    final res = DivinationEngine.cast(
      topic: topic,
      number: 3,
      now: DateTime(2026, 11, 7, 15, 30),
    );

    if (res.mainStars.isEmpty && res.auxStars.isEmpty) {
      problems.add('主題 $topic 起卦星曜全為空');
    }
    if (res.plainExplanation.isEmpty) {
      problems.add('主題 $topic 解卦說明為空');
    }
    if (res.actionAdvice.length < 3) {
      problems.add('主題 $topic 行動建議少於 3 條');
    }

    print('PASS 主題【${res.focusPalaceName}宮】卦象：${res.verdictTitle}');
  }

  print('----------------------------------------');
  if (problems.isEmpty) {
    print('PASS 簡少年紫微占卜引擎測試全部通過！');
  } else {
    print('FAIL 測試失敗：');
    for (final p in problems) {
      print('  - $p');
    }
    throw StateError('測試失敗');
  }
}
