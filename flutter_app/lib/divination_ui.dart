// 紫微占卦（紫卦）頁面：簡少年版／大耕版、生肖或數字起卦（時間起卦為選項）、卦盤與解卦、兩派對照、一事不二問、存入紀錄。
// 引擎 zigua.dart；與 PWA mobile/app.js openDivinationModal 同一套流程（規劃：docs/新功能規劃_紫微占卦_2026-11-27.md）。
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'chart_text.dart' as ctext;
import 'dark_adapt.dart';
import 'divination_records.dart';
import 'dual_chart_ui.dart';
import 'zigua.dart';
import 'ziwei.dart' as zw;

const Color _muted = Color(0xFF8A8378);

Color ziguaToneColor(String tone) => switch (tone) {
      '吉' => dk(const Color(0xFF107C41)),
      '凶' => dk(const Color(0xFFB3121B)),
      _ => dk(const Color(0xFF8A8378)),
    };

String ziguaSchoolLabel(String s) => s == 'dageng' ? '大耕版' : '簡少年版';

String _numText(Object v) {
  final d = (v as num).toDouble();
  return d == d.roundToDouble() ? '${d.toInt()}' : '$d';
}

/// 起卦方式的說明：「生肖起卦 兔」「數字起卦 789（789 → 24 → 6）」
String ziguaMethodText(Map<String, dynamic> cast) => switch (cast['method']) {
      'zodiac' => '生肖起卦：${cast['input']}',
      'number' => '數字起卦：${cast['input']}（${(cast['steps'] as List).join(' → ')}，從子位數到${zw.zhiChars[cast['branch'] as int]}）',
      'natal' => '命盤起卦：${cast['input']}，卦盤命宮在${zw.zhiChars[cast['branch'] as int]}（大耕進階班 p16）',
      _ => '時間起卦（非教材做法）',
    };

/// 一版解卦：吉凶並列、重點、依角色分段的跡象、其他老師參考、一般建議（收合）
class ZiguaReadingView extends StatelessWidget {
  const ZiguaReadingView({super.key, required this.reading});
  final Map<String, dynamic> reading;

  static const _jianRoles = ['本宮', '對宮', '一起看', '三方', '暗合', '夾'];
  static const _dagengRoles = ['外顯', '內心', '結構', '潛在', '入卦', '檢查'];

