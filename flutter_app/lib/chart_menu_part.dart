part of 'main.dart';

// 命盤選單（盤旁「命盤 ▾」）與盤面圖層開關：把散在工具選單與設定頁的常用動作集中一處。
// 同 PWA mobile/app.js openChartMenu／renderLayerChips。

/// 盤面圖層開關：鍵＝顯示文字；對應設定見 [_ChartMenuUi._layerOn]
const List<(String, String)> boardLayerChips = [
  ('birthHua', '生年'),
  ('selfHua', '自化'),
  ('shensha', '神煞'),
  ('zuoyou', '左右'),
  ('changqu', '昌曲'),
  ('focus', '聚焦'),
];

const Map<String, String> boardLayerTips = {
  'birthHua': '標示本命（生年）祿權科忌',
  'selfHua': '宮格邊緣畫自化箭頭（往外離心、往內向心）；關閉改為宮名旁徽章',
  'shensha': '列出神煞雜曜',
  'zuoyou': '顯示左輔、右弼（依生月）',
  'changqu': '顯示文昌、文曲（依生時）',
  'focus': '聚焦遮罩：點宮位時，本宮、三方四正、夾宮、暗合以外的宮調暗',
};

extension _ChartMenuUi on _ChartPageState {
  bool _layerOn(String key) => switch (key) {
        'selfHua' => _selfHuaArrows,
        'shensha' => _showShensha,
        'focus' => _focusMask,
        _ => !_hiddenStars.contains(key),
      };

  Future<void> _toggleLayer(String key) {
    final on = !_layerOn(key);
    switch (key) {
      case 'selfHua':
        return _applyBoardSettings({'selfHuaDisplay': on ? 'arrow' : 'badge'});
      case 'shensha':
        return _setShowShensha(on);
      case 'focus':
        return _applyBoardSettings({'focusMask': on});
    }
    final next = {..._hiddenStars};
    on ? next.remove(key) : next.add(key);
    return _applyBoardSettings({'hiddenStarGroups': next.toList()..sort()});
  }

  /// 祿權科忌篩選：切換一種四化在盤面上顯示與否
  Future<void> _toggleHua(String hua) {
    final next = {..._hiddenHua};
    next.contains(hua) ? next.remove(hua) : next.add(hua);
    return _applyBoardSettings({
      'hiddenHua': [for (final h in const ['祿', '權', '科', '忌']) if (next.contains(h)) h],
    });
  }

  /// 盤面上方的四化篩選（祿權科忌）與向心長線開關
  Widget _huaFilterChips() {
    Widget chip(Key key, String label, bool on, String tip, VoidCallback onTap, {Color? color}) => Padding(
          padding: const EdgeInsets.only(right: 3),
          child: Tooltip(
            message: tip,
            child: FilterChip(
              key: key,
              label: Text(label, style: TextStyle(fontSize: 12, color: on ? color : null)),
              selected: on,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              labelPadding: const EdgeInsets.symmetric(horizontal: 2),
              onSelected: (_) => onTap(),
            ),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      const Text('四化', style: TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
      const SizedBox(width: 4),
      for (final h in const ['祿', '權', '科', '忌'])
        chip(ValueKey('hua-filter-$h'), h, !_hiddenHua.contains(h), '盤面顯示化$h（星曜四化、自化與飛星連線）',
            () => _toggleHua(h),
            color: _arrow.color(h)),
      if (_selfHuaArrows)
        chip(const ValueKey('layer-selfHuaLong'), '向心長線', _selfHuaLong, '向心自化改畫成由對宮穿過中宮的長線',
            () => _applyBoardSettings({'selfHuaLong': !_selfHuaLong})),
    ]);
  }

  /// 逐步揭露：從只有宮名開始
  void _startReveal() => _refresh(() => _reveal = 0);
  void _endReveal() => _refresh(() => _reveal = null);

  /// 上一步／下一步（停在第一步與最後一步）
  void _stepReveal(int delta) {
    if (_reveal == null) return;
    final next = (_reveal! + delta).clamp(0, revealSteps.length - 1);
    if (next != _reveal) _refresh(() => _reveal = next);
  }

  /// 盤面上方的逐步揭露列：第幾步、上一步、下一步、全部打開、結束
  Widget _revealBar(double width) {
    final r = _reveal!;
    final last = revealSteps.length - 1;
    return SizedBox(
      key: const ValueKey('reveal-bar'),
      width: width,
      height: 40,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Tooltip(
            message: revealStepDesc[r],
            child: Text('逐步揭露 ${r + 1}/${revealSteps.length}・${revealSteps[r]}',
                key: const ValueKey('reveal-label'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 6),
          IconButton(
            key: const ValueKey('reveal-prev'),
            tooltip: '上一步（←）',
            icon: const Icon(Icons.chevron_left),
            onPressed: r > 0 ? () => _stepReveal(-1) : null,
          ),
          FilledButton.tonal(
            key: const ValueKey('reveal-next'),
            onPressed: r < last ? () => _stepReveal(1) : null,
            child: Text(r < last ? '下一步：${revealSteps[r + 1]}' : '已全部打開'),
          ),
          TextButton(
            key: const ValueKey('reveal-all'),
            onPressed: r < last ? () => _refresh(() => _reveal = last) : null,
            child: const Text('全部打開'),
          ),
          IconButton(
            key: const ValueKey('reveal-end'),
            tooltip: '結束逐步揭露',
            icon: const Icon(Icons.close),
            onPressed: _endReveal,
          ),
        ]),
      ),
    );
  }

