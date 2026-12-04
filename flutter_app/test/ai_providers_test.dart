// 多家 AI 服務：請求格式、回應解析、模型清單、金鑰存放（與 PWA mobile/ai_providers_test.mjs 對應）
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ziwei/ai_assistant.dart';
import 'package:ziwei/ai_assistant_ui.dart';
import 'package:ziwei/ai_providers.dart';
import 'package:ziwei/credential_store.dart';
import 'package:ziwei/kb.dart';
import 'package:ziwei/library_data.dart';
import 'package:ziwei/library_repository.dart';
import 'package:ziwei/ziwei.dart' as zw;

class _MemCredentials implements CredentialStore {
  Map<String, String> values = {};
  @override
  Future<Map<String, String>> read() async => Map.from(values);
  @override
  Future<void> write(Map<String, String> data) async => values = Map.from(data);
}

AiSettings _s(String id, {String key = 'KEY', String model = '', String baseUrl = ''}) =>
    AiSettings(provider: aiProviderById(id), apiKey: key, model: model, baseUrl: baseUrl);

const _img = AiImage('image/png', 'iVBORw0KGgo=');

void main() {
  tearDown(() => AiProviders.debugTransport = null);

  test('服務清單：20 家主流服務、id 不重複；OpenAI 相容服務共用同一格式', () {
    expect(aiProviders.map((p) => p.id).toSet(), hasLength(aiProviders.length));
    expect(aiProviders.map((p) => p.id), [
      'gemini', 'openai', 'anthropic', 'openrouter', 'xai', 'deepseek', 'perplexity', 'mistral', 'groq',
      'together', 'fireworks', 'cerebras', 'cohere', 'qwen', 'moonshot', 'zhipu', 'siliconflow',
      'ollama', 'lmstudio', 'custom',
    ]);
    expect(aiProviders.where((p) => p.format == AiFormat.openai), hasLength(18));
    expect(aiProviders.where((p) => !p.supportsVision).map((p) => p.id), ['deepseek', 'cerebras']);
    expect(aiProviders.where((p) => p.keyOptional).map((p) => p.id), ['ollama', 'lmstudio', 'custom']);
    expect(aiProviders.every((p) => p.shortLabel.isNotEmpty), isTrue);
    expect(aiProviders.where((p) => p.id != 'custom').every((p) => p.consoleUrl.startsWith('https://')), isTrue);
    expect(aiProviderById('不存在').id, 'gemini');
  });

  test('Gemini：請求格式與舊版相同（單則不帶 role），圖片用 inline_data，JSON 模式', () {
    final r = AiProviders.chatRequest(_s('gemini', model: 'models/gemini-x'), [const AiMessage('user', '問題')]);
    expect(r.url.toString(), 'https://generativelanguage.googleapis.com/v1beta/models/gemini-x:generateContent');
    expect(r.headers['x-goog-api-key'], 'KEY');
    final body = jsonDecode(r.body!) as Map;
    expect(body['contents'], [
      {'parts': [{'text': '問題'}]}
    ]);
    expect(body['generationConfig'], {'temperature': 0.7, 'maxOutputTokens': 8192});

    final multi = jsonDecode(AiProviders.chatRequest(_s('gemini'), [
      const AiMessage('user', '一'),
      const AiMessage('model', '二'),
      const AiMessage('user', '看圖', images: [_img]),
    ], json: true).body!) as Map;
    expect((multi['contents'] as List).map((c) => c['role']), ['user', 'model', 'user']);
    expect((multi['contents'] as List).last['parts'].first, {'inline_data': {'mime_type': 'image/png', 'data': 'iVBORw0KGgo='}});
    expect(multi['generationConfig']['responseMimeType'], 'application/json');
    expect(_s('gemini').resolvedModel, 'gemini-flash-latest');
  });

  test('Claude：原生 Messages API、版本標頭、伺服器端備援、圖片區塊、不送 temperature', () {
    final r = AiProviders.chatRequest(_s('anthropic'), [
      const AiMessage('user', '一'),
      const AiMessage('model', '二'),
      const AiMessage('user', '看圖', images: [_img]),
    ]);
    expect(r.url.toString(), 'https://api.anthropic.com/v1/messages');
    expect(r.headers['x-api-key'], 'KEY');
    expect(r.headers['anthropic-version'], AiProviders.anthropicVersion);
    expect(r.headers['anthropic-beta'], 'server-side-fallback-2026-07-01');
    expect(r.headers.containsKey('anthropic-dangerous-direct-browser-access'), isFalse, reason: 'App 不需要瀏覽器標頭');
    final body = jsonDecode(r.body!) as Map;
    expect(body['model'], 'claude-opus-5-5');
    expect(body['fallbacks'], 'default');
    expect(body.containsKey('temperature'), isFalse);
    expect(body['max_tokens'], greaterThanOrEqualTo(16000));
    final msgs = body['messages'] as List;
    expect(msgs.map((m) => m['role']), ['user', 'assistant', 'user']);
    expect(msgs.last['content'].first, {
      'type': 'image',
      'source': {'type': 'base64', 'media_type': 'image/png', 'data': 'iVBORw0KGgo='}
    });
    // Haiku 沒有伺服器端備援：不送 fallbacks 與 beta 標頭
    final haiku = AiProviders.chatRequest(_s('anthropic', model: 'claude-haiku-5-5'), [const AiMessage('user', 'x')]);
    expect(haiku.headers.containsKey('anthropic-beta'), isFalse);
    expect((jsonDecode(haiku.body!) as Map).containsKey('fallbacks'), isFalse);
    expect(AiProviders.chatRequest(_s('anthropic'), [const AiMessage('user', 'x')], browser: true)
        .headers['anthropic-dangerous-direct-browser-access'], 'true');
  });

  test('OpenAI 相容：Bearer、assistant 角色、圖片用 data URL、不送 temperature／max_tokens', () {
    final r = AiProviders.chatRequest(_s('openai', model: 'gpt-x'), [
      const AiMessage('user', '一'),
      const AiMessage('model', '二'),
      const AiMessage('user', '看圖', images: [_img]),
    ], json: true);
    expect(r.url.toString(), 'https://api.openai.com/v1/chat/completions');
    expect(r.headers['Authorization'], 'Bearer KEY');
    final body = jsonDecode(r.body!) as Map;
    expect(body.keys.toSet(), {'model', 'messages', 'response_format'});
    final msgs = body['messages'] as List;
    expect(msgs[0], {'role': 'user', 'content': '一'});
    expect(msgs[1]['role'], 'assistant');
    expect(msgs[2]['content'][0], {'type': 'image_url', 'image_url': {'url': 'data:image/png;base64,iVBORw0KGgo='}});
    // 各家網址
    expect(AiProviders.chatRequest(_s('groq', model: 'm'), []).url.toString(), 'https://api.groq.com/openai/v1/chat/completions');
    expect(AiProviders.chatRequest(_s('deepseek'), []).url.toString(), 'https://api.deepseek.com/chat/completions');
    expect(AiProviders.chatRequest(_s('perplexity'), []).url.toString(), 'https://api.perplexity.ai/chat/completions');
    expect(AiProviders.chatRequest(_s('together', model: 'm'), []).url.toString(), 'https://api.together.xyz/v1/chat/completions');
    expect(AiProviders.chatRequest(_s('fireworks', model: 'm'), []).url.toString(), 'https://api.fireworks.ai/inference/v1/chat/completions');
    expect(AiProviders.chatRequest(_s('cerebras', model: 'm'), []).url.toString(), 'https://api.cerebras.ai/v1/chat/completions');
    expect(AiProviders.chatRequest(_s('cohere'), []).url.toString(), 'https://api.cohere.ai/compatibility/v1/chat/completions');
    expect(AiProviders.chatRequest(_s('qwen'), []).url.toString(), 'https://dashscope-intl.aliyuncs.com/compatible-mode/v1/chat/completions');
    expect(AiProviders.chatRequest(_s('moonshot', model: 'm'), []).url.toString(), 'https://api.moonshot.ai/v1/chat/completions');
    expect(AiProviders.chatRequest(_s('zhipu'), []).url.toString(), 'https://open.bigmodel.cn/api/paas/v4/chat/completions');
    expect(AiProviders.chatRequest(_s('siliconflow', model: 'm'), []).url.toString(), 'https://api.siliconflow.cn/v1/chat/completions');
    // 本機 Ollama／LM Studio 免金鑰：不送 Authorization
    final ollamaReq = AiProviders.chatRequest(_s('ollama', key: '', model: 'qwen2.5'), []);
    expect(ollamaReq.url.toString(), 'http://localhost:11434/v1/chat/completions');
    expect(ollamaReq.headers.containsKey('Authorization'), isFalse);
    final lmsReq = AiProviders.chatRequest(_s('lmstudio', key: '', model: 'local-model'), []);
    expect(lmsReq.url.toString(), 'http://localhost:1234/v1/chat/completions');
    expect(lmsReq.headers.containsKey('Authorization'), isFalse);
    // 自訂（本機端點）：網址去尾斜線、沒金鑰就不送 Authorization
    final local = AiProviders.chatRequest(_s('custom', key: '', model: 'llama3', baseUrl: 'http://localhost:11434/v1/'), []);
    expect(local.url.toString(), 'http://localhost:11434/v1/chat/completions');
    expect(local.headers.containsKey('Authorization'), isFalse);
  });

  test('送出前檢查：缺金鑰、缺模型、缺網址', () {
    expect(_s('anthropic', key: '').problem, contains('API Key'));
    expect(_s('openai').problem, contains('模型'), reason: 'OpenAI 沒有長期有效的預設模型');
    expect(_s('openai', model: 'gpt-x').problem, isNull);
    expect(_s('custom', key: '', model: 'm').problem, contains('服務網址'));
    expect(_s('custom', key: '', model: 'm', baseUrl: 'localhost:11434').problem, contains('http'));
    expect(_s('custom', key: '', model: 'm', baseUrl: 'http://localhost:11434/v1').problem, isNull);
    expect(_s('openrouter').resolvedModel, 'openrouter/auto');
  });

  test('解析回應：三種格式的文字、截斷、拒答、錯誤訊息', () {
    expect(AiProviders.parseChat(_s('gemini'), 200, jsonEncode({
      'candidates': [
        {'content': {'parts': [{'text': '想', 'thought': true}, {'text': '答'}]}, 'finishReason': 'MAX_TOKENS'}
      ]
    })).text, '答\n\n（回答過長，已被截斷）');
    expect(AiProviders.parseChat(_s('anthropic'), 200, jsonEncode({
      'content': [{'type': 'thinking', 'thinking': ''}, {'type': 'text', 'text': '甲'}, {'type': 'text', 'text': '乙'}],
      'stop_reason': 'end_turn'
    })).text, '甲乙');
    final refused = AiProviders.parseChat(_s('anthropic'), 200,
        jsonEncode({'content': [], 'stop_reason': 'refusal', 'stop_details': {'type': 'refusal', 'category': 'cyber'}}));
    expect(refused.text, contains('拒絕'));
    expect(refused.text, contains('cyber'));
    expect(AiProviders.parseChat(_s('openai', model: 'm'), 200, jsonEncode({
      'choices': [
        {'message': {'role': 'assistant', 'content': '好'}, 'finish_reason': 'length'}
      ]
    })).text, '好\n\n（回答過長，已被截斷）');
    final err = AiProviders.parseChat(_s('anthropic'), 401,
        jsonEncode({'type': 'error', 'error': {'type': 'authentication_error', 'message': 'invalid x-api-key'}}));
    expect(err.error, isTrue);
    expect(err.text, startsWith('API 呼叫失敗（狀態碼 401，Anthropic Claude／claude-opus-5-5）：invalid x-api-key'));
    expect(err.text, contains('金鑰無效'));
    expect(AiProviders.parseChat(_s('openai', model: 'gone'), 404, '{"error":{"message":"no model"}}').text, contains('載入模型清單'));
    expect(AiProviders.parseChat(_s('gemini'), 200, '<html>').error, isTrue);
  });

  test('模型清單：Gemini 只列可對話模型並去掉 models/；其他取 data[].id 排序', () {
    final g = AiProviders.parseModels(_s('gemini'), jsonEncode({
      'models': [
        {'name': 'models/gemini-b', 'supportedGenerationMethods': ['generateContent']},
        {'name': 'models/embed', 'supportedGenerationMethods': ['embedContent']},
        {'name': 'models/gemini-a', 'supportedGenerationMethods': ['generateContent', 'countTokens']},
      ]
    }));
    expect(g, ['gemini-a', 'gemini-b']);
    expect(AiProviders.parseModels(_s('openai'), '{"data":[{"id":"z"},{"id":"a"}]}'), ['a', 'z']);
    final req = AiProviders.modelsRequest(_s('anthropic'));
    expect(req.method, 'GET');
    expect(req.url.toString(), 'https://api.anthropic.com/v1/models?limit=1000');
    expect(req.headers['anthropic-version'], AiProviders.anthropicVersion);
  });

  test('AI 助教整條流程：選 Claude 時送到 Anthropic、多輪對話角色正確', () async {
    final sent = <AiRequest>[];
    AiProviders.debugTransport = (r) async {
      sent.add(r);
      return (200, jsonEncode({'content': [{'type': 'text', 'text': '第${sent.length}輪'}], 'stop_reason': 'end_turn'}));
    };
    final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final r1 = await AiAssistantEngine.ask(settings: _s('anthropic'), userPrompt: '我適合創業嗎？', chart: chart);
    expect(r1.text, '第1輪');
    expect(r1.error, isFalse);
    final r2 = await AiAssistantEngine.ask(settings: _s('anthropic'), userPrompt: '那何時？', chart: chart, history: [
      {'role': 'user', 'text': '前問'},
      {'role': 'model', 'text': '前答'},
    ]);
    expect(r2.text, '第2輪');
    final body = jsonDecode(sent.last.body!) as Map;
    expect((body['messages'] as List).map((m) => m['role']), ['user', 'assistant', 'user']);
    expect(sent.first.url.host, 'api.anthropic.com');
    expect((jsonDecode(sent.first.body!) as Map)['messages'][0]['content'][0]['text'], contains('【使用者提問】'));
  });

  test('舊測試介面 AiAssistantEngine.debugTransport 對各家都有效，金鑰取自認證標頭', () async {
    final keys = <String>[];
    AiAssistantEngine.debugTransport = (url, key, body) async {
      keys.add(key);
      return (200, jsonEncode({'choices': [{'message': {'content': 'ok'}}]}));
    };
    addTearDown(() => AiAssistantEngine.debugTransport = null);
    final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final r = await AiAssistantEngine.ask(settings: _s('openai', key: 'sk-1', model: 'm'), userPrompt: 'q', chart: chart);
    expect(r.text, 'ok');
    expect(keys, ['sk-1']);
  });

  test('連線例外轉成錯誤回覆，不丟例外', () async {
    AiProviders.debugTransport = (r) async => throw const SocketException('離線');
    final r = await AiProviders.chat(_s('openai', model: 'm'), [const AiMessage('user', 'x')]);
    expect(r.error, isTrue);
    expect(r.text, startsWith('請求發生例外'));
  });

  test('設定存取：Gemini 沿用舊欄位，其他服務各自一份；空值移除', () {
    final settings = <String, dynamic>{'gemini_api_key': 'G', 'gemini_model': 'gm'};
    expect(AiSettingsStore.currentProvider(settings).id, 'gemini');
    expect(AiSettingsStore.read(settings).apiKey, 'G');
    AiSettingsStore.write(settings, _s('anthropic', key: 'A', model: 'claude-sonnet-5-5'));
    AiSettingsStore.write(settings, _s('custom', key: '', model: 'llama3', baseUrl: 'http://localhost:11434/v1'));
    expect(settings['ai_provider'], 'custom');
    expect(settings['ai_api_keys'], {'anthropic': 'A'});
    expect(settings['ai_models'], {'anthropic': 'claude-sonnet-5-5', 'custom': 'llama3'});
    expect(settings['ai_base_url'], 'http://localhost:11434/v1');
    expect(settings['gemini_api_key'], 'G', reason: '切到別家不影響 Gemini 的金鑰');
    final claude = AiSettingsStore.read(settings, 'anthropic');
    expect((claude.apiKey, claude.model), ('A', 'claude-sonnet-5-5'));
    AiSettingsStore.write(settings, _s('anthropic', key: '', model: ''));
    expect(settings.containsKey('ai_api_keys'), isFalse);
    expect(settings['ai_models'], {'custom': 'llama3'});
  });

  test('其他服務的金鑰：不進備份、不寫入資料檔，只存系統憑證區；還原備份保留本機金鑰', () async {
    final local = LibraryData(settings: {
      'ai_provider': 'anthropic',
      'ai_api_keys': {'anthropic': 'sk-ant-secret', 'openai': 'sk-proj-secret'},
    });
    final backup = local.backup();
    expect(backup, isNot(contains('sk-ant-secret')));
    expect(backup, isNot(contains('sk-proj-secret')));
    expect(backup, contains('"ai_provider": "anthropic"'), reason: '選哪家服務不是秘密，可以跟著備份');
    final merged = local.merge(LibraryData.parseBackup(backup));
    expect(merged.settings['ai_api_keys'], {'anthropic': 'sk-ant-secret', 'openai': 'sk-proj-secret'});

    final dir = await Directory.systemTemp.createTemp('ai-keys-');
    addTearDown(() => dir.delete(recursive: true));
    final secrets = _MemCredentials();
    final repo = LibraryRepository(dir.path, credentials: secrets);
    await repo.load();
    await repo.save(local);
    for (final f in dir.listSync().whereType<File>()) {
      expect(f.readAsStringSync(), isNot(contains('sk-ant-secret')), reason: f.path);
    }
    expect(jsonDecode(secrets.values['ai_api_keys']!), {'anthropic': 'sk-ant-secret', 'openai': 'sk-proj-secret'});
    final reloaded = await LibraryRepository(dir.path, credentials: secrets).load();
    expect(reloaded.settings['ai_api_keys'], {'anthropic': 'sk-ant-secret', 'openai': 'sk-proj-secret'});
    expect(reloaded.settings['ai_provider'], 'anthropic');
  });

  test('Windows 憑證區上限 2560 位元組：八家都填真實長度的金鑰仍在範圍內', () {
    final keys = {
      'anthropic': 'sk-ant-api03-${'x' * 95}',
      'openai': 'sk-proj-${'x' * 156}',
      'openrouter': 'sk-or-v1-${'x' * 64}',
      'xai': 'xai-${'x' * 80}',
      'deepseek': 'sk-${'x' * 32}',
      'mistral': 'x' * 32,
      'groq': 'gsk_${'x' * 52}',
      'custom': 'x' * 64,
    };
    final all = jsonEncode({
      'gemini_api_key': 'AIza${'x' * 35}',
      'ai_api_keys': jsonEncode(keys),
      'webdav_pass': 'x' * 64,
      'webdav_encrypt_pass': 'x' * 64,
      'app_lock_hash': 'x' * 120,
    });
    expect(utf8.encode(all).length, lessThan(2560));
  });

  testWidgets('AI 介面：快捷晶片切換多家服務，並為各家提供動態設定教學', (tester) async {
    final chart = zw.chartFromSolar(1990, 7, 12, 4, 56, '男');
    final lib = LibraryData(settings: {
      'ai_api_keys': {'openai': 'sk-openai-saved'},
    });
    await tester.pumpWidget(MaterialApp(
      home: AiAssistantPage(chart: chart, kb: Kb(const []), libraryData: lib, initialTab: 1),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('ai-provider-chips')), findsOneWidget);
    expect(find.textContaining('OpenAI ✓'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ai-chip-qwen')));
    await tester.pumpAndSettle();
    expect(find.text('OpenAI 相容'), findsOneWidget);
    expect(find.text('支援看圖辨識'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ai-key-help')));
    await tester.pumpAndSettle();
    expect(find.text('如何取得 阿里雲 通義千問 Qwen（國際版） 金鑰'), findsOneWidget);
    expect(find.textContaining('modelstudio.console.alibabacloud.com'), findsWidgets);
    await tester.tap(find.text('我知道了'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('ai-chip-ollama')));
    await tester.pumpAndSettle();
    expect(find.text('免金鑰（本機／自訂）'), findsOneWidget);
    expect(find.text('設定說明'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('ai-key-help')));
    await tester.pumpAndSettle();
    expect(find.text('如何設定 Ollama（本機免費離線）'), findsOneWidget);
    expect(find.textContaining('ollama pull'), findsOneWidget);
  });
}
