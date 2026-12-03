/// 紫微百科與驗證核心邏輯（對應 mobile/encyclopedia.js）
library;

import 'dart:convert';

import 'palace_tools.dart';
import 'patterns.dart' as pt;
import 'research_tools.dart';
import 'shensha.dart' as ss;
import 'study_marks.dart';
import 'ziwei.dart' as zw;

const String classicBookKey = 'classic-patterns';
const String theoryNotePrefix = 'theory-note:';
const List<String> theoryVerdicts = ['待驗證', '高度應驗', '部分應驗', '多有例外'];

class IntroSection {
  const IntroSection(this.id, this.title, this.subtitle, this.coreFormula, this.previewNote);
  final String id, title, subtitle, coreFormula, previewNote;
}

const List<IntroSection> introSections = [
  IntroSection('palaces12', '十二宮', '逆時針排布',
      '命→兄→夫→子→財→疾→遷→友→官→田→福→父（地支固定，命宮隨生月時辰移動）。',
      '從命宮起逆時針依序排列十二宮；第二階段將支援點擊任意地支格即時旋轉試算。'),
  IntroSection('ming_shen', '命宮身宮', '命主・身主',
      '寅宮起正月順數至生月，從該宮起子時逆數至生時得命宮、順數至生時得身宮。',
      '命宮看先天性格與格局，身宮看後天發展重心與行事傾向（與命同宮或落福、官、遷、財、夫）。'),
  IntroSection('palace_gans', '宮干', '五虎遁起宮干',
      '甲己之年丙作首，乙庚之歲戊為頭，丙辛必定尋庚起，丁壬壬位順行流，戊癸甲寅好追求。',
      '由生年天干推得寅宮天干後順排十二宮，為各宮宮干飛星四化（祿權科忌）的起點。'),
  IntroSection('wuxing_ju', '五行局', '納音起局數',
      '依命宮干支六十甲子納音定水二、木三、金四、土五、火六局。',
      '五行局數決定紫微星安星算法與大限起運歲數（2～6 歲起第一大限）。'),
  IntroSection('ziwei_star', '紫微星', '定北斗樞紐',
      '依農曆生日與五行局數求商數餘數，定出紫微星落宮。',
      '紫微星落定後，天府星按斜對軸線推算而出，十四主星骨架隨之展開。'),
  IntroSection('main14', '十四主星', '紫微・天府兩星系',
      '紫微星系逆行：紫、機、△、陽、武、同、△△、廉；天府星系順行：府、陰、貪、巨、相、梁、殺、△△△、破。',
      '涵蓋開創、領導、支援與合作四類星情特質，是南派論斷星情的核心。'),
  IntroSection('sihua', '四化', '祿・權・科・忌',
      '生年四化看先天課題，大限流年看行運引動，宮干飛化與自化看宮位因果。',
      '十天干各引動四顆主輔星化祿（緣／財）、化權（掌／衝）、化科（名／解）、化忌（執／結）。'),
  IntroSection('shensha12', '十二神', '長生・太歲・將前',
      '包含博士十二神、長生十二神、歲建十二神與將前十二神。',
      '輔助補充宮位盛衰節奏與流年細微應象。'),
];

class SouthNorthSystemRow {
  const SouthNorthSystemRow(this.aspect, this.south, this.north);
  final String aspect, south, north;
}

const List<SouthNorthSystemRow> southNorthSystemTable = [
  SouthNorthSystemRow('論斷核心', '三方四正：星曜組合與格局', '祿權科忌：生年四化、自化、飛宮'),
  SouthNorthSystemRow('用星', '百餘顆：十四主星、六吉六煞、祿存、天馬、雜曜神煞', '約 18 顆：十四主星加輔弼昌曲（亦有只用 15 顆）'),
  SouthNorthSystemRow('亮度與雜曜', '重視：廟旺利陷與雜曜細微意象', '不著重：不重亮度與多數雜曜'),
];

const List<(String title, String body)> southNorthDetailCompare = [
  ('論斷方式', '南派以單一宮位及其三方四正為範圍，從星曜組合與亮度判讀宮位的狀態；北派著重宮位之間的四化往來，藉以追溯事件的前因後果。'),
  ('四化的運用', '南派以生年四化為主，觀察化在哪一顆星、落在哪一宮；北派除生年四化外，另看各宮宮干所飛出的四化落入何宮，以及化回本宮的自化。'),
  ('身宮與來因宮', '南派重視身宮所落的宮位；北派重視來因宮所落的宮位。'),
  ('格局與星情', '南派重視格局（殺破狼、紫府朝垣、機月同梁格等）並重視星曜特性；北派以四化為優先，重視自化的離心與向心，並以星性作為輔助。'),
  ('常用術語', '南派：三方四正、會照、夾宮、廟旺利陷、身宮。\n北派：宮干飛化、自化、離心、向心、來因宮。'),
];

class FactionMapItem {
  const FactionMapItem(this.group, this.name, this.focus, this.notes);
  final String group, name, focus, notes;
}

