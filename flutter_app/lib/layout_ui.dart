part of 'main.dart';

/// 0.23.0 版面：命盤優先。
/// - 生辰輸入收成一行摘要，點「修改」才展開
/// - 功能依用途分五組（運勢、分析、占卜、學習、我的），手機放底部導覽列、寬螢幕列在左欄
/// - 四化追蹤時盤上只標步驟序號，完整說明列在命盤下方

class _ToolItem {
  const _ToolItem(this.icon, this.label, this.desc, this.onTap, {this.needChart = true, this.section});
  final IconData icon;
  final String label;
  final String desc;
  final VoidCallback onTap;
  final bool needChart;
  final String? section;
}

class _ToolGroup {
  const _ToolGroup(this.label, this.icon, this.items);
  final String label;
  final IconData icon;
  final List<_ToolItem> items;
}

const List<String> _lunarMonthNames = [
  '正月', '二月', '三月', '四月', '五月', '六月', '七月', '八月', '九月', '十月', '十一月', '十二月'
];

String _lunarDayName(int d) {
  const n = ['', '一', '二', '三', '四', '五', '六', '七', '八', '九', '十'];
  if (d <= 10) return '初${n[d]}';
  if (d < 20) return '十${n[d - 10]}';
  if (d == 20) return '二十';
  if (d < 30) return '廿${n[d - 20]}';
  return '三十';
}

/// 使用統計延遲存檔：連點多個功能時只寫一次
Timer? _usageSaveTimer;

extension _LayoutUi on _ChartPageState {
  /// 記一次功能使用（本機，不上傳）；使用者可在「使用統計」停用
  void _noteToolUse(String label) {
    if (_library.settings[UsageStats.offKey] == true) return;
    _library.settings[UsageStats.key] = UsageStats.record(_library.settings[UsageStats.key], label, DateTime.now());
    _usageSaveTimer?.cancel();
    _usageSaveTimer = Timer(const Duration(seconds: 3), () => _persistLibrary().catchError((_) => false));
  }

  /// 依功能名稱找選單項目（學習路徑「開啟」用）
  _ToolItem? _findTool(Kb kb, String label) {
    for (final g in _toolGroups(kb)) {
      for (final t in g.items) {
        if (UsageStats.baseLabel(t.label) == label) return t;
      }
    }
    return null;
  }

