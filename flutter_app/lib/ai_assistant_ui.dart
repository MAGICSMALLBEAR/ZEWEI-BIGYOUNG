import 'dart:async';
import 'dart:convert';

import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import 'ai_assistant.dart';
import 'ai_context.dart';
import 'ai_providers.dart';
import 'chart_text.dart' show palaceMentions;
import 'companion.dart';
import 'kb.dart';
import 'lecture_pages.dart';
import 'library_data.dart';
import 'network_request.dart';
import 'tts_service.dart';
import 'ziwei.dart' as zw;

/// AI 智能解讀助教介面
class AiAssistantPage extends StatefulWidget {
  final zw.Chart chart;
  final Kb kb;
  final LibraryData libraryData;
  final Future<void> Function(LibraryData)? onSaveLibrary;
  final Future<bool> Function(Map<String, dynamic>)? onSaveSnapshot;
  final Map<String, dynamic>? input;
  final String? profile;

  /// 三師條目（teachers.json）與格局定義：問 Gemini 時挑相關的一起附上，回答標註引用
  final List<Map<String, dynamic>> teachers;
  final Map<String, dynamic>? patterns;
  final void Function(int video, String time)? onPlayVideo;

  /// 整張命盤文字（含目前疊上的運限，見 chart_text.dart）；問 Gemini 時取代命宮摘要
  final String? chartDoc;

  /// 疊盤的流年（沒疊時 null），只用來在畫面上說明附了哪一年的運限
  final int? overlayYear;

  /// 疊盤與進階上下文所需的附加資料（來因、自化、疊宮、筆記、事件）
  final zw.Overlay? overlay;
  final Map<String, dynamic>? overlayRules;
  final Map<String, dynamic>? palaceNotes;
  final List<Map<String, dynamic>> events;

  /// 特定模式參數（例如由合盤頁直接切入雙人問答）
  final int initialTab;
  final String? customTitle;
  final String? contextNote;
  final List<String>? customQuickPrompts;

  /// 「附上三師教材」開關的預設值；時辰不詳模式為 false（暫填時辰的盤不能拿來挑教材）
  final bool withRefsDefault;

  /// 初始預填問題（例如由伴侶錦囊直通請教）
  final String? initialPrompt;

  /// 點回答裡的宮名：回到盤面標出該宮（地支索引）；null 時宮名不可點
  final void Function(int palace)? onShowPalace;

  const AiAssistantPage({
    super.key,
    required this.chart,
    required this.kb,
    required this.libraryData,
    this.onSaveLibrary,
    this.onSaveSnapshot,
    this.input,
    this.profile,
    this.teachers = const [],
    this.patterns,
    this.onPlayVideo,
    this.chartDoc,
    this.overlayYear,
    this.overlay,
    this.overlayRules,
    this.palaceNotes,
    this.events = const [],
    this.initialTab = 0,
    this.customTitle,
    this.contextNote,
    this.customQuickPrompts,
    this.withRefsDefault = true,
    this.initialPrompt,
    this.onShowPalace,
  });

  @override
  State<AiAssistantPage> createState() => _AiAssistantPageState();
}

class _ChatTurnData {
  const _ChatTurnData({
    required this.question,
    required this.wirePrompt,
    required this.answer,
    this.context,
    this.isError = false,
    this.snapshot = const {},
  });
  final String question;
  final String wirePrompt;
  final String answer;
  final AiContext? context;
  final bool isError;
  final Map<String, dynamic> snapshot;
}

