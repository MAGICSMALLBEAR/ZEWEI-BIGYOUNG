import 'package:material_ui/material_ui.dart';
import 'app_controllers.dart';
import 'bazi.dart' as bz;
import 'chart_comparison_tools.dart';
import 'extra.dart' as ex;
import 'ziwei.dart' as zw;

class ComparisonCandidate {
  const ComparisonCandidate(this.label, this.view, this.clock, this.effective,
      {this.lichunView});
  final String label;
  final ChartView view;
  final ChartView? lichunView;
  final DateTime clock, effective;
}

class SolarTermCompareBundle {
  const SolarTermCompareBundle({
    required this.term,
    required this.signedMinutes,
    required this.isLichun,
    required this.precisionNote,
    required this.currentYearSwitch,
    required this.candidates,
  });
  final bz.SolarTerm term;
  final int signedMinutes;
  final bool isLichun;
  final String precisionNote;
  final String currentYearSwitch;
  final List<ComparisonCandidate> candidates;
}

class BoundaryComparePage extends StatefulWidget {
  const BoundaryComparePage({
    super.key,
    required this.candidates,
    required this.onApply,
    this.solarTerm,
    this.initialSolarTerm = false,
  });
  final List<ComparisonCandidate> candidates;
  final ValueChanged<ComparisonCandidate> onApply;
  final SolarTermCompareBundle? solarTerm;
  final bool initialSolarTerm;
  @override
  State<BoundaryComparePage> createState() => _BoundaryComparePageState();
}

class _BoundaryComparePageState extends State<BoundaryComparePage> {
  int selected = 0;
  int termSelected = 0;
  late bool solarMode = widget.initialSolarTerm && widget.solarTerm != null;
  bool previewLichunSwitch = false;

  String _fmt(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  Widget _buildSolarTermBody(SolarTermCompareBundle bundle) {
    final current = bundle.candidates.firstWhere((c) => c.label == '目前輸入',
        orElse: () => bundle.candidates.first);
    final candidate = bundle.candidates[termSelected];
    final useLichun =
        bundle.isLichun && bundle.currentYearSwitch != '立春' && previewLichunSwitch;
    final leftView = (useLichun ? current.lichunView : null) ?? current.view;
    final rightView =
        (useLichun ? candidate.lichunView : null) ?? candidate.view;
    final currentBazi = bz.baziPillars(current.view.chart);
    final candBazi = bz.baziPillars(candidate.view.chart);
    final changedPillars = bz.changedPillarLabels(currentBazi, candBazi);
    final preCand = bundle.candidates.first;
    final postCand = bundle.candidates.last;
    final crossDiff = bz.changedPillarLabels(
        bz.baziPillars(preCand.view.chart), bz.baziPillars(postCand.view.chart));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('最近交節：${bundle.term.name}（${_fmt(bundle.term.at)} UTC+8）',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(bz.formatTermOffset(bundle.term.name, bundle.signedMinutes)),
              const SizedBox(height: 4),
              Text(bundle.precisionNote, style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 6),
              Text(
                '交節前後八字變動：${crossDiff.isEmpty ? '無' : crossDiff.join('、')}'
                '（${bz.pillarsText(bz.baziPillars(preCand.view.chart))} → ${bz.pillarsText(bz.baziPillars(postCand.view.chart))}）',
                style: const TextStyle(fontSize: 12.5),
              ),
              if (bundle.isLichun && bundle.currentYearSwitch != '立春') ...[
                const SizedBox(height: 6),
                const Text(
                  '目前換年分界為「正月初一」，立春交界只改變八字年／月柱，紫微命盤不動；可開啟下方預覽以「立春換年」檢視受影響宮位。',
                  style: TextStyle(fontSize: 12),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('以「立春換年」預覽紫微宮位差異'),
                  value: previewLichunSwitch,
                  onChanged: (v) => setState(() => previewLichunSwitch = v),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        for (var i = 0; i < bundle.candidates.length; i++)
          ChoiceChip(
            label: Text(bundle.candidates[i].label),
            selected: termSelected == i,
            onSelected: (_) => setState(() => termSelected = i),
          ),
      ]),
      const SizedBox(height: 8),
      Text(
        '鐘錶時間：${_fmt(candidate.clock)}\n'
        '排盤時間：${_fmt(candidate.effective)}\n'
        '八字四柱：${bz.pillarsText(candBazi)}'
        '${changedPillars.isEmpty ? '（與目前輸入相同）' : '（變動：${changedPillars.join('、')}）'}\n'
        '紫微四柱：${bz.pillarsText(ex.pillars(rightView.chart))}',
      ),
      const SizedBox(height: 8),
      ChartDifferenceView(changes: compareCharts(leftView, rightView)),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: () => widget.onApply(candidate),
        child: const Text('套用此鐘錶時間'),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.candidates.firstWhere((c) => c.label == '目前輸入');
    final candidate = widget.candidates[selected];
    final bundle = widget.solarTerm;
    return Scaffold(
        appBar: AppBar(title: const Text('出生時間交界比較')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (bundle != null) ...[
            Wrap(spacing: 8, children: [
              ChoiceChip(
                label: const Text('相鄰時辰交界'),
                selected: !solarMode,
                onSelected: (_) => setState(() => solarMode = false),
              ),
              ChoiceChip(
                label: Text('精確節氣交界（${bundle.term.name}）'),
                selected: solarMode,
                onSelected: (_) => setState(() => solarMode = true),
              ),
            ]),
            const SizedBox(height: 10),
          ],
          if (solarMode && bundle != null)
            _buildSolarTermBody(bundle)
          else ...[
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
          ],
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