const List<FactionMapItem> southNorthSchoolMap = [
  FactionMapItem('南派', '三合古派（全書傳統）', '星情廟旺・經典古格', '依《紫微斗數全書》《全集》判斷三方四正與古書成敗格局。'),
  FactionMapItem('南派', '中州派', '六十星系・借星互涉', '重視空宮借星、對宮互涉與星曜性質在不同宮垣的微妙轉化。'),
  FactionMapItem('北派', '飛星紫微', '宮干飛化・祿追忌轉', '以十二宮飛化、三代疊盤與沖照追蹤吉凶應期。'),
  FactionMapItem('北派', '欽天四化', '來因宮・自化平衡', '強調來因宮體用、向心與離心自化及星曜男女陰陽。'),
  FactionMapItem('合參', '現代綜合實戰派', '南派定性・北派應期', '先以三合與格局定命盤體質，再以飛星四化追蹤流年流月引動點。'),
];

class CommonClassicBook {
  const CommonClassicBook(this.chapterId, this.title, this.era, this.desc);
  final String chapterId, title, era, desc;
}

const List<CommonClassicBook> commonClassicBooks = [
  CommonClassicBook('taiwei', '《紫微斗數全書》卷一〈太微賦〉', '明清傳本', '總論星曜吉凶與夾破要訣，共 11 格。'),
  CommonClassicBook('zhuxing_wenda', '《紫微斗數全書》卷一〈諸星問答論〉', '明清傳本', '闡述祿馬、天相印星與四化宜忌，共 2 格。'),
  CommonClassicBook('gusui', '《紫微斗數全書》卷二〈骨髓賦〉', '明清傳本', '紫微經典格局總匯，收錄 37 格成敗要訣。'),
  CommonClassicBook('ding_gui', '《紫微斗數全書》卷二〈定富／貴／貧賤局〉', '明清傳本', '依富貴貧賤分類詳論吉凶夾格，合計 20 格。'),
  CommonClassicBook('quanshu_5', '《紫微斗數全書》卷五', '明清傳本', '詳述十四主星廟陷與諸多夾命格，共 22 格。'),
  CommonClassicBook('quanji', '《紫微斗數全集》古歌', '傳世歌訣', '收錄〈文星拱命〉等口訣歌賦。'),
];

class ClassicalChapter {
  const ClassicalChapter({
    required this.id,
    required this.short,
    required this.title,
    required this.count,
  });
  final String id, short, title;
  final int count;

  factory ClassicalChapter.fromJson(Map<String, dynamic> j) => ClassicalChapter(
        id: j['id'] as String,
        short: j['short'] as String,
        title: j['title'] as String,
        count: (j['count'] as num).toInt(),
      );
}

class ClassicTableMeta {
  const ClassicTableMeta({
    required this.table,
    required this.no,
    required this.strictStatus,
    required this.unit,
    required this.note,
    this.geometryWhy,
  });

  final String table, strictStatus, unit, note;
  final int no;
  final String? geometryWhy;

  factory ClassicTableMeta.fromJson(Map<String, dynamic> j) => ClassicTableMeta(
        table: (j['table'] ?? '') as String,
        no: (j['no'] as num).toInt(),
        strictStatus: (j['strictStatus'] ?? 'derivable') as String,
        unit: (j['unit'] ?? '本命') as String,
        note: (j['note'] ?? '') as String,
        geometryWhy: j['geometryWhy'] as String?,
      );
}

class ClassicalPattern {
  const ClassicalPattern({
    required this.index,
    required this.id,
    required this.name,
    required this.chapter,
    required this.kind,
    required this.stars,
    required this.original,
    required this.plain,
    required this.condition,
    required this.mastersView,
    this.patternId,
    this.rule,
    this.classicTable,
    this.sourceRef,
  });

  final int index;
  final String id, name, chapter, kind, original, plain, condition, mastersView;
  final List<String> stars;
  final String? patternId;
  final Map<String, dynamic>? rule;
  final ClassicTableMeta? classicTable;
  final String? sourceRef;

  factory ClassicalPattern.fromJson(Map<String, dynamic> j) => ClassicalPattern(
        index: (j['index'] as num).toInt(),
        id: j['id'] as String,
        name: j['name'] as String,
        chapter: j['chapter'] as String,
        kind: j['kind'] as String,
        stars: [for (final s in (j['stars'] as List? ?? const [])) s.toString()],
        original: (j['original'] ?? '') as String,
        plain: (j['plain'] ?? '') as String,
        condition: (j['condition'] ?? '') as String,
        mastersView: (j['mastersView'] ?? '') as String,
        patternId: j['patternId'] as String?,
        rule: j['rule'] is Map ? Map<String, dynamic>.from(j['rule'] as Map) : null,
        classicTable: j['classicTable'] is Map
            ? ClassicTableMeta.fromJson(Map<String, dynamic>.from(j['classicTable'] as Map))
            : null,
        sourceRef: j['sourceRef'] as String?,
      );
}

typedef PatternGroup = ({
  String key,
  String label,
  String shortLabel,
  List<ClassicalPattern> patterns,
});

