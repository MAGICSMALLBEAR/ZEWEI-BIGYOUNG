part of 'main.dart';

/// 問題導向首頁：排完盤直接給四個大按鈕，預設「今年感情、今年財運、適合什麼工作、今天宜忌」。
/// 0.28.0 起四個按鈕可自選（settings['quickButtons']）：任一個流年主題（y:主題）、本命主題（n:主題）或今天宜忌。
/// 其他功能仍在底部「運勢／分析／占卜／學習／我的」。可在門派與盤面設定關掉（settings['quickBar'] = false）。

/// 本命主題設定（assets/natal_topics.json），第一次用到才載入
Map<String, dynamic>? _natalConfigCache;

const List<String> defaultQuickButtons = ['y:love', 'y:wealth', 'n:career', 'today'];

/// 舊版按鈕的 widget key（測試與習慣沿用）
const Map<String, String> _quickKeyAlias = {'y:love': 'love', 'y:wealth': 'wealth', 'n:career': 'career'};

class _QuickChoice {
  const _QuickChoice(this.key, this.icon, this.label, this.sub);
  final String key, label, sub;
  final IconData icon;
}

const Map<String, IconData> _topicIcons = {
  'love': Icons.favorite_border, 'career': Icons.business_center_outlined, 'wealth': Icons.savings_outlined,
  'health': Icons.local_hospital_outlined, 'family': Icons.family_restroom, 'social': Icons.groups_outlined,
  'mind': Icons.self_improvement, 'travel': Icons.flight_takeoff, 'home': Icons.home_outlined,
  'children': Icons.child_care, 'study': Icons.menu_book_outlined, 'documents': Icons.description_outlined,
  'partner': Icons.handshake_outlined, 'safety': Icons.health_and_safety_outlined,
  'personality': Icons.person_search_outlined, 'marriage': Icons.favorite_outline, 'kin': Icons.diversity_3,
};

extension _QuickUi on _ChartPageState {
  bool get _showQuickBar => _library.settings['quickBar'] != false;
  bool get _showCalendarBanner => _library.settings['calendarBanner'] != false;

  Future<void> _setQuickBar(bool v) async {
    _library.settings = {..._library.settings, 'quickBar': v};
    await _persistLibrary();
    _refresh(() {});
  }

  Future<void> _setCalendarBanner(bool v) async {
    _library.settings = {..._library.settings, 'calendarBanner': v};
    await _persistLibrary();
    _refresh(() {});
  }

