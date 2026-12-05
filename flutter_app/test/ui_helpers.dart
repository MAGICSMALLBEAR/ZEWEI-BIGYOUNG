// 0.23.0 版面的測試輔助：功能收進底部五組、生辰表單預設收合、運限列分頁
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// 功能名稱 → 底部導覽列分組
const toolGroup = {
  '運勢日曆': '運勢',
  '萬年曆': '運勢',
  '擇日': '運勢',
  '大運走勢': '運勢',
  '四化追蹤鏈': '運勢',
  '時間疊盤解析': '運勢',
  '飛星': '分析',
  '飛化總表': '分析',
  '本盤格局總覽': '分析',
  '轉宮查詢': '分析',
  '同類盤統計': '分析',
  '出生時間與節氣交界比較': '分析',
  '門派差異比較': '分析',
  '神煞雜曜與十二神': '分析',
  '全息健康': '分析',
  '定盤': '分析',
  '時辰不詳': '分析',
  '合盤': '分析',
  '雙人看盤': '分析',
  '宮位飛入': '分析',
  '人物入盤': '分析',
  '多人關係圖': '分析',
  '雙人時間軸': '分析',
  '反查尋盤': '分析',
  '本命主題': '分析',
  '紫微占卦': '占卜',
  '紫微牌卡': '占卜',
  '學習路徑': '學習',
  '紫微百科與驗證': '學習',
  '三師說法對照': '學習',
  '課程': '學習',
  'AI 助教': '學習',
  '複製命盤給 AI': '學習',
  '教材全文搜尋': '學習',
  '看盤題庫': '學習',
  '講義範例盤練習': '學習',
  '我的書籤與筆記': '學習',
  '儲存命盤': '我的',
  '語音生辰輸入': '我的',
  '他家命盤匯入': '我的',
  '完整備份': '我的',
  '完整報告匯出': '我的',
  '命盤庫': '我的',
  '分享命盤圖': '我的',
  '顯示設定': '我的',
  '使用統計': '我的',
  '每日運勢提醒': '我的',
  '命盤連結／QR code': '我的',
  '事件日誌與年度回顧': '我的',
};

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
  await tester.pumpAndSettle();
}

/// 點底部分組，再點清單裡的功能（label 以「（」結尾時用部分比對，例如「命盤庫（」）
Future<void> openTool(WidgetTester tester, String label) async {
  final group = toolGroup.entries.firstWhere((e) => label.startsWith(e.key)).value;
  await tester.tap(find.text(group).last);
  await _settle(tester);
  final item = (label.endsWith('（') ? find.textContaining(label) : find.text(label)).last;
  await tester.ensureVisible(item);
  await tester.tap(item);
  await _settle(tester);
}

/// 展開生辰表單（已展開就不動）
Future<void> openBirthForm(WidgetTester tester) async {
  final edit = find.text('修改');
  if (edit.evaluate().isEmpty) return;
  await tester.ensureVisible(edit);
  await tester.tap(edit);
  await _settle(tester);
}

/// 切到運限列的某一層分頁（大限／流年／流月／流日／流時）
Future<void> periodTab(WidgetTester tester, String layer) async {
  final tab = find.byKey(ValueKey('periodTab-$layer'));
  await tester.ensureVisible(tab);
  await tester.tap(tab);
  await tester.pump();
}
