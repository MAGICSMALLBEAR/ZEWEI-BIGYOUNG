/// 多家 AI 服務：熱門服務只有三種串接格式（Gemini、OpenAI 相容、Anthropic Claude），
/// 這裡把「組請求」與「解析回應」寫成純函式（好測、與 PWA mobile/ai_providers.js 對跑），
/// 送出則共用 network_request.dart。看圖辨識（他家命盤截圖）也走同一層。
library;

import 'dart:convert';

import 'network_request.dart';

enum AiFormat { gemini, openai, anthropic }

class AiProvider {
  const AiProvider({
    required this.id,
    required this.label,
    required this.format,
    required this.baseUrl,
    this.defaultModel = '',
    this.modelHint = '',
    this.keyHint = '',
    this.keyOptional = false,
    this.note = '',
  });

  final String id, label;
  final AiFormat format;

  /// 空字串＝由使用者填（自訂服務）
  final String baseUrl;

  /// 預設模型；空字串＝沒有長期有效的別名，須自己填或「載入模型清單」挑
  final String defaultModel;
  final String modelHint, keyHint, note;

  /// 本機服務（Ollama、LM Studio）不需要金鑰
  final bool keyOptional;
}

/// 新增服務時兩端（本檔與 mobile/ai_providers.js）一起加
const aiProviders = <AiProvider>[
  AiProvider(
    id: 'gemini',
    label: 'Google Gemini',
    format: AiFormat.gemini,
    baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
    defaultModel: 'gemini-flash-latest',
    modelHint: '例如 gemini-flash-latest、gemini-pro-latest',
    keyHint: 'Google AI Studio（aistudio.google.com）→ Get API key，有免費額度',
  ),
  AiProvider(
    id: 'anthropic',
    label: 'Anthropic Claude',
    format: AiFormat.anthropic,
    baseUrl: 'https://api.anthropic.com/v1',
    defaultModel: 'claude-opus-5-5',
    modelHint: '例如 claude-opus-5-5、claude-sonnet-5-5、claude-haiku-5-5',
    keyHint: 'Claude 開發者平台（platform.claude.com）→ API Keys',
  ),
  AiProvider(
    id: 'openai',
    label: 'OpenAI（ChatGPT）',
    format: AiFormat.openai,
    baseUrl: 'https://api.openai.com/v1',
    modelHint: '按「載入模型清單」挑選，或自行填入模型名稱',
    keyHint: 'OpenAI 平台（platform.openai.com）→ API keys',
  ),
  AiProvider(
    id: 'openrouter',
    label: 'OpenRouter（一把 Key 用多家模型）',
    format: AiFormat.openai,
    baseUrl: 'https://openrouter.ai/api/v1',
    defaultModel: 'openrouter/auto',
    modelHint: 'openrouter/auto 自動挑選；也可填 anthropic/…、openai/…、google/… 等',
    keyHint: 'openrouter.ai → Keys；一把 Key 可切換 GPT、Claude、Gemini 等上百種模型',
  ),
  AiProvider(
    id: 'xai',
    label: 'xAI Grok',
    format: AiFormat.openai,
    baseUrl: 'https://api.x.ai/v1',
    modelHint: '按「載入模型清單」挑選，或自行填入模型名稱',
    keyHint: 'xAI 主控台（console.x.ai）→ API Keys',
  ),
  AiProvider(
    id: 'deepseek',
    label: 'DeepSeek',
    format: AiFormat.openai,
    baseUrl: 'https://api.deepseek.com',
    defaultModel: 'deepseek-chat',
    modelHint: '例如 deepseek-chat、deepseek-reasoner',
    keyHint: 'DeepSeek 開放平台（platform.deepseek.com）→ API keys',
    note: 'DeepSeek 的 API 目前不收圖片，只能用在文字問答',
  ),
  AiProvider(
    id: 'mistral',
    label: 'Mistral',
    format: AiFormat.openai,
    baseUrl: 'https://api.mistral.ai/v1',
    defaultModel: 'mistral-large-latest',
    modelHint: '例如 mistral-large-latest、mistral-medium-latest',
    keyHint: 'Mistral 主控台（console.mistral.ai）→ API Keys',
  ),
  AiProvider(
    id: 'groq',
    label: 'Groq',
    format: AiFormat.openai,
    baseUrl: 'https://api.groq.com/openai/v1',
    modelHint: '按「載入模型清單」挑選，或自行填入模型名稱',
    keyHint: 'Groq 主控台（console.groq.com）→ API Keys',
  ),
  AiProvider(
    id: 'custom',
    label: '自訂（OpenAI 相容／本機 Ollama、LM Studio）',
    format: AiFormat.openai,
    baseUrl: '',
    modelHint: '填入該服務的模型名稱，例如 llama3.2、qwen2.5',
    keyHint: '本機 Ollama、LM Studio 不需要金鑰，可留空',
    keyOptional: true,
    note: '服務網址填到 /v1 為止，例如 http://localhost:11434/v1（Ollama）、http://localhost:1234/v1（LM Studio）',
  ),
];