  @override
  Widget build(BuildContext context) {
    final school = reading['school'] as String;
    final signs = (reading['signs'] as List).cast<Map<String, dynamic>>();
    final roles = school == 'dageng' ? _dagengRoles : _jianRoles;
    final others = (reading['others'] as List).cast<Map<String, dynamic>>();
    return Card(
      key: ValueKey('zg-reading-$school'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(ziguaSchoolLabel(school), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
            Text('吉 ${_numText(reading['good'] as Object)}',
                key: ValueKey('zg-good-$school'), style: TextStyle(color: ziguaToneColor('吉'), fontWeight: FontWeight.w700)),
            const Text('　／　'),
            Text('凶 ${_numText(reading['bad'] as Object)}',
                key: ValueKey('zg-bad-$school'), style: TextStyle(color: ziguaToneColor('凶'), fontWeight: FontWeight.w700)),
          ]),
          Text('${reading['note']}', style: const TextStyle(fontSize: 11, color: _muted, height: 1.4)),
          const SizedBox(height: 4),
          for (final h in (reading['highlights'] as List)) Text('・$h', style: const TextStyle(fontSize: 12.5, height: 1.45)),
          for (final role in roles)
            if (signs.any((s) => s['role'] == role))
              ExpansionTile(
                key: ValueKey('zg-role-$school-$role'),
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: role == roles.first,
                title: Text('$role（${signs.where((s) => s['role'] == role).map((s) => s['palace']).toSet().map((p) => zw.pn('$p')).join('、')}）',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                children: [
                  for (final s in signs.where((s) => s['role'] == role))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text.rich(
                          TextSpan(children: [
                            TextSpan(
                                text: '${s['tone']} ',
                                style: TextStyle(color: ziguaToneColor(s['tone'] as String), fontWeight: FontWeight.w700)),
                            TextSpan(text: '${s['part']}　', style: const TextStyle(color: _muted)),
                            TextSpan(text: zw.PalaceNaming.text('${s['text']}')),
                            if ((s['source'] as String).isNotEmpty)
                              TextSpan(text: '　${s['source']}', style: const TextStyle(fontSize: 10.5, color: _muted)),
                          ]),
                          style: const TextStyle(fontSize: 12, height: 1.45)),
                    ),
                ],
              ),
          if (others.isNotEmpty)
            ExpansionTile(
              key: ValueKey('zg-others-$school'),
              tilePadding: EdgeInsets.zero,
              title: Text('其他老師參考（${others.length}）', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              children: [
                for (final q in others)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text('${q['teacher']}・${q['title']}：${q['text']}　${q['source']}',
                        style: const TextStyle(fontSize: 12, height: 1.45)),
                  ),
              ],
            ),
          ExpansionTile(
            key: ValueKey('zg-advice-$school'),
            tilePadding: EdgeInsets.zero,
            title: const Text('一般建議（程式整理，非老師原文）', style: TextStyle(fontSize: 13, color: _muted)),
            children: [
              const Align(alignment: Alignment.centerLeft, child: Text('情勢順時：', style: TextStyle(fontSize: 12, color: _muted))),
              for (final a in ziguaAdvice['good']!) Align(alignment: Alignment.centerLeft, child: Text('・$a', style: const TextStyle(fontSize: 12))),
              const Align(alignment: Alignment.centerLeft, child: Text('情勢不順時：', style: TextStyle(fontSize: 12, color: _muted))),
              for (final a in ziguaAdvice['bad']!) Align(alignment: Alignment.centerLeft, child: Text('・$a', style: const TextStyle(fontSize: 12))),
            ],
          ),
        ]),
      ),
    );
  }
}

/// 數字推算（大耕版；洛書九宮數，大耕進階班 p72）：取數宮位可改、單位可選，超出問題時間範圍時提示
class ZiguaNumbersView extends StatefulWidget {
  const ZiguaNumbersView({super.key, required this.chart, required this.cast});
  final zw.Chart chart;
  final Map<String, dynamic> cast;

  @override
  State<ZiguaNumbersView> createState() => _ZiguaNumbersViewState();
}

