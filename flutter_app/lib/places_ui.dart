part of 'main.dart';

extension _PlaceFeatures on _ChartPageState {
  /// 自訂出生地或離線城市（city:… 鍵）
  Map<String, dynamic>? _customPlace(String id) =>
      _library.places.where((p) => p['id'] == id).firstOrNull ??
      (id.startsWith('city:') ? CityTable.instance?.byKey[id]?.place : null);

  /// 線上搜尋結果沒有時區時，用離線城市表裡同國、經度最近的城市補上
  String _guessZone(String country, double longitude) {
    final t = CityTable.instance;
    if (t == null || country.isEmpty) return '';
    City? best;
    for (final c in t.cities) {
      if (c.cc != country) continue;
      if (best == null || (c.longitude - longitude).abs() < (best.longitude - longitude).abs()) best = c;
    }
    return best?.zone ?? '';
  }
  String _offsetKey(DateTime clock, String place) =>
      '$place|${clock.toIso8601String()}';
  Future<void> _preparePlace(DateTime clock, String place) async {
    final p = _customPlace(place);
    if (p == null || p['offsetMinutes'] != null) return;
    final key = _offsetKey(clock, place);
    if (_offsetCache.containsKey(key)) return;
    _offsetCache[key] =
        await DeviceServices.timeZoneOffset(p['zone'] as String, clock);
  }

  Future<void> _resolveBirthPlace(DateTime clock) async {
    final key = _offsetKey(clock, _place);
    if (_resolvingOffsetKey == key) return;
    _resolvingOffsetKey = key;
    _refresh(() {
      _chart = null;
      _overlay = null;
      _error = null;
      _hint = '正在取得出生當日的時區資料…';
    });
    try {
      await _preparePlace(clock, _place);
      if (mounted && _resolvingOffsetKey == key) {
        _resolvingOffsetKey = null;
        _rebuild();
      }
    } catch (e) {
      if (mounted && _resolvingOffsetKey == key) {
        _resolvingOffsetKey = null;
        _refresh(() => _error = '時區無法計算：$e。可編輯出生地改用手動 UTC 時差。');
      }
    }
  }

  Future<void> _editPlace([Map<String, dynamic>? initial]) async {
    final place = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => PlaceEditor(initial: initial ?? {}));
    if (place == null) return;
    _library.places = [
      place,
      ..._library.places.where((p) => p['id'] != place['id'])
    ];
    _offsetCache.clear();
    if (await _persistLibrary()) {
      _place = place['id'] as String;
      _rebuild();
    }
  }

  void _openPlaces() {
    var query = '', busy = false;
    var results = <Map<String, dynamic>>[];
    const zones = {
      'TW': 'Asia/Taipei',
      'JP': 'Asia/Tokyo',
      'KR': 'Asia/Seoul',
      'GB': 'Europe/London',
      'FR': 'Europe/Paris',
      'DE': 'Europe/Berlin',
      'IN': 'Asia/Kolkata',
      'SG': 'Asia/Singapore',
      'HK': 'Asia/Hong_Kong',
      'MY': 'Asia/Kuala_Lumpur',
      'TH': 'Asia/Bangkok',
      'CN': 'Asia/Shanghai'
    };
    _sheet<void>((ctx, update) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('出生地搜尋與自訂',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          TextField(
              decoration: const InputDecoration(
                  labelText: '城市名稱（中文或英文，可加國家）',
                  hintText: '例如 台北、Taipei、Los Angeles',
                  prefixIcon: Icon(Icons.search)),
              onChanged: (v) => update(() => query = v)),
          Wrap(spacing: 8, children: [
            FilledButton(
                onPressed: busy || query.trim().isEmpty
                    ? null
                    : () async {
                        update(() => busy = true);
                        try {
                          final found =
                              await DeviceServices.searchCities(query.trim());
                          if (ctx.mounted) update(() => results = found);
                        } catch (e) {
                          _message('城市搜尋暫不可用：$e。仍可選離線清單或手動新增。');
                        } finally {
                          if (ctx.mounted) update(() => busy = false);
                        }
                      },
                child: Text(busy ? '搜尋中…' : '線上城市搜尋')),
            OutlinedButton(
                onPressed: () async {
                  await _editPlace();
                  if (ctx.mounted) update(() {});
                },
                child: const Text('手動新增出生地')),
          ]),
          const Text('下方離線清單可用中文或英文（含 Kaohsiung、Hsinchu 等舊式拼法）篩選，另有全球約 2,000 個城市（附時區）可離線搜尋；'
              '清單沒有的城市按「線上城市搜尋」，中英文都能查，時區請在儲存前核對。',
              style: TextStyle(fontSize: 12)),
          for (final p in results)
            ListTile(
                title: Text(p['name'] as String),
                subtitle: Text('經度 ${p['longitude']}'),
                onTap: () async {
                  await _editPlace({
                    ...p,
                    'zone': zones[p['country']] ??
                        _guessZone('${p['country']}', (p['longitude'] as num).toDouble())
                  });
                  if (ctx.mounted) update(() {});
                }),
          const Divider(),
          for (final p in _library.places.where((p) => ex.placeMatches(
              '${p['name']}', query,
              extra: ['${p['zone'] ?? ''}'.split('/').last.replaceAll('_', ' ')])))
            ListTile(
                title: Text(p['name']),
                subtitle: Text('${p['longitude']}° · ${p['zone']}'),
                onTap: () {
                  _place = p['id'];
                  Navigator.pop(ctx);
                  _rebuild();
                },
                trailing: IconButton(
                    tooltip: '編輯出生地',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () async {
                      await _editPlace(p);
                      if (ctx.mounted) update(() {});
                    })),
          for (final p in ex.places.entries
              .where((p) => ex.placeMatches(p.key, query)))
            ListTile(
                title: Text(p.key),
                subtitle: Text('經度 ${p.value.$1}°'),
                onTap: () {
                  _place = p.key;
                  Navigator.pop(ctx);
                  _rebuild();
                }),
          if (query.trim().isNotEmpty && CityTable.instance != null) ...[
            const Divider(),
            const Text('全球城市（離線）', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            for (final c in CityTable.instance!.search(query, exclude: ex.places.keys.toSet()))
              ListTile(
                  key: ValueKey(c.key),
                  dense: true,
                  title: Text(c.label),
                  subtitle: Text('${c.en} · 經度 ${c.longitude}° · ${c.zone}'),
                  onTap: () {
                    _place = c.key;
                    _offsetCache.removeWhere((k, _) => k.startsWith('${c.key}|'));
                    Navigator.pop(ctx);
                    _rebuild();
                  }),
          ],
        ]));
  }
}