class _AiAssistantPageState extends State<AiAssistantPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _apiKeyController = TextEditingController();
  final TextEditingController _modelController = TextEditingController();
  final TextEditingController _baseUrlController = TextEditingController();

  /// 目前選的 AI 服務（下拉選單；按「保存」才寫入設定）
  late String _providerId = AiSettingsStore.currentProvider(widget.libraryData.settings).id;
  bool _loadingModels = false;

  AiProvider get _provider => aiProviderById(_providerId);
  AiSettings get _aiSettings => AiSettings(
        provider: _provider,
        apiKey: _apiKeyController.text,
        model: _modelController.text,
        baseUrl: _baseUrlController.text,
      );

  bool _hasSavedKey(AiProvider p) =>
      AiSettingsStore.read(widget.libraryData.settings, p.id).apiKey.trim().isNotEmpty;

  String _formatLabel(AiFormat f) => switch (f) {
        AiFormat.gemini => 'Gemini 原生',
        AiFormat.anthropic => 'Anthropic 原生',
        AiFormat.openai => 'OpenAI 相容',
      };

  /// 把某家服務已存的金鑰、模型、網址帶進輸入框
  void _loadProvider(String id) {
    final saved = AiSettingsStore.read(widget.libraryData.settings, id);
    _providerId = id;
    _apiKeyController.text = saved.apiKey;
    _modelController.text = saved.model;
    _baseUrlController.text = saved.baseUrl;
  }
  final TextEditingController _promptController = TextEditingController();

  bool _isLoading = false;
  int _loadingPhase = 0;
  Timer? _loadingTimer;
  RequestCancellation? _request;
  final List<_ChatTurnData> _turns = [];
  final _savedSnapshots = <String>{};

  static const List<String> _loadingPhrases = [
    '正在整理命盤十二宮星曜與四化脈絡...',
    '正在比對大耕進階疊宮、簡少年實戰與三師教材...',
    'AI 正在深入推演命盤因果與吉凶落點...',
    '即將完成，正在為您編排結構化解讀報告...',
  ];

  /// 附上教材條目（預設開）；關掉就用 0.25.0 以前的提問
  late bool _withRefs = widget.withRefsDefault;

  /// 附上進階分析與筆記／事件（來因、自化、忌沖、疊宮、宮位筆記與歷史事件）
  bool _withInsights = true;
  int _contextStart = 0;

  static const List<String> _defaultQuickPrompts = [
    '請綜合三位老師的角度，分析我適合創業還是當上班族？',
    '我的正緣何時會出現？另一半大概是什麼樣的性格？',
    '我命盤中的化忌在哪裡？該如何轉化為成功的動力？',
    '今年運勢中，我最需要防範的三個盲點是什麼？',
  ];

  List<String> get _quickPrompts =>
      widget.customQuickPrompts ?? _defaultQuickPrompts;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
    _loadProvider(_providerId);
    if (widget.initialPrompt != null && widget.initialPrompt!.isNotEmpty) {
      _promptController.text = widget.initialPrompt!;
    }
  }

  /// 回答裡宮名連結的點擊辨識器：依「第幾則回答－第幾個宮名」重用，頁面關閉時釋放
  final Map<String, TapGestureRecognizer> _palaceTaps = {};

  /// AI 回答：提到的宮名（命宮、大限夫妻宮…）可點，點了回盤面標出那一宮。同 PWA ai_ui.js answerHtml
  Widget _answerText(int idx, String text, TextStyle style) {
    final onShow = widget.onShowPalace;
    final ms = onShow == null ? const <(int, int, int)>[] : palaceMentions(text, widget.chart, widget.overlay);
    if (ms.isEmpty) return SelectableText(text, key: ValueKey('ai-answer-$idx'), style: style);
    final link = TextStyle(
      color: Theme.of(context).colorScheme.primary,
      decoration: TextDecoration.underline,
      fontWeight: FontWeight.w600,
    );
    final spans = <TextSpan>[];
    var pos = 0;
    for (final (k, (a, b, palace)) in ms.indexed) {
      if (a > pos) spans.add(TextSpan(text: text.substring(pos, a)));
      final r = _palaceTaps.putIfAbsent('$idx-$k', TapGestureRecognizer.new)
        ..onTap = () {
          Navigator.of(context).maybePop();
          onShow!(palace);
        };
      spans.add(TextSpan(text: text.substring(a, b), style: link, recognizer: r));
      pos = b;
    }
    if (pos < text.length) spans.add(TextSpan(text: text.substring(pos)));
    return SelectableText.rich(TextSpan(style: style, children: spans), key: ValueKey('ai-answer-$idx'));
  }

  @override
  void dispose() {
    for (final r in _palaceTaps.values) {
      r.dispose();
    }
    _loadingTimer?.cancel();
    _request?.cancel();
    _tabController.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    _baseUrlController.dispose();
    _promptController.dispose();
    super.dispose();
  }

  void _saveApiKey() async {
    final previous = Map<String, dynamic>.from(widget.libraryData.settings);
    try {
      final s = _aiSettings;
      AiSettingsStore.write(widget.libraryData.settings, s);
      if (widget.onSaveLibrary != null) {
        await widget.onSaveLibrary!(widget.libraryData);
      }
      if (!mounted) return;
      final model = s.resolvedModel;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                '已保存 ${s.provider.label} 設定（模型：${model.isEmpty ? '尚未填寫' : model}）')),
      );
    } catch (e) {
      widget.libraryData.settings = previous;
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('設定未儲存：$e')));
      }
    }
  }

  void _changeRequestOptions(VoidCallback change) {
    setState(() {
      change();
      _contextStart = _turns.length;
    });
  }

  /// 載入目前服務的模型清單，挑一個填入模型欄
  Future<void> _pickModel() async {
    if (_loadingModels) return;
    setState(() => _loadingModels = true);
    List<String> models;
    try {
      models = await AiProviders.listModels(_aiSettings);
    } catch (e) {
      if (mounted) {
        setState(() => _loadingModels = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'.replaceFirst('Bad state: ', ''))));
      }
      return;
    }
    if (!mounted) return;
    setState(() => _loadingModels = false);
    if (models.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('這家服務沒有回傳可用的模型')));
      return;
    }
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('${_provider.label} 可用模型（${models.length}）'),
        children: [
          SizedBox(
            width: 420,
            height: 420,
            child: ListView(children: [
              for (final m in models)
                ListTile(
                  dense: true,
                  title: Text(m),
                  selected: m == _aiSettings.resolvedModel,
                  onTap: () => Navigator.pop(ctx, m),
                ),
            ]),
          ),
        ],
      ),
    );
    if (picked != null && mounted) setState(() => _modelController.text = picked);
  }

  void _askAi(String prompt, {bool preview = false}) async {
    if (_isLoading) return;
    final settings = _aiSettings;
    final problem = settings.problem;
    if (!preview && problem != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(problem)),
      );
      return;
    }

    final validTurns = [
      for (final t in _turns.skip(_contextStart))
        if (!t.isError) t
    ];
    final ctx = _withRefs
        ? buildAiContext(widget.chart, prompt,
            kb: {for (final e in widget.kb.entries) e.id: e.raw},
            teachers: widget.teachers,
            patterns: widget.patterns)
        : null;
    final extra =
        (validTurns.isEmpty && _withInsights && widget.customTitle == null)
            ? buildAiInsights(
                widget.chart,
                overlay: widget.overlay,
                overlayRules: widget.overlayRules,
                palaceNotes: widget.palaceNotes,
                events: widget.events,
                question: prompt,
              )
            : null;
    final history = [
      for (final t in validTurns) ...[
        {'role': 'user', 'text': t.wirePrompt},
        {'role': 'model', 'text': t.answer},
      ],
    ];
    final wire = history.isEmpty
        ? AiAssistantEngine.buildPrompt(
            widget.chart, prompt, ctx, widget.chartDoc, extra)
        : AiAssistantEngine.buildFollowUpPrompt(prompt, ctx);
    if (preview) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('預覽送往 ${settings.provider.label} 的內容'),
          content: SizedBox(
            width: 640,
            child: SingleChildScrollView(
              child: SelectableText([
                for (final turn in history)
                  '${turn['role'] == 'user' ? '先前提問' : '先前回答'}\n${turn['text']}',
                '本次提問\n$wire',
              ].join('\n\n')),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('關閉')),
          ],
        ),
      );
      return;
    }
    final snapshot = <String, dynamic>{
      'id': 'ai-${DateTime.now().microsecondsSinceEpoch}',
      'profile': widget.profile ?? 'temporary',
      'question': prompt,
      'provider': settings.provider.id,
      'model': settings.resolvedModel,
      'school': widget.chart.school.toJson(),
      'effectiveBirth': DateTime.utc(widget.chart.birthY, widget.chart.birthM,
              widget.chart.birthD, widget.chart.hour, widget.chart.minute)
          .toIso8601String(),
      'input': widget.input == null
          ? {
              'date':
                  '${widget.chart.birthY}-${widget.chart.birthM.toString().padLeft(2, '0')}-${widget.chart.birthD.toString().padLeft(2, '0')}',
              'time': widget.chart.birthTime,
              'gender': widget.chart.gender,
              'place': ''
            }
          : jsonDecode(jsonEncode(widget.input)),
      'chartDoc': widget.chartDoc ?? '',
      'mode': widget.customTitle ?? '本命問答',
      'overlayYear': widget.overlayYear,
      'withRefs': _withRefs,
      'withInsights': widget.customTitle == null && _withInsights,
      'requestPrompt': wire,
      'history': history,
      'refs': ctx?.refs.map((r) => r.toJson()).toList() ?? [],
    };

    _promptController.clear();
    _loadingPhase = 0;
    _loadingTimer?.cancel();
    _loadingTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (mounted && _isLoading) {
        setState(() {
          _loadingPhase = (_loadingPhase + 1) % _loadingPhrases.length;
        });
      } else {
        timer.cancel();
      }
    });
    setState(() => _isLoading = true);
    final request = RequestCancellation();
    _request = request;

    final reply = await AiAssistantEngine.ask(
      settings: settings,
      userPrompt: prompt,
      chart: widget.chart,
      context: ctx,
      chartDoc: widget.chartDoc,
      extraDoc: extra,
      history: history,
      cancellation: request,
    );

    _loadingTimer?.cancel();
    _loadingTimer = null;

    if (!mounted || _request != request) return;
    _request = null;
    final res = reply.text, isErr = reply.error;
    setState(() {
      _turns.add(_ChatTurnData(
        question: prompt,
        wirePrompt: wire,
        answer: res,
        context: ctx,
        isError: isErr,
        snapshot: {
          ...snapshot,
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'answer': res,
          'cited': ctx?.cited(res).map((r) => r.id).toList() ?? [],
          'review': {'status': '待驗證', 'note': '', 'eventIds': <String>[]}
        },
      ));
      _isLoading = false;
    });
  }

  /// 回答引用到的教材條目：老師、標題、原句與出處（可點講義頁、影片）
  List<Widget> _citations(_ChatTurnData turn) {
    final ctx = turn.context;
    if (ctx == null || turn.isError) return const [];
    final cited = ctx.cited(turn.answer);
    return [
      const Divider(height: 20),
      Text(
          cited.isEmpty
              ? '這次回答沒有標註教材編號（附上 ${ctx.refs.length} 條教材，可展開查看）'
              : '引用的教材（${cited.length} 條）',
          key: const ValueKey('ai-cited-title'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
      for (final r in cited) _refTile(r),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(
            '這次附上的全部教材（${ctx.refs.length} 條，宮位：${ctx.palaces.map(zw.pn).join('、')}）',
            style: const TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
        children: [for (final r in ctx.refs) _refTile(r)],
      ),
    ];
  }

  Widget _refTile(AiRef r) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('[${r.id}] ${r.teacher}・${zw.PalaceNaming.text(r.title)}',
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? const Color(0xFFB39DDB)
                    : const Color(0xFF6B3FA0))),
        Text(zw.PalaceNaming.text(r.text),
            style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: isDark ? Colors.white70 : Colors.black87)),
        if (r.source.isNotEmpty)
          SourceLinks(
              source: r.source,
              teacher: r.teacher,
              onPlayVideo: widget.onPlayVideo),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.customTitle ?? 'AI 智能解讀助教'),
        actions: [
          SpeakButton(text: () {
            final r = AiAssistantEngine.generateLocalReadings(widget.chart);
            return [for (final e in r.entries) '${e.key}。${e.value}']
                .join('\n');
          }),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(icon: Icon(Icons.psychology_alt), text: '三師本地智慧'),
            Tab(icon: Icon(Icons.smart_toy), text: 'AI 智能問答'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildLocalReadingsTab(),
          _buildAiChatTab(),
        ],
      ),
    );
  }

  /// 本地三師論盤頁籤
  Widget _buildLocalReadingsTab() {
    final readings = AiAssistantEngine.generateLocalReadings(widget.chart);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E2E1A) : const Color(0xFFF1F8E9),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color:
                    isDark ? const Color(0xFF4C753B) : const Color(0xFFAED581)),
          ),
          child: Row(
            children: [
              Icon(Icons.verified,
                  color: isDark
                      ? const Color(0xFF81C784)
                      : const Color(0xFF33691E),
                  size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '本地免聯網智能推論：結合大耕老師格局架構、簡少年行動指引與吳明光三方四正判斷式。',
                  style: TextStyle(
                      color: isDark
                          ? const Color(0xFFC8E6C9)
                          : const Color(0xFF1B5E20),
                      fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final entry in readings.entries)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        entry.key == '核心格局'
                            ? Icons.star
                            : entry.key == '事業職場'
                                ? Icons.work
                                : entry.key == '感情桃花'
                                    ? Icons.favorite
                                    : entry.key == '財運理財'
                                        ? Icons.monetization_on
                                        : entry.key == '健康心性'
                                            ? Icons.health_and_safety
                                            : Icons.healing,
                        size: 18,
                        color: const Color(0xFF512DA8),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        entry.key,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  Text(
                    entry.value,
                    style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: isDark ? Colors.white70 : Colors.black87),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMentorCard() {
    final controller = CompanionController.instance;
    final char = controller.active;
    final state = _isLoading
        ? CompanionState.thinking
        : (_turns.isNotEmpty ? CompanionState.happy : CompanionState.speaking);
    final statusText = _isLoading
        ? '正在翻閱三師講義與星曜因果鏈，為您深入推演中...'
        : (_turns.isNotEmpty
            ? '推演完成！已融合命盤三方四正與三師教材為您解惑。'
            : '主人好！任何關於本盤主星、飛星或運限的疑惑，我結合三師教材為您拆解。');

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: char.themeColor.withValues(alpha: 0.3)),
      ),
      color: char.badgeBg.withValues(alpha: 0.55),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: char.themeColor, width: 2),
                color: char.badgeBg,
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/companions/${char.id}_${state.name}.png',
                  width: 48,
                  height: 48,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) =>
                      Icon(Icons.psychology, color: char.themeColor),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        char.name,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: char.themeColor,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: char.badgeBg,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                              color: char.themeColor.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          char.title,
                          style: TextStyle(
                            fontSize: 10,
                            color: char.themeColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    statusText,
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: Theme.of(context).textTheme.bodyMedium?.color),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showApiKeyTutorialDialog(BuildContext context) {
    final p = _provider;
    final steps = <String>[
      if (p.id == 'ollama') ...[
        '前往官網下載並安裝 Ollama（支援 Windows／macOS／Linux）。',
        '於終端機執行 `ollama pull qwen2.5`（或 `llama3.2` 等模型）下載離線模型。',
        '確認 Ollama 服務已啟動（預設網址 ${p.baseUrl}），API Key 可留空。',
        '回到本頁填入模型名稱或按「載入模型清單」挑選，點擊「保存」即可離線使用！',
      ] else if (p.id == 'lmstudio') ...[
        '前往官網下載並安裝 LM Studio，於軟體內下載任一 GGUF 模型。',
        '切到「Developer / Local Server」分頁，載入模型並啟動伺服器（預設埠號 1234）。',
        '確認伺服器位址為 ${p.baseUrl}，API Key 可留空。',
        '回到本頁按「載入模型清單」挑選已載入模型並點擊「保存」即可使用！',
      ] else if (p.id == 'custom') ...[
        '準備任何支援 OpenAI `/chat/completions` 格式的端點（如自架 vLLM、LiteLLM 或大陸區端點）。',
        '在「服務網址」填入完整基底位址（通常結尾為 `/v1` 或 `/paas/v4`）。',
        '若該端點需要驗證請填入 API Key；本機或免驗證端點可留空。',
        '填入模型名稱或按「載入模型清單」挑選後點擊「保存」即可使用！',
      ] else ...[
        '前往 ${p.label} 官方控制台（${p.keyHint}）。',
        '登入帳號並建立一組新的 API Key，將完整金鑰字串複製下來。',
        '回到本頁貼進「API Key」欄位；模型欄${p.defaultModel.isNotEmpty ? '可留空用預設 ${p.defaultModel}' : '請按右側「載入模型清單」挑選或自行輸入'}。',
        '點擊「保存」後即可在上方晶片或選單隨時切換各家 AI 服務！',
      ],
    ];
    final intro = switch (p.id) {
      'gemini' => 'Google 提供一般使用者免費的 Gemini API 額度，算盤學習可零成本入門。',
      'openrouter' => 'OpenRouter 只需一把金鑰即可統一呼叫 GPT、Claude、Gemini、DeepSeek 等上百種模型。',
      'ollama' || 'lmstudio' => '${p.label} 在您自己的電腦離線運算，不需申請金鑰，命盤資料完全不離開本機。',
      'custom' => '可自由串接企業內網代理、地區專用端點（如通義大陸版／Kimi 大陸版）或任何相容服務。',
      _ => '${p.label} 使用官方直連端點（${_formatLabel(p.format)}），填入金鑰即可在智能助教與看圖辨識中使用。',
    };
    final securityNote = p.keyOptional && p.baseUrl.startsWith('http://localhost')
        ? '本機隱私保證：對話與命盤資料直接送往本機 ${p.label}，不會傳送到任何外部伺服器。'
        : p.keyOptional
            ? '安全保證：若有填寫金鑰僅保存在本機安全憑證區，直連您設定的端點，不經任何第三方中轉。'
            : '安全保證：金鑰僅保存在本機安全憑證區（不進備份），直連 ${p.label} 伺服器，不經任何第三方中轉。';

    showDialog(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.vpn_key, color: Color(0xFF673AB7)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  p.keyOptional ? '如何設定 ${p.label}' : '如何取得 ${p.label} 金鑰',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(intro, style: const TextStyle(fontSize: 13, height: 1.4)),
                if (p.consoleUrl.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                    icon: const Icon(Icons.copy, size: 14),
                    label: Text('複製網址 ${p.consoleUrl}', style: const TextStyle(fontSize: 11.5)),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: p.consoleUrl));
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text('已複製網址：${p.consoleUrl}')),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 12),
                for (var i = 0; i < steps.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _tutorialStep('${i + 1}', steps[i]),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF352D1D) : const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.security, size: 16, color: Colors.amber.shade800),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(securityNote, style: const TextStyle(fontSize: 11, height: 1.3)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('我知道了'),
            ),
          ],
        );
      },
    );
  }

  Widget _tutorialStep(String number, String text, {Widget? action}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 10,
          backgroundColor: const Color(0xFF673AB7),
          child: Text(
            number,
            style: const TextStyle(
                fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text, style: const TextStyle(fontSize: 12.5, height: 1.35)),
              if (action != null) ...[
                const SizedBox(height: 4),
                action,
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCapTag(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Text(text, style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w600)),
      );

  /// AI 智能問答頁籤（支援多模型服務商切換）
  Widget _buildAiChatTab() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildMentorCard(),
        // API Key 設定卡片
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          color: isDark ? const Color(0xFF26202E) : const Color(0xFFF9F7FB),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.vpn_key,
                        size: 16, color: Color(0xFF673AB7)),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'AI 服務設定（支援多模型自備金鑰 BYOK）',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                    TextButton.icon(
                      key: const ValueKey('ai-key-help'),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _showApiKeyTutorialDialog(context),
                      icon: const Icon(Icons.help_outline, size: 14),
                      label: Text(_provider.keyOptional ? '設定說明' : '取得金鑰教學',
                          style: const TextStyle(fontSize: 11)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  key: const ValueKey('ai-provider-chips'),
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final p in aiProviders)
                      if (p.quickChip)
                        ChoiceChip(
                          key: ValueKey('ai-chip-${p.id}'),
                          label: Text(
                            '${p.shortLabel.isEmpty ? p.label : p.shortLabel}${_hasSavedKey(p) ? ' ✓' : ''}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          selected: p.id == _providerId,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          onSelected: (_) {
                            if (p.id != _providerId) {
                              setState(() => _loadProvider(p.id));
                            }
                          },
                        ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  key: const ValueKey('ai-provider'),
                  initialValue: _providerId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'AI 服務（共 ${aiProviders.length} 家）',
                    labelStyle: const TextStyle(fontSize: 12),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    for (final p in aiProviders)
                      DropdownMenuItem(
                          value: p.id,
                          child: Text(
                              '${p.label}${_hasSavedKey(p) ? ' ✓ 已填金鑰' : ''}',
                              style: const TextStyle(fontSize: 13))),
                  ],
                  onChanged: (v) {
                    if (v == null || v == _providerId) return;
                    setState(() => _loadProvider(v));
                  },
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _buildCapTag(
                      _formatLabel(_provider.format),
                      isDark ? const Color(0xFFB39DDB) : const Color(0xFF5E35B1),
                    ),
                    _buildCapTag(
                      _provider.supportsVision ? '支援看圖辨識' : '僅文字問答',
                      _provider.supportsVision
                          ? (isDark ? const Color(0xFF81C784) : const Color(0xFF2E7D32))
                          : (isDark ? const Color(0xFFFFB74D) : const Color(0xFFE65100)),
                    ),
                    _buildCapTag(
                      _provider.keyOptional ? '免金鑰（本機／自訂）' : '需 API Key',
                      isDark ? const Color(0xFF90CAF9) : const Color(0xFF1565C0),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const ValueKey('ai-key'),
                        controller: _apiKeyController,
                        obscureText: true,
                        decoration: InputDecoration(
                          hintText: _provider.keyOptional
                              ? 'API Key（可留空）'
                              : '填入 ${_provider.label} 的 API Key',
                          hintStyle: const TextStyle(fontSize: 12),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      key: const ValueKey('ai-save'),
                      onPressed: _saveApiKey,
                      child: const Text('保存'),
                    ),
                  ],
                ),
                if (_provider.baseUrl.isEmpty) ...[
                  const SizedBox(height: 8),
                  TextField(
                    key: const ValueKey('ai-base-url'),
                    controller: _baseUrlController,
                    decoration: const InputDecoration(
                      labelText: '服務網址',
                      labelStyle: TextStyle(fontSize: 12),
                      hintText: 'http://localhost:11434/v1',
                      hintStyle: TextStyle(fontSize: 12),
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('ai-model'),
                  controller: _modelController,
                  decoration: InputDecoration(
                    labelText: _provider.defaultModel.isEmpty
                        ? '模型'
                        : '模型（留空用預設 ${_provider.defaultModel}）',
                    labelStyle: const TextStyle(fontSize: 12),
                    hintText: _provider.modelHint,
                    hintStyle: const TextStyle(fontSize: 12),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      key: const ValueKey('ai-load-models'),
                      tooltip: '載入模型清單',
                      icon: _loadingModels
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.format_list_bulleted, size: 18),
                      onPressed: _loadingModels ? null : _pickModel,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    _provider.keyHint,
                    if (_provider.note.isNotEmpty) _provider.note,
                    'API Key 只存在這台裝置的系統安全憑證區，不會進備份；發問時直接連到 ${_provider.label}，不經第三方中轉。',
                  ].join('\n'),
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 快捷問題
        const Text('快捷提問：',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _quickPrompts.map((p) {
            return ActionChip(
              label: Text(p, style: const TextStyle(fontSize: 11.5)),
              onPressed: () {
                _promptController.text = p;
                _askAi(p);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 14),

        // 自訂提問框
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _promptController,
                decoration: InputDecoration(
                  hintText: _turns.length == _contextStart
                      ? '請教 AI 助教關於本盤之任何問題...'
                      : '繼續追問（保留前文脈絡）...',
                  hintStyle: const TextStyle(fontSize: 13),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: '送出',
              icon: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send, color: Color(0xFF673AB7)),
              onPressed: _isLoading
                  ? null
                  : () {
                      final p = _promptController.text.trim();
                      if (p.isNotEmpty) _askAi(p);
                    },
            ),
          ],
        ),
        TextButton.icon(
          key: const ValueKey('ai-preview-request'),
          onPressed: _isLoading
              ? null
              : () {
                  final p = _promptController.text.trim();
                  if (p.isNotEmpty) {
                    _askAi(p, preview: true);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('請先輸入要預覽的問題')),
                    );
                  }
                },
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('預覽送出內容'),
        ),
        if (_isLoading)
          TextButton.icon(
              onPressed: () => _request?.cancel(),
              icon: const Icon(Icons.close),
              label: const Text('取消連線')),
        SwitchListTile(
          key: const ValueKey('ai-with-refs'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _withRefs,
          onChanged: _isLoading
              ? null
              : (v) => _changeRequestOptions(() => _withRefs = v),
          title: const Text('附上三師教材與本盤格局', style: TextStyle(fontSize: 13)),
          subtitle: const Text('依提問挑相關宮位（感情→夫妻、工作→官祿…），回答會標註引用了哪條教材',
              style: TextStyle(fontSize: 11)),
        ),
        if (widget.customTitle == null)
          SwitchListTile(
            key: const ValueKey('ai-with-insights'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: _withInsights,
            onChanged: _isLoading
                ? null
                : (v) => _changeRequestOptions(() => _withInsights = v),
            title: const Text('附上進階分析與筆記／事件', style: TextStyle(fontSize: 13)),
            subtitle: const Text('首輪附來因體用、自化交感、忌沖統計、疊宮命中、宮位筆記與事件日誌',
                style: TextStyle(fontSize: 11)),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                widget.contextNote ??
                    (widget.overlayYear == null
                        ? '提問會附上整張命盤（十二宮星曜、亮度、四化、自化；目前沒有疊運限）'
                        : '提問會附上整張命盤與 ${widget.overlayYear} 年運限（十二宮星曜、亮度、四化、自化）'),
                key: const ValueKey('ai-chart-doc-note'),
                style:
                    TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
              ),
            ),
            if (_turns.isNotEmpty)
              TextButton.icon(
                key: const ValueKey('ai-new-chat'),
                onPressed: _isLoading
                    ? null
                    : () => setState(() {
                          _turns.clear();
                          _contextStart = 0;
                        }),
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('新對話', style: TextStyle(fontSize: 12)),
              ),
          ],
        ),
        if (_turns.isNotEmpty)
          Text(_turns.length == _contextStart
              ? '下一次提問從新脈絡開始，先前對話仍可在下方查看。'
              : '追問會附上本段對話。更改附帶資料選項會開啟新的脈絡。'),
        const SizedBox(height: 8),

        if (_isLoading)
          Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                  color: isDark
                      ? const Color(0xFF9575CD).withValues(alpha: 0.4)
                      : const Color(0xFF673AB7).withValues(alpha: 0.3)),
            ),
            color: isDark ? const Color(0xFF2A2233) : const Color(0xFFF9F7FB),
            elevation: 1,
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 32,
                        height: 32,
                        child: Image.asset(
                          'assets/companions/${CompanionController.instance.active.id}_thinking.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) =>
                              const CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${CompanionController.instance.active.name} · 推演中...',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? const Color(0xFFFFD54F)
                                    : const Color(0xFF673AB7),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _loadingPhrases[
                                  _loadingPhase % _loadingPhrases.length],
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark
                                    ? Colors.white70
                                    : Colors.purple.shade900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      minHeight: 4,
                      backgroundColor:
                          isDark ? Colors.white12 : Colors.purple.shade50,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isDark
                            ? const Color(0xFFFFD54F)
                            : const Color(0xFF673AB7),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // AI 多輪對話紀錄卡片
        for (var idx = 0; idx < _turns.length; idx++) ...[
          Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '問（第 ${idx + 1} 輪）：${_turns[idx].question}',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: isDark
                            ? const Color(0xFFFFD54F)
                            : const Color(0xFF4A3728)),
                  ),
                  const Divider(height: 14),
                  Row(
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: CompanionController
                                  .instance.active.themeColor),
                          color: CompanionController.instance.active.badgeBg,
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/companions/${CompanionController.instance.active.id}_speaking.png',
                            width: 22,
                            height: 22,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => Icon(Icons.psychology,
                                size: 14,
                                color: CompanionController
                                    .instance.active.themeColor),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${CompanionController.instance.active.name}（AI 智能助教解惑）：',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                            color:
                                CompanionController.instance.active.themeColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _answerText(
                    idx,
                    _turns[idx].answer,
                    TextStyle(
                        fontSize: 13.5,
                        height: 1.55,
                        color: isDark ? Colors.white70 : Colors.black87),
                  ),
                  if (widget.onShowPalace != null && palaceMentions(_turns[idx].answer, widget.chart, widget.overlay).isNotEmpty)
                    Text('點畫底線的宮名，回盤面標出那一宮',
                        style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white54 : Colors.black45)),
                  ..._citations(_turns[idx]),
                  if (!_turns[idx].isError && widget.onSaveSnapshot != null)
                    TextButton.icon(
                        key: ValueKey('save-ai-snapshot-$idx'),
                        onPressed: _savedSnapshots
                                .contains(_turns[idx].snapshot['id'])
                            ? null
                            : () async {
                                final row = _turns[idx].snapshot;
                                if (await widget.onSaveSnapshot!(row) &&
                                    mounted) {
                                  setState(() =>
                                      _savedSnapshots.add(row['id'] as String));
                                }
                              },
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: Text(
                            _savedSnapshots.contains(_turns[idx].snapshot['id'])
                                ? '已保存解讀快照'
                                : '保存解讀快照')),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
