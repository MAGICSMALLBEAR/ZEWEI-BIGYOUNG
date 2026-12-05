part of 'main.dart';

/// 命盤連結與 QR code：分享目前這張盤、從連結（ziwei://、PWA 網址、貼上的代碼）開盤。
extension _LinkUi on _ChartPageState {
  /// 整張盤（含目前疊上的運限）轉成結構化文字，複製後貼到外部 AI
  String _currentChartText({bool footer = true}) {
    final ov = _overlay;
    return ctext.chartText(_chart!,
        periods: [
          if (ov != null) ...[ov.decade, ov.annual, ov.small],
          if (_monthP != null) _monthP!,
          if (_dayP != null) _dayP!,
          if (_hourP != null) _hourP!,
        ],
        year: ov?.year,
        age: ov?.age,
        footer: footer);
  }

  Future<void> _copyChartText() async {
    if (_chart == null) return;
    await Clipboard.setData(ClipboardData(text: _currentChartText()));
    _message(_overlay == null
        ? '已複製命盤文字，可貼到 ChatGPT、Claude 等 AI'
        : '已複製命盤文字（含${_overlay!.year}年運限），可貼到 ChatGPT、Claude 等 AI');
  }

  /// 目前這張盤的連結內容
  ChartLink _currentLink({bool withName = false}) {
    final custom = _customPlace(_place);
    final name = (_activeRecord['name'] as String? ?? '').trim();
    return ChartLink(
      date: '${_birthDate.year}-${_ChartPageState._two(_birthDate.month)}-${_ChartPageState._two(_birthDate.day)}',
      time: '${_ChartPageState._two(_birthTime.hour)}:${_ChartPageState._two(_birthTime.minute)}',
      gender: _gender,
      place: custom == null ? _place : '',
      customPlace: custom == null
          ? null
          : LinkPlace(custom['name'] as String, (custom['longitude'] as num).toDouble(),
              zone: (custom['zone'] as String?)?.isNotEmpty == true ? custom['zone'] as String : null,
              offsetMinutes: (custom['offsetMinutes'] as num?)?.toInt()),
      dstOverride: _place.isEmpty ? null : _dstOverride,
      twinOrder: _twinOrder,
      school: ChartLink.schoolDiff(_school.toJson()),
      name: withName ? name : '',
      year: _year,
    );
  }

  String get _pwaUrl => (_library.settings['pwaUrl'] as String? ?? '').trim();

