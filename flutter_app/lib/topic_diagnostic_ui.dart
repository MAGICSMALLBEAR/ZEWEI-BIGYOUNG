// flutter_app/lib/topic_diagnostic_ui.dart
// 一鍵主題式診斷報告介面（感情／事業／財運走勢與化解方案）
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'dark_adapt.dart';
import 'display_names.dart';
import 'kb.dart';
import 'lecture_pages.dart';
import 'topics.dart' as tp;
import 'ziwei.dart' as zw;

/// 主題式診斷報告專屬 BottomSheet 介面
class TopicDiagnosticSheet extends StatefulWidget {
  const TopicDiagnosticSheet({
    super.key,
    required this.chart,
    required this.overlayYear,
    required this.currentTopicId,
    required this.topicsData,
    required this.patternsData,
    required this.kb,
    required this.onExportText,
    required this.onSavePdf,
    required this.onSharePdf,
    this.lectureTiles,
    this.practice = const [],
    this.palaceExtras,
  });

  final zw.Chart chart;
  final int overlayYear;
  final String currentTopicId;
  final Map<String, dynamic> topicsData;
  final Map<String, dynamic> patternsData;
  final Kb kb;
  final void Function(tp.TopicReport report) onExportText;
  final void Function(tp.TopicReport report) onSavePdf;
  final void Function(tp.TopicReport report) onSharePdf;

  /// 依主題回傳「吳明光延伸觀看」課程連結（可點選跳播）；沒有就不顯示
  final List<Widget> Function(String topicId)? lectureTiles;

  /// 簡少年 ch11-26 實戰提示（teachers.json 的 practice 條目），依 topics 欄位對應主題
  final List<Map<String, dynamic>> practice;

  /// 主題宮（最上層）的宮位四面與時間疊盤摘要（由主畫面組，與宮位面板同一套）；month 是流月尺度選的月
  final List<Widget> Function(tp.TopicReport report, int month)? palaceExtras;

  static void show(
    BuildContext context, {
    required zw.Chart chart,
    required int overlayYear,
    required String initialTopicId,
    required Map<String, dynamic> topicsData,
    required Map<String, dynamic> patternsData,
    required Kb kb,
    required void Function(tp.TopicReport report) onExportText,
    required void Function(tp.TopicReport report) onSavePdf,
    required void Function(tp.TopicReport report) onSharePdf,
    List<Widget> Function(String topicId)? lectureTiles,
    List<Map<String, dynamic>> practice = const [],
    List<Widget> Function(tp.TopicReport report, int month)? palaceExtras,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => TopicDiagnosticSheet(
        chart: chart,
        overlayYear: overlayYear,
        currentTopicId: initialTopicId,
        topicsData: topicsData,
        patternsData: patternsData,
        kb: kb,
        onExportText: onExportText,
        onSavePdf: onSavePdf,
        onSharePdf: onSharePdf,
        lectureTiles: lectureTiles,
        practice: practice,
        palaceExtras: palaceExtras,
      ),
    );
  }

  @override
  State<TopicDiagnosticSheet> createState() => _TopicDiagnosticSheetState();
}

class _TopicDiagnosticSheetState extends State<TopicDiagnosticSheet> {
  late String _activeTopicId;

  /// 時間層：流年（今年）、大限（這十年）、流月（這個月）
  String _scope = '流年';
  late int _month;

  @override
  void initState() {
    super.initState();
    _activeTopicId = widget.currentTopicId;
    // 流月預設：看的是今年就用本月（農曆），否則正月
    final now = DateTime.now();
    final lunar = zw.toLunar(now.year, now.month, now.day);
    _month = lunar.year == widget.overlayYear ? lunar.month : 1;
  }