  /// 學習路徑：入門 → 初階 → 進階，每步連到對應功能
  void _openLearningPath(Kb kb) {
    Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (ctx) => LearningPathPage(
        progress: _library.settings[learningPathKey],
        onChanged: (p) {
          _library.settings[learningPathKey] = p;
          _persistLibrary().catchError((_) => false);
        },
        toolAvailable: (label) {
          final t = _findTool(kb, label);
          return t != null && (!t.needChart || _chart != null);
        },
        onOpenTool: (label) {
          final t = _findTool(kb, label);
          if (t == null) return false;
          Navigator.of(ctx).pop();
          _noteToolUse(t.label);
          t.onTap();
          return true;
        },
      ),
    ));
  }

  /// App 切到背景時，把還在等的使用統計立刻存起來
  void _flushUsageSave() {
    if (_usageSaveTimer?.isActive != true) return;
    _usageSaveTimer!.cancel();
    _persistLibrary().catchError((_) => false);
  }

  /// 使用統計：各功能開過幾次、最近一次；可清除或停用
  void _openUsageStats() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
        final off = _library.settings[UsageStats.offKey] == true;
        final list = UsageStats.ranked(_library.settings[UsageStats.key]);
        final total = list.fold<int>(0, (a, e) => a + (e.value['n'] as int));
        final muted = TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.onSurfaceVariant);
        return SafeArea(
          child: SingleChildScrollView(
            key: const ValueKey('usage-stats'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('使用統計', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('只記在這台裝置（隨完整備份一起備份），不會上傳。用來在「找功能」上方列出常用功能，也讓你看看自己最常用什麼。',
                  style: muted),
              SwitchListTile(
                key: const ValueKey('usage-stats-toggle'),
                contentPadding: EdgeInsets.zero,
                title: const Text('記錄功能使用次數'),
                value: !off,
                onChanged: (v) {
                  _library.settings[UsageStats.offKey] = !v;
                  _persistLibrary().catchError((_) => false);
                  update(() {});
                },
              ),
              Text(list.isEmpty ? '還沒有紀錄' : '共 ${list.length} 個功能、$total 次', style: muted),
              for (final e in list)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.key),
                  subtitle: Text('最近 ${e.value['last']}・第一次 ${e.value['first']}', style: muted),
                  trailing: Text('${e.value['n']} 次', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              if (list.isNotEmpty)
                TextButton.icon(
                  key: const ValueKey('usage-stats-clear'),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('清除統計'),
                  onPressed: () {
                    _library.settings.remove(UsageStats.key);
                    _persistLibrary().catchError((_) => false);
                    update(() {});
                  },
                ),
            ]),
          ),
        );
      }),
    );
  }

  // ------------------------------------------------------------ 生辰摘要列
  String get _placeName {
    if (_place.isEmpty) return '不校正';
    if (ex.places.containsKey(_place)) return _place;
    return _customPlace(_place)?['name'] as String? ?? '不校正';
  }

  Widget _hintText() {
    if (_hint.isEmpty) return const SizedBox.shrink();
    final clock = DateTime.utc(_birthDate.year, _birthDate.month, _birthDate.day,
        _birthTime.hour, _birthTime.minute);
    final dstAct = _dstPromptFor(clock, _place, dst: _dstOverride);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: Text(_hint,
                style: TextStyle(
                    fontSize: 11,
                    color: _hint.contains('⚠') || _hint.startsWith('時辰交界')
                        ? dk(const Color(0xFFB3121B))
                        : dk(const Color(0xFF8A8378)))),
          ),
          // 有校正真太陽時才有步驟可看（N8）
          if (_hint.startsWith('真太陽時'))
            TextButton(
              key: const ValueKey('solar-steps-btn'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 28),
                textStyle: const TextStyle(fontSize: 11.5),
              ),
              onPressed: _showSolarSteps,
              child: const Text('怎麼算？'),
            ),
        ]),
        if (dstAct != null)
          TextButton(
            key: const ValueKey('dst-toggle-btn'),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: const Size(0, 26),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(fontSize: 11.5),
            ),
            onPressed: () => _toggleDst(dstAct.nextDst),
            child: Text(dstAct.buttonLabel),
          ),
      ]),
    );
  }

  /// 手機版頂端：收合時一行摘要，展開時是完整輸入表單
  /// 儲存按鈕：未存過顯示「儲存」，已存過顯示「已存」（點了可改姓名、分類、標籤）
  Widget _saveButton({bool icon = false}) {
    final saved = _savedCurrent != null;
    final enabled = _userDataReady && _chart != null;
    final ic = Icon(saved ? Icons.bookmark : Icons.bookmark_add_outlined, size: icon ? null : 16);
    if (icon) {
      return IconButton(
          tooltip: saved ? '已存入命盤庫（點此編輯）' : '儲存命盤',
          icon: ic,
          onPressed: enabled ? _saveCurrentChart : null);
    }
    return TextButton.icon(
      icon: ic,
      label: Text(saved ? '已存' : '儲存'),
      onPressed: enabled ? _saveCurrentChart : null,
    );
  }

  Widget _buildBirthSummary(Kb kb) {
    if (_formOpen) {
      return Column(children: [
        _buildForm(kb),
        _hintText(),
        _boundaryShortcut(),
        _backupReminder(),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              icon: const Icon(Icons.expand_less, size: 18),
              label: const Text('收合'),
              onPressed: () => _refresh(() => _formOpen = false),
            ),
          ),
        ),
      ]);
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    String two(int v) => v.toString().padLeft(2, '0');
    final date = _privacyMode
        ? '****-**-**'
        : '${_birthDate.year}-${two(_birthDate.month)}-${two(_birthDate.day)}';
    final time = '${two(_birthTime.hour)}:${two(_birthTime.minute)}';
    // 載入的命盤標記「時辰不詳」且時間沒被改過：時間是暫填，摘要列改顯示「時辰不詳」，點了進比較頁
    final hourUnknown = _activeRecord['hourUnknown'] == true && _activeRecord['time'] == time;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Material(
          color: isDark ? const Color(0xFF22222A) : const Color(0xFFF6F1E9),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _refresh(() => _formOpen = true),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
              child: Row(children: [
                Icon(Icons.person_outline, size: 20, color: dk(const Color(0xFF8A6D3B))),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    DefaultTextStyle.merge(
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                      child: Wrap(spacing: 10, children: [
                        Text(date),
                        if (hourUnknown)
                          InkWell(
                            key: const ValueKey('summary-hour-unknown'),
                            onTap: _openUnknownHour,
                            child: Text('時辰不詳（暫排 $time）',
                                style: TextStyle(color: dk(const Color(0xFFB3121B)), decoration: TextDecoration.underline)),
                          )
                        else
                          Text(time),
                        Text('$_gender${_twinOrder == 2 ? '（次胎）' : _twinOrder >= 3 ? '（第 $_twinOrder 胎・原盤${_school.multipleBirthPalace}立極）' : ''}'),
                      ]),
                    ),
                    Text('出生地 $_placeName',
                        style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
                  ]),
                ),
                _saveButton(),
                TextButton.icon(
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('修改'),
                  onPressed: () => _refresh(() => _formOpen = true),
                ),
              ]),
            ),
          ),
        ),
      ),
      _hintText(),
        _boundaryShortcut(),
      _backupReminder(),
    ]);
  }

  // ------------------------------------------------------------ 功能分組
  /// 深淺色與盤面主題都在配色頁（明暗、主題、四化配色、星曜色，附即時預覽）
  void _cycleTheme() => _openAppearance();

  void _openAppearance() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: _wide ? const BoxConstraints(maxWidth: 760) : null,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            AppearanceSheet(
              settings: () => _library.settings,
              onSave: (patch) async {
                final next = {..._library.settings, ...patch}
                  ..removeWhere((k, v) => v == null && patch.containsKey(k));
                _library.settings = next;
                applyAppearance(next);
                _refresh(() {});
                await _persistLibrary();
              },
            ),
          ],
        ),
      ),
    );
  }

  // 分組、分段與順序和 PWA app.js TOOL_GROUPS 一致，由 app/test_menu_parity.py 檢查
  List<_ToolGroup> _toolGroups(Kb kb) {
    final mode = themeNotifier.value;
    const fly = '🔀 飛星與宮位', geju = '🏛 格局與星系', pair = '👥 合盤與比對', hour = '⏱ 時辰與定盤', rule = '🔧 反查與規則';
    const guide = '🧭 導覽與伴侶', study = '📚 教材與學習', ai = '🤖 AI 智能解讀';
    const data = '📁 命盤與資料管理', backup = '💾 備份與還原', track = '📅 驗證追蹤與日誌', report = '📄 報告與分享', setting = '⚙️ 設定';
    return [
      _ToolGroup('運勢', Icons.trending_up, [
        _ToolItem(Icons.radar, '三代吉煞重疊雷達', '大限／流年／流月三代四化疊沖、煞星重逢、夾忌與歲前引動掃描', _openCollisionRadar),
        _ToolItem(Icons.layers_outlined, '時間疊盤解析', '大限到流時三張盤一組，看宮位、星曜、四化疊併的參考解析', () => _openTimeStack(kb)),
        _ToolItem(Icons.calendar_month, '運勢日曆', '每天、每個時辰的吉凶一覽', _openFortuneCalendar),
        _ToolItem(Icons.event_note_outlined, '萬年曆', '1600–2600 年國農曆、精確二十四節氣、黃曆神煞、十二時辰與干支反查（一般／命理師雙模式）',
            _openPerpetualCalendar,
            needChart: false),
        _ToolItem(Icons.event_available, '擇日', '依命盤替簽約、搬家、求職等事挑日子與時辰', _openZeri),
        _ToolItem(Icons.show_chart, '大運走勢', '一生大限與流年起伏走勢圖', _openFortuneCurve),
        _ToolItem(Icons.event_repeat, '應期查詢', '掃描未來 10 年流年流月，列出最強祿忌引動年月',
            _openYingqi),
        _ToolItem(Icons.hub, '四化追蹤鏈', '祿轉祿、忌轉忌，一步步看因果',
            () => _openSihuaTrace(_chart!.mingIndex)),
      ]),
      _ToolGroup('分析', Icons.insights, [
        _ToolItem(Icons.alt_route, '飛星', '宮干四化飛入哪一宮', () => _openFlying(_chart!.mingIndex), section: fly),
        _ToolItem(Icons.grid_on, '飛化總表', '12 宮祿權科忌飛入飛出一覽，看哪宮被忌打最多', _openFlyingTable, section: fly),
        _ToolItem(Icons.swap_horiz, '轉宮查詢', '把基準宮當作命宮，反查相對宮位與星曜', () => _openRelativePalace(), section: fly),
        _ToolItem(Icons.account_tree_outlined, '六親借宮立極', '以任一宮為太極命宮重排全盤，深入觀照六親造化', () => _openTaijiSheet(), section: fly),
        _ToolItem(Icons.workspace_premium_outlined, '本盤格局總覽', '全盤成立的吉格、凶格一次看，依宮位篩選並跳到該宮',
            () => _openPatternOverview(kb), section: geju),
        _ToolItem(Icons.auto_stories, '中州派星系與格局深化', '60 星系原型解構、三方四正力量量化、百官朝拱度與主煞互涉格局', () => _openStarSystemAnalysis(), section: geju),
        _ToolItem(Icons.person_search_outlined, '本命主題', '個性、婚姻、財富、工作、健康、六親：一生的傾向（三師教材整理）',
            _openNatalMenu, section: geju),
        _ToolItem(Icons.star_outline, '神煞雜曜與十二神', '每宮神煞、長生博士歲前將前一覽', _openShenshaTable, section: geju),
        _ToolItem(Icons.health_and_safety, '全息健康', '疾厄與身體部位對照', _openHealthMap, section: geju),
        _ToolItem(Icons.people_outline, '合盤', '兩人命盤互看（太歲入卦）', _openSynastry, section: pair),
        _ToolItem(Icons.view_column_outlined, '雙人看盤', '兩張完整命盤並排，流運同步、左右對調、各自切流年', _openDualChart,
            section: pair),
        _ToolItem(Icons.call_split, '宮位飛入', '任一宮或生年對多人的落點與四化，反查誰飛入我的某一宮', _openCrossFly,
            section: pair),
        _ToolItem(Icons.groups_2_outlined, '人物入盤', '家人、伴侶、同事依太歲入卦落在我盤上的哪一宮', _openPeopleBoard,
            section: pair),
        _ToolItem(Icons.hub_outlined, '多人關係圖',
            '三人以上兩兩合盤評分矩陣與祿忌流向圖', _openGroupSynastry,
            needChart: false, section: pair),
        _ToolItem(Icons.timeline, '雙人時間軸',
            '疊合兩人一生運勢曲線，標記結婚／同祿同忌／大限飛忌年份', _openPairTimeline,
            section: pair),
        _ToolItem(Icons.compare_arrows, '相似命盤比對',
            '搜尋命盤庫同命宮主星、同格局或同大限走向並對照經歷', _openSimilarCharts, section: pair),
        _ToolItem(Icons.people_outline, '命盤庫共盤', '列出命盤庫裡和目前命盤同一盤型的人，並標出三台八座是否也相同',
            () => _openSharedType(ChartType.of(_chart!)), section: pair),
        _ToolItem(Icons.bar_chart, '同類盤統計', '依分類與標籤統計命盤庫裡的同類盤', () => _openRecordStats(),
            needChart: false, section: pair),
        _ToolItem(Icons.manage_history, '定盤', '時辰不確定時，用十二時辰與人生事件比對', _openRectify, section: hour),
        _ToolItem(Icons.help_outline, '時辰不詳', '不知道出生時辰：列出 12 個時辰都一樣的部分與各宮可能的主星',
            _openUnknownHour, section: hour),
        _ToolItem(Icons.compare_arrows, '出生時間與節氣交界比較',
            '比較前後時辰與精確節氣交界的四柱及宮星差異', _openBoundaryCompare, section: hour),
        _ToolItem(Icons.compare, '門派差異比較', '固定生辰比較單一設定並保存方案', _openSchoolCompare, section: hour),
        _ToolItem(Icons.manage_search, '反查尋盤', '依星曜、四化或格局反查出生時間', _openChartSearch,
            needChart: false, section: rule),
        _ToolItem(Icons.tune, '撥盤與找同盤型', '以年干、年支、命宮、紫微、月、時直接組盤，反查同盤型的生辰',
            _openDial, section: rule),
        _ToolItem(Icons.rule, '自訂格局規則', '管理 68 條內建與自訂判斷式，並匯出入規則集',
            _openCustomPatterns,
            needChart: false, section: rule),
      ]),
      _ToolGroup('占卜', Icons.auto_awesome, [
        _ToolItem(Icons.auto_awesome, '紫微占卦', '簡少年紫卦／大耕兩派：生肖或數字起卦，事件宮完整解盤', _openDivination,
            needChart: false),
        _ToolItem(Icons.style, '紫微牌卡', '抽牌看星曜與宮位的提示', _openCards, needChart: false),
      ]),
      _ToolGroup('學習', Icons.school, [
        _ToolItem(Icons.pets_outlined, '導覽伴侶工坊', '選擇小耕、文曲喵、阿龜等 7 款命理導覽伴侶或開關懸浮掛件',
            () => showCompanionPickerSheet(context, _chart), needChart: false, section: guide),
        _ToolItem(Icons.school_outlined, '小耕童子新手村導覽', '重新體驗排盤與看盤 4 步沉浸式引導',
            () => showCompanionOnboardingTour(context, force: true), needChart: false, section: guide),
        _ToolItem(Icons.route_outlined, '學習路徑', '入門 → 初階 → 進階 18 步，每步連到對應功能並記錄完成',
            () => _openLearningPath(kb), needChart: false, section: study),
        _ToolItem(Icons.menu_book_outlined, '紫微百科與驗證', '114 古書格局・四張格表・古籍原文庫・南北派對照與樣本統計驗證',
            _openEncyclopedia, needChart: false, section: study),
        _ToolItem(Icons.compare_arrows, '三師說法對照', '同一顆星在同一宮，三位老師說法並列：一致、分歧、各有側重',
            _openTeacherCompare, needChart: false, section: study),
        _ToolItem(Icons.video_library, '課程', '大耕老師課程與筆記', _openLectures, needChart: false, section: study),
        _ToolItem(Icons.search, '教材全文搜尋', '在所有教材裡找關鍵字', _openSearch, needChart: false, section: study),
        _ToolItem(Icons.quiz_outlined, '教材複習卡與錯題本', '從教材製作問答卡並安排複習', _openStudyCards, needChart: false, section: study),
        _ToolItem(Icons.fact_check_outlined, '看盤題庫', '從命盤自動出題練看盤，答案附依據', _openQuiz, needChart: false, section: study),
        _ToolItem(Icons.school, '講義範例盤練習', '60 張講義範例盤：答檢核題、寫結論、翻開對照', _openPractice, needChart: false, section: study),
        _ToolItem(Icons.bookmarks_outlined, '我的書籤與筆記', '講義書籤、劃線與影片時間筆記', _openStudyMarks, needChart: false, section: study),
        _ToolItem(Icons.smart_toy, 'AI 助教', '用目前命盤問問題', () => _openAiAssistant(kb), section: ai),
        _ToolItem(Icons.content_copy, '複製命盤給 AI', '整張盤與目前運限轉成文字，貼到 ChatGPT、Claude 等提問',
            _copyChartText, section: ai),
      ]),
      _ToolGroup('我的', Icons.person, [
        _ToolItem(Icons.bookmark_add, '儲存命盤', '存進命盤庫並設定分類', _saveCurrentChart, section: data),
        _ToolItem(Icons.folder_shared, '命盤庫（${_history.length}）', '已存的命盤、分類與同步', _openHistory,
            needChart: false, section: data),
        _ToolItem(Icons.document_scanner_outlined, '他家命盤匯入', '貼上其他排盤軟體的生辰文字，核對國農曆與盤面後帶入排盤',
            () => _openChartOcrImport(), needChart: false, section: data),
        _ToolItem(Icons.mic_none, '語音生辰輸入', '以國語、台語或英文口語說出生辰，快速排盤', () => _openVoiceBirth(),
            needChart: false, section: data),
        _ToolItem(Icons.table_view_outlined, '命盤資料管理', 'CSV／Excel (.xlsx)、命例清單截圖批次匯入及比較合併疑似重複命盤', _openChartDataTools, needChart: false, section: data),
        _ToolItem(Icons.restore_from_trash_outlined, '回收桶與操作復原', '找回誤刪資料、復原分類與標籤', _openRecovery, needChart: false, section: data),
        _ToolItem(Icons.manage_search, '跨資料搜尋', '命盤、筆記、事件、教材與 AI 回答', _openUnifiedSearch, needChart: false, section: data),
        _ToolItem(Icons.cloud_done_outlined, '備份狀態', '上次備份時間與待備份變更（列在命盤庫上方）', _openRecords,
            needChart: false, section: backup),
        _ToolItem(Icons.backup_outlined, '完整備份', '命盤、占卦、學習紀錄與設定匯出成檔案；PWA 也能還原', () => _backupLibrary(),
            needChart: false, section: backup),
        _ToolItem(Icons.enhanced_encryption_outlined, '密碼加密備份', '以 AES-256 密碼加密完整備份，App 與 PWA 互通還原',
            () => _backupLibrary(encrypted: true), needChart: false, section: backup),
        _ToolItem(Icons.settings_backup_restore, '還原備份', 'App 或 PWA 的備份檔（含密碼加密備份）都可以，與現有資料合併',
            () => _restoreLibrary(), needChart: false, section: backup),
        _ToolItem(Icons.fact_check_outlined, '待回驗清單與提醒', '安排回驗日期、查看到期與完成狀態', _openFollowups, needChart: false, section: track),
        _ToolItem(Icons.notifications_active_outlined, '每日運勢提醒', '每天早上通知今日流日四化與宜忌、桌面小工具、匯出行事曆',
            _openDailyReminder, needChart: false, section: track),
        _ToolItem(Icons.event_note, '事件日誌與年度回顧', '長期追蹤事件，年底對照 12 流月引動與應驗率',
            _openEventLog, section: track),
        _ToolItem(Icons.timeline, '跨年度回驗時間軸', '依年份對照流年、事件、快照與回驗', _openResearchTimeline, needChart: false, section: track),
        _ToolItem(Icons.bookmarks_outlined, 'AI 解讀快照', '保存回答與引用，連結事件日誌回驗', _openSnapshots, section: track),
        _ToolItem(Icons.description_outlined, '自選章節整合報告', '選擇年度、主題、事件和快照，再預覽匯出', () => _openIntegratedReport(),
            needChart: false, section: report),
        _ToolItem(Icons.picture_as_pdf_outlined, '完整報告匯出', '目前命盤勾好全部主題與筆記，預覽後匯出 TXT／PDF',
            () => _openIntegratedReport(full: true), needChart: false, section: report),
        _ToolItem(Icons.ios_share, '分享命盤圖', '輸出命盤圖片', _share, section: report),
        _ToolItem(Icons.qr_code_2, '命盤連結／QR code', '把這張盤編成連結或 QR code，對方一開就排好；也可貼上別人的連結',
            _openShareLink, section: report),
        _ToolItem(Icons.tune, '門派與盤面設定', '晚子時、閏月、四化版本、盤面顯示項目', _openSettings,
            needChart: false, section: setting),
        _ToolItem(Icons.text_fields, '顯示設定', '字級與字型、盤面字級、顯示項目與雜曜、自化與箭頭、中宮', _openDisplaySettings,
            needChart: false, section: setting),
        _ToolItem(
            Icons.lock_outline,
            'App 啟動鎖與隱私',
            _appLockConfig.isConfigured
                ? '已啟用 PIN 啟動鎖，點擊調整或立即鎖定'
                : '設定啟動 PIN 碼與生物辨識解鎖，避免借用裝置時側看',
            _openAppLockSettings,
            needChart: false, section: setting),
        _ToolItem(_privacyMode ? Icons.visibility_off : Icons.visibility,
            '隱私遮罩', _privacyMode ? '目前：開啟，點擊恢復顯示出生年月日' : '隱藏出生年月日，方便截圖分享',
            () => _refresh(() => _privacyMode = !_privacyMode),
            needChart: false, section: setting),
        _ToolItem(
            mode == ThemeMode.dark
                ? Icons.dark_mode
                : mode == ThemeMode.light
                    ? Icons.light_mode
                    : Icons.brightness_auto,
            '配色與深淺色',
            '目前：${boardThemes[themeOf(_library.settings)]}・${mode == ThemeMode.dark ? '深色' : mode == ThemeMode.light ? '淺色' : '跟隨系統'}',
            _cycleTheme,
            needChart: false, section: setting),
        _ToolItem(Icons.insights_outlined, '使用統計', '本機記錄常用功能與次數，不上傳；可清除或停用', _openUsageStats,
            needChart: false, section: setting),
      ]),
    ];
  }

  /// 功能清單：上方「找功能」可跨五組搜尋名稱、說明與口語別名；g 為 null 時直接進入搜尋
  void _openToolGroup(Kb kb, _ToolGroup? g) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? const Color(0xFFFFD54F) : const Color(0xFFB3862C);
    var query = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: _wide ? const BoxConstraints(maxWidth: 760) : null,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
        final groups = _toolGroups(kb);
        Widget tile(_ToolItem t, {String? group}) => ListTile(
              leading: Icon(t.icon, color: isDark ? const Color(0xFFD4B160) : const Color(0xFF8A6D3B)),
              title: Text(t.label),
              subtitle: Text(group == null ? t.desc : '$group・${t.desc}', style: const TextStyle(fontSize: 12)),
              enabled: !t.needChart || _chart != null,
              onTap: () {
                Navigator.pop(ctx);
                _noteToolUse(t.label);
                t.onTap();
              },
            );
        Widget header(String text) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(text,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: accent, letterSpacing: 0.5)),
            );
        final searching = query.trim().isNotEmpty || g == null;
        final hits = [
          for (final grp in groups)
            for (final t in grp.items)
              if (toolMatches(query, label: t.label, desc: t.desc, group: grp.label, section: t.section)) (grp, t),
        ];
        String? lastSection;
        // 常用功能：沒在搜尋時列在最上方（本組已列出的不重複）
        final all = {for (final grp in groups) for (final t in grp.items) UsageStats.baseLabel(t.label): (grp, t)};
        final frequent = query.trim().isEmpty && _library.settings[UsageStats.offKey] != true
            ? [
                for (final l in UsageStats.top(_library.settings[UsageStats.key], n: 8))
                  if (all[l] != null && all[l]!.$1.label != g?.label) all[l]!
              ].take(4).toList()
            : const <(_ToolGroup, _ToolItem)>[];
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(8, 0, 8, 12 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Row(children: [
                    Icon(g?.icon ?? Icons.search, color: accent, size: 22),
                    const SizedBox(width: 8),
                    Text(g?.label ?? '找功能', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    key: const ValueKey('tool-search'),
                    autofocus: g == null,
                    decoration: const InputDecoration(
                      isDense: true,
                      prefixIcon: Icon(Icons.search, size: 20),
                      hintText: '找功能：例如 備份、轉宮、格局、時辰',
                    ),
                    onChanged: (v) => update(() => query = v),
                  ),
                ),
                if (frequent.isNotEmpty) ...[
                  header('常用功能'),
                  for (final (grp, t) in frequent) tile(t, group: grp.label),
                ],
                if (searching) ...[
                  header(query.trim().isEmpty ? '輸入關鍵字，跨五組找功能' : '找到 ${hits.length} 項'),
                  for (final (grp, t) in hits) tile(t, group: '${grp.label}${t.section == null ? '' : '・${t.section}'}'),
                  if (query.trim().isNotEmpty && hits.isEmpty)
                    const Padding(
                        padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: Text('沒有符合的功能，換個說法試試，例如「報告」「健康」「合盤」。')),
                ] else
                  for (final t in g.items) ...[
                    if (t.section != null && t.section != lastSection) ...[
                      () {
                        lastSection = t.section;
                        return header(t.section!);
                      }(),
                    ],
                    tile(t),
                  ],
                if (!searching && g.label == '我的')
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Center(
                      child: Text(
                        '紫微斗數 $appVersionLabel',
                        style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      }),
    );
  }

  /// 手機底部導覽列：每組點開是一張功能清單
  Widget _buildDock(Kb kb) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF18181D) : const Color(0xFFFBF8F3),
      child: SafeArea(
        top: false,
        child: Container(
          height: 56,
          decoration: BoxDecoration(
              border: Border(
                  top: BorderSide(color: isDark ? const Color(0xFF2A2A30) : const Color(0xFFE6E1D8)))),
          child: Row(children: [
            for (final g in _toolGroups(kb))
              Expanded(
                child: InkWell(
                  onTap: () => _openToolGroup(kb, g),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(g.icon, size: 22, color: dk(const Color(0xFF8A6D3B))),
                    const SizedBox(height: 2),
                    Text(g.label, style: const TextStyle(fontSize: 11)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  /// 寬螢幕左欄：五組功能直接列出
  Widget _buildToolGroupsInline(Kb kb) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ActionChip(
            key: const ValueKey('tool-search-open'),
            avatar: const Icon(Icons.search, size: 16),
            label: const Text('找功能'),
            onPressed: () => _openToolGroup(kb, null),
          ),
          for (final g in _toolGroups(kb)) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Text(g.label,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: dk(const Color(0xFF8A6D3B)))),
            ),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in g.items)
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(t.icon, size: 16),
                  label: Text(t.label),
                  tooltip: t.desc,
                  onPressed: t.needChart && _chart == null
                      ? null
                      : () {
                          _noteToolUse(t.label);
                          t.onTap();
                        },
                ),
            ]),
          ],
        ]),
      );

  // ------------------------------------------------------------ 中宮詳細資料
  void _openChartInfo() {
    final chart = _chart;
    if (chart == null) return;
    final sv = _overlay;
    final ziweiPillars = ex.pillars(chart);
    final baziPillars = bz.baziPillars(chart);
    final baziDiffers = bz.pillarsText(baziPillars) != bz.pillarsText(ziweiPillars);
    final term = bz.birthTerm(chart);
    final noteCtrl = TextEditingController(text: _activeRecord['centerNote'] as String? ?? '');
    final schoolParts = <String>[
      if (chart.school.chartMode != '天盤') '中州${chart.school.chartMode}',
      if (chart.school.yearSwitch != '正月初一') '${chart.school.yearSwitch}換年',
      if (chart.school.brightnessSchool != '全書') '${chart.school.brightnessSchool}亮度',
      if (chart.school.customSihua.isNotEmpty)
        '自訂四化（${[for (final g in zw.parseCustomSihua(chart.school.customSihua).keys) zw.ganChars[g]].join()}干）',
      if (chart.school.flowStarLevel != '精簡祿羊陀') chart.school.flowStarLevel,
      if (chart.school.gui != zw.defaultGui) '癸${chart.school.gui}',
      if (chart.school.geng != zw.defaultGeng) '庚${chart.school.geng}',
      if (chart.school.wu != zw.defaultWu) '戊${chart.school.wu}',
      if (chart.school.ren != zw.defaultRen) '壬${chart.school.ren}',
      if (chart.school.lateZi != '隔日') '晚子${chart.school.lateZi}',
      if (chart.school.leap != '月中') '閏月${chart.school.leap}',
      if (chart.school.huoLing != '全書順行') '火鈴${chart.school.huoLing}',
      if (chart.school.kuiyue != '通行午寅') '魁鉞${chart.school.kuiyue}',
      if (chart.school.tianma != '年馬') chart.school.tianma,
      if (chart.school.xiaoxian != '男順女逆') '小限${chart.school.xiaoxian}',
      if (chart.school.shenshaRule != '通行順數') '雜曜${chart.school.shenshaRule}',
    ];
    final rows = <(String, String)>[
      ('命局', '${chart.yearGz}年　${chart.gender}命　${chart.bureau}'),
      if (schoolParts.isNotEmpty) ('門派', schoolParts.join('、')),
      ('西曆',
          _privacyMode ? '****-**-**  ${chart.birthTime}' : '${chart.birthY}-${chart.birthM}-${chart.birthD}  ${chart.birthTime}'),
      (
        '農曆',
        _privacyMode
            ? '${chart.yearGz}年〔生辰隱匿〕'
            : '${chart.lunar.year}年${chart.lunar.isLeap ? '閏' : ''}${chart.lunar.month}月${chart.lunar.day}日'
      ),
      if (_privacyMode)
        ('四柱', '${bz.gz(ziweiPillars.first)}年〔生辰隱匿〕')
      else ...[
        ('四柱', bz.pillarsText(ziweiPillars)),
        ('納音', bz.nayinText(ziweiPillars)),
        if (baziDiffers) ('八字', '${bz.pillarsText(baziPillars)}（節氣）'),
        (
          '節氣',
          bz.birthTermText(term) +
              (term.nearJie
                  ? '\n⚠ 出生在交節前後 ${bz.nearTermHours} 小時內，建議使用「精確節氣交界比較」核對四柱與立春換年差異。'
                  : '')
        ),
        ...() {
          // 八字整合：十神、藏干、起運、大運、日主強弱（依節氣排的八字四柱）
          const names = ['年', '月', '日', '時'];
          final gods = bz.stemTenGods(baziPillars), hidden = bz.hiddenTenGods(baziPillars);
          final luck = bz.baziLuck(chart), strength = bz.dayStrength(chart);
          return <(String, String)>[
            ('十神', [for (var i = 0; i < 4; i++) '${names[i]} ${zw.ganChars[baziPillars[i].$1]}${gods[i]}'].join('　')),
            (
              '藏干',
              [
                for (var i = 0; i < 4; i++)
                  '${zw.zhiChars[baziPillars[i].$2]} ${[for (var k = 0; k < hidden[i].length; k++) '${zw.ganChars[bz.hiddenStems[baziPillars[i].$2][k]]}${hidden[i][k]}'].join('')}'
              ].join('　')
            ),
            ('起運', bz.baziLuckText(chart)),
            ('大運', [for (var i = 0; i < luck.pillars.length; i++) '${bz.gz(luck.pillars[i])} ${luck.ageAt(i)}'].join('・')),
            (
              '日主',
              '${bz.dayStrengthText(chart)}（${strength.deLing ? '得令' : '失令'}）\n'
                  '計分：${[for (final e in strength.parts) if (e.$4 > 0) '${e.$1}${e.$2}${e.$3} ${e.$4 % 10 == 0 ? e.$4 ~/ 10 : (e.$4 / 10).toStringAsFixed(1)}'].join('、')}\n'
                  '天干每字 10 分；地支年 10、月令 30、日 15、時 15，依藏干本氣／中氣／餘氣分配；比劫與印星合計，滿 100。60 以上身強、50–59 偏強、40–49 偏弱、未滿 40 身弱（標準計分，各派算法不同，僅供參考）。'
            ),
          ];
        }(),
      ],
      ('命宮', '${zw.zhiChars[chart.mingIndex]}　身宮 ${zw.zhiChars[chart.shenIndex]}'),
      ('命主', '${ss.mingZhu(chart)}　身主 ${ss.shenZhu(chart)}'),
      (
        '來因',
        () {
          final p = chart.palaces[laiyinIndex(chart)];
          return '${zw.pn(p.name)} ${p.gan}${p.zhi}';
        }()
      ),
      if (sv != null) ...[
        ('流年', '${sv.year}　${sv.annual.gz}年　虛歲 ${sv.age}'),
        ('大限', '${sv.decade.label}　${sv.decade.gz}'),
        ('斗君', zw.zhiChars[sv.doujunIndex]),
        if (_monthP != null) ('流月', _monthP!.label),
        if (_dayP != null) ('流日', '${_dayP!.label.split(' ').last}（國曆 $_daySolar）'),
        if (_hourP != null) ('流時', _hourP!.label.split(' ').last),
      ],
    ];
    _sheet<void>((ctx, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('命盤資料', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final (k, v) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                    width: 44,
                    child: Text(k, style: TextStyle(fontSize: 13, color: dk(const Color(0xFF8A8378))))),
                Expanded(child: Text(v, style: const TextStyle(fontSize: 14))),
              ]),
            ),
          if (!_privacyMode) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                  baziDiffers
                      ? '四柱年月依農曆，與排盤一致；八字年以立春、月以節氣交接，所以兩者不同。日柱、時柱相同。'
                      : '四柱年月依農曆，與排盤一致；此盤依節氣排的八字四柱也相同。',
                  style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
            ),
            TextButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _openBoundaryCompare(initialSolarTerm: true);
              },
              icon: const Icon(Icons.compare_arrows, size: 16),
              label: const Text('比較交節前後四柱與宮位'),
            ),
          ],
          if (sv != null) ...[
            const SizedBox(height: 8),
            Text('盤面三層：${_layers.map((e) => e.$1).join('／')}',
                style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
          ],
          const Divider(height: 24),
          const Text('這張盤的中宮文字', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          if (_activeRecord.isEmpty) ...[
            Text('命盤儲存後才能寫這張盤自己的中宮文字。',
                style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
            TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _saveCurrentChart();
                },
                child: const Text('儲存命盤')),
          ] else ...[
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('center-note'),
              controller: noteCtrl,
              minLines: 1,
              maxLines: 4,
              maxLength: 200,
              decoration: const InputDecoration(
                isDense: true,
                border: OutlineInputBorder(),
                hintText: '例如：{姓名}　問：今年換工作',
              ),
            ),
            Row(children: [
              Expanded(
                  child: Text('可用 {姓名}{虛歲}{流年} 等代碼；要在顯示設定勾選「自訂文字」。',
                      style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378))))),
              FilledButton(
                  onPressed: () async {
                    await _setCenterNote(noteCtrl.text);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('儲存')),
            ]),
          ],
        ]));
  }

  /// 這張盤的中宮文字存進命盤紀錄（隨備份匯出）
  Future<void> _setCenterNote(String text) async {
    if (_activeRecord.isEmpty) return;
    final r = {..._activeRecord, 'centerNote': text.trim()};
    final id = LibraryData.identity(r);
    await _saveHistory([for (final x in _history) LibraryData.identity(x) == id ? r : x]);
    _refresh(() {});
  }

  // ------------------------------------------------------------ 四化追蹤步驟清單
  /// 追蹤中要保持清楚的宮位（其他宮格變淡）
  Set<int> get _traceFocus {
    final t = _activeTrace;
    if (t == null) return const {};
    final steps = _activeTraceStep == 0
        ? t.steps
        : t.steps.where((s) => s.stepIndex == _activeTraceStep);
    final out = <int>{t.initialPalace};
    for (final s in steps) {
      out
        ..add(s.sourcePalace)
        ..add(s.targetPalace);
    }
    if (t.hasClashWarning &&
        (_activeTraceStep == 0 || _activeTraceStep == t.steps.length)) {
      out.add(t.finalClashPalace);
    }
    return out;
  }

  Widget _traceStepsPanel() {
    final t = _activeTrace;
    if (t == null) return const SizedBox.shrink();
    final n = t.steps.length;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget dot(int i, Color c) => Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          child: Text('$i',
              style: TextStyle(fontSize: 11, color: dk(Colors.white), fontWeight: FontWeight.w700)),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1C1C22) : const Color(0xFFFBF8F3),
          border: Border.all(color: isDark ? const Color(0xFF2A2A30) : const Color(0xFFE6E1D8)),
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.fromLTRB(4, 0, 8, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconButton(
              tooltip: '上一步',
              icon: const Icon(Icons.chevron_left),
              onPressed: _activeTraceStep > 0 ? () => _refresh(() => _activeTraceStep--) : null,
            ),
            Expanded(
              child: Text(
                  _activeTraceStep == 0
                      ? '${t.mode}：全部 $n 步（點步驟逐步看）'
                      : '${t.mode}：第 $_activeTraceStep / $n 步',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ),
            IconButton(
              tooltip: '下一步',
              icon: const Icon(Icons.chevron_right),
              onPressed: _activeTraceStep < n ? () => _refresh(() => _activeTraceStep++) : null,
            ),
            if (_activeTraceStep != 0)
              TextButton(onPressed: () => _refresh(() => _activeTraceStep = 0), child: const Text('全部')),
          ]),
          for (final s in t.steps)
            InkWell(
              onTap: () => _refresh(
                  () => _activeTraceStep = _activeTraceStep == s.stepIndex ? 0 : s.stepIndex),
              child: Opacity(
                opacity: _activeTraceStep == 0 || _activeTraceStep == s.stepIndex ? 1 : 0.4,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
                  child: Row(children: [
                    dot(s.stepIndex, SihuaTracePainter.getStepColor(s.stepIndex)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                          '${zw.pn(s.sourceName)}（${s.sourceGanZhi}）${s.star}化${s.hua} → ${zw.pn(s.targetName)}'
                          '${s.isSelf ? '（自化，停）' : ''}',
                          style: const TextStyle(fontSize: 12.5)),
                    ),
                  ]),
                ),
              ),
            ),
          if (t.hasClashWarning)
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
              child: Text('⚠ 最後化忌入${t.finalPalaceName}，沖${t.finalClashPalaceName}（盤上紅色虛線）',
                  style: TextStyle(fontSize: 12, color: dk(const Color(0xFFB3121B)))),
            ),
        ]),
      ),
    );
  }
}

/// 掛上後把自己捲到所在水平列的中間（只動最近的那一層捲動）
class _AutoReveal extends StatefulWidget {
  const _AutoReveal({super.key, required this.child});
  final Widget child;
  @override
  State<_AutoReveal> createState() => _AutoRevealState();
}

class _AutoRevealState extends State<_AutoReveal> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = context.findRenderObject();
      final scroll = Scrollable.maybeOf(context);
      if (box == null || scroll == null || scroll.position.axis != Axis.horizontal) return;
      scroll.position.ensureVisible(box, alignment: 0.5, duration: const Duration(milliseconds: 200));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