class _ZiguaNumbersViewState extends State<ZiguaNumbersView> {
  late List<String> palaces =
      ziguaNumberPalaces(widget.cast['topic'] as String?, (widget.cast['eventPalaces'] as List).cast<String>());
  String unit = '';
  final _custom = TextEditingController();

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final range = '${widget.cast['range'] ?? ''}';
    final nums = ziguaNumbers(widget.chart, palaces, range: range, unit: unit);
    final unitText = unit == '自訂' ? _custom.text.trim() : unit;
    final limit = nums['limit'] as double?;
    return Card(
      key: const ValueKey('zg-numbers'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('數字推算（洛書九宮數，大耕進階班 p72）', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text('取數宮位（點選增減）：', style: TextStyle(fontSize: 12, color: _muted)),
          Wrap(spacing: 4, runSpacing: 2, children: [
            for (final p in zw.palaceNames)
              FilterChip(
                key: ValueKey('zg-num-palace-$p'),
                label: Text(zw.pn(p), style: const TextStyle(fontSize: 11)),
                selected: palaces.contains(p),
                visualDensity: VisualDensity.compact,
                onSelected: (on) => setState(() => palaces = on
                    ? [...palaces, p]
                    : palaces.where((x) => x != p).toList()),
              ),
          ]),
          const SizedBox(height: 4),
          Wrap(spacing: 10, children: [
            for (final r in (nums['palaces'] as List).cast<Map>())
              Text('${zw.pn('${r['palace']}')}（${r['zhi']}）＝${r['n']}',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 4),
          const Text('單位：', style: TextStyle(fontSize: 12, color: _muted)),
          Wrap(spacing: 4, children: [
            for (final u in [...ziguaUnits, '自訂'])
              ChoiceChip(
                key: ValueKey('zg-num-unit-$u'),
                label: Text(u, style: const TextStyle(fontSize: 11)),
                selected: unit == u,
                visualDensity: VisualDensity.compact,
                onSelected: (on) => setState(() => unit = on ? u : ''),
              ),
          ]),
          if (unit == '自訂')
            TextField(
              key: const ValueKey('zg-num-custom'),
              controller: _custom,
              decoration: const InputDecoration(isDense: true, hintText: '例如：人、件、千元'),
              onChanged: (_) => setState(() {}),
            ),
          const SizedBox(height: 4),
          if ((nums['combos'] as List).isEmpty)
            const Text('請至少選一個宮位。', style: TextStyle(fontSize: 12, color: _muted))
          else
            for (final x in (nums['combos'] as List).cast<Map>())
              Text.rich(
                key: ValueKey('zg-num-${x['kind']}-${x['expr']}'),
                TextSpan(children: [
                  TextSpan(text: '${x['kind']}　', style: const TextStyle(color: _muted)),
                  TextSpan(text: '${x['expr']} = ${x['value']}$unitText', style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (x['over'] == true)
                    TextSpan(
                        text: '　超出「$range」（約 ${limit!.floor()}$unitText 以內）',
                        style: TextStyle(color: ziguaToneColor('凶'), fontSize: 11.5)),
                ]),
                style: const TextStyle(fontSize: 13, height: 1.5),
              ),
          const SizedBox(height: 4),
          for (final n in (nums['notes'] as List)) Text('・$n', style: const TextStyle(fontSize: 11, color: _muted, height: 1.4)),
        ]),
      ),
    );
  }
}

/// 卦盤＋解卦（起卦結果與從紀錄重開共用）；可切換兩派對照
class ZiguaResultView extends StatefulWidget {
  const ZiguaResultView({
    super.key,
    required this.cast,
    required this.data,
    required this.question,
    this.settings = const {},
    this.chartSchool = const zw.School(),
    this.onAskAi,
  });

  final Map<String, dynamic> cast;
  final ZiguaData data;
  final String question;
  final Map<String, dynamic> settings;
  final zw.School chartSchool;

  /// 「問 AI 解卦」：帶入卦盤文字（[ziguaAiDoc]）；未提供時不顯示按鈕
  final void Function(String doc)? onAskAi;

  @override
  State<ZiguaResultView> createState() => _ZiguaResultViewState();
}

class _ZiguaResultViewState extends State<ZiguaResultView> {
  bool compare = false;
  late zw.Chart chart = ziguaChart(widget.cast, widget.chartSchool);
  final _readings = <String, Map<String, dynamic>>{};

  Map<String, dynamic> readingOf(String school) => _readings[school] ??= ziguaRead(chart, widget.cast, school, widget.data);

  /// 問 AI 的卦盤文字（大耕版附預設宮位的數字推算）
  String aiDoc(String school) {
    final c = widget.cast;
    final nums = school == 'dageng'
        ? ziguaNumbers(chart, ziguaNumberPalaces(c['topic'] as String?, (c['eventPalaces'] as List).cast<String>()))
        : null;
    return zw.PalaceNaming.text(
        ziguaAiDoc(c, readingOf(school), widget.question, ctext.chartText(chart, footer: false), numbers: nums));
  }