  Widget _scopeBar(bool isDark) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
        child: Row(children: [
          Expanded(
            child: SegmentedButton<String>(
              key: const ValueKey('topic-scope'),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: '流年', label: Text('流年')),
                ButtonSegment(value: '大限', label: Text('大限')),
                ButtonSegment(value: '流月', label: Text('流月')),
              ],
              selected: {_scope},
              onSelectionChanged: (v) => setState(() => _scope = v.first),
            ),
          ),
          if (_scope == '流月') ...[
            const SizedBox(width: 8),
            DropdownButton<int>(
              key: const ValueKey('topic-month'),
              value: _month,
              items: [
                for (var m = 1; m <= 12; m++) DropdownMenuItem(value: m, child: Text('$m月')),
              ],
              onChanged: (v) => setState(() => _month = v!),
            ),
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final report = tp.topicReport(
      widget.chart,
      widget.overlayYear,
      _activeTopicId,
      widget.topicsData,
      widget.patternsData,
      scope: _scope,
      month: _month,
    );

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topicsList = (widget.topicsData['topics'] as List).cast<Map<String, dynamic>>();

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollController) {
        // 用 Material 當底（不是有底色的 Container），裡面 ListTile／ExpansionTile 的點擊水波紋才看得到
        return Material(
          color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAF8F4),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          clipBehavior: Clip.antiAlias,
          elevation: 8,
          shadowColor: Colors.black54,
          child: Column(
            children: [
              // 頂部拖曳把手
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // 主題快捷切換 Tab 列
              SizedBox(
                height: 46,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  itemCount: topicsList.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (ctx, idx) {
                    final t = topicsList[idx];
                    final tid = t['id'] as String;
                    final isSel = tid == _activeTopicId;
                    return ChoiceChip(
                      label: Text('${_topicEmoji(tid)} ${t['title'] as String}'),
                      selected: isSel,
                      selectedColor: isDark ? const Color(0xFFC49A6C) : const Color(0xFF2C3E50),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                        color: isSel ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF33302B)),
                      ),
                      onSelected: (val) {
                        if (val) setState(() => _activeTopicId = tid);
                      },
                    );
                  },
                ),
              ),

              _scopeBar(isDark),

              const Divider(height: 1),

              // 內容可捲動區域
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    // 1. 綜合診斷指標儀表盤卡片
                    _buildDiagnosticHeader(report, isDark),

                    const SizedBox(height: 16),

                    // 2. 匯出與複製操作列
                    _buildActionToolbar(report, isDark),

                    const SizedBox(height: 16),

                    // 3. 三步走勢推論路徑
                    _buildThreeStepsSection(report, isDark),

                    const SizedBox(height: 16),

                    // 4. 關鍵引動判斷式清單
                    _buildRulesSection(report, isDark),

                    // 4b. 主題宮的三方四正・夾宮・暗合與時間疊盤
                    ...?widget.palaceExtras?.call(report, _month),

                    const SizedBox(height: 16),

                    // 5. 大耕老師與簡少年落地實踐化解錦囊
                    _buildRemediesSection(report, isDark),

                    if (report.notes.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      _buildNotesSection(report, isDark),
                    ],

                    // 6. 各宮評分、要素與聯動宮位
                    const SizedBox(height: 16),
                    _buildScoresSection(report, isDark),

                    // 7. 簡少年實戰提示、吳明光延伸觀看
                    ..._buildPracticeSection(),
                    ..._buildLectureSection(),

                    const SizedBox(height: 12),
                    Text(
                      report.teaching,
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? Colors.white38 : const Color(0xFF8A8378),
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// 診斷指標卡片
  Widget _buildDiagnosticHeader(tp.TopicReport r, bool isDark) {
    final mainP = r.palaces.first;
    final goodSc = r.directions.contains('吉') ? mainP.good.score : 0;
    final badSc = mainP.bad.score;
    final total = (goodSc + badSc).clamp(1, 8);
    final goodPct = ((goodSc / total) * 100).round();

    Color badgeColor = dk(const Color(0xFFF57F17));
    String badgeText = '🟡 吉凶交雜 · 審慎而行';
    if (goodSc >= 3 && goodSc > badSc) {
      badgeColor = dk(const Color(0xFF2E7D32));
      badgeText = '🟢 機遇大吉 · 積極開拓';
    } else if (badSc >= 3 && badSc > goodSc) {
      badgeColor = dk(const Color(0xFFC62828));
      badgeText = '🔴 警戒防守 · 避坑化煞';
    } else if (goodSc == 0 && badSc == 0) {
      badgeColor = dk(const Color(0xFF1565C0));
      badgeText = '⚖️ 平穩蓄力 · 謀定後動';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF2C3440), const Color(0xFF1E242C)]
              : [const Color(0xFF2C3E50), const Color(0xFF1A252F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${r.title}主題診斷報告',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: dk(Colors.white),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: dk(Colors.white)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            zw.PalaceNaming.text('${tp.scopeHeading(r)}｜${tp.scopeQuestion(r)}'),
            style: TextStyle(fontSize: 12, color: dk(Colors.white70)),
          ),
          const SizedBox(height: 10),
          Text(
            zw.PalaceNaming.text(r.verdict),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.5,
              color: dk(Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          // 雙色比例進度條
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 6,
              child: LinearProgressIndicator(
                value: goodPct / 100,
                backgroundColor: dk(const Color(0xFFE53935)),
                valueColor: AlwaysStoppedAnimation<Color>(dk(const Color(0xFF4CAF50))),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('吉象指數 $goodPct% ($goodSc/4)', style: TextStyle(fontSize: 11, color: dk(Colors.white70))),
              Text('風險指數 ${100 - goodPct}% ($badSc/4)', style: TextStyle(fontSize: 11, color: dk(Colors.white70))),
            ],
          ),
        ],
      ),
    );
  }

  /// 快捷操作列
  Widget _buildActionToolbar(tp.TopicReport r, bool isDark) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.copy, size: 15),
            label: const Text('複製診斷報告'),
            style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: () => _copyReportText(r),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.text_snippet_outlined, size: 15),
            label: const Text('匯出文字'),
            style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: () => widget.onExportText(r),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
            label: const Text('儲存 PDF'),
            style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: () => widget.onSavePdf(r),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            icon: const Icon(Icons.share, size: 15),
            label: const Text('分享 PDF'),
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              backgroundColor: isDark ? const Color(0xFFC49A6C) : const Color(0xFF14508C),
            ),
            onPressed: () => widget.onSharePdf(r),
          ),
        ],
      ),
    );
  }

  /// 三步走勢推論路徑
  Widget _buildThreeStepsSection(tp.TopicReport r, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${const ['', '一', '兩', '三', '四'][r.palaces.first.steps.length.clamp(0, 4)]}步走勢推論路徑（簡少年：由近而遠 ${r.palaces.first.steps.map((s) => s.layer).join('→')}）',
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        for (final p in r.palaces)
          for (final (k, s) in p.steps.indexed)
            _buildStepCard(s, p.name, isDark, k),
      ],
    );
  }

  Widget _buildStepCard(tp.Step s, String palaceName, bool isDark, [int order = 0]) {
    const no = ['①', '②', '③', '④'];
    final layerTitle = '${no[order.clamp(0, 3)]} ${switch (s.layer) {
      '流月' => '流月重點（這個月的顯象）',
      '流年' => '流年應期焦點（當前顯象）',
      '大限' => '大限十年大運（環境背景）',
      _ => '本命先天根基（性格盲點）',
    }}';

    final stars = s.mainStars.isNotEmpty
        ? s.mainStars.map((m) => '$m${DisplayNames.name('brightness', s.brightness[m] ?? '')}').join('、')
        : '空宮（借對宮 ${s.borrowed.join('、')}）';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF282828) : Colors.white,
        border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFE9ECEF)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  layerTitle,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${s.layer}${zw.pn(palaceName)}（${s.zhi}）',
                style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '坐守星曜：$stars',
            style: const TextStyle(fontSize: 12, height: 1.4),
          ),
          if (s.hua.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('四化引動：${s.hua.join('、')}',
                style: TextStyle(fontSize: 12, color: dk(const Color(0xFFC0392B)), fontWeight: FontWeight.w600)),
          ],
          if (s.good.isNotEmpty || s.bad.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              children: [
                if (s.good.isNotEmpty)
                  Text('吉：${s.good.join('、')}　',
                      style: TextStyle(fontSize: 11, color: dk(const Color(0xFF2E7D32)))),
                if (s.bad.isNotEmpty)
                  Text('凶：${s.bad.join('、')}',
                      style: TextStyle(fontSize: 11, color: dk(const Color(0xFFC62828)))),
              ],
            ),
          ],
          if (s.patterns.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '格局觸發：${s.patterns.map((x) => '${x.$1}（${x.$2}）').join('、')}',
              style: TextStyle(fontSize: 11, color: dk(const Color(0xFFB3862C)), fontWeight: FontWeight.w600),
            ),
          ],
          for (final m in s.mainStars.isNotEmpty ? s.mainStars : s.borrowed)
            if (widget.kb.starPalace(m, palaceName) case final e?)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(zw.PalaceNaming.text('$m：${e.summary}'),
                    style: TextStyle(fontSize: 11, height: 1.5, color: isDark ? Colors.white60 : const Color(0xFF5D574F))),
              ),
        ],
      ),
    );
  }

  /// 各宮凶吉分數、要素與聯動宮位
  Widget _buildScoresSection(tp.TopicReport r, bool isDark) {
    final muted = TextStyle(fontSize: 12, height: 1.6, color: isDark ? Colors.white70 : const Color(0xFF5D574F));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('各宮評分與聯動', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        for (final p in r.palaces) ...[
          Text('${zw.pn(p.name)}　凶 ${p.bad.score}/4${r.directions.contains('吉') ? '　吉 ${p.good.score}/4' : ''}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          for (final f in p.factors.where((f) => f.found.isNotEmpty))
            Text('${f.label}：${f.found.join('、')}', style: muted),
        ],
        for (final x in r.related)
          Text(
              '聯動 ${r.scope}${zw.pn(x.name)}（${zw.zhiChars[x.index]}）凶 ${x.bad}/4 吉 ${x.good}/4'
              '${x.found != null && x.found!.isNotEmpty ? '　${x.found!.join('、')}' : ''}',
              style: muted),
      ],
    );
  }

  List<Widget> _buildPracticeSection() {
    final items = widget.practice
        .where((e) => (e['topics'] as List? ?? const []).contains(_activeTopicId))
        .toList();
    if (items.isEmpty) return const [];
    return [
      const Padding(
        padding: EdgeInsets.only(top: 16, bottom: 4),
        child: Text('簡少年實戰提示', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ),
      for (final e in items)
        ExpansionTile(
          key: ValueKey('practice-${e['id']}'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: Text('${e['code']}　${e['title']}', style: const TextStyle(fontSize: 13)),
          subtitle: Text('${e['chapter']}', style: const TextStyle(fontSize: 11)),
          children: [
            for (final line in (e['text'] as List).cast<String>())
              Text(line, style: const TextStyle(fontSize: 12, height: 1.6)),
            SourceLinks(source: e['source'] as Map),
          ],
        ),
    ];
  }

  List<Widget> _buildLectureSection() {
    final tiles = widget.lectureTiles?.call(_activeTopicId) ?? const <Widget>[];
    if (tiles.isEmpty) return const [];
    return [
      const Padding(
        padding: EdgeInsets.only(top: 16, bottom: 4),
        child: Text('吳明光延伸觀看', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
      ),
      ...tiles,
    ];
  }

  /// 關鍵引動判斷式清單
  Widget _buildRulesSection(tp.TopicReport r, bool isDark) {
    final rows = <String>[];
    for (final p in r.palaces) {
      for (var k = 1; k <= 2; k++) {
        if (p.bad.rules[k].ok) rows.add('✓ ${p.bad.rules[k].rule}：${p.bad.rules[k].detail}');
      }
      for (final (tc, label) in [(p.bad, '凶'), (p.good, '吉')]) {
        if (r.directions.contains(label)) {
          for (final k in const [0, 3]) {
            if (tc.rules[k].ok) rows.add('✓ $label・${tc.rules[k].rule}：${tc.rules[k].detail}');
          }
        }
      }
    }

    if (rows.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('關鍵引動判斷式', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF252525) : const Color(0xFFF4F1EA),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(row, style: const TextStyle(fontSize: 12, height: 1.5)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// 大耕老師與簡少年落地實踐化解錦囊
  Widget _buildRemediesSection(tp.TopicReport r, bool isDark) {
    final allRemedies = <tp.Remedy>[
      for (final p in r.palaces) ...p.remedies,
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF332B1A) : const Color(0xFFFFF8E1),
        border: Border(left: BorderSide(color: dk(const Color(0xFFFFB300)), width: 4)),
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, size: 16, color: dk(const Color(0xFFFFA000))),
              const SizedBox(width: 6),
              Text(
                '大耕老師與簡少年落地化解錦囊',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: dk(const Color(0xFFFFA000))),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (allRemedies.isNotEmpty) ...[
            for (final rm in allRemedies) ...[
              Text(
                '${rm.layer}${rm.star}化忌解厄指引：',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: dk(const Color(0xFFD32F2F))),
              ),
              const SizedBox(height: 4),
              for (final e in rm.entries) ...[
                Text(
                  '${e['teacher']}${e['issues'] == null ? '' : '［${(e['issues'] as List).cast<String>().join('、')}］'}：'
                  '${(e['text'] as List).cast<String>().join('；')}',
                  style: const TextStyle(fontSize: 12, height: 1.6),
                ),
                const SizedBox(height: 4),
              ],
              const SizedBox(height: 6),
            ],
          ] else ...[
            const Text(
              '此主題在今年無直接化忌反沖，屬於平順或順境期。宜把握當前良機積極拓展，同時未雨綢繆、嚴控開支與健康作息，讓好運長久延續！',
              style: TextStyle(fontSize: 12, height: 1.6),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNotesSection(tp.TopicReport r, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF252525) : const Color(0xFFF3EFE7),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final n in r.notes)
            Text(zw.PalaceNaming.text(n), style: const TextStyle(fontSize: 12, height: 1.6)),
        ],
      ),
    );
  }

  void _copyReportText(tp.TopicReport r) {
    final sb = StringBuffer();
    sb.writeln('【${r.title}主題診斷報告】');
    sb.writeln('時間：${tp.scopeHeading(r)}');
    sb.writeln('問事：${r.question}');
    sb.writeln('結論：${r.verdict}\n');

    for (final p in r.palaces) {
      sb.writeln('【${zw.pn(p.name)}】');
      for (final s in p.steps) {
        final stars = s.mainStars.isNotEmpty ? s.mainStars.join('、') : '空宮';
        sb.writeln('${s.layer}：$stars（四化：${s.hua.isEmpty ? '無' : s.hua.join('、')}）');
      }
      sb.writeln();
    }

    Clipboard.setData(ClipboardData(text: zw.PalaceNaming.text(sb.toString())));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已複製診斷報告至剪貼簿！'), duration: Duration(seconds: 2)),
    );
  }

  static String _topicEmoji(String id) {
    return switch (id) {
      'love' => '❤️',
      'career' => '💼',
      'wealth' => '💰',
      'health' => '🏥',
      'family' => '👨‍👩‍👧',
      'social' => '🤝',
      'mind' => '🧘',
      'travel' => '✈️',
      'home' => '🏠',
      'children' => '👶',
      'study' => '📚',
      'documents' => '📝',
      'partner' => '🤝',
      'safety' => '🛡️',
      _ => '✨',
    };
  }
}
