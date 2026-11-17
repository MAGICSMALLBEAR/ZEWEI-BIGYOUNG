import 'dart:convert';
import 'dart:io';
import 'ai_context.dart';
import 'chart_text.dart' as ctext;
import 'ziwei.dart' as zw;

/// AI 智能解讀助教引擎（包含本地三師智慧論盤與 Gemini API 串接）
class AiAssistantEngine {
  /// 本地三師智慧綜合論盤
  static Map<String, String> generateLocalReadings(zw.Chart chart) {
    final ming = chart.ming;
    final shen = chart.shen;
    final mainStars = ming.stars.where(zw.mainStars.contains).toList();
    final auxStars = ming.stars.where((s) => !zw.mainStars.contains(s)).toList();

    final mainStarsStr = mainStars.isEmpty ? '空宮（借對宮星曜）' : mainStars.join('、');
    final auxStarsStr = auxStars.isEmpty ? '無煞吉獨守' : auxStars.join('、');

    // 尋找官祿宮與財帛宮
    final guanlu = chart.palaces.firstWhere((p) => p.name == '官祿');
    final caibo = chart.palaces.firstWhere((p) => p.name == '財帛');
    final fuqi = chart.palaces.firstWhere((p) => p.name == '夫妻');
    final jie = chart.palaces.firstWhere((p) => p.name == '疾厄');

    // 尋找生年化忌
    String jiLocation = '無';
    for (final p in chart.palaces) {
      if (p.sihuaMarks.containsValue('忌')) {
        final jiStar = p.sihuaMarks.entries.firstWhere((e) => e.value == '忌').key;
        jiLocation = '${zw.pn(p.name)}（$jiStar化忌）';
        break;
      }
    }

    final readings = {
      '核心格局': '【命格總體特質】：命宮坐${zw.zhiChars[chart.mingIndex]}宮，主星為$mainStarsStr，輔曜有$auxStarsStr。\n'
          '身宮在${zw.zhiChars[chart.shenIndex]}（${zw.pn(shen.name)}），五行局為${chart.bureau}。\n'
          '・大耕老師心法：命宮為一生核心樞紐與價值觀取向，${mainStars.isNotEmpty ? '${mainStars.first}代表生來帶有的天賦與使命' : '空宮借對宮星曜，代表後天適應環境能力極強，借力使力'}。\n'
          '・簡少年觀點：身宮在${zw.pn(shen.name)}，代表後半生乃至30歲後行事的落腳點與自我認同重心在於${zw.pn(shen.name)}之事。',

      '事業職場': '【職場與事業開展】：官祿宮坐${zw.zhiChars[guanlu.index]}，主星為${guanlu.stars.where(zw.mainStars.contains).join('、').ifEmpty('借星曜')}。\n'
          '・吳明光判斷式：事業方向看命宮與官祿宮連動，若${zw.pn('官祿')}有祿權或吉星拱照，宜爭取核心掌權或開創舞台；若見煞忌，宜走專業技術或冷門門檻行業。\n'
          '・行動指南：強化自身不可替代之專業技能，勿隨波逐流，凡事按部就班建立 SOP。',

      '感情桃花': '【感情與人際緣分】：夫妻宮坐${zw.zhiChars[fuqi.index]}，主星為${fuqi.stars.where(zw.mainStars.contains).join('、').ifEmpty('借星曜')}。\n'
          '・簡少年要訣：感情看夫妻宮三方四正與引動。重視雙方精神契合度與日常溝通。\n'
          '・大耕老師提醒：夫妻宮也是事業的隱藏對宮（${zw.pn('官祿')}對照），感情與工作常相互牽動，心定則家和、家和則業興。',

      '財運理財': '【財帛與資產守成】：財帛宮坐${zw.zhiChars[caibo.index]}，主星為${caibo.stars.where(zw.mainStars.contains).join('、').ifEmpty('借星曜')}。\n'
          '・財富心法：正財看財帛、庫運看田宅。見祿存化祿宜穩健滾雪球，見空劫羊陀宜設定停損機制，嚴防衝動投機。',

      '健康心性': '【健康與身心調養】：疾厄宮坐${zw.zhiChars[jie.index]}。\n'
          '・全息身心對照：關注本命與運限化忌牽動之宮位。平常宜養成規律運動習慣，多親近自然釋放壓力。',

      '化忌解厄': '【化忌轉化指南】：本命生年忌落在 $jiLocation。\n'
          '・簡少年十天干化忌解方：化忌是靈魂的渴望與空缺，越在乎之處越容易患得患失。只要「先看壞、認清現實盲點」，進而採取「具體行為調整」，化忌之處便能轉化為人生最強大的修煉成就！',
    };
    return {for (final e in readings.entries) e.key: zw.PalaceNaming.text(e.value)};
  }

