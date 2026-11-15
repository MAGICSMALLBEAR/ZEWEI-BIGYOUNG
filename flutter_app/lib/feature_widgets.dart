import 'package:material_ui/material_ui.dart';

class FieldsDialog extends StatefulWidget {
  const FieldsDialog(
      {super.key,
      required this.title,
      required this.fields,
      this.initial = const {},
      this.multiline = const {}});
  final String title;
  final Map<String, String> fields, initial;
  final Set<String> multiline;
  @override
  State<FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<FieldsDialog> {
  late final controllers = {
    for (final k in widget.fields.keys)
      k: TextEditingController(text: widget.initial[k] ?? '')
  };
  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final e in widget.fields.entries)
                Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextField(
                      controller: controllers[e.key],
                      decoration: InputDecoration(
                          labelText: e.value,
                          border: const OutlineInputBorder()),
                      minLines: widget.multiline.contains(e.key) ? 3 : 1,
                      maxLines: widget.multiline.contains(e.key) ? 6 : 1,
                    )),
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(context, {
                    for (final e in controllers.entries)
                      e.key: e.value.text.trim()
                  }),
              child: const Text('儲存'))
        ],
      );
}

String recordLabel(Map<String, dynamic> r) =>
    (r['name'] as String? ?? '').trim().isNotEmpty
        ? r['name'] as String
        : '${r['date']} ${r['time']} ${r['gender']}';
