part of 'main.dart';

// 門派設定（自 main.dart 拆出；與 _ChartPageState 共用狀態）

extension _SettingsUi on _ChartPageState {
  // ------------------------------------------------------------ 自訂十干四化（門派 customSihua；同 PWA app.js customSihuaHtml）
  List<Widget> _customSihuaItems(void Function(zw.School) apply) {
    final custom = zw.parseCustomSihua(_school.customSihua);
    final muted = TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)));
    return [
      const SizedBox(height: 12),
      Row(children: [
        const Expanded(child: Text('自訂十干四化', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
        if (custom.isNotEmpty)
          TextButton(
            key: const ValueKey('custom-sihua-clear'),
            onPressed: () => apply(_school.copyWith(customSihua: '')),
            child: const Text('全部恢復'),
          ),
      ]),
      Text('依自己採用的派別逐干改祿權科忌；自訂的干優先於上面的庚戊壬癸選項，會影響生年、宮干、運限四化與飛星', style: muted),
      for (var g = 0; g < 10; g++)
        () {
          final q = zw.sihuaQuad(g, _school.geng, _school);
          final mine = custom.containsKey(g);
          return ListTile(
            key: ValueKey('custom-sihua-${zw.ganChars[g]}'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            leading: Text(zw.ganChars[g], style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            title: Text('${q[0]}祿、${q[1]}權、${q[2]}科、${q[3]}忌',
                style: TextStyle(fontSize: 13, fontWeight: mine ? FontWeight.w700 : null)),
            subtitle: mine ? Text('已自訂', style: muted) : null,
            trailing: const Icon(Icons.edit_outlined, size: 18),
            onTap: () => _editCustomSihua(g, apply),
          );
        }(),
    ];
  }

  /// 改一個天干的祿權科忌（四顆星不可重複）
  Future<void> _editCustomSihua(int gan, void Function(zw.School) apply) async {
    final current = [...zw.sihuaQuad(gan, _school.geng, _school)];
    final defaultQuad = zw.sihuaQuad(gan, _school.geng, _school.copyWith(customSihua: ''));
    final picked = await showDialog<List<String>?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          final dup = current.toSet().length != 4;
          return AlertDialog(
            title: Text('${zw.ganChars[gan]}干四化'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 4; i++)
                Row(children: [
                  SizedBox(width: 40, child: Text('化${'祿權科忌'[i]}', style: const TextStyle(fontWeight: FontWeight.w600))),
                  Expanded(
                    child: DropdownButton<String>(
                      key: ValueKey('custom-sihua-pick-$i'),
                      isExpanded: true,
                      value: current[i],
                      items: [for (final s in zw.sihuaStarChoices) DropdownMenuItem(value: s, child: Text(s))],
                      onChanged: (v) => update(() => current[i] = v!),
                    ),
                  ),
                ]),
              if (dup) const Text('四顆星不能重複', style: TextStyle(color: Colors.red, fontSize: 12)),
              Text('預設：${defaultQuad[0]}祿、${defaultQuad[1]}權、${defaultQuad[2]}科、${defaultQuad[3]}忌',
                  style: const TextStyle(fontSize: 11)),
            ]),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
              TextButton(
                key: const ValueKey('custom-sihua-reset'),
                onPressed: () => Navigator.pop(ctx, const <String>[]),
                child: const Text('恢復預設'),
              ),
              FilledButton(
                key: const ValueKey('custom-sihua-save'),
                onPressed: dup ? null : () => Navigator.pop(ctx, current),
                child: const Text('套用'),
              ),
            ],
          );
        },
      ),
    );
    if (picked == null) return;
    final map = {...zw.parseCustomSihua(_school.customSihua)};
    if (picked.isEmpty || picked.join(',') == defaultQuad.join(',')) {
      map.remove(gan);
    } else {
      map[gan] = picked;
    }
    final raw = [for (final e in map.entries) '${zw.ganChars[e.key]}:${e.value.join(',')}'].join(';');
    apply(_school.copyWith(customSihua: zw.normalizeCustomSihua(raw)));
  }

  // ------------------------------------------------------------ 門派設定
  void _openSettings() {
    Widget group(String title, String note, Map<String, String> options,
            String current, void Function(String) pick) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(height: 12),
          Text(title,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          if (note.isNotEmpty)
            Text(note,
                style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
          RadioGroup<String>(
            groupValue: current,
            onChanged: (v) => pick(v!),
            child: Column(children: [
              for (final e in options.entries)
                RadioListTile<String>(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: e.key,
                  title: Text(e.key),
                  subtitle: Text(e.value, style: const TextStyle(fontSize: 11)),
                ),
            ]),
          ),
        ]);
    Map<String, String> sihuaLabels(
        Map<String, List<String>> variants, String dflt) =>
        {
          for (final MapEntry(key: v, value: q) in variants.entries)
            v: '${q[0]}祿、${q[1]}權、${q[2]}科、${q[3]}忌${v == dflt ? '（預設）' : ''}'
        };
    final geng = sihuaLabels(zw.gengVariants, zw.defaultGeng);
    final wu = sihuaLabels(zw.wuVariants, zw.defaultWu);
    final ren = sihuaLabels(zw.renVariants, zw.defaultRen);
    final gui = sihuaLabels(zw.guiVariants, zw.defaultGui);
    _sheet<void>((context, setSheet) {
      void apply(zw.School s) {
        _setSchool(s);
        setSheet(() {});
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('門派設定',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        TextButton.icon(onPressed: () { Navigator.pop(context); _openSchoolCompare(); }, icon: const Icon(Icons.compare_arrows), label: const Text('先比較門派差異')),
        Text('預設值即大耕講義的算法。改了會立即重排，並記住設定。',
            style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
        group('庚干四化', '簡少年講義 ch7-8 列出兩種版本', geng, _school.geng,
            (v) => apply(_school.copyWith(geng: v))),
        group('戊干四化', '部分派別戊干化科用太陽替代右弼', wu, _school.wu,
            (v) => apply(_school.copyWith(wu: v))),
        group('壬干四化', '部分派別壬干化科用天府替代左輔', ren, _school.ren,
            (v) => apply(_school.copyWith(ren: v))),
        group('癸干四化', '部分派別癸干化科用太陽替代太陰', gui, _school.gui,
            (v) => apply(_school.copyWith(gui: v))),
        ..._customSihuaItems(apply),
        group(
            '換年分界（正月初一／立春）',
            '影響立春前後出生的年干支、五虎遁、五行局與生年四化',
            zw.School.yearSwitchOptions,
            _school.yearSwitch,
            (v) => apply(_school.copyWith(yearSwitch: v))),
        group(
            '晚子時（23:00–24:00 出生）',
            '大耕入門班 p013：晚子視為隔日',
            zw.School.lateZiOptions,
            _school.lateZi,
            (v) => apply(_school.copyWith(lateZi: v))),
        group('閏月出生', '影響命身宮、左輔右弼、天刑天姚與流月', zw.School.leapOptions, _school.leap,
            (v) => apply(_school.copyWith(leap: v))),
        group('火星／鈴星起法', '影響本命火星、鈴星落宮', zw.School.huoLingOptions,
            _school.huoLing, (v) => apply(_school.copyWith(huoLing: v))),
        group('天魁／天鉞起法', '影響辛年生年與流曜之天魁、天鉞落宮', zw.School.kuiyueOptions,
            _school.kuiyue, (v) => apply(_school.copyWith(kuiyue: v))),
        group('天馬起法', '年馬依生年支、月馬依排盤用生月支', zw.School.tianmaOptions,
            _school.tianma, (v) => apply(_school.copyWith(tianma: v))),
        group('起運前童限算法', '只影響起大限前；小限模式不另起大限四化', zw.School.childhoodOptions, _school.childhood, (v) => apply(_school.copyWith(childhood: v))),
        group('第三胎起立極宮位', '依自己採用的說法手動指定原盤宮位；非三師共同定法', zw.School.multipleBirthPalaceOptions, _school.multipleBirthPalace, (v) => apply(_school.copyWith(multipleBirthPalace: v))),
        group('小限順逆', '影響各歲小限宮位走向', zw.School.xiaoxianOptions,
            _school.xiaoxian, (v) => apply(_school.copyWith(xiaoxian: v))),
        group('雜曜安星（天才天壽／三台八座）', '影響神煞雜曜落宮', zw.School.shenshaRuleOptions,
            _school.shenshaRule, (v) => apply(_school.copyWith(shenshaRule: v))),
        group('流月／流日／流時流曜', '精簡祿羊陀或排齊十流曜（含魁鉞昌曲馬鸞喜）',
            zw.School.flowStarLevelOptions, _school.flowStarLevel,
            (v) => apply(_school.copyWith(flowStarLevel: v))),
        group('星曜亮度流派', '影響各宮主星廟旺利陷標示與強弱權重',
            zw.School.brightnessSchoolOptions, _school.brightnessSchool,
            (v) => apply(_school.copyWith(brightnessSchool: v))),
        group('中州天地人三盤立極', '切換天盤（命宮）／地盤（身宮）／人盤（福德宮）重排十二宮職稱',
            zw.School.chartModeOptions, _school.chartMode,
            (v) => apply(_school.copyWith(chartMode: v))),
        const SizedBox(height: 12),
        ..._boardDisplayItems(setSheet),
        Row(children: [
          const Text('朗讀語速', style: TextStyle(fontSize: 13)),
          const SizedBox(width: 12),
          SegmentedButton<double>(
            segments: [
              for (final (v, t) in TtsService.rateOptions)
                ButtonSegment(value: v, label: Text(t)),
            ],
            selected: {TtsService.instance.rate},
            onSelectionChanged: (v) {
              TtsService.instance.rate = v.first;
              _library.settings = {..._library.settings, 'ttsRate': v.first};
              _persistLibrary().catchError((_) => false);
              setSheet(() {});
            },
          ),
        ]),
        TextButton.icon(
            onPressed: _chart == null
                ? null
                : () {
                    Navigator.pop(context);
                    _openShenshaTable();
                  },
            icon: const Icon(Icons.table_rows_outlined, size: 18),
            label: const Text('神煞雜曜與十二神一覽')),
        const SizedBox(height: 8),
        Text('斗君：講義法（本命寅宮宮名找流年同名宮）與古法（流年命宮逆數生月、順數生時）結果必定相同，不需設定。',
            style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
        if (!_school.isDefault)
          TextButton(
              onPressed: () => apply(const zw.School()),
              child: const Text('恢復大耕預設')),
      ]);
    });
  }
  /// 盤面顯示項目（門派設定與顯示設定「顯示項目」分頁共用）
  List<Widget> _boardDisplayItems(StateSetter setSheet) => [
        const Text('盤面顯示',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            const Expanded(child: Text('盤面版型', style: TextStyle(fontSize: 13))),
            SegmentedButton<String>(
              key: const ValueKey('board-layout'),
              segments: [
                for (final e in boardLayouts.entries) ButtonSegment(value: e.key, label: Text(e.value)),
              ],
              selected: {_boardLayout},
              onSelectionChanged: (v) async {
                await _setBoardLayout(v.first);
                setSheet(() {});
              },
            ),
          ]),
        ),
        Text(boardLayoutDesc[_boardLayout]!, style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            const Expanded(child: Text('盤面精簡度', style: TextStyle(fontSize: 13))),
            SegmentedButton<String>(
              key: const ValueKey('board-density'),
              segments: [
                for (final e in boardDensities.entries) ButtonSegment(value: e.key, label: Text(e.value)),
              ],
              selected: {_density},
              onSelectionChanged: (v) async {
                _library.settings = {..._library.settings, ...densityPreset(v.first)};
                await _persistLibrary();
                setSheet(() {});
              },
            ),
          ]),
        ),
        Text(boardDensityDesc[_density]!, style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('盤面配色', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final e in boardThemes.entries)
                  ChoiceChip(
                    key: ValueKey('board-theme-${e.key}'),
                    label: Text(e.value, style: const TextStyle(fontSize: 12)),
                    selected: themeOf(_library.settings) == e.key,
                    onSelected: (selected) async {
                      if (!selected) return;
                      _library.settings = {..._library.settings, 'boardTheme': e.key};
                      applyAppearance(_library.settings);
                      await _persistLibrary();
                      setSheet(() {});
                    },
                  ),
              ],
            ),
          ]),
        ),
        Text('每個配色都有淺色、深色兩套；分享圖跟著盤面配色。四化顏色、星曜顏色與預覽在選單「配色與深淺色」。',
            style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
        SwitchListTile(
          key: const ValueKey('quick-bar-switch'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _showQuickBar,
          onChanged: (v) async {
            await _setQuickBar(v);
            setSheet(() {});
          },
          title: const Text('首頁四個問題'),
          subtitle: const Text('盤面上方的四個大按鈕（預設今年感情、今年財運、適合什麼工作、今天宜忌）',
              style: TextStyle(fontSize: 11)),
        ),
        SwitchListTile(
          key: const ValueKey('calendar-banner-switch'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _showCalendarBanner,
          onChanged: (v) async {
            await _setCalendarBanner(v);
            setSheet(() {});
          },
          title: const Text('首頁今日曆訊列'),
          subtitle: const Text('顯示今日國農曆、干支與二十四節氣，點一下開萬年曆',
              style: TextStyle(fontSize: 11)),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('quick-pick'),
            icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
            label: const Text('自選四個按鈕（也可長按首頁按鈕）'),
            onPressed: _pickQuickButtons,
          ),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _showShensha,
          onChanged: (v) {
            _setShowShensha(v);
            setSheet(() {});
          },
          title: const Text('顯示神煞雜曜'),
          subtitle: const Text('孤辰、寡宿、華蓋、旬空、截空等 33 顆，以小字列在宮格；點宮位看意涵',
              style: TextStyle(fontSize: 11)),
        ),
        SwitchListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _showTwelveGods,
          onChanged: (v) {
            _setShowTwelveGods(v);
            setSheet(() {});
          },
          title: const Text('顯示十二神'),
          subtitle: const Text('長生、博士、歲前、將前四組，以小字列在宮格底部；點宮位看意涵',
              style: TextStyle(fontSize: 11)),
        ),
        SwitchListTile(
          key: const ValueKey('extended-stars-switch'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _showExtendedStars,
          onChanged: (v) {
            _setShowExtendedStars(v);
            setSheet(() {});
          },
          title: const Text('顯示延伸古法小星'),
          subtitle: const Text('月馬（生月天馬）、副截空、副旬空、月破、天赦、年支劫煞等 6 顆古法小星',
              style: TextStyle(fontSize: 11)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _showXiaoxian,
          onChanged: (v) {
            _setShowXiaoxian(v);
            setSheet(() {});
          },
          title: const Text('顯示小限宮名標籤'),
          subtitle: const Text('標示虛歲小限宮位（男順女逆），觀察個人主觀心態與私密狀態',
              style: TextStyle(fontSize: 11)),
        ),
        SwitchListTile(
          key: const ValueKey('palace-ages-switch'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _showPalaceAges,
          onChanged: (v) async {
            await _setBoardFlag('showPalaceAges', v);
            setSheet(() {});
          },
          title: const Text('每宮列出流年、小限歲數'),
          subtitle: const Text('宮格下方列出走到這宮的虛歲（1–72 歲），不用切換運限就知道哪幾歲在這宮；完整盤預設開啟',
              style: TextStyle(fontSize: 11)),
        ),
        SwitchListTile(
          key: const ValueKey('directions-switch'),
          dense: true,
          contentPadding: EdgeInsets.zero,
          value: _showDirections,
          onChanged: (v) async {
            await _setBoardFlag('showDirections', v);
            setSheet(() {});
          },
          title: const Text('盤外圍標示方位'),
          subtitle: const Text('依地支標正南方、南偏東等八方位（上南下北、左東右西），可對照陽宅方位；完整盤預設開啟',
              style: TextStyle(fontSize: 11)),
        ),
        const SizedBox(height: 8),
        const Text('雜曜分組', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        for (final e in starGroupLabels.entries)
          SwitchListTile(
            key: ValueKey('star-group-${e.key}'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: !_hiddenStars.contains(e.key),
            onChanged: (v) async {
              final next = {..._hiddenStars};
              v ? next.remove(e.key) : next.add(e.key);
              await _applyBoardSettings({'hiddenStarGroups': next.toList()..sort()});
              setSheet(() {});
            },
            title: Text('顯示${e.value}'),
            subtitle: Text(starGroupNotes[e.key]!, style: const TextStyle(fontSize: 11)),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            const Expanded(
                child: Text('疊盤顯示模式', style: TextStyle(fontSize: 13))),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('三層滑動（標準）')),
                ButtonSegment(value: true, label: Text('全層展開')),
              ],
              selected: {_fullLayers},
              onSelectionChanged: (v) {
                _setFullLayers(v.first);
                setSheet(() {});
              },
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            const Expanded(
                child: Text('宮格下方的運限宮名', style: TextStyle(fontSize: 13))),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 3, label: Text('三層')),
                ButtonSegment(value: 2, label: Text('兩層')),
                ButtonSegment(value: 1, label: Text('一層')),
                ButtonSegment(value: 0, label: Text('不顯示')),
              ],
              selected: {_palaceLabelCount},
              onSelectionChanged: (v) {
                _setPalaceLabelCount(v.first);
                setSheet(() {});
              },
            ),
          ]),
        ),
        for (final (key, label, options) in [
          ('palaceFriend', '交友宮名稱', zw.PalaceNaming.friendOptions),
          ('palaceCareer', '官祿宮名稱', zw.PalaceNaming.careerOptions),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
              SegmentedButton<String>(
                segments: [for (final o in options) ButtonSegment(value: o, label: Text(o))],
                selected: {key == 'palaceFriend' ? zw.PalaceNaming.friend : zw.PalaceNaming.career},
                onSelectionChanged: (v) {
                  _setPalaceNaming(key, v.first);
                  setSheet(() {});
                },
              ),
            ]),
          ),
      ];

  /// 自化顯示方式與徽章符號（顯示設定「自化與箭頭」分頁）
  List<Widget> _selfHuaDisplayItems(StateSetter setSheet) {
    final display = selfHuaDisplayOf(_library.settings);
    final style = _library.settings['selfHuaBadgeStyle'] as String? ?? 'classic';
    return [
      const Text('自化顯示', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      Text('徽章：宮名旁標「自化忌」等，點宮位後在星曜旁標向心／離心；'
          '箭頭：宮格邊緣常駐彩色小箭頭，往外為離心（本宮干化本宮星）、往內為向心（對宮干化入）。',
          style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
      const SizedBox(height: 6),
      SegmentedButton<String>(
        key: const ValueKey('self-hua-display'),
        segments: [
          for (final e in selfHuaDisplays.entries) ButtonSegment(value: e.key, label: Text(e.value)),
        ],
        selected: {display},
        onSelectionChanged: (v) async {
          await _applyBoardSettings({'selfHuaDisplay': v.first});
          setSheet(() {});
        },
      ),
      const SizedBox(height: 10),
      const Text('自化徽章符號', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in selfHuaBadgeStyles.entries)
          ChoiceChip(
            key: ValueKey('self-hua-style-${e.key}'),
            label: Text(e.value, style: const TextStyle(fontSize: 12)),
            selected: style == e.key,
            onSelected: (_) async {
              await _applyBoardSettings({'selfHuaBadgeStyle': e.key});
              setSheet(() {});
            },
          ),
      ]),
      const Divider(height: 24),
    ];
  }

  /// 盤面字級分項（顯示設定「盤面字級」分頁）
  List<Widget> _boardFontItems(StateSetter setSheet) {
    final cur = _boardFont;
    return [
      const Text('盤面字級', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      Text('命盤各部分分開調整大小，會再乘上全 App 字級；宮格放不下時自動縮小。',
          style: TextStyle(fontSize: 11, color: dk(const Color(0xFF8A8378)))),
      for (final e in boardFontParts.entries)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Expanded(child: Text(e.value, style: const TextStyle(fontSize: 13))),
            SegmentedButton<double>(
              key: ValueKey('board-font-${e.key}'),
              showSelectedIcon: false,
              segments: [
                for (final (label, v) in boardFontSteps) ButtonSegment(value: v, label: Text(label)),
              ],
              selected: {cur[e.key]!},
              onSelectionChanged: (v) async {
                await _applyBoardSettings({
                  'boardFont': {...cur, e.key: v.first}
                });
                setSheet(() {});
              },
            ),
          ]),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () async {
            await _applyBoardSettings({'boardFont': <String, double>{}});
            setSheet(() {});
          },
          child: const Text('全部恢復標準'),
        ),
      ),
    ];
  }
}