AiProvider aiProviderById(String? id) => aiProviders.firstWhere((p) => p.id == id, orElse: () => aiProviders.first);

/// 送給 AI 的一張圖片（base64，不含 data: 前綴）
class AiImage {
  const AiImage(this.mimeType, this.base64Data);
  final String mimeType, base64Data;
}

/// 一則對話；role 只有 user／model（各格式送出時再轉成 assistant 等）
class AiMessage {
  const AiMessage(this.role, this.text, {this.images = const []});
  final String role, text;
  final List<AiImage> images;
}

/// 使用者對某家服務的設定
class AiSettings {
  const AiSettings({required this.provider, this.apiKey = '', this.model = '', this.baseUrl = ''});
  final AiProvider provider;
  final String apiKey, model, baseUrl;

  /// 空白回預設；Gemini 容許貼上 "models/xxx"
  String get resolvedModel {
    var m = model.trim();
    if (provider.format == AiFormat.gemini && m.startsWith('models/')) m = m.substring('models/'.length);
    return m.isEmpty ? provider.defaultModel : m;
  }

  String get resolvedBaseUrl {
    final u = (provider.baseUrl.isEmpty ? baseUrl : provider.baseUrl).trim();
    return u.endsWith('/') ? u.substring(0, u.length - 1) : u;
  }

  /// 送出前檢查；回傳 null＝可以送
  String? get problem {
    if (apiKey.trim().isEmpty && !provider.keyOptional) return '請先填寫 ${provider.label} 的 API Key';
    if (resolvedBaseUrl.isEmpty) return '請先填寫服務網址（例如 http://localhost:11434/v1）';
    if (!RegExp(r'^https?://').hasMatch(resolvedBaseUrl)) return '服務網址須以 http:// 或 https:// 開頭';
    if (resolvedModel.isEmpty) return '請先填寫模型名稱，或按「載入模型清單」挑選';
    return null;
  }
}

class AiRequest {
  const AiRequest(this.url, this.headers, this.body, {this.method = 'POST'});
  final Uri url;
  final Map<String, String> headers;
  final String? body;
  final String method;
}

class AiReply {
  const AiReply(this.text, {this.error = false});
  final String text;
  final bool error;
}

class AiProviders {
  static const anthropicVersion = '2026-10-21';

  /// 支援伺服器端備援的 Claude 模型：安全分類器拒答時改由 Anthropic 建議的模型回答（Haiku 不支援）
  static const _anthropicFallbackModels = {
    'claude-fable-5-2', 'claude-fable-5-1', 'claude-opus-5-5', 'claude-opus-5', 'claude-sonnet-5-5',
  };