  @override
  void didUpdateWidget(covariant ZiguaResultView old) {
    super.didUpdateWidget(old);
    if (!identical(old.cast, widget.cast)) {
      chart = ziguaChart(widget.cast, widget.chartSchool);
      _readings.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final school = widget.cast['school'] as String;
    final other = school == 'dageng' ? 'jian' : 'dageng';
    final b = widget.cast['birth'] as Map;
    final palaces = (widget.cast['eventPalaces'] as List).cast<String>();
    final event = chart.palaces.indexWhere((p) => p.name == palaces.first);
    final reading = readingOf(school);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(ziguaMethodText(widget.cast), key: const ValueKey('zg-method-text'), style: const TextStyle(fontSize: 12.5)),
      Text(
          '命宮：${zw.zhiChars[widget.cast['branch'] as int]}　事件宮：${palaces.map(zw.pn).join('、')}'
          '${widget.cast['method'] == 'time' ? '' : '　亂序盤：${b['y']}-${b['m']}-${b['d']} ${b['h']}:${'${b['mi']}'.padLeft(2, '0')} ${b['gender']}'}',
          style: const TextStyle(fontSize: 11.5, color: _muted)),
      if (widget.cast['method'] != 'time')
        const Text('命宮依起卦地支重新立極（星曜、宮干照原盤）。', style: TextStyle(fontSize: 11, color: _muted)),
      if (school == 'dageng')
        const Text('大耕版的起卦方式取自簡少年 Ch24（大耕用命盤起卦的步驟在入門班課程影音，講義沒有）。',
            style: TextStyle(fontSize: 11, color: _muted)),
      const SizedBox(height: 6),
      DualBoard(
        key: const ValueKey('zg-board'),
        side: DualSide('卦盤', chart),
        year: 0,
        selected: event,
        showBazi: false,
        showYear: false,
        title: '紫微占卦',
        settings: widget.settings,
        onTap: (_) {},
      ),
      ZiguaReadingView(reading: reading),
      if (school == 'dageng') ZiguaNumbersView(chart: chart, cast: widget.cast),
      Wrap(spacing: 8, children: [
        FilterChip(
          key: const ValueKey('zg-compare'),
          label: Text('兩派對照（加看${ziguaSchoolLabel(other)}）'),
          selected: compare,
          onSelected: (v) => setState(() => compare = v),
        ),
        TextButton.icon(
          key: const ValueKey('zg-copy'),
          icon: const Icon(Icons.copy, size: 16),
          label: const Text('複製解卦文字'),
          onPressed: () async {
            final text = zw.PalaceNaming.text(ziguaReadingLines(widget.cast, reading, widget.question).join('\n'));
            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已複製解卦文字')));
          },
        ),
        if (widget.onAskAi != null)
          TextButton.icon(
            key: const ValueKey('zg-ask-ai'),
            icon: const Icon(Icons.smart_toy_outlined, size: 16),
            label: const Text('問 AI 解卦'),
            onPressed: () => widget.onAskAi!(aiDoc(school)),
          ),
      ]),
      if (compare) ...[
        ZiguaReadingView(reading: readingOf(other)),
        if (other == 'dageng') ZiguaNumbersView(chart: chart, cast: widget.cast),
      ],
    ]);
  }
}

/// 紫微占卦頁面
class DivinationPage extends StatefulWidget {
  const DivinationPage({super.key, this.chart, this.store, this.data, this.chartSchool = const zw.School(), this.onAskAi});

  /// 命主本命盤：只有大耕版「命盤起卦」用來立極（進階班 p16）；生肖、數字起卦仍用亂序盤
  final zw.Chart? chart;

  /// 占卦紀錄庫；未提供時不顯示存檔與紀錄功能
  final DivinationStore? store;

  /// 教材資料（kb、teachers、patterns）
  final Future<ZiguaData>? data;
  final zw.School chartSchool;

  /// 卦盤「問 AI 解卦」
  final void Function(String doc)? onAskAi;

  @override
  State<DivinationPage> createState() => _DivinationPageState();
}

class _DivinationPageState extends State<DivinationPage> {
  late String school = (widget.store?.settings()['divinationSchool'] as String?) == 'dageng' ? 'dageng' : 'jian';
  final _question = TextEditingController();
  final _number = TextEditingController();
  String topic = 'love';
  String customPalace = '命宮';
  String range = '三個月內';
  String method = 'zodiac';
  String? zodiac;

  /// 大耕命盤起卦（進階班 p16）：太歲入卦（對方生肖、生年天干）或運限官祿宮起卦（運限層、時間點）
  String natalMode = 'taisui';
  String? otherZodiac;
  int? otherGan;
  String natalLayer = '流年';
  late int natalYear = zw.lunarYearOf(DateTime.now());
  int natalMonth = 1;
  bool natalLeap = false;
  Map<String, dynamic>? cast;
  String castQuestion = '';
  Map<String, dynamic>? saved;
  String? error;