class EncyclopediaData {
  EncyclopediaData({required this.chapters, required this.patterns})
      : _byId = {for (final p in patterns) p.id: p},
        _byIndex = {for (final p in patterns) p.index: p},
        _chById = {for (final c in chapters) c.id: c};

  final List<ClassicalChapter> chapters;
  final List<ClassicalPattern> patterns;
  final Map<String, ClassicalPattern> _byId;
  final Map<int, ClassicalPattern> _byIndex;
  final Map<String, ClassicalChapter> _chById;

  static EncyclopediaData fromJsonString(String raw) =>
      fromJson(jsonDecode(raw) as Map<String, dynamic>);

  static EncyclopediaData fromJson(Map<String, dynamic> raw) => EncyclopediaData(
        chapters: [
          for (final c in (raw['chapters'] as List))
            ClassicalChapter.fromJson(Map<String, dynamic>.from(c as Map))
        ],
        patterns: [
          for (final p in (raw['patterns'] as List))
            ClassicalPattern.fromJson(Map<String, dynamic>.from(p as Map))
        ],
      );

  ClassicalPattern? byId(String id) => _byId[id];
  ClassicalPattern? byIndex(int index) => _byIndex[index];
  ClassicalChapter? chapterOf(String id) => _chById[id];

  List<ClassicalPattern> search(String query) {
    final tokens = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return patterns;
    return [
      for (final p in patterns)
        if (_matches(p, tokens)) p,
    ];
  }

  bool _matches(ClassicalPattern p, List<String> tokens) {
    final ch = _chById[p.chapter];
    final hay = [
      p.name,
      p.kind,
      ch?.title ?? '',
      ch?.short ?? '',
      ...p.stars,
      p.original,
      p.plain,
      p.condition,
      p.mastersView,
    ].join(' ').toLowerCase();
    return tokens.every(hay.contains);
  }

  List<PatternGroup> groupByChapter([String query = '']) {
    final items = search(query);
    return [
      for (final c in chapters)
        if (items.where((p) => p.chapter == c.id).toList() case final list when list.isNotEmpty)
          (key: c.id, label: c.title, shortLabel: c.short, patterns: list),
    ];
  }

  List<PatternGroup> groupByStar([String query = '']) {
    final items = search(query);
    final out = <PatternGroup>[];
    for (final s in zw.mainStars) {
      final list = [
        for (final p in items)
          if (p.stars.contains(s)) p,
      ];
      if (list.isNotEmpty) {
        out.add((key: s, label: '$s星系相關格局', shortLabel: s, patterns: list));
      }
    }
    final other = [
      for (final p in items)
        if (!p.stars.any(zw.mainStars.contains)) p,
    ];
    if (other.isNotEmpty) {
      out.add((key: '_other', label: '輔煞／四化／雜格', shortLabel: '輔煞雜格', patterns: other));
    }
    return out;
  }

  static const classicTableNames = ['定富局', '定貴局', '定貧賤局', '定雜局'];

  List<PatternGroup> groupByClassicTable([String query = '']) {
    final items = search(query).where((p) => p.classicTable != null).toList();
    return [
      for (final tbl in classicTableNames)
        if (items.where((p) => p.classicTable!.table == tbl).toList()
            case final list when list.isNotEmpty) ...[
          () {
            list.sort((a, b) => a.classicTable!.no.compareTo(b.classicTable!.no));
            return (
              key: 'tbl_$tbl',
              label: '卷一〈$tbl〉（${list.length} 格）',
              shortLabel: tbl,
              patterns: list,
            );
          }(),
        ],
    ];
  }
}

/// 穩定全文，供 StudyMarks.highlight 與 segments 使用
String patternFullText(ClassicalPattern p) =>
    '【古書原文】${p.original}\n\n【白話解析】${p.plain}\n\n【成格條件】${p.condition}\n\n【名家與現代觀點】${p.mastersView}';

List<MarkEntry> classicMarksFor(Map learning, int index) =>
    StudyMarks.marksOf(learning, classicBookKey, index);

List<({MarkEntry entry, ClassicalPattern? pattern})> allClassicMarks(
  Map learning,
  EncyclopediaData enc,
) =>
    [
      for (final e in StudyMarks.allMarks(learning))
        if (e.value['book'] == classicBookKey)
          (entry: e, pattern: enc.byIndex((e.value['page'] as num).toInt())),
    ];

class ClassicalMatchHit {
  const ClassicalMatchHit({
    required this.pattern,
    required this.palaceIndices,
    required this.palaceNames,
  });
  final ClassicalPattern pattern;
  final List<int> palaceIndices;
  final List<String> palaceNames;
}