  Widget _calendarBanner() {
    if (!_showCalendarBanner) return const SizedBox.shrink();
    final now = DateTime.now();
    final info = pc.dayInfo(now.year.clamp(1600, 2600), now.month, now.day);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final term = info.termToday != null
        ? '今日交${info.termToday!.name}'
        : '距${info.nextTerm.name}${info.daysToNextTerm}天';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Material(
        color: isDark ? const Color(0xFF1F2128) : const Color(0xFFF6F1E9),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: const ValueKey('home-calendar-banner'),
          borderRadius: BorderRadius.circular(10),
          onTap: _openPerpetualCalendar,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 5, 4, 5),
            child: Row(children: [
              Icon(Icons.event_note_outlined, size: 16, color: dk(const Color(0xFF8A6D3B))),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${now.month}/${now.day}（${info.weekdayName}）· 農曆${pc.lunarMonthText(info.lunar.month, info.lunar.isLeap)}${pc.lunarDayText(info.lunar.day)} · ${info.dayGz}日 · $term${info.isTianShe ? ' · ★天赦' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                key: const ValueKey('home-calendar-banner-hide'),
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                tooltip: '收起今日曆訊列（可在門派與盤面設定打開）',
                icon: Icon(Icons.close, size: 14, color: dk(const Color(0xFF8A8378))),
                onPressed: () {
                  _setCalendarBanner(false);
                  _message('已收起首頁今日曆訊列，可在「門派與盤面設定」重新開啟');
                },
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// 可放在首頁的按鈕：14 個流年主題、6 個本命主題、今天宜忌
  List<_QuickChoice> get _quickChoices => [
        for (final t in ((_topics?['topics'] as List?) ?? const []).cast<Map<String, dynamic>>())
          _QuickChoice('y:${t['id']}', _topicIcons[t['id']] ?? Icons.auto_awesome, '今年${t['title']}', '$_thisLunarYear 流年'),
        const _QuickChoice('n:career', Icons.work_outline, '適合什麼工作', '本命官祿與命宮'),
        for (final t in ((_natalConfigCache?['topics'] as List?) ?? const []).cast<Map<String, dynamic>>())
          _QuickChoice('n:${t['id']}', _topicIcons[t['id']] ?? Icons.auto_awesome, '${t['title']}', '本命'),
        const _QuickChoice('today', Icons.wb_sunny_outlined, '今天宜忌', '流日四化'),
      ];

  List<String> get _quickKeys {
    final raw = _library.settings['quickButtons'];
    if (raw is List && raw.length == 4 && raw.every((e) => e is String)) return raw.cast<String>();
    return defaultQuickButtons;
  }

  void _runQuick(Kb kb, String key) {
    if (key == 'today') {
      _openToday();
    } else if (key == 'n:career') {
      _openCareerFit();
    } else if (key.startsWith('n:')) {
      _openNatalTopic(key.substring(2));
    } else if (key.startsWith('y:')) {
      _openThisYearTopic(kb, key.substring(2));
    }
  }

  /// 今年＝今天的農曆年；流年不是今年就先切過去
  void _openThisYearTopic(Kb kb, String id) {
    if (_year != _thisLunarYear) _setYear(_thisLunarYear);
    if (_overlay == null || _topics == null || _patterns == null) {
      _message('主題資料載入中，請稍候再按一次');
      return;
    }
    _openTopic(kb, id);
  }

  Future<Map<String, dynamic>> _natalConfig() async {
    return _natalConfigCache ??=
        jsonDecode(await rootBundle.loadString('assets/natal_topics.json')) as Map<String, dynamic>;
  }

  Widget _quickBar(Kb kb) {
    if (!_showQuickBar || _chart == null) return const SizedBox.shrink();
    if (_natalConfigCache == null && _quickKeys.any((k) => k.startsWith('n:') && k != 'n:career')) {
      _natalConfig().then((_) => _refresh(() {}));
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final choices = {for (final c in _quickChoices) c.key: c};
    Widget btn(String key) {
      final c = choices[key] ?? _QuickChoice(key, Icons.auto_awesome, key, '');
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Material(
            color: isDark ? const Color(0xFF22222A) : const Color(0xFFF6F1E9),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: ValueKey('quick-${_quickKeyAlias[key] ?? key}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => _runQuick(kb, key),
              onLongPress: _pickQuickButtons,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(c.icon, size: 24, color: dk(const Color(0xFF9C2B23))),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(c.label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(c.sub, style: TextStyle(fontSize: 10, color: dk(const Color(0xFF8A8378)))),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(9, 6, 9, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final k in _quickKeys) btn(k),
        SizedBox(
          width: 22,
          child: IconButton(
            key: const ValueKey('quick-hide'),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            tooltip: '收起（可在門派與盤面設定打開）',
            icon: Icon(Icons.close, size: 14, color: dk(const Color(0xFF8A8378))),
            onPressed: () {
              _setQuickBar(false);
              _message('已收起首頁四個問題，可在「門派與盤面設定」重新打開');
            },
          ),
        ),
      ]),
    );
  }

  /// 自選首頁四個按鈕（長按任一按鈕，或門派與盤面設定）
  Future<void> _pickQuickButtons() async {
    await _natalConfig();
    if (!mounted) return;
    final keys = [..._quickKeys];
    final choices = _quickChoices;
    final picked = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('首頁四個按鈕'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 4; i++)
              DropdownButton<String>(
                key: ValueKey('quick-pick-$i'),
                isExpanded: true,
                value: keys[i],
                items: [
                  for (final c in choices) DropdownMenuItem(value: c.key, child: Text('${c.label}（${c.sub}）')),
                ],
                onChanged: (v) => setD(() => keys[i] = v!),
              ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, [...defaultQuickButtons]), child: const Text('恢復預設')),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            FilledButton(onPressed: () => Navigator.pop(ctx, keys), child: const Text('儲存')),
          ],
        ),
      ),
    );
    if (picked == null) return;
    _library.settings = {..._library.settings, 'quickButtons': picked, 'quickBar': true};
    await _persistLibrary();
    _refresh(() {});
  }

  /// 適合什麼工作：本命官祿宮、命宮與生年四化的教材說法
  void _openCareerFit() {
    final chart = _chart;
    if (chart == null) return;
    _kbFuture.then((kb) {
      if (!mounted) return;
      _openFitPage(
          '適合什麼工作',
          '依本命盤的官祿宮（工作舞台）、命宮（做事風格）與生年四化，列出三位老師教材裡的說法。流年的工作運勢請看「今年事業」主題報告。',
          careerFit(chart, {for (final e in kb.entries) e.id: e.raw}, _teachAll));
    });
  }

  /// 本命主題（個性與天賦、婚姻型態、財富格局、健康體質、六親緣分）
  Future<void> _openNatalTopic(String id) async {
    final chart = _chart;
    if (chart == null) return;
    final config = await _natalConfig();
    final kb = await _kbFuture;
    if (!mounted) return;
    final t = natalTopic(chart, id,
        config: config, kb: {for (final e in kb.entries) e.id: e.raw}, teachers: _teachAll, patterns: _effectivePatterns);
    _openFitPage(t.title, '${t.question}　${t.intro}', t.fit);
  }

  /// 本命主題清單（分析 → 本命主題）
  Future<void> _openNatalMenu() async {
    final config = await _natalConfig();
    if (!mounted) return;
    await _sheet<void>((ctx, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('本命主題', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          Text('看一生的傾向：只整理三位老師教材原文與本盤命中的格局。某一年的運勢請看主題列的流年主題。',
              style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
          for (final t in [
            {'id': 'career', 'title': '工作方向', 'question': '適合什麼工作？'},
            ...natalTopicList(config),
          ])
            ListTile(
              key: ValueKey('natal-${t['id']}'),
              leading: Icon(_topicIcons[t['id']] ?? Icons.work_outline, color: dk(const Color(0xFF8A6D3B))),
              title: Text('${t['title']}'),
              subtitle: Text('${t['question']}', style: const TextStyle(fontSize: 12)),
              onTap: () {
                Navigator.pop(ctx);
                t['id'] == 'career' ? _openCareerFit() : _openNatalTopic(t['id'] as String);
              },
            ),
        ]));
  }

  /// 教材整理頁（適合什麼工作、本命主題共用）
  void _openFitPage(String title, String intro, CareerFit fit) {
    final teacherColor = {
      '大耕': dk(const Color(0xFF9C2B23)),
      '簡少年': dk(const Color(0xFF14508C)),
      '吳明光': dk(const Color(0xFF2E7D32)),
      '格局': dk(const Color(0xFF8E44AD)),
    };
    Navigator.of(context).push(MaterialPageRoute(
      builder: (ctx) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          Text(intro, style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
          if (fit.keywords.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              for (final k in fit.keywords)
                Chip(label: Text(k, style: const TextStyle(fontSize: 12)), visualDensity: VisualDensity.compact),
            ]),
          ],
          for (final s in fit.sections) ...[
            const SizedBox(height: 14),
            Text(s.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            Text(zw.PalaceNaming.text(s.lead), style: TextStyle(fontSize: 12.5, color: dk(const Color(0xFF8A8378)))),
            if (s.items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text('教材裡沒有對應的說法。', style: TextStyle(fontSize: 13)),
              ),
            for (final it in s.items)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${it.teacher}・${zw.PalaceNaming.text(it.title)}',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: teacherColor[it.teacher] ?? dk(const Color(0xFF8A6D3B)))),
                  Text(zw.PalaceNaming.text(it.text), style: const TextStyle(fontSize: 13.5, height: 1.6)),
                  if (it.source.isNotEmpty)
                    SourceLinks(source: it.source, teacher: it.teacher, onPlayVideo: _playCourseVideo),
                ]),
              ),
          ],
        ]),
      ),
    ));
  }

  /// 今天宜忌：目前這張盤的今日流日（與每日提醒同一套內容），可切到今天的流日盤
  void _openToday() {
    final chart = _chart;
    if (chart == null) return;
    final now = DateTime.now();
    final b = dailyBrief(chart, now.year, now.month, now.day);
    final hours = zr.zeriEvents
        .map((ev) => zr.zeriDay(chart, ev.key, now.year, now.month, now.day))
        .toList();
    // 今天各時辰九項加總，挑最好的三個
    final totals = List<int>.filled(12, 0);
    for (final d in hours) {
      for (final h in d.hours) {
        totals[h.hourZhi] += h.score;
      }
    }
    final best = [for (var z = 0; z < 12; z++) z]
      ..sort((a, c) => totals[a] != totals[c] ? totals[c] - totals[a] : a - c);
    _sheet<void>((ctx, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('今天宜忌　${b.title}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(b.body, style: const TextStyle(fontSize: 14, height: 1.6)),
          if (AlmanacTable.instance != null) ...[
            const SizedBox(height: 6),
            Builder(builder: (_) {
              final a = almanacDay(AlmanacTable.instance!, now.year, now.month, now.day);
              return Text(
                  '農民曆：${a.summary}\n宜：${a.yi.join('、')}\n忌：${a.ji.join('、')}',
                  key: const ValueKey('today-almanac'),
                  style: TextStyle(fontSize: 12.5, height: 1.5, color: dk(const Color(0xFF5B4A2E))));
            }),
          ],
          const SizedBox(height: 6),
          Text('較好的時辰：${best.take(3).where((z) => totals[z] > 0).map((z) => zr.ZeriHour(z, 0, const []).hourText).join('、').ifEmpty('今天各時辰都平平')}',
              style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 4),
          Text('與擇日同一套評分（流日四化落入九種事項的相關宮位），僅供參考。',
              style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                final lunar = zw.toLunar(now.year, now.month, now.day);
                _refresh(() {
                  _year = lunar.year;
                  _yearCtrl.text = '${lunar.year}';
                  _fm = lunar.month;
                  _fmLeap = lunar.isLeap;
                  _fd = lunar.day;
                  _fh = null;
                  _periodTab = '流日';
                });
                _rebuild();
              },
              child: const Text('看今天的流日盤'),
            ),
            OutlinedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _openZeri();
              },
              child: const Text('擇日'),
            ),
            OutlinedButton(
              onPressed: () {
                Navigator.pop(ctx);
                _openDailyReminder();
              },
              child: const Text('每天提醒我'),
            ),
          ]),
        ]));
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
