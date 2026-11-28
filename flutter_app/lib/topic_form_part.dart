part of 'main.dart';

// 主題報告按鈕列與生辰輸入表單（自 main.dart 拆出；與 _ChartPageState 共用狀態）

extension _TopicFormUi on _ChartPageState {
  /// 主題報告按鈕列：要有流年才能做三代判斷
  Widget _buildTopicBar(Kb kb, {bool safeBottom = true}) {
    if (_overlay == null || _topics == null || _patterns == null) {
      return const SizedBox.shrink();
    }
    // 單列、可左右滑，固定在底部只佔一列高度
    return SafeArea(
      top: false,
      bottom: safeBottom,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
        child: Row(
          children: [
            Text('${_overlay!.year} 主題',
                style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
            // 14 個主題分「生活」「關係」兩組，同一列左右滑
            for (final (group, topics) in tp.topicGroupsOf(
                (_topics!['topics'] as List).cast<Map<String, dynamic>>())) ...[
              Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Text(group,
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: dk(const Color(0xFF8A6D3B)))),
              ),
              for (final t in topics)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ActionChip(
                    key: ValueKey('topic-${t['id']}'),
                    label: Text(t['title'] as String),
                    onPressed: () => _openTopic(kb, t['id'] as String),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Map<String, dynamic>? get _effectivePatterns => _patterns == null
      ? null
      : pt.mergePatternsData(
          _patterns!,
          pt.customPatternsFromSettings(_library.settings),
          disabled: pt.disabledPatternIds(_library.settings),
        );

  void _openTopic(Kb kb, String id) {
    TopicDiagnosticSheet.show(
      context,
      chart: _chart!,
      overlayYear: _overlay!.year,
      initialTopicId: id,
      topicsData: _topics!,
      patternsData: _effectivePatterns ?? _patterns!,
      kb: kb,
      onExportText: (r) => _exportTopic(r, kb, 'text'),
      onSavePdf: (r) => _exportTopic(r, kb, 'pdf'),
      onSharePdf: (r) => _exportTopic(r, kb, 'share'),
      lectureTiles: _lectureTiles,
      practice: [for (final e in _teachAll) if (e['type'] == 'practice') e],
      palaceExtras: (r, month) => _topicPalaceExtras(kb, r, month),
    );
  }

  /// 生辰輸入（手機版點摘要列「修改」展開；寬螢幕常駐左欄）
  Widget _buildForm(Kb kb) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ActionChip(
            avatar: const Icon(Icons.calendar_today, size: 16),
            label: Text('${_birthDate.year}-'
                '${_birthDate.month.toString().padLeft(2, '0')}-'
                '${_birthDate.day.toString().padLeft(2, '0')}'),
            onPressed: _pickDate,
          ),
          ActionChip(
            avatar: const Icon(Icons.schedule, size: 16),
            label: Text('${_birthTime.hour.toString().padLeft(2, '0')}:'
                '${_birthTime.minute.toString().padLeft(2, '0')}'),
            onPressed: _pickTime,
          ),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: '男', label: Text('男')),
              ButtonSegment(value: '女', label: Text('女')),
            ],
            selected: {_gender},
            onSelectionChanged: (s) {
              _gender = s.first;
              _rebuild();
            },
          ),
          ActionChip(
              label: const Text('農曆輸入'),
              onPressed: () async {
                final d = await showDialog<DateTime>(
                    context: context,
                    builder: (_) => LunarBirthdayDialog(initial: _birthDate));
                if (d != null && mounted) {
                  _birthDate = d;
                  _rebuild();
                }
              }),
          ActionChip(
            avatar: const Icon(Icons.mic, size: 16),
            label: const Text('語音生辰'),
            tooltip: '語音輸入生辰（支援國語、台語、英文）',
            onPressed: _openVoiceBirth,
          ),
          ActionChip(
            avatar: const Icon(Icons.document_scanner_outlined, size: 16),
            label: const Text('他家命盤'),
            tooltip: '貼上其他排盤軟體的生辰文字，核對後帶入',
            onPressed: _openChartOcrImport,
          ),
          DropdownButton<int>(
            key: const ValueKey('birth-order'),
            value: _twinOrder,
            items: [for (var n = 1; n <= 12; n++) DropdownMenuItem(value: n, child: Text(n == 1 ? '長胎／單生' : n == 2 ? '次胎（遷移立極）' : '第 $n 胎（手動立極）'))],
            onChanged: (v) { if (v != null) { _twinOrder = v; _rebuild(); } },
          ),
          if (_twinOrder >= 3)
            DropdownButton<String>(
              key: const ValueKey('multiple-birth-palace'),
              value: _school.multipleBirthPalace,
              items: [for (final n in zw.palaceNames) DropdownMenuItem(value: n, child: Text('原盤$n立命'))],
              onChanged: (v) { if (v != null) { _school = _school.copyWith(multipleBirthPalace: v); _rebuild(); } },
            ),
          if (_birthDate.year < 1900 || _birthDate.year > 2100)
            const Text('1600–2600：前推格里曆、UTC+8 現代農曆回推，可能與歷代官曆不同；遠期近午夜可能差一天。', style: TextStyle(fontSize: 12)),
          DropdownButton<String>(
            value: _place,
            items: [
              const DropdownMenuItem(value: '', child: Text('出生地：不校正')),
              for (final k in ex.places.keys)
                DropdownMenuItem(value: k, child: Text(k)),
              for (final p in _library.places)
                DropdownMenuItem<String>(
                    value: p['id'] as String,
                    child: Text((p['name'] as String).length > 20
                        ? '${(p['name'] as String).substring(0, 20)}…'
                        : p['name'] as String)),
              // 離線城市表選的城市（city:… 鍵）
              if (_place.startsWith('city:') && _customPlace(_place) != null)
                DropdownMenuItem<String>(
                    value: _place, child: Text(_customPlace(_place)!['name'] as String)),
            ],
            onChanged: (v) {
              _place = v ?? '';
              _rebuild();
            },
          ),
          ActionChip(label: const Text('搜尋／自訂出生地'), onPressed: _openPlaces),
        ],
      ),
    );
  }
}