/// 將古書格局集編譯為可供 PatternMatcher 使用的規則表（排除〈定雜局〉運限格）。
Map<String, dynamic> buildClassicalRuleDataset(
  EncyclopediaData enc,
  Map<String, dynamic>? basePatternsData,
) {
  final baseMap = <String, Map<String, dynamic>>{
    for (final raw in (basePatternsData?['patterns'] as List? ?? const []))
      (raw as Map)['id'] as String: Map<String, dynamic>.from(raw),
  };
  final synth = <Map<String, dynamic>>[];
  for (final cp in enc.patterns) {
    if (cp.classicTable?.unit == '運限') continue;
    Map<String, dynamic>? r;
    if (cp.patternId != null && baseMap.containsKey(cp.patternId)) {
      r = {
        ...baseMap[cp.patternId!]!,
        'id': cp.id,
        'name': cp.name,
        'kind': cp.kind,
        'reading': cp.plain,
      };
    } else if (cp.rule != null) {
      r = {
        ...cp.rule!,
        'id': cp.id,
        'name': cp.name,
        'kind': cp.kind,
        'reading': cp.plain,
        'source': const {'teacher': '古書格局'},
      };
    }
    if (r != null) synth.add(r);
  }
  return <String, dynamic>{
    'groups': basePatternsData?['groups'] ?? const <String, dynamic>{},
    'patterns': synth,
  };
}

List<ClassicalMatchHit> matchClassicalPatterns(
  zw.Chart chart,
  EncyclopediaData enc,
  Map<String, dynamic>? basePatternsData, {
  bool includeBorrowed = false,
}) {
  final data = buildClassicalRuleDataset(enc, basePatternsData);
  final rawHits = pt.findPatterns(chart, data, null, includeBorrowed);
  final byId = <String, List<int>>{};
  for (final h in rawHits) {
    byId.putIfAbsent(h.id, () => []).add(h.index);
  }
  return [
    for (final cp in enc.patterns)
      if (byId[cp.id] case final indices?)
        ClassicalMatchHit(
          pattern: cp,
          palaceIndices: indices,
          palaceNames: [
            for (final i in indices) '${zw.pn(chart.palaces[i].name)}(${chart.palaces[i].zhi})'
          ],
        ),
  ];
}

List<Map<String, dynamic>> linkTeacherEntries(
  ClassicalPattern p,
  List<Map<String, dynamic>> teachAll, {
  int limit = 6,
}) {
  if (teachAll.isEmpty) return const [];
  final mains = p.stars.where(zw.mainStars.contains).toSet();
  final starSet = mains.isNotEmpty ? mains : p.stars.toSet();
  final scored = <(int, Map<String, dynamic>)>[];
  for (final e in teachAll) {
    final title = (e['title'] ?? '').toString();
    final star = (e['star'] ?? '').toString();
    final stars = ((e['stars'] as List?) ?? const []).map((x) => x.toString()).toSet();
    final text = ((e['text'] as List?) ?? const []).join(' ');
    var score = 0;
    if (title.contains(p.name) || text.contains(p.name)) score += 10;
    if (star.isNotEmpty && starSet.contains(star)) score += 4;
    if (stars.any(starSet.contains)) score += 3;
    if (score >= 4) scored.add((score, e));
  }
  scored.sort((a, b) => b.$1.compareTo(a.$1));
  return [for (final s in scored.take(limit)) s.$2];
}

class SouthNorthSnapshot {
  const SouthNorthSnapshot({
    required this.chartSummary,
    required this.mingBrightnessSummary,
    required this.shenInfo,
    required this.sanfangSummary,
    required this.matchedClassics,
    required this.laiyinPalace,
    required this.laiyinDetailText,
    required this.natalHuaRows,
    required this.selfHuaRows,
    required this.mingFlyingRows,
    required this.synthesisComment,
  });

  final String chartSummary;
  final String mingBrightnessSummary;
  final String shenInfo;
  final String sanfangSummary;
  final List<ClassicalMatchHit> matchedClassics;
  final String laiyinPalace;
  final String laiyinDetailText;
  final List<String> natalHuaRows;
  final List<String> selfHuaRows;
  final List<String> mingFlyingRows;
  final String synthesisComment;
}

