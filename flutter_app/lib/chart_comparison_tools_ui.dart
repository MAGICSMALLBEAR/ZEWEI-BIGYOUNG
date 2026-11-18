import 'package:material_ui/material_ui.dart';
import 'app_controllers.dart';
import 'chart_comparison_tools.dart';
import 'ziwei.dart' as zw;

class ComparisonCandidate {
  const ComparisonCandidate(this.label, this.view, this.clock, this.effective);
  final String label;
  final ChartView view;
  final DateTime clock, effective;
}

class BoundaryComparePage extends StatefulWidget {
  const BoundaryComparePage(
      {super.key, required this.candidates, required this.onApply});
  final List<ComparisonCandidate> candidates;
  final ValueChanged<ComparisonCandidate> onApply;
  @override
  State<BoundaryComparePage> createState() => _BoundaryComparePageState();
}

class _BoundaryComparePageState extends State<BoundaryComparePage> {
  int selected = 0;
  @override
  Widget build(BuildContext context) {
    final current = widget.candidates.firstWhere((c) => c.label == '目前輸入');
    final candidate = widget.candidates[selected];
    return Scaffold(
        appBar: AppBar(title: const Text('出生時間交界比較')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('以下以目前出生地與校正方式試排。請核對鐘錶時間與排盤時間；比較差異不代表時辰已獲確認。'),
          Wrap(spacing: 8, children: [
            for (var i = 0; i < widget.candidates.length; i++)
              ChoiceChip(
                  label: Text(widget.candidates[i].label),
                  selected: selected == i,
                  onSelected: (_) => setState(() => selected = i))
          ]),
          Text(
              '鐘錶時間：${candidate.clock.toString().split('.').first}\n排盤時間：${candidate.effective.toString().split('.').first}'),
          ChartDifferenceView(
              changes: compareCharts(current.view, candidate.view)),
          FilledButton(
              onPressed: () => widget.onApply(candidate),
              child: const Text('套用此鐘錶時間')),
        ]));
  }
}

class SchoolComparePage extends StatefulWidget {
  const SchoolComparePage(
      {super.key,
      required this.school,
      required this.buildView,
      required this.onApply,
      required this.presets,
      required this.onSavePreset});
  final zw.School school;
  final ChartView Function(zw.School) buildView;
  final Future<bool> Function(zw.School) onApply;
  final List<Map<String, dynamic>> Function() presets;
  final Future<bool> Function(String, zw.School) onSavePreset;
  @override
  State<SchoolComparePage> createState() => _SchoolComparePageState();
}

class _SchoolComparePageState extends State<SchoolComparePage> {
  String field = 'geng';
  late zw.School candidate = zw.School.fromJson({
    ...widget.school.toJson(),
    field: schoolComparisonOptions[field]!
        .$2
        .firstWhere((v) => v != widget.school.toJson()[field])
  });
  final name = TextEditingController();
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final changes = compareCharts(
        widget.buildView(widget.school), widget.buildView(candidate));
    return Scaffold(
        appBar: AppBar(title: const Text('門派差異比較')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('固定同一生辰、出生地及運限，比較設定改變後的宮星、亮度、四化、神煞與運限。'),
          DropdownButtonFormField<String>(
              initialValue: field,
              items: [
                for (final e in schoolComparisonOptions.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value.$1))
              ],
              onChanged: busy
                  ? null
                  : (v) => setState(() {
                        field = v!;
                        candidate = zw.School.fromJson({
                          ...widget.school.toJson(),
                          field: schoolComparisonOptions[field]!.$2.firstWhere(
                              (x) => x != widget.school.toJson()[field])
                        });
                      })),
          DropdownButtonFormField<String>(
              key: ValueKey('$field-${candidate.toJson()[field]}'),
              initialValue: candidate.toJson()[field],
              items: [
                for (final value in schoolComparisonOptions[field]!.$2)
                  DropdownMenuItem(value: value, child: Text(value))
              ],
              onChanged: busy
                  ? null
                  : (v) => setState(() => candidate =
                      zw.School.fromJson({...candidate.toJson(), field: v}))),
          Text('原設定：${widget.school.toJson()[field]}'),
          ChartDifferenceView(changes: changes),
          FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      setState(() => busy = true);
                      final ok = await widget.onApply(candidate);
                      if (!mounted) return;
                      setState(() => busy = false);
                      if (ok && context.mounted) Navigator.pop(context);
                    },
              child: const Text('套用比較方案')),
          TextField(
              controller: name,
              maxLength: 40,
              decoration: const InputDecoration(labelText: '方案名稱')),
          OutlinedButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (name.text.trim().isEmpty) return;
                      if (await widget.onSavePreset(
                              name.text.trim(), candidate) &&
                          mounted) {
                        setState(() {});
                      }
                    },
              child: const Text('另存比較方案')),
          for (final p in widget.presets())
            ListTile(
                title: Text('${p['name']}'),
                trailing: const Icon(Icons.compare_arrows),
                onTap: () => setState(() => candidate = zw.School.fromJson(
                    Map<String, dynamic>.from(p['school'] as Map)))),
        ]));
  }
}

class ChartDifferenceView extends StatelessWidget {
  const ChartDifferenceView({super.key, required this.changes});
  final List<ChartDifference> changes;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            '差異 ${changes.length} 項；影響 ${changes.where((c) => c.index != null).map((c) => c.index).toSet().length} 宮',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        if (changes.isEmpty) const Text('目前比較的宮星與運限結果相同；設定仍可能在其他生辰或運限才產生影響。'),
        for (final c in changes)
          Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: ListTile(
                  title: Text('${c.palace}・${c.field}'),
                  subtitle: Text('原盤：${c.before}\n比較盤：${c.after}'))),
      ]);
}
