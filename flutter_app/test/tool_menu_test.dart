// 功能選單「找功能」比對規則（與 PWA app.js toolMatches 相同；選單兩端一致性見 app/test_menu_parity.py）
import 'package:flutter_test/flutter_test.dart';
import 'package:ziwei/tool_menu.dart';

void main() {
  bool m(String q, String label, {String desc = '', String group = '', String? section}) =>
      toolMatches(q, label: label, desc: desc, group: group, section: section);

  test('名稱、說明、分組、分段與口語別名都能比對', () {
    expect(m('轉宮', '轉宮查詢'), isTrue);
    expect(m('轉宮', '六親借宮立極'), isTrue, reason: '別名');
    expect(m('PDF', '完整報告匯出'), isTrue, reason: '別名不分大小寫');
    expect(m('pdf', '完整報告匯出'), isTrue);
    expect(m('分享', '分享命盤圖'), isTrue);
    expect(m('紀錄', '命盤庫（12）'), isTrue, reason: '動態計數去掉後查別名');
    expect(m('飛星與宮位', '飛化總表', section: '🔀 飛星與宮位'), isTrue);
    expect(m('我的', '顯示設定', group: '我的'), isTrue);
  });

  test('多個詞要同時符合；空白查詢不列結果', () {
    expect(m('時辰 交界', '出生時間與節氣交界比較'), isTrue);
    expect(m('時辰 交界', '定盤'), isFalse);
    expect(m('  ', '定盤'), isFalse);
    expect(m('完全不相關', '定盤'), isFalse);
  });

  test('去掉功能名稱後面的動態計數', () {
    expect(toolBaseLabel('命盤庫（12）'), '命盤庫');
    expect(toolBaseLabel('命盤連結／QR code'), '命盤連結／QR code');
  });
}
