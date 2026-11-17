import 'package:material_ui/material_ui.dart';
import 'display_names.dart';

class DisplayNamesSection extends StatefulWidget {
  const DisplayNamesSection(
      {super.key, required this.settings, required this.onSave});
  final Map<String, dynamic> Function() settings;
  final Future<void> Function(Map<String, dynamic>) onSave;
  @override
  State<DisplayNamesSection> createState() => _DisplayNamesSectionState();
}

class _DisplayNamesSectionState extends State<DisplayNamesSection> {
  late Map<String, String> _draft =
      DisplayNames.normalize(widget.settings()['displayNames']);
  int _revision = 0;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(),
        const Text('星曜與亮度名稱',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const Text('只換顯示名稱，計算與教材原文維持原名。空白恢復預設，最多 8 字。'),
        for (final g in displayNameGroups.entries)
          ExpansionTile(title: Text(displayNameLabels[g.key]!), children: [
            for (final n in g.value)
              Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: TextFormField(
                    key: ValueKey('${g.key}:$n:$_revision'),
                    initialValue: _draft['${g.key}:$n'] ?? '',
                    maxLength: 8,
                    decoration: InputDecoration(
                        labelText: n,
                        hintText: '預設：$n',
                        helperText: '預覽：${DisplayNames.name(g.key, n)}',
                        counterText: ''),
                    onChanged: (v) {
                      _draft =
                          DisplayNames.normalize({..._draft, '${g.key}:$n': v});
                    },
                  )),
          ]),
        Wrap(spacing: 8, children: [
          FilledButton(
              onPressed: () async {
                await widget.onSave({
                  'displayNames': {..._draft}
                });
                if (mounted) setState(() {});
              },
              child: const Text('儲存名稱並預覽')),
          TextButton(
              onPressed: () async {
                await widget.onSave({'displayNames': <String, String>{}});
                if (mounted) {
                  setState(() {
                    _draft = {};
                    _revision++;
                  });
                }
              },
              child: const Text('恢復全部預設名稱')),
        ]),
      ]);
}
