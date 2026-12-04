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
    this.shortLabel = '',
    this.defaultModel = '',
    this.modelHint = '',
    this.keyHint = '',
    this.consoleUrl = '',
    this.keyOptional = false,
    this.supportsVision = true,
    this.quickChip = false,
    this.note = '',
  });

  final String id, label, shortLabel;
  final AiFormat format;

  /// 空字串＝由使用者填（自訂服務）
  final String baseUrl;

  /// 預設模型；空字串＝沒有長期有效的別名，須自己填或「載入模型清單」挑
  final String defaultModel;
  final String modelHint, keyHint, consoleUrl, note;

  /// 本機服務（Ollama、LM Studio、自訂）不需要金鑰
  final bool keyOptional;

  /// 是否支援傳送圖片進行看圖辨識
  final bool supportsVision;

  /// 是否顯示於上方常用服務快捷切換列
  final bool quickChip;
}

/// 新增服務時兩端（本檔與 mobile/ai_providers.js）一起加
const aiProviders = <AiProvider>[
  AiProvider(
    id: 'gemini',
    label: 'Google Gemini',
    shortLabel: 'Gemini',
    format: AiFormat.gemini,
    baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
    defaultModel: 'gemini-flash-latest',
    modelHint: '例如 gemini-flash-latest、gemini-pro-latest',
    keyHint: 'Google AI Studio（aistudio.google.com）→ Get API key，有免費額度',
    consoleUrl: 'https://aistudio.google.com/apikey',
    quickChip: true,
  ),
  AiProvider(
    id: 'openai',
    label: 'OpenAI（ChatGPT）',
    shortLabel: 'OpenAI',
    format: AiFormat.openai,
    baseUrl: 'https://api.openai.com/v1',
    modelHint: '例如 gpt-5、gpt-5-mini、gpt-4.1，或按「載入模型清單」挑選',
    keyHint: 'OpenAI 平台（platform.openai.com）→ API keys',
    consoleUrl: 'https://platform.openai.com/api-keys',
    quickChip: true,
  ),
  AiProvider(
    id: 'anthropic',
    label: 'Anthropic Claude',
    shortLabel: 'Claude',
    format: AiFormat.anthropic,
    baseUrl: 'https://api.anthropic.com/v1',
    defaultModel: 'claude-opus-5-5',
    modelHint: '例如 claude-opus-5-5、claude-sonnet-5-5、claude-haiku-5-5',
    keyHint: 'Claude 開發者平台（platform.claude.com）→ API Keys',
    consoleUrl: 'https://platform.claude.com/settings/keys',
    quickChip: true,
  ),
  AiProvider(
    id: 'openrouter',
    label: 'OpenRouter（一把 Key 用多家模型）',
    shortLabel: 'OpenRouter',
    format: AiFormat.openai,
    baseUrl: 'https://openrouter.ai/api/v1',
    defaultModel: 'openrouter/auto',
    modelHint: 'openrouter/auto 自動挑選；也可填 anthropic/…、openai/…、google/… 等',
    keyHint: 'openrouter.ai → Keys；一把 Key 可切換 GPT、Claude、Gemini 等上百種模型',
    consoleUrl: 'https://openrouter.ai/keys',
    quickChip: true,
  ),
  AiProvider(
    id: 'xai',
    label: 'xAI Grok',
    shortLabel: 'Grok',
    format: AiFormat.openai,
    baseUrl: 'https://api.x.ai/v1',
    modelHint: '例如 grok-4、grok-3-mini，或按「載入模型清單」挑選',
    keyHint: 'xAI 主控台（console.x.ai）→ API Keys',
    consoleUrl: 'https://console.x.ai/',
    quickChip: true,
  ),
  AiProvider(
    id: 'deepseek',
    label: 'DeepSeek',
    shortLabel: 'DeepSeek',
    format: AiFormat.openai,
    baseUrl: 'https://api.deepseek.com',
    defaultModel: 'deepseek-chat',
    modelHint: '例如 deepseek-chat、deepseek-reasoner',
    keyHint: 'DeepSeek 開放平台（platform.deepseek.com）→ API keys',
    consoleUrl: 'https://platform.deepseek.com/api_keys',
    supportsVision: false,
    quickChip: true,
    note: 'DeepSeek 的 API 目前不收圖片，只能用在文字問答',
  ),
  AiProvider(
    id: 'perplexity',
    label: 'Perplexity（Sonar 聯網搜尋）',
    shortLabel: 'Perplexity',
    format: AiFormat.openai,
    baseUrl: 'https://api.perplexity.ai',
    defaultModel: 'sonar',
    modelHint: '例如 sonar、sonar-pro、sonar-reasoning-pro',
    keyHint: 'Perplexity 設定（perplexity.ai/settings/api）→ API Keys',
    consoleUrl: 'https://www.perplexity.ai/settings/api',
    quickChip: true,
    note: 'Perplexity 不提供模型清單 API，請直接填 sonar、sonar-pro 或 sonar-reasoning-pro',
  ),
  AiProvider(
    id: 'mistral',
    label: 'Mistral',
    shortLabel: 'Mistral',
    format: AiFormat.openai,
    baseUrl: 'https://api.mistral.ai/v1',
    defaultModel: 'mistral-large-latest',
    modelHint: '例如 mistral-large-latest、mistral-medium-latest',
    keyHint: 'Mistral 主控台（console.mistral.ai）→ API Keys',
    consoleUrl: 'https://console.mistral.ai/api-keys',
  ),
  AiProvider(
    id: 'groq',
    label: 'Groq（高速推論）',
    shortLabel: 'Groq',
    format: AiFormat.openai,
    baseUrl: 'https://api.groq.com/openai/v1',
    modelHint: '例如 llama-3.3-70b-versatile，或按「載入模型清單」挑選',
    keyHint: 'Groq 主控台（console.groq.com）→ API Keys',
    consoleUrl: 'https://console.groq.com/keys',
    quickChip: true,
  ),
  AiProvider(
    id: 'together',
    label: 'Together AI',
    shortLabel: 'Together',
    format: AiFormat.openai,
    baseUrl: 'https://api.together.xyz/v1',
    modelHint: '按「載入模型清單」挑選，或填入 Together 模型名稱',
    keyHint: 'Together 平台（api.together.ai）→ API Keys',
    consoleUrl: 'https://api.together.ai/settings/api-keys',
  ),
  AiProvider(
    id: 'fireworks',
    label: 'Fireworks AI',
    shortLabel: 'Fireworks',
    format: AiFormat.openai,
    baseUrl: 'https://api.fireworks.ai/inference/v1',
    modelHint: '按「載入模型清單」挑選，或填入 accounts/fireworks/models/…',
    keyHint: 'Fireworks 主控台（fireworks.ai/account/api-keys）→ Create API Key',
    consoleUrl: 'https://fireworks.ai/account/api-keys',
  ),
  AiProvider(
    id: 'cerebras',
    label: 'Cerebras（超高速推論）',
    shortLabel: 'Cerebras',
    format: AiFormat.openai,
    baseUrl: 'https://api.cerebras.ai/v1',
    modelHint: '例如 llama-3.3-70b、qwen-3-32b，或按「載入模型清單」挑選',
    keyHint: 'Cerebras Cloud（cloud.cerebras.ai）→ API Keys',
    consoleUrl: 'https://cloud.cerebras.ai/',
    supportsVision: false,
    note: 'Cerebras 主打超高速文字推論，不收圖片',
  ),
  AiProvider(
    id: 'cohere',
    label: 'Cohere',
    shortLabel: 'Cohere',
    format: AiFormat.openai,
    baseUrl: 'https://api.cohere.ai/compatibility/v1',
    defaultModel: 'command-a-03-2025',
    modelHint: '例如 command-a-03-2025、command-r-plus',
    keyHint: 'Cohere Dashboard（dashboard.cohere.com）→ API Keys',
    consoleUrl: 'https://dashboard.cohere.com/api-keys',
  ),
  AiProvider(
    id: 'qwen',
    label: '阿里雲 通義千問 Qwen（國際版）',
    shortLabel: 'Qwen',
    format: AiFormat.openai,
    baseUrl: 'https://dashscope-intl.aliyuncs.com/compatible-mode/v1',
    defaultModel: 'qwen-plus',
    modelHint: '例如 qwen-plus、qwen-max、qwen-turbo',
    keyHint: '阿里雲百煉 Model Studio（modelstudio.console.alibabacloud.com）→ API-KEY',
    consoleUrl: 'https://modelstudio.console.alibabacloud.com/',
    quickChip: true,
    note: '中國大陸帳號請改選「自訂」並填 https://dashscope.aliyuncs.com/compatible-mode/v1',
  ),
  AiProvider(
    id: 'moonshot',
    label: 'Moonshot Kimi',
    shortLabel: 'Kimi',
    format: AiFormat.openai,
    baseUrl: 'https://api.moonshot.ai/v1',
    modelHint: '例如 kimi-k2-0905-preview、moonshot-v1-auto，或按「載入模型清單」挑選',
    keyHint: 'Moonshot 開放平台（platform.moonshot.ai）→ API Key 管理',
    consoleUrl: 'https://platform.moonshot.ai/console/api-keys',
    quickChip: true,
    note: '中國大陸帳號請改選「自訂」並填 https://api.moonshot.cn/v1',
  ),
  AiProvider(
    id: 'zhipu',
    label: '智譜 AI（GLM）',
    shortLabel: 'GLM',
    format: AiFormat.openai,
    baseUrl: 'https://open.bigmodel.cn/api/paas/v4',
    defaultModel: 'glm-4-plus',
    modelHint: '例如 glm-4-plus、glm-4.5、glm-4-flash',
    keyHint: '智譜開放平台（open.bigmodel.cn）→ API Keys',
    consoleUrl: 'https://open.bigmodel.cn/usercenter/apikeys',
    quickChip: true,
    note: '海外 Z.AI 帳號請改選「自訂」並填 https://api.z.ai/api/paas/v4',
  ),
  AiProvider(
    id: 'siliconflow',
    label: 'SiliconFlow（矽基流動）',
    shortLabel: 'SiliconFlow',
    format: AiFormat.openai,
    baseUrl: 'https://api.siliconflow.cn/v1',
    modelHint: '按「載入模型清單」挑選，例如 deepseek-ai/DeepSeek-V3、Qwen/Qwen2.5-72B-Instruct',
    keyHint: 'SiliconFlow（cloud.siliconflow.cn）→ API 金鑰',
    consoleUrl: 'https://cloud.siliconflow.cn/account/ak',
  ),
  AiProvider(
    id: 'ollama',
    label: 'Ollama（本機免費離線）',
    shortLabel: 'Ollama',
    format: AiFormat.openai,
    baseUrl: 'http://localhost:11434/v1',
    modelHint: '填入本機已下載模型（如 qwen2.5、llama3.2），或按「載入模型清單」',
    keyHint: '本機 Ollama 不需要金鑰，可留空',
    consoleUrl: 'https://ollama.com/',
    keyOptional: true,
    quickChip: true,
    note: '免金鑰、資料完全不離開電腦；遠端主機請改選「自訂」',
  ),
  AiProvider(
    id: 'lmstudio',
    label: 'LM Studio（本機免費離線）',
    shortLabel: 'LM Studio',
    format: AiFormat.openai,
    baseUrl: 'http://localhost:1234/v1',
    modelHint: '先在 LM Studio 啟動 Local Server，再按「載入模型清單」挑選',
    keyHint: '本機 LM Studio 不需要金鑰，可留空',
    consoleUrl: 'https://lmstudio.ai/',
    keyOptional: true,
    note: '免金鑰、資料完全不離開電腦；遠端主機請改選「自訂」',
  ),
  AiProvider(
    id: 'custom',
    label: '自訂（任何 OpenAI 相容 API）',
    shortLabel: '自訂',
    format: AiFormat.openai,
    baseUrl: '',
    modelHint: '填入該服務的模型名稱，或按「載入模型清單」挑選',
    keyHint: '若為本機服務或免驗證端點，API Key 可留空',
    keyOptional: true,
    quickChip: true,
    note: '服務網址填到 /v1 為止，例如 http://localhost:11434/v1（Ollama）、https://dashscope.aliyuncs.com/compatible-mode/v1（通義大陸版）',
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