SouthNorthSnapshot analyzeSouthNorth(
  zw.Chart chart,
  EncyclopediaData enc,
  Map<String, dynamic>? basePatternsData,
) {
  final ming = chart.ming;
  final shen = chart.shen;
  String describe(zw.Palace p) {
    final mains = p.stars.where(zw.mainStars.contains).toList();
    if (mains.isEmpty) return '空宮（無正曜，借對宮）';
    return mains.map((s) {
      final b = p.brightness[s] ?? '';
      return b.isEmpty ? s : '$s($b)';
    }).join('、');
  }

  final szz = zw.sanfangSizheng(ming.index);
  final szzDesc = [
    for (final idx in szz.skip(1))
      '${zw.pn(chart.palaces[idx].name)}(${chart.palaces[idx].zhi})：${describe(chart.palaces[idx])}',
  ].join('；');

  final matched = matchClassicalPatterns(chart, enc, basePatternsData, includeBorrowed: true);
  final ly = laiyinDetail(chart);
  final natalHua = [
    for (final b in ly.birthStars) '生年化${b.$2} → ${b.$1}（${b.$3}）',
  ];
  final selfList = [
    for (final sh in selfHuaOf(chart))
      '${zw.pn(chart.palaces[sh.palace].name)} ${sh.star} ${sh.kind}自化${sh.hua}',
  ];
  final mingFly = [
    for (final m in flyingFrom(chart, ming.index))
      '命干${ming.gan}飛${m.star}化${m.hua} → ${zw.pn(chart.palaces[m.target].name)}${m.self ? '（自化）' : ''}',
  ];

  final lyLabel = '${zw.pn(ly.palaceName)}（${chart.palaces[ly.palace].gan}${chart.palaces[ly.palace].zhi}）';
  final synthesis =
      '南派先以${zw.pn(ming.name)}（${describe(ming)}）與三方四正鎖定先天體質，再參考${matched.isEmpty ? '星情組合' : '命中的${matched.take(3).map((e) => e.pattern.name).join('、')}'}；北派則從來因宮$lyLabel出發，順看生年四化與${selfList.length}處自化動態追蹤應期。';

  return SouthNorthSnapshot(
    chartSummary: '陽曆 ${chart.birthY}-${chart.birthM.toString().padLeft(2, '0')}-${chart.birthD.toString().padLeft(2, '0')} · ${chart.gender} · ${chart.bureau}',
    mingBrightnessSummary: '${zw.pn(ming.name)}(${ming.gan}${ming.zhi})：${describe(ming)}',
    shenInfo: '身宮落${zw.pn(shen.name)}(${shen.zhi})',
    sanfangSummary: szzDesc,
    matchedClassics: matched,
    laiyinPalace: lyLabel,
    laiyinDetailText: '${ly.meaning}\n${ly.tiYongSummary}',
    natalHuaRows: natalHua,
    selfHuaRows: selfList,
    mingFlyingRows: mingFly,
    synthesisComment: synthesis,
  );
}

class SampleChart {
  const SampleChart({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.chart,
    this.record,
    this.example,
  });

  final String id, title, subtitle;
  final zw.Chart chart;
  final Map<String, dynamic>? record;
  final Map<String, dynamic>? example;
}

List<SampleChart> examplesFromJson(
  List<Map<String, dynamic>> examples,
  zw.School school,
) {
  final out = <SampleChart>[];
  for (final ex in examples) {
    final dt = ex['dt'] as List?;
    final gender = (ex['gender'] ?? '男').toString();
    if (dt == null || dt.length < 5) continue;
    try {
      final y = (dt[0] as num).toInt();
      final m = (dt[1] as num).toInt();
      final d = (dt[2] as num).toInt();
      final h = (dt[3] as num).toInt();
      final mi = (dt[4] as num).toInt();
      final c = zw.chartFromSolar(y, m, d, h, mi, gender, school: school);
      out.add(SampleChart(
        id: (ex['id'] ?? '').toString(),
        title: (ex['title'] ?? '範例盤').toString(),
        subtitle:
            '$y-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')} '
            '${h.toString().padLeft(2, '0')}:${mi.toString().padLeft(2, '0')} $gender · ${ex['chapter'] ?? ''}',
        chart: c,
        example: ex,
      ));
    } catch (_) {}
  }
  return out;
}

List<SampleChart> recordsToSamples(
  List<Map<String, dynamic>> records,
  zw.Chart? Function(Map<String, dynamic>) chartOfRecord,
) {
  final out = <SampleChart>[];
  for (final r in records) {
    final c = chartOfRecord(r);
    if (c == null) continue;
    final name = (r['name'] ?? '').toString().trim();
    final dt = '${r['date']} ${r['time']} ${r['gender']}';
    out.add(SampleChart(
      id: LibraryDataId.identity(r),
      title: name.isNotEmpty ? name : dt,
      subtitle: '$dt${(r['category'] ?? '').toString().isNotEmpty ? ' · ${r['category']}' : ''}',
      chart: c,
      record: r,
    ));
  }
  return out;
}

class LibraryDataId {
  static String identity(Map<String, dynamic> r) =>
      r['id'] as String? ?? '${r['date']}|${r['time']}|${r['gender']}|${r['place'] ?? ''}';
}

class PatternStatRow {
  const PatternStatRow(this.pattern, this.count, this.total, this.matchedSamples);
  final ClassicalPattern pattern;
  final int count, total;
  final List<SampleChart> matchedSamples;
  double get ratio => total == 0 ? 0.0 : count / total;
}

List<PatternStatRow> patternFrequencyStats(
  List<SampleChart> samples,
  EncyclopediaData enc,
  Map<String, dynamic>? basePatternsData,
) {
  final byPid = <String, List<SampleChart>>{
    for (final p in enc.patterns) p.id: [],
  };
  for (final s in samples) {
    for (final hit in matchClassicalPatterns(s.chart, enc, basePatternsData)) {
      byPid[hit.pattern.id]?.add(s);
    }
  }
  final rows = [
    for (final p in enc.patterns)
      PatternStatRow(p, byPid[p.id]!.length, samples.length, byPid[p.id]!),
  ];
  rows.sort((a, b) =>
      b.count != a.count ? b.count - a.count : a.pattern.index - b.pattern.index);
  return rows;
}

class VerificationMatch {
  const VerificationMatch({
    required this.sample,
    required this.palaces,
    required this.events,
  });
  final SampleChart sample;
  final List<String> palaces;
  final List<Map<String, dynamic>> events;
}