  /// 預設模型：Google 維護的別名，會自動指向目前的 Flash 版本，
  /// 避免像 gemini-1.5-flash 那樣寫死後被退役。
  static const String defaultModel = 'gemini-flash-latest';

  /// 設定值正規化：空白回預設，容許使用者貼上 "models/xxx"。
  static String normalizeModel(String? raw) {
    var m = (raw ?? '').trim();
    if (m.startsWith('models/')) m = m.substring('models/'.length);
    return m.isEmpty ? defaultModel : m;
  }

  /// 從 API 錯誤回應取出 error.message，取不到就回原文。
  static String extractApiError(String body) {
    try {
      final j = jsonDecode(body);
      if (j is Map && j['error'] is Map && j['error']['message'] is String) {
        return j['error']['message'] as String;
      }
    } catch (_) {}
    return body;
  }

  /// 送給 Gemini 的完整提問（整張命盤文字＋進階分析＋教材條目與格局＋使用者問題）；PWA 的 learn.js 與此對跑。
  /// [context] 為 null 時不附教材。[chartDoc] 為 [ctext.chartText] 產生的整盤文字（含目前疊上的運限）；
  /// 沒給時用本命盤（不含運限）。[extraDoc] 為可選的進階上下文（來因、自化、疊宮、筆記、事件等）。
  static String buildPrompt(zw.Chart chart, String userPrompt, [AiContext? context, String? chartDoc, String? extraDoc]) {
    final refBlock = _refBlock(context), citeRule = _citeRule(context);
    final doc = chartDoc ?? ctext.chartText(chart, footer: false);
    final extra = (extraDoc == null || extraDoc.trim().isEmpty) ? '' : '\n$extraDoc\n';
    return zw.PalaceNaming.text('''
你是一位精通紫微斗數的資深命理助教，融合了大耕老師、簡少年、吳明光三位老師的推論體系：
1. 大耕老師：注重宮位互涉、格局邏輯、三層運限與易經因果變卦。
2. 簡少年：注重生活問題導向、三段論（定義時間 -> 先看壞再看好 -> 提出可落實的解方）。
3. 吳明光：注重三方四正、三代引動、化忌取象化解。

$doc
$extra$refBlock
【使用者提問】：
$userPrompt

請依上面的命盤回答，說明依據哪一宮、哪些星與四化；給出溫暖、具體、富有智慧且可落實的繁體中文解答。$citeRule
''');
  }

  /// 多輪追問的提問文本（沿用前面命盤與對話歷史，僅補上新題相關的教材條目）
  static String buildFollowUpPrompt(String userPrompt, [AiContext? context]) {
    final refBlock = _refBlock(context), citeRule = _citeRule(context);
    return zw.PalaceNaming.text('''
$refBlock【使用者追問】：
$userPrompt

請延續上面的命盤與前文對話脈絡回答，說明依據哪一宮、哪些星與四化；給出溫暖、具體、富有智慧且可落實的繁體中文解答。$citeRule
'''.trimLeft());
  }

  /// 教材區塊前後各空一行；沒有教材時是空字串
  static String _refBlock(AiContext? c) => c == null ? '' : '\n${c.block}\n';
  static String _citeRule(AiContext? c) =>
      c == null ? '' : '\n每個論點後面用 [T編號] 標註依據的教材條目；最後一行寫「引用：」列出用到的編號（例如「引用：T1、T3」）。';