  /// 組出對話請求。[json] 要求回答只輸出 JSON（看圖辨識用）；[browser] 為 PWA 專用標頭（App 用不到）
  static AiRequest chatRequest(AiSettings s, List<AiMessage> messages,
      {double temperature = 0.7, int maxTokens = 8192, bool json = false, bool browser = false}) {
    final base = s.resolvedBaseUrl, model = s.resolvedModel, key = s.apiKey.trim();
    switch (s.provider.format) {
      case AiFormat.gemini:
        final contents = [
          for (final m in messages)
            {
              // 只有一則時沿用舊版請求格式（不帶 role）
              if (messages.length > 1) 'role': m.role == 'model' ? 'model' : 'user',
              'parts': [
                for (final img in m.images) {'inline_data': {'mime_type': img.mimeType, 'data': img.base64Data}},
                {'text': m.text},
              ],
            }
        ];
        return AiRequest(
          Uri.parse('$base/models/${Uri.encodeComponent(model)}:generateContent'),
          {'Content-Type': 'application/json; charset=utf-8', 'x-goog-api-key': key},
          jsonEncode({
            'contents': contents,
            'generationConfig': {
              'temperature': temperature,
              // 2.5 以後的 Flash 會先「思考」再回答，思考也算輸出額度，給寬一點以免被截斷
              'maxOutputTokens': maxTokens,
              if (json) 'responseMimeType': 'application/json',
            },
          }),
        );
      case AiFormat.anthropic:
        // 新版 API 不收 temperature；思考由模型自行調整（adaptive，不另設定）
        final fallback = _anthropicFallbackModels.contains(model);
        return AiRequest(
          Uri.parse('$base/messages'),
          {
            'Content-Type': 'application/json; charset=utf-8',
            'x-api-key': key,
            'anthropic-version': anthropicVersion,
            if (fallback) 'anthropic-beta': 'server-side-fallback-2026-07-01',
            if (browser) 'anthropic-dangerous-direct-browser-access': 'true',
          },
          jsonEncode({
            'model': model,
            'max_tokens': maxTokens < 16000 ? 16000 : maxTokens,
            if (fallback) 'fallbacks': 'default',
            'messages': [
              for (final m in messages)
                {
                  'role': m.role == 'model' ? 'assistant' : 'user',
                  'content': [
                    for (final img in m.images)
                      {
                        'type': 'image',
                        'source': {'type': 'base64', 'media_type': img.mimeType, 'data': img.base64Data},
                      },
                    {'type': 'text', 'text': m.text},
                  ],
                }
            ],
          }),
        );
      case AiFormat.openai:
        // 不送 temperature／max_tokens：部分推理模型只接受預設值，交給各家預設最穩
        return AiRequest(
          Uri.parse('$base/chat/completions'),
          {
            'Content-Type': 'application/json; charset=utf-8',
            if (key.isNotEmpty) 'Authorization': 'Bearer $key',
          },
          jsonEncode({
            'model': model,
            'messages': [
              for (final m in messages)
                {
                  'role': m.role == 'model' ? 'assistant' : 'user',
                  'content': m.images.isEmpty
                      ? m.text
                      : [
                          for (final img in m.images)
                            {
                              'type': 'image_url',
                              'image_url': {'url': 'data:${img.mimeType};base64,${img.base64Data}'},
                            },
                          {'type': 'text', 'text': m.text},
                        ],
                }
            ],
            if (json) 'response_format': {'type': 'json_object'},
          }),
        );
    }
  }

  /// 從 API 錯誤回應取出 error.message（三種格式都是這個位置），取不到就回原文
  static String extractApiError(String body) {
    try {
      final j = jsonDecode(body);
      if (j is Map && j['error'] is Map && j['error']['message'] is String) return j['error']['message'] as String;
      if (j is Map && j['error'] is String) return j['error'] as String;
    } catch (_) {}
    return body.length > 500 ? '${body.substring(0, 500)}…' : body;
  }

