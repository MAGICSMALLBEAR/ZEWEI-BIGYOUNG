// 中宮顯示內容：可選項目、順序、自訂文字（共用一段＋每張盤一段，可用 {代碼}）
import 'bazi.dart' as bz;
import 'extra.dart' as ex;
import 'palace_tools.dart';
import 'shensha.dart' as ss;
import 'ziwei.dart' as zw;

/// 可放在中宮的項目（順序即預設順序）
const centerItemLabels = <String, String>{
  'title': '標題「紫微斗數命盤」',
  'summary': '年干支・性別・五行局',
  'solar': '西曆生日',
  'lunar': '農曆生日',
  'pillars': '四柱',
  'nayin': '納音',
  'jieqi': '出生節氣',
  'baziTable': '八字四柱與十神（含藏干）',
  'qiyun': '八字起運',
  'strength': '日主強弱',
  'ming': '命宮・身宮',
  'mingzhu': '命主・身主',
  'laiyin': '來因宮',
  'annual': '流年（虛歲）',
  'decade': '大限',
  'small': '小限',
  'doujun': '斗君',
  'flow': '流月・流日・流時（有選才顯示）',
  'custom': '自訂文字',
  'layers': '運限層標籤',
  'hint': '「點此看…」提示',
};

/// 預設：與原本中宮相同
const defaultCenterOn = {
  'title', 'summary', 'solar', 'lunar', 'pillars', 'ming', 'annual', 'decade', 'custom', 'layers', 'hint', //
  'qiyun', 'strength',
};

class CenterItem {
  const CenterItem(this.id, this.on);
  final String id;
  final bool on;
  String get label => centerItemLabels[id]!;
  Map<String, dynamic> toJson() => {'id': id, 'on': on};
}

/// 讀設定 settings['centerLayout']：未知項目丟掉，缺的項目依預設補在最後
List<CenterItem> centerLayoutOf(Map<String, dynamic> settings) {
  final raw = settings['centerLayout'];
  final out = <CenterItem>[];
  final seen = <String>{};
  if (raw is List) {
    for (final e in raw) {
      if (e is Map && centerItemLabels.containsKey(e['id']) && seen.add(e['id'] as String)) {
        out.add(CenterItem(e['id'] as String, e['on'] == true));
      }
    }
  }
  for (final id in centerItemLabels.keys) {
    if (seen.add(id)) out.add(CenterItem(id, defaultCenterOn.contains(id)));
  }
  return out;
}

/// 自訂文字可用的代碼
const centerPlaceholders = <String, String>{
  '姓名': '命盤姓名（隱私遮罩時為「某君」）',
  '關係': '命盤關係',
  '分類': '命盤分類',
  '性別': '男／女',
  '年干支': '生年干支',
  '局數': '五行局',
  '命宮': '命宮地支',
  '身宮': '身宮所在宮名',
  '流年': '流年西元年',
  '流年干支': '流年干支',
  '虛歲': '流年虛歲',
  '大限': '目前大限歲數',
  '今天': '今天日期',
};

String expandCenterText(String template, Map<String, String> vars) =>
    template.replaceAllMapped(RegExp(r'\{([^{}]{1,8})\}'), (m) => vars[m.group(1)] ?? m.group(0)!);

/// 中宮一行：kind 決定樣式
/// bazi：八字表，value 以「／」分成天干十神、四柱、藏干十神三段（藏干十神以空白分柱）
enum CenterLineKind { title, summary, row, text, layers, hint, bazi }

class CenterLine {
  const CenterLine(this.kind, this.value, [this.label = '']);
  final CenterLineKind kind;
  final String label, value;
}

class CenterContext {
  const CenterContext({
    required this.chart,
    this.overlay,
    bool privacy = false,
    this.ageOnly = false,
    this.record = const {},
    this.sharedText = '',
    this.monthLabel,
    this.dayLabel,
    this.hourLabel,
    DateTime? today,
  })  : privacy = privacy || ageOnly,
        _today = today;

  final zw.Chart chart;
  final zw.Overlay? overlay;
  final bool privacy;

  /// 投影／上課模式「只顯示歲數」：生日與時間都不列，西曆一行改成虛歲（隱含隱私遮罩）。同 PWA prefs.js x.ageOnly
  final bool ageOnly;

  /// 目前載入的命盤紀錄（每張盤的文字在 record['centerNote']）
  final Map<String, dynamic> record;
  final String sharedText;
  final String? monthLabel, dayLabel, hourLabel;
  final DateTime? _today;

  Map<String, String> get vars {
    final c = chart, sv = overlay;
    final t = _today ?? DateTime.now();
    final name = (record['name'] as String? ?? '').trim();
    return {
      '姓名': privacy && name.isNotEmpty ? '某君' : name,
      '關係': record['relationship'] as String? ?? '',
      '分類': record['category'] as String? ?? '',
      '性別': c.gender,
      '年干支': c.yearGz,
      '局數': c.bureau,
      '命宮': '${zw.zhiChars[c.mingIndex]}宮',
      '身宮': zw.pn(c.shen.name),
      '流年': sv == null ? '' : '${sv.year}',
      '流年干支': sv == null ? '' : sv.annual.gz,
      '虛歲': sv == null ? '' : '${sv.age}',
      '大限': sv == null ? '' : sv.decade.label,
      '今天': '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}',
    };
  }
}

