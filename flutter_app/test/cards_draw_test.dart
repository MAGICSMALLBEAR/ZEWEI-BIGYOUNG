// 紫微牌卡圖卡抽牌：牌陣位置、洗牌、插畫檔名、牌面樣式與 PWA 對跑（app/fixtures/cards_draw.json，tool/export_cards_draw.dart 產生）；
// 頁面：洗牌 → 牌背攤開點選 → 翻牌 → 解讀，倒位整張轉 180 度，沒有插畫時程式繪製牌面
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/card_face.dart';
import 'package:ziwei/cards_data.dart';
import 'package:ziwei/cards_ui.dart';

void main() {
  final fx = jsonDecode(File('../app/fixtures/cards_draw.json').readAsStringSync()) as Map<String, dynamic>;
  dynamic j(Object? x) => jsonDecode(jsonEncode(x));

  test('牌陣、洗牌、插畫檔名、牌面樣式與對照資料一致', () {
    for (final m in const ['single', 'classic', 'timeFlow', 'innerOuter']) {
      expect([for (final p in cardSpreadPlan(m)) {'position': p.position, 'deck': p.deck}], fx['plans'][m]);
    }
    for (final s in (fx['shuffles'] as List).cast<Map>()) {
      final got = cardShuffle(s['deck'] as String, s['seed'] as int);
      expect([for (final c in got) {'id': c.id, 'upright': c.upright}], s['cards']);
      expect({for (final c in got) c.id}.length, cardDeckOf(s['deck'] as String).length);
    }
    // 想一個數字洗幾次：0 與 1 相同、超過 99 以 99 計
    for (final s in (fx['shufflesTimes'] as List).cast<Map>()) {
      final got = cardShuffle(s['deck'] as String, s['seed'] as int, s['times'] as int);
      expect([for (final c in got) {'id': c.id, 'upright': c.upright}], s['cards']);
    }
    expect(cardShuffle('main', 9, 1), cardShuffle('main', 9));
    expect(cardShuffle('main', 9, 7), isNot(cardShuffle('main', 9)));
    expect(cardShuffle('main', 9, 150), cardShuffle('main', 9, 99));
    // 內外雙主星：外顯／內心宮與合論文字
    for (final t in (fx['innerOuter'] as List).cast<Map>()) {
      final p = cardInnerOuterPalaces(t['topic'] as String);
      expect([p.outer, p.inner, p.source], [t['outer'], t['inner'], t['source']]);
      final cards = [
        for (final c in (t['cards'] as List).cast<Map>())
          (name: c['name'] as String, upright: c['upright'] as bool, number: c['number'] as int?, keywords: c['keywords'] as String)
      ];
      expect(cardInnerOuterSummary(t['topic'] as String, cards), t['summary']);
    }
    expect(cardInnerOuterPalaces('感情桃花'), (outer: '夫妻', inner: '官祿', source: '超準紫微牌 1 p016'));
    expect(j([for (final c in allZiweiCards) cardFaceSpec(c)]), fx['faces']);
    expect(j(cardBackSpec), fx['back']);
    expect([for (final c in allZiweiCards) cardArtFile(c), cardBackArtFile], fx['art']);
    expect(allZiweiCards.length, 70);
    expect(cardArtFile(cardById('main.紫微')), 'main_01');
    expect(cardArtFile(cardById('life.養')), 'life_12');
    expect(cardFaceSpec(cardById('main.紫微天府'))['title'], ['紫微', '天府']);
    expect(cardFaceSpec(cardById('aux.化忌'))['mark'], '忌');
    expect(cardFaceSpec(cardById('life.帝旺'))['mark'], '${cardById('life.帝旺').number}');
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(500, 5000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: ZiweiCardsPage()));
    await tester.pumpAndSettle();
  }

  Future<void> shuffle(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('cd-shuffle')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('cd-shuffling')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester, int i) async {
    await tester.tap(find.byKey(ValueKey('cd-pick-$i')));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
  }

  testWidgets('大耕三牌占：主星、輔星、長生依序攤開點選，翻牌後出現解讀；倒位轉 180 度', (tester) async {
    await pump(tester);
    expect(find.text('靜心默念三次・洗牌'), findsOneWidget);
    await shuffle(tester);
    expect(find.text('請抽第 1 張（共 3 張）：主星牌（心態與核心）'), findsOneWidget);
    expect(find.byKey(const ValueKey('cd-pick-38')), findsOneWidget);
    expect(find.byKey(const ValueKey('cd-pick-39')), findsNothing);
    expect(find.byKey(const ValueKey('cd-empty-0')), findsOneWidget);
    await pick(tester, 7);
    expect(find.byKey(const ValueKey('cd-slot-0')), findsOneWidget);
    expect(find.text('請抽第 2 張（共 3 張）：輔星牌（外力與變化）'), findsOneWidget);
    expect(find.byKey(const ValueKey('cd-pick-18')), findsOneWidget);
    expect(find.byKey(const ValueKey('cd-pick-19')), findsNothing);
    await pick(tester, 3);
    expect(find.text('請抽第 3 張（共 3 張）：長生牌（時空與應期）'), findsOneWidget);
    expect(find.byKey(const ValueKey('cd-pick-11')), findsOneWidget);
    await pick(tester, 11);
    expect(find.byKey(const ValueKey('cd-prompt')), findsNothing);
    expect(find.text('占卦綜合指引'), findsOneWidget);
    // 解讀卡附縮圖；沒有插畫時程式繪製牌面
    final thumbs = find.byWidgetPredicate((w) => w is GestureDetector && '${w.key}'.contains('cd-thumb-'));
    expect(thumbs, findsNWidgets(3));
    expect(find.byKey(const ValueKey('card-painted')), findsWidgets);
    final faces = tester.widgetList<ZiweiCardFace>(find.byType(ZiweiCardFace)).toList();
    final decks = {for (final f in faces) f.card.deck};
    expect(decks, {'main', 'aux', 'life'});
    // 倒位的牌整張轉 180 度
    final reversed = faces.where((f) => !f.upright).toList();
    for (final f in reversed) {
      final rot = find.descendant(of: find.byWidget(f), matching: find.byType(Transform)).first;
      expect(tester.widget<Transform>(rot).transform.getRotation().entry(0, 0), closeTo(math.cos(math.pi), 1e-6));
    }
    await tester.tap(find.byKey(const ValueKey('cd-slot-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cd-zoom')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('時間之流：三張都從主星牌抽，抽過的位置空出、不會重複', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('cd-mode-2')));
    await tester.pumpAndSettle();
    await shuffle(tester);
    await pick(tester, 0);
    expect(find.byKey(const ValueKey('cd-pick-0')), findsNothing);
    expect(find.text('請抽第 2 張（共 3 張）：現在（瓶頸與局勢）'), findsOneWidget);
    await pick(tester, 1);
    await pick(tester, 2);
    final ids = {
      for (final f in tester.widgetList<ZiweiCardFace>(find.byType(ZiweiCardFace))) f.card.id,
    };
    expect(ids.length, 3);
    expect(find.text('占卦綜合指引'), findsOneWidget);
    // 重新洗牌會清掉
    await shuffle(tester);
    expect(find.text('占卦綜合指引'), findsNothing);
    expect(find.text('請抽第 1 張（共 3 張）：過去（因由與起點）'), findsOneWidget);
  });

  testWidgets('不挑牌直接抽與單牌直斷', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('cd-mode-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('cd-quick')));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('cd-slot-0')), findsOneWidget);
    expect(find.textContaining('【單牌直斷】'), findsOneWidget);
  });

  testWidgets('內外雙主星：五張依外顯主星、外顯輔星、內心主星、內心輔星、長生抽；想的數字決定洗幾次', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('cd-mode-3')));
    await tester.pumpAndSettle();
    // 預設主題工作事業：外顯官祿、內心夫妻；換成感情桃花：外顯夫妻、內心官祿（超準紫微牌 1 p016）
    expect(find.textContaining('外顯看官祿宮、內心看夫妻宮'), findsOneWidget);
    await tester.tap(find.text('感情桃花'));
    await tester.pumpAndSettle();
    expect(find.textContaining('外顯看夫妻宮、內心看官祿宮（超準紫微牌 1 p016）'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('cd-times')), '7');
    await shuffle(tester);
    expect(find.text('依您想的數字洗了 7 次'), findsOneWidget);
    expect(find.text('請抽第 1 張（共 5 張）：外顯主星（表面狀態）'), findsOneWidget);
    await pick(tester, 0);
    expect(find.text('請抽第 2 張（共 5 張）：外顯輔星（外在助力或阻力）'), findsOneWidget);
    await pick(tester, 0);
    expect(find.text('請抽第 3 張（共 5 張）：內心主星（隱藏的內心）'), findsOneWidget);
    // 主星牌已抽走第 0 張，空出來不能再抽
    expect(find.byKey(const ValueKey('cd-pick-0')), findsNothing);
    await pick(tester, 1);
    await pick(tester, 1);
    expect(find.text('請抽第 5 張（共 5 張）：長生牌（狀況與數字）'), findsOneWidget);
    await pick(tester, 4);
    final faces = tester.widgetList<ZiweiCardFace>(find.byType(ZiweiCardFace)).toList();
    expect({for (final f in faces) f.card.id}.length, 5);
    expect(find.textContaining('【內外雙主星合論】'), findsOneWidget);
    expect(find.textContaining('外顯（夫妻宮）'), findsOneWidget);
    expect(find.textContaining('內心（官祿宮）'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