  /// 解析 Gemini 回應：合併非思考段落；截斷、無回答、被安全過濾時給說明
  static String responseText(Map<String, dynamic> json) {
    final candidates = json['candidates'] as List?;
    if (candidates != null && candidates.isNotEmpty) {
      final cand = candidates[0] as Map<String, dynamic>;
      final parts = (cand['content'] as Map?)?['parts'] as List?;
      final text = [
        for (final p in parts ?? const [])
          if (p is Map && p['text'] is String && p['thought'] != true) p['text'] as String
      ].join();
      if (text.isNotEmpty) {
        return cand['finishReason'] == 'MAX_TOKENS' ? '$text\n\n（回答過長，已被截斷）' : text;
      }
      final reason = cand['finishReason'];
      if (reason != null) return '未能取得有效回答（結束原因：$reason），請換個問法再試。';
    }
    final block = (json['promptFeedback'] as Map?)?['blockReason'];
    if (block != null) return '提問被 Gemini 安全過濾擋下（$block），請換個問法再試。';

    return '未能取得有效回答，請稍後重試。';
  }

  /// 測試用：設定後改用這個函式送出（回傳狀態碼與回應本文），不連網
  static Future<(int, String)> Function(Uri url, String apiKey, String body)? debugTransport;

  /// 呼叫 Google Gemini API 進行深度論命（支援多輪對話 history: [{role, text}]）
  static Future<String> askGemini({
    required String apiKey,
    required String userPrompt,
    required zw.Chart chart,
    String? model,
    AiContext? context,
    String? chartDoc,
    String? extraDoc,
    List<Map<String, String>> history = const [],
  }) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    final modelName = normalizeModel(model);

    try {
      final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/${Uri.encodeComponent(modelName)}:generateContent');

      final contextPrompt = history.isEmpty
          ? buildPrompt(chart, userPrompt, context, chartDoc, extraDoc)
          : buildFollowUpPrompt(userPrompt, context);

      final contents = history.isEmpty
          ? [
              {
                'parts': [
                  {'text': contextPrompt}
                ]
              }
            ]
          : [
              for (final h in history)
                {
                  'role': h['role'] ?? 'user',
                  'parts': [
                    {'text': h['text'] ?? ''}
                  ]
                },
              {
                'role': 'user',
                'parts': [
                  {'text': contextPrompt}
                ]
              }
            ];

      final requestBody = jsonEncode({
        'contents': contents,
        'generationConfig': {
          'temperature': 0.7,
          // 2.5 以後的 Flash 會先「思考」再回答，思考也算輸出額度，給寬一點以免被截斷
          'maxOutputTokens': 8192,
        }
      });

      if (debugTransport != null) {
        final (code, body) = await debugTransport!(url, apiKey, requestBody);
        if (code != 200) return 'API 呼叫失敗（狀態碼 $code，模型 $modelName）：${extractApiError(body)}';
        return responseText(jsonDecode(body) as Map<String, dynamic>);
      }
      final req = await client.postUrl(url);
      req.headers.set('Content-Type', 'application/json; charset=utf-8');
      // 金鑰放 header 而非網址，避免出現在錯誤訊息或記錄裡
      req.headers.set('x-goog-api-key', apiKey);
      req.add(utf8.encode(requestBody));
      final resp = await req.close().timeout(const Duration(seconds: 90));

      final respBody = await resp.transform(utf8.decoder).join();
      if (resp.statusCode != 200) {
        final msg = extractApiError(respBody);
        final hint = resp.statusCode == 404
            ? '\n\n模型「$modelName」不存在或已退役，請在上方「模型」欄改填其他名稱（留空則用預設 $defaultModel）。'
            : '';
        return 'API 呼叫失敗（狀態碼 ${resp.statusCode}，模型 $modelName）：$msg$hint';
      }

      return responseText(jsonDecode(respBody) as Map<String, dynamic>);
    } catch (e) {
      return '請求發生例外：$e';
    } finally {
      client.close();
    }
  }
}

extension _StringExt on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