  void _openShareLink() {
    if (_chart == null) return;
    var withName = false;
    var usePwa = _pwaUrl.isNotEmpty;
    final urlCtrl = TextEditingController(text: _pwaUrl);
    final pasteCtrl = TextEditingController();
    final hasName = (_activeRecord['name'] as String? ?? '').trim().isNotEmpty;
    _sheet<void>((ctx, update) {
      final link = _currentLink(withName: withName);
      final base = usePwa && urlCtrl.text.trim().isNotEmpty
          ? urlCtrl.text.trim().split('#').first
          : appLinkBase;
      final url = link.link(base);
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('命盤連結／QR code', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('連結裡有出生年月日時、性別、出生地與門派設定；對方用 App 或網頁版打開就會排出同一張盤。',
            style: TextStyle(fontSize: 12, color: dk(const Color(0xFF8A8378)))),
        const SizedBox(height: 10),
        Center(
          child: Container(
            color: dk(Colors.white),
            padding: const EdgeInsets.all(8),
            child: QrImageView(
              key: const ValueKey('chart-qr'),
              data: url,
              size: 220,
              backgroundColor: dk(Colors.white),
              errorCorrectionLevel: QrErrorCorrectLevel.M,
            ),
          ),
        ),
        const SizedBox(height: 6),
        SelectableText(url, style: const TextStyle(fontSize: 11)),
        if (hasName)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('附上姓名'),
            subtitle: const Text('預設不附，避免連結外流時看得出是誰'),
            value: withName,
            onChanged: (v) => update(() => withName = v),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('用網頁版網址'),
          subtitle: Text(usePwa
              ? '對方用瀏覽器就能開（需填網頁版網址）'
              : '用 ziwei:// 連結，對方手機要裝這個 App；掃描後直接開 App'),
          value: usePwa,
          onChanged: (v) => update(() => usePwa = v),
        ),
        if (usePwa)
          TextField(
            key: const ValueKey('pwa-url'),
            controller: urlCtrl,
            decoration: const InputDecoration(
                isDense: true,
                border: OutlineInputBorder(),
                labelText: '網頁版網址',
                hintText: 'https://…/index.html'),
            onChanged: (_) => update(() {}),
            onSubmitted: (v) async {
              _library.settings = {..._library.settings, 'pwaUrl': v.trim()};
              await _persistLibrary();
            },
          ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, children: [
          FilledButton.icon(
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('複製連結'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (usePwa && urlCtrl.text.trim() != _pwaUrl) {
                _library.settings = {..._library.settings, 'pwaUrl': urlCtrl.text.trim()};
                await _persistLibrary();
              }
              _message('已複製命盤連結');
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.share, size: 18),
            label: const Text('分享'),
            onPressed: () => SharePlus.instance.share(ShareParams(text: '紫微命盤${withName && hasName ? '：${_activeRecord['name']}' : ''}\n$url')),
          ),
        ]),
        const Divider(height: 28),
        const Text('打開別人給的命盤連結', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey('paste-link'),
          controller: pasteCtrl,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
              isDense: true, border: OutlineInputBorder(), hintText: '貼上連結或命盤代碼'),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _openChartLink(pasteCtrl.text);
            },
            child: const Text('開啟'),
          ),
        ),
      ]);
    });
  }

  /// 收到命盤連結：先顯示內容讓使用者確認，再排盤（可順便存入命盤庫）
  Future<void> _openChartLink(String text) async {
    final ChartLink link;
    try {
      link = parseChartLink(text);
    } on FormatException catch (e) {
      _message(e.message);
      return;
    }
    final placeText = link.customPlace?.name ??
        (link.place.isEmpty ? '不校正' : (ex.places.containsKey(link.place) ? link.place : '${link.place}（此版本沒有這個地點，改為不校正）'));
    final schoolText = link.school.isEmpty
        ? '預設'
        : [for (final e in link.school.entries) e.value].join('、');
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('收到命盤連結'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (link.name.isNotEmpty) Text('姓名：${link.name}'),
          Text('生日：${link.date} ${link.time} ${link.gender}${link.twinOrder == 2 ? '（次胎）' : link.twinOrder >= 3 ? '（第 ${link.twinOrder} 胎・原盤${link.fullSchool.multipleBirthPalace}立極）' : ''}'),
          Text('出生地：$placeText'),
          Text('門派：$schoolText'),
          if (link.year != null) Text('流年：${link.year}'),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(ctx, 'save'), child: const Text('排盤並存入命盤庫')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'open'), child: const Text('排盤')),
        ],
      ),
    );
    if (action == null || !mounted) return;
    var placeId = ex.places.containsKey(link.place) ? link.place : '';
    final cp = link.customPlace;
    final city = cp == null ? null : CityTable.instance?.match(cp.name, cp.longitude);
    if (city != null) {
      placeId = city.key;
    } else if (cp != null) {
      final same = _library.places
          .where((p) =>
              p['name'] == cp.name &&
              ((p['longitude'] as num).toDouble() - cp.longitude).abs() < 0.0001)
          .firstOrNull;
      if (same != null) {
        placeId = same['id'] as String;
      } else {
        placeId = 'place-${DateTime.now().microsecondsSinceEpoch}';
        _library.places = [
          {
            'id': placeId,
            'name': cp.name,
            'longitude': cp.longitude,
            'zone': cp.zone ?? '',
            'offsetMinutes': cp.offsetMinutes,
          },
          ..._library.places,
        ];
        _offsetCache.clear();
        await _persistLibrary();
      }
    }
    final input = <String, dynamic>{
      'date': link.date,
      'time': link.time,
      'gender': link.gender,
      'twinOrder': link.twinOrder,
      'year': link.year ?? _year,
      'place': placeId,
      if (link.dstOverride != null && placeId.isNotEmpty) 'dstOverride': link.dstOverride,
      'school': link.fullSchool.toJson(),
      if (link.name.isNotEmpty) 'name': link.name,
    };
    final existing = _history
        .where((r) =>
            r['date'] == input['date'] &&
            r['time'] == input['time'] &&
            r['gender'] == input['gender'] &&
            (r['place'] ?? '') == placeId &&
            (r['twinOrder'] ?? 1) == link.twinOrder)
        .firstOrNull;
    _applyInput(existing ?? input);
    if (action == 'save' && existing == null) {
      unawaited(_saveCurrentChart());
    } else if (existing != null) {
      _message('命盤庫已有這張盤，已直接開啟');
    }
  }
}
