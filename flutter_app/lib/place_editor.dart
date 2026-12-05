import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'device_services.dart';

int? parseUtcOffset(String text) {
  final s =
      text.trim().replaceFirst(RegExp(r'^(UTC|GMT)', caseSensitive: false), '');
  if (s.isEmpty) return null;
  final parts = s.split(':');
  double? hours;
  if (parts.length == 2) {
    final h = int.tryParse(parts[0]), m = int.tryParse(parts[1]);
    if (h == null || m == null || m < 0 || m > 59) {
      throw const FormatException('UTC 時差格式不正確');
    }
    hours = (h.abs() + m / 60) * (s.startsWith('-') ? -1 : 1);
  } else {
    hours = double.tryParse(s);
  }
  if (hours == null || !hours.isFinite || hours < -12 || hours > 14) {
    throw const FormatException('UTC 時差必須介於 -12 與 +14 小時');
  }
  return (hours * 60).round();
}

class PlaceEditor extends StatefulWidget {
  const PlaceEditor({super.key, this.initial = const {}});
  final Map<String, dynamic> initial;
  @override
  State<PlaceEditor> createState() => _PlaceEditorState();
}

class _PlaceEditorState extends State<PlaceEditor> {
  late final name =
      TextEditingController(text: widget.initial['name'] as String? ?? '');
  late final longitude =
      TextEditingController(text: '${widget.initial['longitude'] ?? ''}');
  late final zone =
      TextEditingController(text: widget.initial['zone'] as String? ?? '');
  late final offset = TextEditingController(
      text: widget.initial['offsetMinutes'] == null
          ? ''
          : '${(widget.initial['offsetMinutes'] as num) / 60}');
  String? error;
  @override
  void dispose() {
    for (final c in [name, longitude, zone, offset]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> chooseZone() async {
    try {
      final zones = await DeviceServices.timeZones();
      if (!mounted) return;
      final chosen = await showSearch<String?>(
          context: context, delegate: _ZoneSearch(zones));
      if (chosen != null) {
        zone.text = chosen;
        setState(() {});
      }
    } catch (_) {
      if (mounted) setState(() => error = '目前無法讀取時區清單，可填 IANA 名稱或 UTC 時差。');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
          title: const Text('自訂出生地'),
          content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                    controller: name,
                    decoration: const InputDecoration(labelText: '名稱')),
                TextField(
                    controller: longitude,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration:
                        const InputDecoration(labelText: '經度（東經正數、西經負數）')),
                TextField(
                    controller: zone,
                    decoration: const InputDecoration(
                        labelText: 'IANA 時區，例如 Asia/Taipei')),
                TextButton(onPressed: chooseZone, child: const Text('搜尋時區名稱')),
                TextField(
                    controller: offset,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration: const InputDecoration(
                        labelText: '手動 UTC 時差（小時，可留空）',
                        hintText: '例如 +08:00、-5、5.75')),
                const Text('留空時以所選時區計算出生當日的歷史時差與夏令時間；若手動填寫，請填出生當時實際使用的總時差。',
                    style: TextStyle(fontSize: 12)),
                if (error != null)
                  Text(error!, style: TextStyle(color: dk(Colors.red))),
              ]))),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消')),
            FilledButton(
                onPressed: () async {
                  try {
                    final lon = double.tryParse(longitude.text.trim()),
                        off = parseUtcOffset(offset.text);
                    if (name.text.trim().isEmpty ||
                        name.text.trim().length > 100 ||
                        lon == null ||
                        !lon.isFinite ||
                        lon < -180 ||
                        lon > 180) {
                      throw const FormatException('請填名稱與 -180 至 180 的經度');
                    }
                    if (off == null) {
                      final zones = await DeviceServices.timeZones();
                      if (!zones.contains(zone.text.trim())) {
                        throw const FormatException(
                            '請選擇有效的 IANA 時區，或改填手動 UTC 時差');
                      }
                    }
                    if (!context.mounted) return;
                    Navigator.pop(context, {
                      'id': widget.initial['id'] ??
                          'place-${DateTime.now().microsecondsSinceEpoch}',
                      'name': name.text.trim(),
                      'longitude': lon,
                      'zone': zone.text.trim(),
                      'offsetMinutes': off
                    });
                  } catch (e) {
                    if (mounted) setState(() => error = '$e');
                  }
                },
                child: const Text('儲存出生地'))
          ]);
}

class _ZoneSearch extends SearchDelegate<String?> {
  _ZoneSearch(this.zones);
  final List<String> zones;
  @override
  List<Widget> buildActions(BuildContext context) => [
        IconButton(
            tooltip: '清除',
            onPressed: () {
              query = '';
            },
            icon: const Icon(Icons.clear))
      ];
  @override
  Widget buildLeading(BuildContext context) => IconButton(
      tooltip: '返回',
      onPressed: () => close(context, null),
      icon: const Icon(Icons.arrow_back));
  Widget results(BuildContext context) {
    final found = zones
        .where((z) => z.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return ListView.builder(
        itemCount: found.length,
        itemBuilder: (_, i) => ListTile(
            title: Text(found[i]), onTap: () => close(context, found[i])));
  }

  @override
  Widget buildResults(BuildContext context) => results(context);
  @override
  Widget buildSuggestions(BuildContext context) => results(context);
}