  /// 投影／上課模式頂列：只顯示歲數、聚焦遮罩、離開
  Widget _projectorBar() => Padding(
        key: const ValueKey('projector-bar'),
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
        child: Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('投影上課', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: dk(const Color(0xFF8A8378)))),
          FilterChip(
            key: const ValueKey('projector-age-only'),
            label: const Text('只顯示歲數', style: TextStyle(fontSize: 12)),
            tooltip: '中宮不列生日與時間，改顯示虛歲',
            selected: _projectorAgeOnly,
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            onSelected: (v) => _applyBoardSettings({'projectorAgeOnly': v}),
          ),
          FilterChip(
            key: const ValueKey('projector-focus'),
            label: const Text('聚焦', style: TextStyle(fontSize: 12)),
            tooltip: boardLayerTips['focus'],
            selected: _focusMask,
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            onSelected: (v) => _applyBoardSettings({'focusMask': v}),
          ),
          FilterChip(
            key: const ValueKey('projector-reveal'),
            label: const Text('逐步揭露', style: TextStyle(fontSize: 12)),
            tooltip: '從只有宮名開始，依序打開主星、四化、輔煞、運限',
            selected: _reveal != null,
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            onSelected: (v) => v ? _startReveal() : _endReveal(),
          ),
          if (_lessonSteps.isNotEmpty)
            FilterChip(
              key: const ValueKey('projector-lesson'),
              label: const Text('講解步驟', style: TextStyle(fontSize: 12)),
              tooltip: '依記下的步驟逐步講解（→ 下一步）',
              selected: _lessonAt != null,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              onSelected: (v) => v ? _startLesson() : _endLesson(),
            ),
          TextButton.icon(
            key: const ValueKey('projector-exit'),
            icon: const Icon(Icons.close, size: 16),
            label: const Text('離開投影（Esc）'),
            onPressed: () => _setBoardFullscreen(false),
          ),
        ]),
      );

  /// 盤面上方的圖層列（生年／自化／神煞／左右／昌曲）
  // 用 Wrap：特大字級的窄螢幕放不下一整列時換行（0.72.0 多了「聚焦」）
  Widget _layerChips() => Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 4, children: [
        const Text('圖層', style: TextStyle(fontSize: 12, color: Color(0xFF8A8378))),
        const SizedBox(width: 4),
        for (final (key, label) in boardLayerChips)
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: Tooltip(
              message: boardLayerTips[key]!,
              child: FilterChip(
                key: ValueKey('layer-$key'),
                label: Text(label, style: const TextStyle(fontSize: 12)),
                selected: _layerOn(key),
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                onSelected: (_) => _toggleLayer(key),
              ),
            ),
          ),
      ]);

  /// 快速定位：0＝今年、1＝本月、2＝今日、3＝此時（流時）
  void _jumpToNow(int level) {
    if (level >= 3) {
      _syncToNow();
      return;
    }
    final now = DateTime.now();
    final l = zw.toLunar(now.year, now.month, now.day);
    _year = l.year;
    _yearCtrl.text = '${l.year}';
    _fm = level >= 1 ? l.month : null;
    _fmLeap = level >= 1 && l.isLeap;
    _fd = level >= 2 ? l.day : null;
    _fh = null;
    _periodTab = const ['流年', '流月', '流日'][level];
    _rebuild();
  }

  /// 本命格局數（不含只在疊盤才成立的）
  int? get _natalPatternCount {
    final pat = _effectivePatterns;
    final c = _chart;
    if (pat == null || c == null) return null;
    return pt.findPatterns(c, pat, null, true).length;
  }

  /// 中州天地人三盤立極切換（同門派設定的同一項）
  void _setChartMode(String mode) {
    if (_school.chartMode == mode) return;
    _setSchool(_school.copyWith(chartMode: mode));
  }

  void _setTwin(bool on) {
    _twinOrder = on ? 2 : 1;
    _rebuild();
  }

  Future<void> _saveAsNewRecord() async {
    final r = await _editRecord(_currentInput(), create: true);
    if (r != null && await _saveHistory([r, ..._history], newProfile: r['id'] as String)) {
      _activeRecord = r;
      _message('已另存為新命盤【${recordLabel(r)}】');
    }
  }

  Future<void> _editSavedRecordInfo() async {
    final saved = _savedCurrent;
    if (saved == null) return;
    final r = await _editRecord(saved);
    if (r == null) return;
    final next = [
      for (final x in _history) LibraryData.identity(x) == LibraryData.identity(saved) ? r : x,
    ];
    if (await _saveHistory(next, newProfile: r['id'] as String)) {
      _activeRecord = r;
      _message('已更新命盤資料【${recordLabel(r)}】');
    }
  }

  // ------------------------------------------------------------ 撥盤與找同盤型（chart_type.dart）
  Widget _dialButton() => FilledButton.tonalIcon(
        key: const ValueKey('dial-btn'),
        style: FilledButton.styleFrom(
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(0, 32),
        ),
        icon: Icon(_dialOpen ? Icons.close : Icons.tune, size: 16),
        label: Text(_dialOpen ? '收起撥盤' : '撥盤', style: const TextStyle(fontSize: 12.5)),
        onPressed: _chart == null ? null : () => _dialOpen ? _closeDial() : _openDial(),
      );

  void _openDial() {
    _dialBackup ??= {
      'date': _birthDate,
      'time': _birthTime,
      'gender': _gender,
      'place': _place,
      'twin': _twinOrder,
      'record': _activeRecord,
    };
    _refresh(() => _dialOpen = true);
  }

  /// 關閉撥盤，保留目前撥出來的盤
  void _closeDial() => _refresh(() {
        _dialOpen = false;
        _dialBackup = null;
      });

  /// 還原開啟撥盤前的生辰
  void _restoreDial() {
    final b = _dialBackup;
    _refresh(() {
      _dialOpen = false;
      _dialBackup = null;
      if (b != null) {
        _birthDate = b['date'] as DateTime;
        _birthTime = b['time'] as TimeOfDay;
        _gender = b['gender'] as String;
        _place = b['place'] as String;
        _twinOrder = b['twin'] as int;
        _activeRecord = b['record'] as Map<String, dynamic>;
      }
    });
    _rebuild();
  }

  /// 載入一筆生辰（撥盤代表生辰、同盤型結果）：不校正真太陽時、不帶命盤庫紀錄
  void _loadBirthHit(SearchHit hit, String gender) {
    _refresh(() {
      _activeRecord = {};
      _birthDate = DateTime(hit.y, hit.m, hit.d);
      _birthTime = TimeOfDay(hour: hit.hour, minute: hit.minute);
      _gender = gender;
      _place = '';
      _fm = _fd = _fh = null;
      _fmLeap = false;
    });
    _rebuild();
  }

  void _setDial(ChartType t) {
    final hit = representativeOf(t, aroundYear: _birthDate.year, school: _school);
    if (hit == null) {
      _message('這個盤型在 1600–2600 年排不出生辰');
      return;
    }
    _loadBirthHit(hit, t.gender);
  }

  Widget _dialPanel() {
    final c = _chart;
    if (c == null) return const SizedBox.shrink();
    String two(int v) => v.toString().padLeft(2, '0');
    return DialPanel(
      type: ChartType.of(c),
      birthText: '${_birthDate.year}-${two(_birthDate.month)}-${two(_birthDate.day)} ${zw.zhiChars[c.hourZhiIndex]}時',
      onChanged: _setDial,
      onFindSame: () => _openSameType(ChartType.of(c)),
      sharedCount: _sharedCount(ChartType.of(c)),
      onShared: () => _openSharedType(ChartType.of(c)),
      onRestore: _restoreDial,
      onClose: _closeDial,
    );
  }

  /// 找同盤型：列出年份範圍內排出同一盤型的生辰，點選載入
  void _openSameType(ChartType t) {
    var from = 1900, to = 2100;
    var hits = findSameType(t, fromYear: from, toYear: to, school: _school);
    final fromCtrl = TextEditingController(text: '$from'), toCtrl = TextEditingController(text: '$to');
    final muted = TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)));
    final cur = _chart;
    // 命盤庫裡已有的同盤型生辰：日期＋時辰 → 姓名
    final savedAt = <String, String>{
      for (final r in _sameTypeRecords(t))
        if (_recordChart(r) case final c?) '${c.birthY}-${c.birthM}-${c.birthD}-${c.hourZhiIndex}': recordLabel(r),
    };
    _sheet<void>((ctx, update) {
      void search() {
        final f = int.tryParse(fromCtrl.text.trim()), e = int.tryParse(toCtrl.text.trim());
        if (f == null || e == null || f < 1600 || e > 2600 || f > e) {
          _message('年份範圍需在 1600–2600 之間');
          return;
        }
        update(() {
          from = f;
          to = e;
          hits = findSameType(t, fromYear: from, toYear: to, school: _school);
        });
      }

      String savedMark(SearchHit h) {
        final n = savedAt['${h.y}-${h.m}-${h.d}-${h.hourZhi}'];
        return n == null ? '' : '　★ $n';
      }

      bool isCurrent(SearchHit h) =>
          cur != null && h.y == cur.birthY && h.m == cur.birthM && h.d == cur.birthD && h.hourZhi == cur.hourZhiIndex;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('找同盤型', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(t.label, style: const TextStyle(fontWeight: FontWeight.w600)),
        Text('同盤型：十四主星、六吉六煞、祿存天馬、生年四化、宮干與大限全同；只有三台、八座、恩光、天貴依生日可能不同。'
            '子時以 00:30 代表；閏月、換年與晚子時依目前門派設定。', style: muted),
        const SizedBox(height: 8),
        Row(children: [
          SizedBox(width: 80, child: TextField(key: const ValueKey('same-from'), controller: fromCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '起年', isDense: true))),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('–')),
          SizedBox(width: 80, child: TextField(key: const ValueKey('same-to'), controller: toCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '迄年', isDense: true))),
          const SizedBox(width: 10),
          FilledButton(key: const ValueKey('same-search'), onPressed: search, child: const Text('查詢')),
        ]),
        const SizedBox(height: 8),
        Text('$from–$to 年共 ${hits.length} 筆${hits.length >= 500 ? '（只列前 500 筆）' : ''}', key: const ValueKey('same-count'), style: muted),
        for (final h in hits)
          ListTile(
            key: ValueKey('same-${h.dateText}-${h.hourZhi}'),
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            title: Text('${h.dateText}　${h.hourText}${isCurrent(h) ? '　（目前的盤）' : ''}'
                '${savedMark(h)}'),
            subtitle: Text('農曆 ${zw.ganChars[(h.lunar.year - 4) % 10]}${zw.zhiChars[(h.lunar.year - 4) % 12]}年'
                '${h.lunar.isLeap ? '閏' : ''}${h.lunar.month}月${h.lunar.day}日'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.pop(ctx);
              _loadBirthHit(h, t.gender);
              _message('已載入 ${h.dateText} ${h.hourText}（同盤型）');
            },
          ),
      ]);
    });
  }

  // ---------------------------------------------------------- 共盤（命盤庫依盤型分組）
  /// 命盤紀錄的盤型與農曆日：依該筆自己的門派、出生地與雙胞胎排盤；時辰不詳不列入
  ({ChartType type, int day})? _recordTypeInfo(Map<String, dynamic> r) {
    if (r['hourUnknown'] == true) return null;
    final k = jsonEncode([r['date'], r['time'], r['gender'], r['place'], r['twinOrder'], r['school'], _school.toJson()]);
    if (_typeMemo.length > 4000) _typeMemo.clear();
    return _typeMemo.putIfAbsent(k, () {
      final c = _recordChart(r);
      return c == null ? null : (type: ChartType.of(c), day: c.lunar.day);
    });
  }

  ChartType? _recordType(Map<String, dynamic> r) => _recordTypeInfo(r)?.type;

  /// 命盤庫裡與 [t] 同盤型的紀錄
  List<Map<String, dynamic>> _sameTypeRecords(ChartType t) => [
        for (final r in _history)
          if (_recordType(r) == t) r
      ];

  /// 命盤庫裡與 [t] 同盤型的人數（不含目前這筆已存命例）
  int _sharedCount(ChartType t) {
    final self = _savedCurrent;
    return _sameTypeRecords(t)
        .where((r) => self == null || LibraryData.identity(r) != LibraryData.identity(self))
        .length;
  }

  /// 共盤名單：命盤庫裡與 [t] 同盤型的人，標出三台八座恩光天貴是否也相同
  void _openSharedType(ChartType t) {
    final muted = TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)));
    final cur = _chart;
    final curDay = cur != null && ChartType.of(cur) == t ? cur.lunar.day : null;
    final self = _savedCurrent;
    final members = _sameTypeRecords(t);
    _sheet<void>((ctx, update) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('命盤庫共盤', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(t.label, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text('命盤庫裡排出同一盤型的人，依各筆自己的門派與出生地排盤，時辰不詳的不列入。'
              '三台、八座、恩光、天貴依農曆生日安星，生日相差 12 天的倍數才落同宮。', style: muted),
          const SizedBox(height: 6),
          if (members.isEmpty)
            const Padding(
              key: ValueKey('shared-empty'),
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Text('命盤庫裡沒有同盤型的命盤。'),
            ),
          for (final r in members)
            Builder(builder: (_) {
              final id = LibraryData.identity(r);
              final day = _recordTypeInfo(r)?.day;
              final isSelf = self != null && LibraryData.identity(self) == id;
              final note = isSelf || curDay == null || day == null
                  ? ''
                  : sameDayStars(day, curDay)
                      ? '　三台八座恩光天貴也相同'
                      : '　三台八座恩光天貴不同';
              return ListTile(
                key: ValueKey('shared-$id'),
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text('${recordLabel(r)}${isSelf ? '（目前的命例）' : ''}'),
                subtitle: Text('${r['date']} ${r['time']} ${r['gender']}命'
                    '${day == null ? '' : '・農曆 $day 日'}$note'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(ctx);
                  _applyInput(r);
                  _message('已載入命盤：${recordLabel(r)}（共盤）');
                },
              );
            }),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            key: const ValueKey('shared-find-births'),
            icon: const Icon(Icons.manage_search, size: 18),
            onPressed: () {
              Navigator.pop(ctx);
              _openSameType(t);
            },
            label: const Text('找同盤型生辰（不限命盤庫）'),
          ),
        ]));
  }

  void _openBirthEditor() => _refresh(() {
        _formOpen = true;
        if (_wide) _showLeftPane = true;
      });

  /// 盤旁「命盤 ▾」按鈕
  Widget _chartMenuButton(Kb kb) => OutlinedButton.icon(
        key: const ValueKey('chart-menu-btn'),
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(0, 32),
        ),
        icon: const Icon(Icons.grid_view, size: 16),
        label: const Text('命盤 ▼', style: TextStyle(fontSize: 12.5)),
        onPressed: _chart == null ? null : () => _openChartMenu(kb),
      );

  void _openChartMenu(Kb kb) {
    final muted = TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)));
    _sheet<void>((ctx, setSheet) {
      void run(VoidCallback f) {
        Navigator.pop(ctx);
        f();
      }

      Widget head(String t) => Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 4),
            child: Text(t, style: muted),
          );
      Widget item(String key, IconData icon, String label, VoidCallback? onTap, {String? trailing}) => ListTile(
            key: ValueKey('cm-$key'),
            dense: true,
            visualDensity: VisualDensity.compact,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Icon(icon, size: 20),
            title: Text(label),
            trailing: trailing == null ? null : Text(trailing, style: muted),
            enabled: onTap != null,
            onTap: onTap == null ? null : () => run(onTap),
          );
      final saved = _savedCurrent;
      final patterns = _natalPatternCount;
      Widget jump(String label, int level) => Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: OutlinedButton(
                key: ValueKey('cm-jump-$level'),
                onPressed: () => run(() => _jumpToNow(level)),
                child: Text(label),
              ),
            ),
          );
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('命盤', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        head('盤式（中州天地人三盤立極）'),
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SegmentedButton<String>(
            key: const ValueKey('cm-chart-mode'),
            showSelectedIcon: false,
            segments: [
              for (final m in zw.School.chartModeOptions.keys)
                ButtonSegment(value: m, label: Text(m), tooltip: zw.School.chartModeOptions[m]),
            ],
            selected: {_school.chartMode},
            onSelectionChanged: (v) {
              _setChartMode(v.first);
              setSheet(() {});
            },
          ),
          FilterChip(
            key: const ValueKey('cm-twin'),
            label: const Text('雙胞胎次胎'),
            tooltip: '同性別雙胞胎的弟妹：以遷移宮立極（第 3 胎以上在生辰表單設定）',
            selected: _twinOrder == 2,
            onSelected: _twinOrder >= 3
                ? null
                : (v) {
                    _setTwin(v);
                    setSheet(() {});
                  },
          ),
        ]),
        const Divider(height: 20),
        item('share', Icons.photo_camera_outlined, '命盤截圖', _share),
        item('ai', Icons.content_copy, '複製命盤問 AI', _copyChartText),
        item('intro', Icons.menu_book_outlined, '紫微斗數－初識命盤', () => _openEncyclopedia()),
        item('projector', Icons.co_present_outlined, '投影上課模式', _startProjector, trailing: '全螢幕・自動遮生辰'),
        item('lesson', Icons.co_present, '講解步驟', _openLessonSheet,
            trailing: _savedCurrent == null ? '先儲存命盤' : '${_lessonSteps.length} 步'),
        item('reveal', Icons.slideshow_outlined, _reveal == null ? '逐步揭露盤面' : '結束逐步揭露', _reveal == null ? _startReveal : _endReveal,
            trailing: '宮名→主星→四化→輔煞→運限'),
        head('命例'),
        item('update', Icons.save_alt, saved == null ? '儲存這筆命例' : '更新這筆命例', _saveCurrentChart,
            trailing: saved == null ? null : recordLabel(saved)),
        item('saveas', Icons.note_add_outlined, '另存為新命例', _saveAsNewRecord),
        item('birth', Icons.event_outlined, '編輯生辰', _openBirthEditor),
        item('info', Icons.manage_accounts_outlined, '編輯命例資料', saved == null ? null : _editSavedRecordInfo,
            trailing: saved == null ? '尚未儲存' : null),
        item('patterns', Icons.auto_awesome_outlined, '本命格局', () => _openPatternOverview(kb),
            trailing: patterns == null ? null : '$patterns 格'),
        if (_chart != null)
          item('shared', Icons.people_outline, '命盤庫共盤', () => _openSharedType(ChartType.of(_chart!)),
              trailing: '${_sharedCount(ChartType.of(_chart!))} 人'),
        head('顯示'),
        SwitchListTile(
          key: const ValueKey('cm-privacy'),
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          secondary: const Icon(Icons.visibility_off_outlined, size: 20),
          title: const Text('匿名顯示'),
          subtitle: const Text('隱藏姓名與出生年月日，方便截圖分享'),
          value: _privacyMode,
          onChanged: (v) {
            _refresh(() => _privacyMode = v);
            setSheet(() {});
          },
        ),
        head('快速定位'),
        Row(children: [jump('今年', 0), jump('本月', 1), jump('今日', 2), jump('此時', 3)]),
      ]);
    });
  }
}