class VerificationResult {
  const VerificationResult({
    required this.pattern,
    required this.totalSamples,
    required this.matches,
  });
  final ClassicalPattern pattern;
  final int totalSamples;
  final List<VerificationMatch> matches;
  int get matchedCount => matches.length;
  double get rate => totalSamples == 0 ? 0.0 : matchedCount / totalSamples;
}

VerificationResult verifyClassicalPattern(
  ClassicalPattern target,
  List<SampleChart> samples,
  EncyclopediaData enc,
  Map<String, dynamic>? basePatternsData,
  List<Map<String, dynamic>> allEvents,
) {
  final records = [
    for (final s in samples)
      if (s.record != null) s.record!,
  ];
  final matches = <VerificationMatch>[];
  for (final s in samples) {
    final hits = matchClassicalPatterns(s.chart, enc, basePatternsData);
    final match = hits.where((h) => h.pattern.id == target.id).firstOrNull;
    if (match == null) continue;
    final evs = <Map<String, dynamic>>[];
    if (s.record != null) {
      final owners = ResearchTools.owners(s.record!, records);
      for (final e in allEvents) {
        if (owners.contains(e['profile'])) evs.add(e);
      }
    }
    matches.add(VerificationMatch(
      sample: s,
      palaces: match.palaceNames,
      events: evs,
    ));
  }
  return VerificationResult(
    pattern: target,
    totalSamples: samples.length,
    matches: matches,
  );
}

String theoryNoteKey(String patternId) => '$theoryNotePrefix$patternId';

Map<String, dynamic>? readTheoryNote(Map learning, String patternId) {
  final raw = learning[theoryNoteKey(patternId)];
  if (raw is! Map) return null;
  if (raw['verdict'] is! String || raw['note'] is! String) return null;
  return Map<String, dynamic>.from(raw);
}

Map<String, dynamic> buildTheoryNoteValue(
  String patternId,
  String verdict,
  String note, {
  DateTime? now,
}) =>
    {
      'patternId': patternId,
      'verdict': theoryVerdicts.contains(verdict) ? verdict : theoryVerdicts.first,
      'note': note.trim(),
      'updatedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
    };

// ------------------------------------------------------------------ 〈定雜局〉8 格獨立運限判定

class DingZaHit {
  const DingZaHit({
    required this.no,
    required this.name,
    required this.note,
    required this.status,
    required this.unit,
    this.startAge,
    this.endAge,
    this.palaceIndex,
    this.palaceName,
    this.detail = '',
  });

  final int no;
  final String name, note, status, unit, detail;
  final int? startAge, endAge, palaceIndex;
  final String? palaceName;
}