  static AiReply parseChat(AiSettings s, int status, String body) {
    final model = s.resolvedModel, label = s.provider.label;
    if (status != 200) {
      final hint = status == 404
          ? '\n\n模型「$model」不存在或已退役，請改填其他模型名稱${s.provider.defaultModel.isEmpty ? '' : '（留空則用預設 ${s.provider.defaultModel}）'}，或按「載入模型清單」挑選。'
          : status == 401 || status == 403
              ? '\n\n金鑰無效或沒有權限，請確認填的是 $label 的 API Key。'
              : status == 429
                  ? '\n\n超過使用額度或請求太頻繁，請稍後再試或到 $label 檢查額度。'
                  : '';
      return AiReply('API 呼叫失敗（狀態碼 $status，$label／$model）：${extractApiError(body)}$hint', error: true);
    }
    final Map<String, dynamic> j;
    try {
      j = jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      return AiReply('API 回應不是有效的 JSON（$label）', error: true);
    }
    switch (s.provider.format) {
      case AiFormat.gemini:
        return AiReply(geminiText(j));
      case AiFormat.anthropic:
        // 先看 stop_reason：拒答時 content 可能是空的
        final stop = j['stop_reason'];
        final text = [
          for (final b in (j['content'] as List? ?? const []))
            if (b is Map && b['type'] == 'text' && b['text'] is String) b['text'] as String
        ].join();
        if (stop == 'refusal') {
          final cat = (j['stop_details'] as Map?)?['category'];
          return AiReply('Claude 拒絕回答這個問題${cat == null ? '' : '（類別：$cat）'}，請換個問法再試。');
        }
        if (text.isEmpty) return AiReply('未能取得有效回答（結束原因：${stop ?? '未知'}），請換個問法再試。');
        return AiReply(stop == 'max_tokens' ? '$text\n\n（回答過長，已被截斷）' : text);
      case AiFormat.openai:
        final choices = j['choices'] as List?;
        if (choices == null || choices.isEmpty) return const AiReply('未能取得有效回答，請稍後重試。');
        final c = choices.first as Map;
        final msg = c['message'] as Map?;
        final content = msg?['content'];
        final text = content is String
            ? content
            : content is List
                ? [for (final p in content) if (p is Map && p['text'] is String) p['text'] as String].join()
                : '';
        final reason = c['finish_reason'];
        if (text.isEmpty) {
          final refusal = msg?['refusal'];
          if (refusal is String && refusal.isNotEmpty) return AiReply('模型拒絕回答：$refusal');
          return AiReply('未能取得有效回答（結束原因：${reason ?? '未知'}），請換個問法再試。');
        }
        return AiReply(reason == 'length' ? '$text\n\n（回答過長，已被截斷）' : text);
    }
  }

  /// Gemini 回應：合併非思考段落；截斷、無回答、被安全過濾時給說明
  static String geminiText(Map<String, dynamic> json) {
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

  /// 「載入模型清單」的請求
  static AiRequest modelsRequest(AiSettings s, {bool browser = false}) {
    final base = s.resolvedBaseUrl, key = s.apiKey.trim();
    return switch (s.provider.format) {
      AiFormat.gemini => AiRequest(Uri.parse('$base/models?pageSize=1000'), {'x-goog-api-key': key}, null, method: 'GET'),
      AiFormat.anthropic => AiRequest(
          Uri.parse('$base/models?limit=1000'),
          {
            'x-api-key': key,
            'anthropic-version': anthropicVersion,
            if (browser) 'anthropic-dangerous-direct-browser-access': 'true',
          },
          null,
          method: 'GET'),
      AiFormat.openai =>
        AiRequest(Uri.parse('$base/models'), {if (key.isNotEmpty) 'Authorization': 'Bearer $key'}, null, method: 'GET'),
    };
  }

  /// 模型清單（依名稱排序）；Gemini 只列能對話的模型
  static List<String> parseModels(AiSettings s, String body) {
    final j = jsonDecode(body);
    if (j is! Map) return const [];
    final out = <String>[];
    if (s.provider.format == AiFormat.gemini) {
      for (final m in (j['models'] as List? ?? const [])) {
        if (m is! Map || m['name'] is! String) continue;
        final methods = m['supportedGenerationMethods'];
        if (methods is List && !methods.contains('generateContent')) continue;
        out.add((m['name'] as String).replaceFirst('models/', ''));
      }
    } else {
      for (final m in (j['data'] as List? ?? const [])) {
        if (m is Map && m['id'] is String) out.add(m['id'] as String);
      }
    }
    return out..sort();
  }

  /// 測試用：設定後改用這個函式送出（回傳狀態碼與回應本文），不連網
  static Future<(int, String)> Function(AiRequest request)? debugTransport;

  static Future<(int, String)> _send(AiRequest r, Duration timeout, RequestCancellation? cancellation,
      [Future<(int, String)> Function(AiRequest)? transport]) async {
    final t = transport ?? debugTransport;
    if (t != null) {
      final op = t(r).timeout(timeout);
      return await (cancellation?.bind(op) ?? op);
    }
    final resp = await requestText(r.url,
        method: r.method, body: r.body, headers: r.headers, timeout: timeout, maxBytes: 4 * 1024 * 1024, cancellation: cancellation);
    return (resp.status, resp.body);
  }

  /// 送出對話；連線例外也轉成 [AiReply]（error: true），畫面不必另外接例外
  static Future<AiReply> chat(AiSettings s, List<AiMessage> messages,
      {double temperature = 0.7,
      int maxTokens = 8192,
      bool json = false,
      RequestCancellation? cancellation,
      Duration timeout = const Duration(seconds: 90),
      Future<(int, String)> Function(AiRequest)? transport}) async {
    final problem = s.problem;
    if (problem != null) return AiReply(problem, error: true);
    try {
      final (status, body) = await _send(
          chatRequest(s, messages, temperature: temperature, maxTokens: maxTokens, json: json), timeout, cancellation,
          transport);
      return parseChat(s, status, body);
    } catch (e) {
      return AiReply('請求發生例外：$e', error: true);
    }
  }

  static Future<List<String>> listModels(AiSettings s, {Duration timeout = const Duration(seconds: 30)}) async {
    if (s.apiKey.trim().isEmpty && !s.provider.keyOptional) throw StateError('請先填寫 ${s.provider.label} 的 API Key');
    if (s.resolvedBaseUrl.isEmpty) throw StateError('請先填寫服務網址');
    final (status, body) = await _send(modelsRequest(s), timeout, null);
    if (status != 200) throw StateError('無法取得模型清單（狀態碼 $status）：${extractApiError(body)}');
    return parseModels(s, body);
  }
}

/// 設定檔裡的 AI 欄位。Gemini 沿用舊欄位（gemini_api_key／gemini_model），其他服務存在 ai_* 對照表；
/// ai_api_keys 與 gemini_api_key 一樣只進系統安全憑證區，不寫入資料檔與備份（見 library_repository.dart）。
class AiSettingsStore {
  static const providerKey = 'ai_provider';
  static const modelsKey = 'ai_models';
  static const keysKey = 'ai_api_keys';
  static const baseUrlKey = 'ai_base_url';
  static const geminiKey = 'gemini_api_key';
  static const geminiModel = 'gemini_model';

