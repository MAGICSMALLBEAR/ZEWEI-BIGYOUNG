/// 新功能自動化驗證腳本：
/// 1. 雙胞胎排盤（簡少年 Ch19：次胎以遷移宮立極，身宮不換）
/// 2. 大耕老師超準紫微牌卡系統（70張牌卡、牌組篩選與牌陣抽牌）
/// 3. 流日運勢日曆推算
/// 4. AI 智能解讀助教（本地三師推論產出）
/// 5. 隱私遮罩模式輸出驗證
///
/// 執行方式：dart run tool/test_new_features.dart
library;

import 'dart:io';

import '../lib/ai_assistant.dart';
import '../lib/cards_data.dart';
import '../lib/report_export.dart';
import '../lib/topics.dart' as tp;
import '../lib/ziwei.dart' as zw;

void main() async {
  print('=== 開始執行新功能驗收測試 ===');
  final problems = <String>[];

  // 1. 雙胞胎排盤驗證
  print('[1/5] 測試雙胞胎排盤邏輯（簡少年 Ch19）...');
  // 基準測試案例：1990-07-12 04:56 男
  final t1 = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', twinOrder: 1);
  final t2 = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', twinOrder: 2);

  if (!t2.isTwinSecond) {
    problems.add('雙胞胎次胎標記未生效');
  }
  if (t2.mingIndex != (t1.mingIndex + 6) % 12) {
    problems.add('雙胞胎次胎命宮未在原遷移宮（應該旋轉6格）：t1=${t1.mingIndex}, t2=${t2.mingIndex}');
  }
  if (t2.shenIndex != t1.shenIndex) {
    problems.add('雙胞胎次胎身宮不應變更：t1.shen=${t1.shenIndex}, t2.shen=${t2.shenIndex}');
  }
  // 檢查所有宮位中的星曜：因為出生時間相同，星曜落點地支應完全相同
  for (var i = 0; i < 12; i++) {
    final s1 = t1.palaces[i].stars.toSet();
    final s2 = t2.palaces[i].stars.toSet();
    if (s1.difference(s2).isNotEmpty || s2.difference(s1).isNotEmpty) {
      problems.add('宮位 $i 的星曜在次胎盤中發生變更！s1=$s1, s2=$s2');
    }
  }
  // 檢查次胎命宮地支的宮名必須為「命宮」
  if (t2.palaces[t2.mingIndex].name != '命宮') {
    problems.add('次胎新命宮名稱不為命宮：${t2.palaces[t2.mingIndex].name}');
  }

  // 2. 大耕老師紫微牌卡模組驗證
  print('[2/5] 測試大耕老師超準紫微牌卡模組...');
  if (allZiweiCards.length != 70) {
    problems.add('牌卡總數不等於 70 張（目前 ${allZiweiCards.length} 張）');
  }
  if (mainDeck.length != 39) { // 14 單星 + 24 雙星 + 1 空宮 = 39
    problems.add('主星牌組數量不正確：${mainDeck.length}');
  }
  if (auxDeck.length != 19) { // 4 四化 + 6 吉 + 6 煞 + 3 雜曜 = 19
    problems.add('輔星牌組數量不正確：${auxDeck.length}');
  }
  if (lifeDeck.length != 12) { // 12 長生
    problems.add('十二長生牌組數量不正確：${lifeDeck.length}');
  }
  // 抽牌測試
  final s1 = drawSingleSpread();
  if (s1.length != 1 || s1[0].activeReading.isEmpty) {
    problems.add('單牌直斷抽牌失敗');
  }
  final s3 = drawClassicThreeSpread();
  if (s3.length != 3 || s3[0].card.deck != 'main' || s3[1].card.deck != 'aux' || s3[2].card.deck != 'life') {
    problems.add('大耕三牌占（主+輔+長生）架構不正確');
  }
  final st = drawTimeFlowSpread();
  if (st.length != 3) {
    problems.add('時間之流牌陣抽牌數量不正確');
  }

  // 3. 流日運勢日曆推算測試
  print('[3/5] 測試流日運勢日曆與四化計算...');
  final (dayP, solarStr) = zw.dayPeriod(t1, 2026, 10, 28);
  if (dayP.kind != '流日') {
    problems.add('流日盤 kind 不正確：${dayP.kind}');
  }
  if (dayP.sihuaMap.length != 4 || !dayP.sihuaMap.containsKey('祿') || !dayP.sihuaMap.containsKey('忌')) {
    problems.add('流日四化未包含完整的祿權科忌');
  }
  if (solarStr.isEmpty) {
    problems.add('流日對應國曆日期為空');
  }

  // 4. AI 智能解讀助教測試
  print('[4/5] 測試 AI 智能解讀助教（本地三師推論產出）...');
  final readings = AiAssistantEngine.generateLocalReadings(t1);
  for (final key in ['核心格局', '事業職場', '感情桃花', '財運理財', '健康心性', '化忌解厄']) {
    if (!readings.containsKey(key) || readings[key]!.isEmpty) {
      problems.add('本地 AI 助教缺少 $key 項目或內容為空');
    }
  }

  // 5. 隱私遮罩模式輸出測試
  print('[5/5] 測試隱私遮罩模式（個資隱匿）...');
  final report = tp.TopicReport(
    'test',
    '財運測試',
    '今年財運如何？',
    2026,
    36,
    ['吉', '凶'],
    '吉凶參半',
    [],
    [],
    [],
    '心得',
    {},
  );
  final input = {
    'name': '張三',
    'date': '1990-07-12',
    'time': '04:56',
    'gender': '男',
    'place': '台北',
  };
  final regularText = topicReportText(report, null, t1, input, privacy: false);
  final maskedText = topicReportText(report, null, t1, input, privacy: true);

  if (!regularText.contains('張三') || !regularText.contains('1990-07-12')) {
    problems.add('正常模式報告未包含姓名或生日');
  }
  if (maskedText.contains('張三') || maskedText.contains('1990-07-12')) {
    problems.add('隱私模式報告未能成功遮蔽姓名或生日');
  }
  if (!maskedText.contains('隱私') && !maskedText.contains('生辰隱匿')) {
    problems.add('隱私模式未標記隱匿字樣');
  }

  // 6. 流時推算測試（12 時辰走勢）
  print('[6/8] 測試流日中 12 時辰流時推算...');
  for (int hz = 0; hz < 12; hz++) {
    final hp = zw.hourPeriod(t1, dayP, hz);
    if (hp.kind != '流時') {
      problems.add('時辰 $hz 之流時 kind 不正確');
    }
    if (hp.sihuaMap.length != 4) {
      problems.add('時辰 $hz 之流時四化不齊全');
    }
    if (hp.mingIndex < 0 || hp.mingIndex >= 12) {
      problems.add('時辰 $hz 之流時命宮索引越界：${hp.mingIndex}');
    }
  }

  // 7. 簡少年全息身心健康對照驗證
  print('[7/8] 測試簡少年全息身心健康臟腑對照...');
  if (t1.sihuaMap['忌'] == null || t1.sihuaMap['忌']!.isEmpty) {
    problems.add('命盤 sihuaMap 未包含生年化忌');
  }
  final jiStar = t1.sihuaMap['忌']!;
  var foundJiPalace = false;
  for (int i = 0; i < 12; i++) {
    if (t1.palaces[i].stars.contains(jiStar)) {
      foundJiPalace = true;
      break;
    }
  }
  if (!foundJiPalace) {
    problems.add('未能在命盤中定位化忌星 $jiStar 之落宮');
  }

  // 8. 命盤四化 Getter 與門派切換驗證
  print('[8/8] 測試 Chart.sihuaMap 與庚干四化門派...');
  final gengApp = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', geng: '陽武陰同');
  final gengWu = zw.chartFromSolar(1990, 7, 12, 4, 56, '男', geng: '陽武同相');
  if (gengApp.sihuaMap['科'] != '太陰' || gengApp.sihuaMap['忌'] != '天同') {
    problems.add('庚干（陽武陰同）四化計算錯誤：${gengApp.sihuaMap}');
  }
  if (gengWu.sihuaMap['科'] != '天同' || gengWu.sihuaMap['忌'] != '天相') {
    problems.add('庚干（陽武同相）四化計算錯誤：${gengWu.sihuaMap}');
  }

  // 輸出總結
  print('----------------------------------------');
  if (problems.isEmpty) {
    print('PASS  所有新功能自動化驗證全數通過！ (0 problems)');
    exit(0);
  } else {
    print('FAIL  發現 ${problems.length} 個問題：');
    for (final p in problems) {
      print(' - $p');
    }
    exit(1);
  }
}