/// 判一張命盤的《紫微斗數全書》卷一〈定雜局〉8 條運限格；不混入本命格列表。
List<DingZaHit> detectDingZa(zw.Chart chart, {int? age}) {
  const shaStars = {'擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'};
  const jiStars = {'左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬'};
  const muZhi = {zw.chou, zw.chen, zw.wei, zw.xu};

  final ssPos = ss.shenshaOf(chart, includeExtended: true);
  final kongSet = <int>{};
  for (final k in const ['旬空', '副旬空', '截空', '副截空']) {
    final idx = ssPos[k];
    if (idx != null) kongSet.add(idx);
  }
  for (final p in chart.palaces) {
    if (p.stars.contains('地空') || p.stars.contains('地劫')) kongSet.add(p.index);
  }

  bool isWeakPalace(int b) {
    final p = chart.palaces[b];
    final mains = p.stars.where(zw.mainStars.contains).toList();
    if (mains.isEmpty) return true;
    return mains.every((s) => p.brightness[s] == '陷');
  }

  bool isStrongPalace(int b) {
    final p = chart.palaces[b];
    return p.stars
        .where(zw.mainStars.contains)
        .any((s) => p.brightness[s] == '廟' || p.brightness[s] == '旺');
  }

  int jiCountIn(List<int> bs) {
    var n = 0;
    for (final b in bs) {
      final p = chart.palaces[b];
      for (final s in p.stars) {
        if (jiStars.contains(s)) n++;
        final mk = p.sihuaMarks[s];
        if (zw.mainStars.contains(s) && mk != null && mk != '忌') n++;
      }
    }
    return n;
  }

  int shaCountIn(List<int> bs) {
    var n = 0;
    for (final b in bs) {
      for (final s in chart.palaces[b].stars) {
        if (shaStars.contains(s)) n++;
      }
    }
    return n;
  }

  bool isXianHao(int b) =>
      isStrongPalace(b) &&
      jiCountIn(zw.sanfangSizheng(b)) >= 2 &&
      shaCountIn(zw.sanfangSizheng(b)) <= 1;

  bool hasLu(int b) {
    final p = chart.palaces[b];
    return p.stars.contains('祿存') || p.sihuaMarks.values.contains('祿');
  }

  final dxs = [
    for (final p in chart.palaces)
      if (p.decade != null) (start: p.decade![0], end: p.decade![1], idx: p.index),
  ]..sort((a, b) => a.start.compareTo(b.start));

  final out = <DingZaHit>[];
  void addHit(int no, String name, String note, String status, String unit,
      int start, int end, int b, [String detail = '']) {
    if (age != null) {
      final hit = unit == '大限' ? (age >= start && age <= end) : (age == start || age == end);
      if (!hit) return;
    }
    out.add(DingZaHit(
      no: no,
      name: name,
      note: note,
      status: status,
      unit: unit,
      startAge: start,
      endAge: end,
      palaceIndex: b,
      palaceName: '${zw.pn(chart.palaces[b].name)}(${chart.palaces[b].zhi})',
      detail: detail,
    ));
  }

  final mingWeak = isWeakPalace(chart.mingIndex);
  final shenWeak = isWeakPalace(chart.shenIndex);
  final mingHasMain = chart.palaces[chart.mingIndex].stars.any(zw.mainStars.contains);
  final mingHasSha = chart.palaces[chart.mingIndex].stars.any(shaStars.contains);

  // 1. 風雲際會：身命雖弱，二限逢祿馬是也
  if (mingWeak && shenWeak) {
    for (final dx in dxs) {
      final szz = zw.sanfangSizheng(dx.idx);
      if (szz.any(hasLu) && szz.any((b) => chart.palaces[b].stars.contains('天馬'))) {
        addHit(1, '風雲際會', '身命雖弱，二限逢祿馬是也', 'derivable', '大限', dx.start, dx.end, dx.idx);
      }
    }
  }
  // 2. 錦上添花：謂限破惡星而行吉地是也
  if (mingHasSha) {
    for (final dx in dxs) {
      if (isXianHao(dx.idx)) {
        addHit(2, '錦上添花', '謂限破惡星而行吉地是也', 'derivable', '大限', dx.start, dx.end, dx.idx);
      }
    }
  }
  // 3. 祿衰馬困：限逢七殺，祿馬空亡是也
  for (final dx in dxs) {
    if (chart.palaces[dx.idx].stars.contains('七殺')) {
      final szz = zw.sanfangSizheng(dx.idx);
      final luEmpty = szz.any((b) => hasLu(b) && kongSet.contains(b));
      final maEmpty = szz.any((b) => chart.palaces[b].stars.contains('天馬') && kongSet.contains(b));
      if (luEmpty || maEmpty) {
        addHit(3, '祿衰馬困', '限逢七殺，祿馬空亡是也', 'derivable', '大限', dx.start, dx.end, dx.idx);
      }
    }
  }
  // 4. 衣錦還鄉：少年不遂，四十後行墓運是也
  final earlyWeak = dxs.where((d) => d.end < 40).isNotEmpty &&
      dxs.where((d) => d.end < 40).every((d) => !isXianHao(d.idx));
  if (earlyWeak) {
    for (final dx in dxs.where((d) => d.start >= 40 && muZhi.contains(d.idx) && isStrongPalace(d.idx))) {
      addHit(4, '衣錦還鄉', '少年不遂，四十後行墓運是也', 'disputed', '大限', dx.start, dx.end, dx.idx);
    }
  }
  // 5. 步數無依：前限接後限，連綿不分是也
  for (var i = 0; i + 1 < dxs.length; i++) {
    final a = dxs[i], b = dxs[i + 1];
    if (!isXianHao(a.idx) && !isStrongPalace(a.idx) && !isXianHao(b.idx) && !isStrongPalace(b.idx)) {
      addHit(5, '步數無依', '前限接後限，連綿不分是也', 'disputed', '大限', a.start, b.end, b.idx,
          '第 ${a.start}–${a.end} 歲與第 ${b.start}–${b.end} 歲連續兩大限均偏弱');
    }
  }
  // 6. 水上駕星：一年好，一年不好是也
  String annualGrade(int vAge) {
    final b = (((chart.lunar.year + vAge - 1) - 4) % 12 + 12) % 12;
    final p = chart.palaces[b];
    final selfSha = p.stars.where(shaStars.contains).length;
    final selfJi = p.sihuaMarks.values.contains('忌');
    if (selfJi || selfSha >= 2) return 'xiong';
    final szz = zw.sanfangSizheng(b);
    if (szz.any(hasLu) || jiCountIn(szz) >= 2) return 'ji';
    return 'ping';
  }
  final maxAge = dxs.isEmpty ? 90 : dxs.last.end;
  for (var a = 1; a < maxAge; a++) {
    final g1 = annualGrade(a), g2 = annualGrade(a + 1);
    if ((g1 == 'ji' && g2 == 'xiong') || (g1 == 'xiong' && g2 == 'ji')) {
      final b2 = (((chart.lunar.year + a) - 4) % 12 + 12) % 12;
      addHit(6, '水上駕星', '一年好，一年不好是也', 'disputed', '流年', a, a + 1, b2,
          '虛歲 $a–${a + 1} 歲吉凶交替');
    }
  }
  // 7. 吉凶相伴：命有主星，限前則發，限衰不發是也
  if (mingHasMain) {
    for (final dx in dxs) {
      if (isXianHao(dx.idx)) {
        addHit(7, '吉凶相伴', '命有主星，限前則發，限衰不發是也', 'disputed', '大限', dx.start, dx.end, dx.idx);
      }
    }
  }
  // 8. 枯木逢春：謂命衰限好是也
  if (mingWeak) {
    for (final dx in dxs) {
      if (isXianHao(dx.idx)) {
        addHit(8, '枯木逢春', '謂命衰限好是也', 'derivable', '大限', dx.start, dx.end, dx.idx);
      }
    }
  }
  out.sort((a, b) => a.no != b.no ? a.no.compareTo(b.no) : (a.startAge ?? 0).compareTo(b.startAge ?? 0));
  return out;
}