  static Map<String, String> _map(Object? v) =>
      v is Map ? {for (final e in v.entries) if (e.value is String) e.key.toString(): e.value as String} : {};

  static AiProvider currentProvider(Map<String, dynamic> settings) => aiProviderById(settings[providerKey] as String?);

  static AiSettings read(Map<String, dynamic> settings, [String? providerId]) {
    final p = providerId == null ? currentProvider(settings) : aiProviderById(providerId);
    final gem = p.id == 'gemini';
    return AiSettings(
      provider: p,
      apiKey: (gem ? settings[geminiKey] as String? : _map(settings[keysKey])[p.id]) ?? '',
      model: (gem ? settings[geminiModel] as String? : _map(settings[modelsKey])[p.id]) ?? '',
      baseUrl: p.baseUrl.isEmpty ? (settings[baseUrlKey] as String? ?? '') : '',
    );
  }

  /// 存入並設為目前使用的服務；空值會移除該欄位
  static void write(Map<String, dynamic> settings, AiSettings s) {
    final id = s.provider.id;
    settings[providerKey] = id;
    void put(String field, String mapKey, String value) {
      if (id == 'gemini') {
        if (value.trim().isEmpty) {
          settings.remove(field);
        } else {
          settings[field] = value.trim();
        }
        return;
      }
      final m = _map(settings[mapKey]);
      if (value.trim().isEmpty) {
        m.remove(id);
      } else {
        m[id] = value.trim();
      }
      if (m.isEmpty) {
        settings.remove(mapKey);
      } else {
        settings[mapKey] = m;
      }
    }

    put(geminiKey, keysKey, s.apiKey);
    put(geminiModel, modelsKey, s.model);
    if (s.provider.baseUrl.isEmpty) {
      if (s.baseUrl.trim().isEmpty) {
        settings.remove(baseUrlKey);
      } else {
        settings[baseUrlKey] = s.baseUrl.trim();
      }
    }
  }
}