  @override
  void dispose() {
    _question.dispose();
    _number.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _settings => widget.store?.settings() ?? const {};

  Future<void> _setSchool(String s) async {
    setState(() {
      school = s;
      if (s != 'dageng' && method == 'natal') method = 'zodiac'; // 命盤起卦只在大耕版
    });
    final st = widget.store;
    if (st != null) {
      st.settings()['divinationSchool'] = s;
      await st.saveSettings();
    }
  }

  Future<void> _openRecords({String? recordId}) async {
    final store = widget.store;
    if (store == null) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DivinationRecordsPage(
        store: store,
        data: widget.data,
        chartSchool: widget.chartSchool,
        initialRecordId: recordId,
        onAskAi: widget.onAskAi,
      ),
    ));
    if (mounted) setState(() {});
  }

  Future<bool> _confirmRepeat(List<Map<String, dynamic>> hits) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('一事不二問'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(school == 'dageng'
                ? '大耕：同樣的事短期（一個月）內不二問；「某人是否愛我」與「我們是否會結婚」算同一個問題。一個月內已經問過同一類問題：'
                : '簡少年：一事不二問。已經有類似的問題還沒回饋：'),
            const SizedBox(height: 6),
            for (final h in hits.take(5))
              TextButton(
                key: ValueKey('zg-repeat-record-${h['id']}'),
                onPressed: () => _openRecords(recordId: h['id'] as String),
                child: Text('${'${h['time']}'.split('T').first}　${h['question']}'),
              ),
          ]),
        ),
        actions: [
          TextButton(key: const ValueKey('zg-repeat-cancel'), onPressed: () => Navigator.pop(ctx, false), child: const Text('不問了')),
          FilledButton(key: const ValueKey('zg-repeat-go'), onPressed: () => Navigator.pop(ctx, true), child: const Text('仍要起卦')),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _cast() async {
    final q = _question.text.trim();
    if (q.isEmpty) {
      setState(() => error = '請先寫下要問的問題（兩位老師都要求問題要清楚）。');
      return;
    }
    final input = method == 'zodiac' ? (zodiac ?? '') : method == 'number' ? _number.text.trim() : '';
    final natalOpts = method != 'natal'
        ? null
        : natalMode == 'taisui'
            ? <String, dynamic>{'mode': 'taisui', 'zodiac': otherZodiac, 'gan': otherGan}
            : <String, dynamic>{
                'mode': 'career',
                'layer': natalLayer,
                'year': natalYear,
                if (natalLayer == '流月') 'month': natalMonth,
                if (natalLayer == '流月') 'leap': natalLeap,
              };
    if (method == 'natal') {
      final ch = widget.chart;
      if (ch == null) {
        setState(() => error = '命盤起卦要用你自己的命盤：請先在盤面排好自己的命盤再來。');
        return;
      }
      if (natalMode == 'taisui' && otherZodiac == null) {
        setState(() => error = '請點對方的生肖。');
        return;
      }
      if (natalCastOf(ch, natalOpts!) == null) {
        setState(() => error = '這個時間點不在命盤的運限範圍內（例如出生之前），請換一個年份。');
        return;
      }
    } else if (method != 'time' && castBranch(method, input) == null) {
      setState(() => error = method == 'zodiac' ? '請點一個生肖。' : '請輸入 3 位數（000 不行）。');
      return;
    }
    final now = DateTime.now();
    final hits = ziguaRepeatCheck(school, q, topic, widget.store?.records ?? const [], now.toUtc().toIso8601String());
    if (hits.isNotEmpty && !await _confirmRepeat(hits)) return;
    if (!mounted) return;
    final c = makeCast(
      method: method,
      input: input,
      seed: ziguaSeedOf(now.millisecondsSinceEpoch),
      topic: topic,
      school: school,
      now: {'y': now.year, 'm': now.month, 'd': now.day, 'h': now.hour, 'mi': now.minute},
      range: range,
      palaces: topic == 'other' ? [customPalace, zw.palaceNames[(zw.palaceNames.indexOf(customPalace) + 6) % 12]] : null,
      chartSchool: widget.chartSchool,
      natalBirth: method == 'natal' && widget.chart != null
          ? {
              'y': widget.chart!.birthY,
              'm': widget.chart!.birthM,
              'd': widget.chart!.birthD,
              'h': widget.chart!.hour,
              'mi': widget.chart!.minute,
              'gender': widget.chart!.gender,
            }
          : null,
      natal: natalOpts,
    );
    setState(() {
      error = null;
      cast = c;
      castQuestion = q;
      saved = null;
    });
  }

  Widget _notice() {
    final n = ziguaNotices[school]!;
    return Card(
      key: ValueKey('zg-notice-$school'),
      child: ExpansionTile(
        initiallyExpanded: true,
        title: Text('${n['title']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        children: [
          if (n['lead'] != null) Align(alignment: Alignment.centerLeft, child: Text('${n['lead']}', style: const TextStyle(fontSize: 12))),
          for (final (i, it) in (n['items'] as List).indexed)
            Align(alignment: Alignment.centerLeft, child: Text('${i + 1}. $it', style: const TextStyle(fontSize: 12, height: 1.45))),
        ],
      ),
    );
  }

  /// 大耕命盤起卦的輸入：在自己的本命盤上立極（大耕進階班 p16）
  Widget _natalInputs() {
    ChoiceChip chip(String key, String label, bool on, VoidCallback tap) => ChoiceChip(
        key: ValueKey(key),
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: on,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => setState(tap));
    const muted = TextStyle(fontSize: 12, color: _muted, height: 1.4);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
          widget.chart == null
              ? '命盤起卦用你自己的本命盤立極（大耕進階班 p16）。目前沒有命盤，請先在盤面排好自己的命盤。'
              : '用你自己的本命盤立極（大耕進階班 p16）；卦盤命宮代表對方，外顯看命宮、內心看遷移。',
          key: const ValueKey('zg-natal-note'),
          style: muted),
      Wrap(spacing: 4, children: [
        chip('zg-natal-taisui', '太歲入卦', natalMode == 'taisui', () => natalMode = 'taisui'),
        chip('zg-natal-career', '運限官祿宮起卦', natalMode == 'career', () => natalMode = 'career'),
      ]),
      if (natalMode == 'taisui') ...[
        const Text('對方的生肖（對方生肖的地支在你盤上當卦的命宮）：', style: muted),
        Wrap(spacing: 4, children: [
          for (final z in ziguaZodiac) chip('zg-natal-zodiac-$z', z, otherZodiac == z, () => otherZodiac = z),
        ]),
        const Text('對方生年天干（知道的話，把對方生年四化入卦；不知道可不選）：', style: muted),
        Wrap(spacing: 4, children: [
          chip('zg-natal-gan-none', '不知道', otherGan == null, () => otherGan = null),
          for (var g = 0; g < 10; g++) chip('zg-natal-gan-$g', zw.ganChars[g], otherGan == g, () => otherGan = g),
        ]),
      ] else ...[
        const Text('時間點：認識對方的時候看「對方是什麼樣的人」，現在看「對方當前的狀態」（進階班 p16）。'
            '取該運限的官祿宮當卦的命宮，該運限四化入卦。', style: muted),
        Wrap(spacing: 4, children: [
          for (final l in ziguaNatalLayers) chip('zg-natal-layer-$l', l, natalLayer == l, () => natalLayer = l),
        ]),
        Row(children: [
          const Text('農曆年：', style: TextStyle(fontSize: 12)),
          IconButton(
              tooltip: '前一年',
              key: const ValueKey('zg-natal-year-dec'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.remove, size: 18),
              onPressed: () => setState(() => natalYear--)),
          Text('$natalYear', key: const ValueKey('zg-natal-year'), style: const TextStyle(fontWeight: FontWeight.w700)),
          IconButton(
              tooltip: '後一年',
              key: const ValueKey('zg-natal-year-inc'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.add, size: 18),
              onPressed: () => setState(() => natalYear++)),
          if (natalLayer == '流月') ...[
            const Text('月：', style: TextStyle(fontSize: 12)),
            DropdownButton<int>(
              key: const ValueKey('zg-natal-month'),
              value: natalMonth,
              isDense: true,
              items: [for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text('$m 月'))],
              onChanged: (v) => setState(() => natalMonth = v ?? natalMonth),
            ),
            Checkbox(
                key: const ValueKey('zg-natal-leap'),
                value: natalLeap,
                visualDensity: VisualDensity.compact,
                onChanged: (v) => setState(() => natalLeap = v ?? false)),
            const Text('閏月', style: TextStyle(fontSize: 12)),
          ],
        ]),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final t = ziguaTopicById(topic);
    final steps = method == 'number' ? castBranch('number', _number.text.trim()) : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('紫微占卦'),
        actions: [
          if (widget.store != null)
            IconButton(
              tooltip: '占卦紀錄庫',
              icon: Badge(
                isLabelVisible: widget.store!.records.isNotEmpty,
                label: Text('${widget.store!.records.length}'),
                child: const Icon(Icons.history_edu),
              ),
              onPressed: _openRecords,
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(key: const ValueKey('zg-list'), padding: const EdgeInsets.all(12), children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'jian', label: Text('簡少年版（紫卦）'), icon: Icon(Icons.auto_awesome, key: ValueKey('zg-school-jian'))),
              ButtonSegment(value: 'dageng', label: Text('大耕版'), icon: Icon(Icons.menu_book, key: ValueKey('zg-school-dageng'))),
            ],
            selected: {school},
            onSelectionChanged: (s) => _setSchool(s.first),
          ),
          const SizedBox(height: 6),
          _notice(),
          TextField(
            key: const ValueKey('zg-question'),
            controller: _question,
            decoration: const InputDecoration(labelText: '① 定義問題（必填，越清楚越好）', hintText: '例如：下個月的業績如何？', isDense: true),
          ),
          const SizedBox(height: 10),
          const Text('② 問題類型（決定事件宮）', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          Wrap(spacing: 4, runSpacing: 2, children: [
            for (final x in ziguaTopics)
              ChoiceChip(
                key: ValueKey('zg-topic-${x.id}'),
                label: Text(x.label, style: const TextStyle(fontSize: 12)),
                selected: topic == x.id,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => topic = x.id),
              ),
          ]),
          if (topic == 'other')
            Row(children: [
              const Text('事件宮：', style: TextStyle(fontSize: 12)),
              DropdownButton<String>(
                key: const ValueKey('zg-palace'),
                value: customPalace,
                isDense: true,
                items: [for (final p in zw.palaceNames) DropdownMenuItem(value: p, child: Text(zw.pn(p)))],
                onChanged: (v) => setState(() => customPalace = v ?? customPalace),
              ),
              const Text('（一起看對宮）', style: TextStyle(fontSize: 11, color: _muted)),
            ])
          else
            Text('事件宮：${zw.pn(t.palace)}${t.withPalaces.isEmpty ? '' : '；一起看：${t.withPalaces.map(zw.pn).join('、')}'}（${t.source}）',
                style: const TextStyle(fontSize: 11.5, color: _muted)),
          if (school == 'dageng') ...[
            const SizedBox(height: 8),
            const Text('問題的時間範圍', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            Wrap(spacing: 4, children: [
              for (final (i, r) in ziguaRanges.indexed)
                ChoiceChip(
                  key: ValueKey('zg-range-$i'),
                  label: Text(r, style: const TextStyle(fontSize: 12)),
                  selected: range == r,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => range = r),
                ),
            ]),
            if (range == '半年內' || range == '一年以上')
              Text('大耕：盡可能問三個月內的事，唯有能力優異的占卦者才能推算到更長的時間。',
                  key: const ValueKey('zg-range-warn'), style: TextStyle(fontSize: 11.5, color: ziguaToneColor('凶'))),
          ],
          const SizedBox(height: 10),
          const Text('③ 起卦方式', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          SegmentedButton<String>(
            segments: [
              const ButtonSegment(value: 'zodiac', label: Text('生肖', key: ValueKey('zg-method-zodiac'))),
              const ButtonSegment(value: 'number', label: Text('數字', key: ValueKey('zg-method-number'))),
              if (school == 'dageng')
                const ButtonSegment(value: 'natal', label: Text('命盤', key: ValueKey('zg-method-natal'))),
              const ButtonSegment(value: 'time', label: Text('時間（非教材）', key: ValueKey('zg-method-time'))),
            ],
            selected: {method},
            onSelectionChanged: (s) => setState(() => method = s.first),
          ),
          const SizedBox(height: 6),
          if (method == 'zodiac') ...[
            const Text('針對這件事，直覺說出一個生肖（簡少年 Ch24 p122）：', style: TextStyle(fontSize: 12, color: _muted)),
            Wrap(spacing: 4, children: [
              for (final z in ziguaZodiac)
                ChoiceChip(
                  key: ValueKey('zg-zodiac-$z'),
                  label: Text(z),
                  selected: zodiac == z,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => zodiac = z),
                ),
            ]),
          ] else if (method == 'number') ...[
            const Text('直覺說出 3 位數，加總到 12 以內，從子位順數（簡少年 Ch24 p124）：', style: TextStyle(fontSize: 12, color: _muted)),
            TextField(
              key: const ValueKey('zg-number'),
              controller: _number,
              keyboardType: TextInputType.number,
              maxLength: 3,
              decoration: const InputDecoration(isDense: true, hintText: '例如 789', counterText: ''),
              onChanged: (_) => setState(() {}),
            ),
            if (steps != null)
              Text('${(steps['steps'] as List).join(' → ')}，從子位數到${zw.zhiChars[steps['branch'] as int]}',
                  key: const ValueKey('zg-number-steps'), style: const TextStyle(fontSize: 12)),
          ] else if (method == 'natal')
            _natalInputs()
          else
            const Text('用占卜當下的時間排盤（舊版做法，非教材做法），命宮照該盤。', style: TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 10),
          if (error != null) Text(error!, key: const ValueKey('zg-error'), style: TextStyle(color: ziguaToneColor('凶'))),
          FilledButton.icon(
            key: const ValueKey('zg-cast'),
            icon: const Icon(Icons.auto_awesome),
            label: const Text('起卦'),
            onPressed: _cast,
          ),
          if (cast != null) ...[
            const Divider(height: 24),
            Text('問題：$castQuestion', style: const TextStyle(fontWeight: FontWeight.w700)),
            if (widget.data == null)
              const Text('教材資料未載入，無法解卦。')
            else
              FutureBuilder<ZiguaData>(
                future: widget.data,
                builder: (_, snap) => snap.data == null
                    ? const Padding(padding: EdgeInsets.all(16), child: Text('教材載入中…'))
                    : ZiguaResultView(
                        key: ValueKey('zg-result-${cast!['seed']}-${cast!['method']}'),
                        cast: cast!,
                        data: snap.data!,
                        question: castQuestion,
                        settings: _settings,
                        chartSchool: widget.chartSchool,
                        onAskAi: widget.onAskAi,
                      ),
              ),
            if (widget.store != null && widget.data != null)
              FutureBuilder<ZiguaData>(
                future: widget.data,
                builder: (_, snap) => snap.data == null
                    ? const SizedBox.shrink()
                    : OutlinedButton.icon(
                        key: const ValueKey('zg-save'),
                        icon: Icon(saved == null ? Icons.bookmark_add_outlined : Icons.bookmark),
                        label: Text(saved == null ? '存入占卦紀錄（分類、組別、標籤）' : '已存入占卦紀錄（點此修改）'),
                        onPressed: () async {
                          final reading = ziguaRead(ziguaChart(cast!, widget.chartSchool), cast!, cast!['school'] as String, snap.data!);
                          final now = DateTime.now();
                          final base = saved ??
                              ziguaRecordOf(cast!, reading, castQuestion, now.toUtc().toIso8601String(),
                                  'div-${now.microsecondsSinceEpoch}');
                          final r = await DivinationSaveDialog.show(context, widget.store!, base, isEdit: saved != null);
                          if (r == null) return;
                          await widget.store!.saveRecord(r, remindDays: takeDivinationRemind(r));
                          if (mounted) setState(() => saved = r);
                        },
                      ),
              ),
          ],
        ]),
      ),
    );
  }
}