// ------------------------------------------------------------------ 公有領域古籍原文庫

class ClassicalTextParagraph {
  const ClassicalTextParagraph({
    required this.id,
    required this.idx,
    required this.title,
    required this.text,
    required this.plain,
    required this.patternIds,
  });

  final String id, title, text, plain;
  final int idx;
  final List<String> patternIds;

  factory ClassicalTextParagraph.fromJson(Map<String, dynamic> j) => ClassicalTextParagraph(
        id: j['id'] as String,
        idx: (j['idx'] as num).toInt(),
        title: (j['title'] ?? '') as String,
        text: (j['text'] ?? '') as String,
        plain: (j['plain'] ?? '') as String,
        patternIds: [for (final p in (j['patternIds'] as List? ?? const [])) p.toString()],
      );
}

class ClassicalTextChapter {
  const ClassicalTextChapter({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.paragraphs,
  });

  final String id, title, subtitle;
  final List<ClassicalTextParagraph> paragraphs;

  factory ClassicalTextChapter.fromJson(Map<String, dynamic> j) => ClassicalTextChapter(
        id: j['id'] as String,
        title: j['title'] as String,
        subtitle: (j['subtitle'] ?? '') as String,
        paragraphs: [
          for (final p in (j['paragraphs'] as List? ?? const []))
            ClassicalTextParagraph.fromJson(Map<String, dynamic>.from(p as Map))
        ],
      );
}

class ClassicalTextBook {
  const ClassicalTextBook({
    required this.slug,
    required this.title,
    required this.dynasty,
    required this.author,
    required this.intro,
    required this.chapters,
  });

  final String slug, title, dynasty, author, intro;
  final List<ClassicalTextChapter> chapters;

  factory ClassicalTextBook.fromJson(Map<String, dynamic> j) => ClassicalTextBook(
        slug: j['slug'] as String,
        title: j['title'] as String,
        dynasty: (j['dynasty'] ?? '') as String,
        author: (j['author'] ?? '') as String,
        intro: (j['intro'] ?? '') as String,
        chapters: [
          for (final c in (j['chapters'] as List? ?? const []))
            ClassicalTextChapter.fromJson(Map<String, dynamic>.from(c as Map))
        ],
      );
}

class ClassicalTextsLibrary {
  ClassicalTextsLibrary(this.books);

  final List<ClassicalTextBook> books;

  static ClassicalTextsLibrary fromJsonString(String raw) =>
      fromJson(jsonDecode(raw) as Map<String, dynamic>);

  static ClassicalTextsLibrary fromJson(Map<String, dynamic> j) => ClassicalTextsLibrary([
        for (final b in (j['books'] as List? ?? const []))
          ClassicalTextBook.fromJson(Map<String, dynamic>.from(b as Map))
      ]);

  int get totalParagraphs => [
        for (final b in books)
          for (final c in b.chapters) c.paragraphs.length
      ].fold(0, (a, b) => a + b);

  ClassicalTextBook? bookBySlug(String slug) {
    for (final b in books) {
      if (b.slug == slug) return b;
    }
    return null;
  }
}

class ClassicalTextSearchHit {
  const ClassicalTextSearchHit({
    required this.book,
    required this.chapter,
    required this.paragraph,
  });

  final ClassicalTextBook book;
  final ClassicalTextChapter chapter;
  final ClassicalTextParagraph paragraph;
}

ClassicalTextSearchHit? findClassicalParagraph(ClassicalTextsLibrary lib, String paragraphId) {
  for (final b in lib.books) {
    for (final c in b.chapters) {
      for (final p in c.paragraphs) {
        if (p.id == paragraphId) {
          return ClassicalTextSearchHit(book: b, chapter: c, paragraph: p);
        }
      }
    }
  }
  return null;
}

List<ClassicalTextSearchHit> searchClassicalTexts(ClassicalTextsLibrary lib, String query) {
  final tokens = query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return const [];
  final out = <ClassicalTextSearchHit>[];
  for (final b in lib.books) {
    for (final c in b.chapters) {
      for (final p in c.paragraphs) {
        final hay = '${b.title} ${c.title} ${p.title} ${p.text} ${p.plain}'.toLowerCase();
        if (tokens.every(hay.contains)) {
          out.add(ClassicalTextSearchHit(book: b, chapter: c, paragraph: p));
        }
      }
    }
  }
  return out;
}