/// 依版面設定產生中宮各行（隱私遮罩規則與原本相同）
List<CenterLine> centerLines(CenterContext x, List<CenterItem> layout) {
  final c = x.chart, sv = x.overlay;
  String two(int n) => n.toString().padLeft(2, '0');
  final out = <CenterLine>[];
  for (final item in layout.where((i) => i.on)) {
    switch (item.id) {
      case 'title':
        out.add(const CenterLine(CenterLineKind.title, '紫微斗數命盤'));
      case 'summary':
        out.add(CenterLine(CenterLineKind.summary,
            '${c.yearGz}年　${c.gender}命　${c.bureau}${c.isTwinSecond ? '（次胎・遷移立極）' : c.twinOrder >= 3 ? '（第 ${c.twinOrder} 胎・原盤${c.school.multipleBirthPalace}立極）' : ''}'));
      case 'solar':
        if (x.ageOnly) {
          if (sv != null) out.add(CenterLine(CenterLineKind.row, '虛歲 ${sv.age}', '年齡'));
          continue;
        }
        out.add(CenterLine(CenterLineKind.row,
            x.privacy ? '****-**-**  ${c.birthTime}' : '${c.birthY}-${two(c.birthM)}-${two(c.birthD)}  ${c.birthTime}', '西曆'));
      case 'lunar':
        if (x.ageOnly) continue;
        out.add(CenterLine(
            CenterLineKind.row,
            x.privacy
                ? '${c.yearGz}年〔生辰隱匿〕'
                : '${c.lunar.year}年${c.lunar.isLeap ? '閏' : ''}${c.lunar.month}月${c.lunar.day}日',
            '農曆'));
      case 'pillars':
        if (!x.privacy) out.add(CenterLine(CenterLineKind.row, bz.pillarsText(ex.pillars(c)), '四柱'));
      case 'nayin':
        if (!x.privacy) out.add(CenterLine(CenterLineKind.row, bz.nayinText(ex.pillars(c)), '納音'));
      case 'jieqi':
        if (!x.privacy) {
          final t = bz.birthTerm(c);
          out.add(CenterLine(CenterLineKind.row, '${t.previous.name}後${t.sincePrevious.inDays}天', '節氣'));
        }
      case 'baziTable':
        if (!x.privacy) {
          final p = bz.baziPillars(c);
          out.add(CenterLine(CenterLineKind.bazi,
              '${bz.stemTenGods(p).join(' ')}／${bz.pillarsText(p)}／${bz.hiddenTenGods(p).map((e) => e.join()).join(' ')}', '八字'));
        }
      case 'qiyun':
        if (!x.privacy) out.add(CenterLine(CenterLineKind.row, bz.baziLuckText(c), '起運'));
      case 'strength':
        if (!x.privacy) out.add(CenterLine(CenterLineKind.row, bz.dayStrengthText(c), '日主'));
      case 'ming':
        out.add(CenterLine(
            CenterLineKind.row, '${zw.zhiChars[c.mingIndex]}　身宮 ${zw.zhiChars[c.shenIndex]}', '命宮'));
      case 'mingzhu':
        out.add(CenterLine(CenterLineKind.row, '${ss.mingZhu(c)}　身主 ${ss.shenZhu(c)}', '命主'));
      case 'laiyin':
        final p = c.palaces[laiyinIndex(c)];
        out.add(CenterLine(CenterLineKind.row, '${zw.pn(p.name)} ${p.gan}${p.zhi}', '來因'));
      case 'annual':
        if (sv != null) out.add(CenterLine(CenterLineKind.row, '${sv.year}　${sv.annual.gz}年　虛歲 ${sv.age}', '流年'));
      case 'decade':
        if (sv != null) out.add(CenterLine(CenterLineKind.row, '${sv.decade.label}　${sv.decade.gz}', '大限'));
      case 'small':
        if (sv != null) {
          // 小限只有宮位（干支用生年干無意義），標出是本命哪一宮
          final i = sv.small.mingIndex;
          out.add(CenterLine(CenterLineKind.row, '${zw.zhiChars[i]}宮・本命${zw.pn(c.palaces[i].name)}', '小限'));
        }
      case 'doujun':
        if (sv != null) out.add(CenterLine(CenterLineKind.row, '${zw.zhiChars[sv.doujunIndex]}宮', '斗君'));
      case 'flow':
        if (x.monthLabel != null) out.add(CenterLine(CenterLineKind.row, x.monthLabel!, '流月'));
        if (x.dayLabel != null) out.add(CenterLine(CenterLineKind.row, x.dayLabel!, '流日'));
        if (x.hourLabel != null) out.add(CenterLine(CenterLineKind.row, x.hourLabel!, '流時'));
      case 'custom':
        final vars = x.vars;
        for (final t in [x.record['centerNote'] as String? ?? '', x.sharedText]) {
          final s = expandCenterText(t, vars).trim();
          if (s.isNotEmpty) out.add(CenterLine(CenterLineKind.text, s));
        }
      case 'layers':
        out.add(const CenterLine(CenterLineKind.layers, ''));
      case 'hint':
        out.add(const CenterLine(CenterLineKind.hint, '點此看節氣、命主身主、來因、斗君'));
    }
  }
  return out;
}
