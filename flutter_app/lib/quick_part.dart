part of 'main.dart';

/// 問題導向首頁：排完盤直接給四個大按鈕（今年感情、今年財運、適合什麼工作、今天宜忌）。
/// 其他功能仍在底部「運勢／分析／占卜／學習／我的」。可在門派與盤面設定關掉（settings['quickBar'] = false）。
extension _QuickUi on _ChartPageState {
  bool get _showQuickBar => _library.settings['quickBar'] != false;

  Future<void> _setQuickBar(bool v) async {
    _library.settings = {..._library.settings, 'quickBar': v};
    await _persistLibrary();
    _refresh(() {});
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

  Widget _quickBar(Kb kb) {
    if (!_showQuickBar || _chart == null) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget btn(String key, IconData icon, String label, String sub, VoidCallback onTap) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Material(
              color: isDark ? const Color(0xFF22222A) : const Color(0xFFF6F1E9),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                key: ValueKey('quick-$key'),
                borderRadius: BorderRadius.circular(12),
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon, size: 24, color: const Color(0xFF9C2B23)),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(sub, style: const TextStyle(fontSize: 10, color: Color(0xFF8A8378))),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(9, 6, 9, 0),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        btn('love', Icons.favorite_border, '今年感情', '$_thisLunarYear 流年', () => _openThisYearTopic(kb, 'love')),
        btn('wealth', Icons.savings_outlined, '今年財運', '$_thisLunarYear 流年', () => _openThisYearTopic(kb, 'wealth')),
        btn('career', Icons.work_outline, '適合什麼工作', '本命官祿與命宮', _openCareerFit),
        btn('today', Icons.wb_sunny_outlined, '今天宜忌', '流日四化', _openToday),
        SizedBox(
          width: 22,
          child: IconButton(
            key: const ValueKey('quick-hide'),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            tooltip: '收起（可在門派與盤面設定打開）',
            icon: const Icon(Icons.close, size: 14, color: Color(0xFF8A8378)),
            onPressed: () {
              _setQuickBar(false);
              _message('已收起首頁四個問題，可在「門派與盤面設定」重新打開');
            },
          ),
        ),
      ]),
    );
  }

  /// 適合什麼工作：本命官祿宮、命宮與生年四化的教材說法
  void _openCareerFit() {
    final chart = _chart;
    if (chart == null) return;
    final kbMap = <String, Map<String, dynamic>>{};
    _kbFuture.then((kb) {
      for (final e in kb.entries) {
        kbMap[e.id] = e.raw;
      }
      if (!mounted) return;
      final fit = careerFit(chart, kbMap, _teachAll);
      const teacherColor = {
        '大耕': Color(0xFF9C2B23),
        '簡少年': Color(0xFF14508C),
        '吳明光': Color(0xFF2E7D32),
      };
      Navigator.of(context).push(MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: const Text('適合什麼工作')),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            const Text('依本命盤的官祿宮（工作舞台）、命宮（做事風格）與生年四化，列出三位老師教材裡的說法。'
                '流年的工作運勢請看「今年事業」主題報告。',
                style: TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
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
              Text(zw.PalaceNaming.text(s.lead), style: const TextStyle(fontSize: 12.5, color: Color(0xFF8A8378))),
              if (s.items.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('教材裡沒有對應的說法。', style: TextStyle(fontSize: 13)),
                ),
              for (final it in s.items)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${it.teacher}・${it.title}',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: teacherColor[it.teacher] ?? const Color(0xFF8A6D3B))),
                    Text(zw.PalaceNaming.text(it.text), style: const TextStyle(fontSize: 13.5, height: 1.6)),
                    if (it.source.isNotEmpty)
                      SourceLinks(source: it.source, teacher: it.teacher, onPlayVideo: _playCourseVideo),
                  ]),
                ),
            ],
          ]),
        ),
      ));
    });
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
                  style: const TextStyle(fontSize: 12.5, height: 1.5, color: Color(0xFF5B4A2E)));
            }),
          ],
          const SizedBox(height: 6),
          Text('較好的時辰：${best.take(3).where((z) => totals[z] > 0).map((z) => zr.ZeriHour(z, 0, const []).hourText).join('、').ifEmpty('今天各時辰都平平')}',
              style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 4),
          const Text('與擇日同一套評分（流日四化落入九種事項的相關宮位），僅供參考。',
              style: TextStyle(fontSize: 11, color: Color(0xFF8A8378))),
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
