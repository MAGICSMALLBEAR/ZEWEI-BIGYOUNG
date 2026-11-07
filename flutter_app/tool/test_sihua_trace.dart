import '../lib/ziwei.dart' as zw;
import '../lib/sihua_trace.dart';
import '../lib/sihua_trace_meanings.dart';

void main() {
  print('=== 開始驗證四化追蹤鏈引擎（祿轉祿、權轉權、科轉科、忌轉忌）===');
  final problems = <String>[];

  // 建立基準測試盤 (1990-07-12 04:56 男命)
  final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');

  // 1. 測試：忌轉忌基本推算
  final jiTrace = SihuaTraceEngine.trace(
    chart: chart,
    startPalace: chart.mingIndex,
    hua: '忌',
  );

  if (jiTrace.steps.isEmpty) {
    problems.add('忌轉忌步驟為空');
  } else {
    print('PASS 忌轉忌成功：共 ${jiTrace.steps.length} 步，'
        '起點【${jiTrace.initialPalaceName}】'
        '→ 終點【${jiTrace.finalPalaceName}】'
        '，直沖【${jiTrace.finalClashPalaceName}】');
  }

  // 2. 測試：祿轉祿推算
  final luTrace = SihuaTraceEngine.trace(
    chart: chart,
    startPalace: chart.mingIndex,
    hua: '祿',
  );

  if (luTrace.steps.isEmpty) {
    problems.add('祿轉祿步驟為空');
  } else {
    print('PASS 祿轉祿成功：共 ${luTrace.steps.length} 步，'
        '起點【${luTrace.initialPalaceName}】'
        '→ 終點【${luTrace.finalPalaceName}】');
  }

  // 3. 測試：權轉權、科轉科
  final quanTrace = SihuaTraceEngine.trace(chart: chart, startPalace: 0, hua: '權');
  final keTrace = SihuaTraceEngine.trace(chart: chart, startPalace: 0, hua: '科');
  if (quanTrace.steps.isEmpty || keTrace.steps.isEmpty) {
    problems.add('權轉權或科轉科推算失敗');
  } else {
    print('PASS 權轉權與科轉科推算正常');
  }

  // 4. 測試：四大生活情境主題診斷
  for (final topic in ['wealth', 'career', 'romance', 'opportunity']) {
    final tResult = SihuaTraceEngine.traceTopic(chart: chart, topicKey: topic);
    if (tResult.steps.isEmpty) {
      problems.add('主題 $topic 追蹤失敗');
    }
  }
  print('PASS 四大生活痛點情境診斷（錢財漏哪、職場雷區、感情卡關、貴人發財）全部通過！');

  // 5. 測試：大耕老師「祿隨忌走」進階比對
  final compareStr = SihuaTraceEngine.compareLuJiIntersection(
    chart: chart,
    startPalace: chart.mingIndex,
  );
  if (compareStr.isEmpty) {
    problems.add('祿隨忌走比對字串為空');
  } else {
    print('PASS 祿隨忌走比對成功：$compareStr');
  }

  // 6. 測試：白話因果劇本產出
  final story = SihuaTraceMeanings.buildNarrativeStory(jiTrace);
  if (!story.contains('【① 起心動念】') || !story.contains('【② 行為傳遞】')) {
    problems.add('白話劇本格式不正確');
  } else {
    print('PASS 白話人生劇本產出正確');
  }

  // 7. 測試：避坑錦囊產出
  final tips = SihuaTraceMeanings.getRemedyTips(jiTrace.finalClashPalaceName);
  if (tips.length != 3) {
    problems.add('避坑錦囊應包含 3 條具體方針');
  } else {
    print('PASS 大耕避坑錦囊（3 條）產出正確');
  }

  print('----------------------------------------');
  if (problems.isEmpty) {
    print('PASS 所有四化追蹤鏈測試全部通過！');
  } else {
    print('FAIL 測試失敗：');
    for (final p in problems) {
      print('  - $p');
    }
    throw StateError('測試失敗');
  }
}
