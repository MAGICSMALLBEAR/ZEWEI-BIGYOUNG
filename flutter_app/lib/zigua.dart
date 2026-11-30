// 紫微占卦（紫卦）引擎：起卦、亂序盤立極、事件宮、簡少年版／大耕版解卦、一事不二問。
// 規劃：docs/新功能規劃_紫微占卦_2026-11-27.md；與 PWA mobile/zigua.js 逐欄相同（app/fixtures/zigua.json 對跑）。
// 起卦依簡少年 ch11-26 Ch24（p121–126）；大耕版的原則依《超準紫微牌 1》p012–016 與大耕進階班 p5–6、p72。
// 教材原句直接讀 kb.json（大耕）、teachers.json（簡少年、吳明光）、patterns.json 的原始條目，不另外編寫。
// 輸出是與 JS 相同欄位的 Map（toJson 結構），畫面直接讀。
library;

import 'palace_tools.dart' as pt;
import 'patterns.dart' as pat;
import 'relations.dart' as rl;
import 'ziwei.dart' as zw;

const List<String> ziguaZodiac = ['鼠', '牛', '虎', '兔', '龍', '蛇', '馬', '羊', '猴', '雞', '狗', '豬'];

/// 洛書九宮數（大耕進階班 p72 圖；辰未戌丑依後天八卦方位補齊），依地支序 子…亥
const List<int> ziguaLuoshu = [1, 8, 8, 3, 4, 4, 9, 2, 2, 7, 6, 6];
const List<String> _hua = ['祿', '權', '科', '忌'];
const List<String> _good = ['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬'];
const List<String> _bad = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];

class ZiguaTopic {
  const ZiguaTopic(this.id, this.label, this.palace, this.withPalaces, this.source);
  final String id, label, palace, source;
  final List<String> withPalaces;
  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'palace': palace, 'with': withPalaces, 'source': source};
}

/// 問題類型 → 事件宮與一起看的宮（規劃文件 5.1）
const List<ZiguaTopic> ziguaTopics = [
  ZiguaTopic('love', '感情、對象、婚姻', '夫妻', ['官祿'], '簡少年夫妻宮規則；超準紫微牌 p016（論感情連帶看官祿）'),
  ZiguaTopic('work', '工作、職位、案子', '官祿', ['夫妻'], '簡少年官祿宮規則'),
  ZiguaTopic('boss', '主管、長官', '父母', ['官祿'], '簡少年官祿宮規則（看父母宮、官之父、官祿宮）'),
  ZiguaTopic('exam', '考試、放榜、文書、政府機關', '父母', ['疾厄'], '簡少年父母宮規則（考試放榜看父母宮吉凶）'),
  ZiguaTopic('income', '進財、收入', '財帛', ['福德'], '簡少年財帛、福德宮規則；大耕進階班 p72（進財看財福）'),
  ZiguaTopic('saving', '存錢、資產、留得住多少', '田宅', ['子女'], '簡少年田宅宮規則；大耕進階班 p72（留財看子田）'),
  ZiguaTopic('partner', '投資朋友、合夥', '交友', ['兄弟'], '簡少年交友宮規則（合夥靠朋友、投資朋友）'),
  ZiguaTopic('startup', '創業夥伴', '兄弟', ['交友'], '簡少年兄弟宮規則（與創業夥伴關係）'),
  ZiguaTopic('home', '房子、搬家、家裡', '田宅', ['子女'], '簡少年田宅宮規則'),
  ZiguaTopic('health', '健康、身體', '疾厄', ['福德'], '簡少年疾厄、福德宮規則'),
  ZiguaTopic('travel', '出門、出國、交通', '遷移', ['疾厄'], '簡少年遷移、子女宮規則'),
  ZiguaTopic('mood', '心情、壓力', '福德', ['財帛'], '簡少年福德宮規則'),
  ZiguaTopic('child', '子女、晚輩', '子女', ['田宅'], '簡少年子女宮規則'),
  ZiguaTopic('sibling', '母親、手足', '兄弟', ['交友'], '簡少年兄弟宮規則'),
  ZiguaTopic('friend', '朋友、同事', '交友', ['遷移'], '大耕進階班 p57（僕役與遷移連動）'),
  ZiguaTopic('lawsuit', '官司、糾紛', '官祿', ['父母', '疾厄'], '大耕初階班 p93（父疾線與官非相關）'),
  ZiguaTopic('self', '自己、整體', '命宮', ['遷移'], '對宮'),
  ZiguaTopic('other', '其他（自選宮位）', '命宮', [], '自選'),
];

ZiguaTopic ziguaTopicById(String? id) => ziguaTopics.firstWhere((t) => t.id == id, orElse: () => ziguaTopics.last);

/// 起卦前注意事項（依版本）
const Map<String, Map<String, dynamic>> ziguaNotices = {
  'jian': {
    'title': '起卦注意事項（簡少年 ch11-26 p126）',
    'items': ['不在混亂的地方起卦。', '不在很陰的地方起卦。', '感到疲倦，請休息。', '一事不二問。', '專注、穩定且相信卦象。'],
  },
  'dageng': {
    'title': '占卦禁忌（大耕《超準紫微牌 1》p015）',
    'lead': '開始前先靜心：在心裡想好問題，默念三遍，專注在想問的事情上。',
    'items': [
      '不可嬉鬧。',
      '避開吵雜的環境。',
      '已知的事不可問。',
      '一事不二問：同樣的事短期（一個月）內不二問。例如「某人是否愛我」與「我們是否會結婚」算同一個問題。',
      '作惡之事不能問。',
      '問題越清楚明確越好。例如「下個月業績如何」比「是否會有錢」更能得到精確的答案。',
      '盡可能問三個月內的事。唯有能力優異的占卦者，才能推算到更長的時間。',
    ],
  },
};
const List<String> ziguaRanges = ['一個月內', '三個月內', '半年內', '一年以上'];

/// 一般建議（舊版保留；程式整理，非老師原文）
const Map<String, List<String>> ziguaAdvice = {
  'good': ['主動把握時機，按部就班推進。', '尋求身邊可信任、有經驗的人協助。', '順利時保持謙虛，穩紮穩打。'],
  'bad': ['急事慢做，重要決定先擱置幾天再看。', '多聽客觀第三者的意見，避免一意孤行。', '重要約定留下書面紀錄，不輕信口頭承諾。'],
};

// ---------------------------------------------------------------- 起卦
/// 生肖或數字 → 命宮地支；數字：各位數加總，大於 12 再加一次，直到 1～12；從子位順數。不合法回傳 null
Map<String, dynamic>? castBranch(String method, String? input) {
  if (method == 'zodiac') {
    final i = ziguaZodiac.indexOf(input ?? '');
    return i < 0 ? null : {'branch': i, 'steps': <int>[]};
  }
  if (method == 'number') {
    final s = (input ?? '').trim();
    if (!RegExp(r'^\d{3}$').hasMatch(s)) return null;
    final steps = <int>[int.parse(s)];
    var n = int.parse(s);
    do {
      n = '$n'.split('').fold(0, (a, d) => a + int.parse(d));
      steps.add(n);
    } while (n > 12);
    if (n == 0) return null;
    return {'branch': n - 1, 'steps': steps};
  }
  return null;
}

/// mulberry32（同題庫 quiz.dart；以 32 位元遮罩重寫 Math.imul）
double Function() ziguaRng(int seed) {
  var a = seed & 0xFFFFFFFF;
  int imul(int x, int y) => ((x & 0xFFFFFFFF) * (y & 0xFFFFFFFF)) & 0xFFFFFFFF;
  return () {
    a = (a + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = a;
    t = imul(t ^ (t >> 15), t | 1);
    t = (t ^ ((t + imul(t ^ (t >> 7), t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF;
    return ((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296;
  };
}

int _pick(double Function() r, int n) => (r() * n).floor();

/// 亂序盤生辰與性別（年 1700–2500，避開排盤範圍邊界）
Map<String, dynamic> ziguaRandomBirth(int seed) {
  final r = ziguaRng(seed);
  return {
    'y': 1700 + _pick(r, 801),
    'm': 1 + _pick(r, 12),
    'd': 1 + _pick(r, 28),
    'h': _pick(r, 24),
    'mi': _pick(r, 60),
    'gender': r() < 0.5 ? '男' : '女',
  };
}

int ziguaSeedOf(int ms) => ms % 4294967296;

/// 卦盤：亂序盤（生肖、數字）或當下時間盤（時間）；生肖、數字以選定地支重新立極
zw.Chart ziguaChart(Map<String, dynamic> cast, [zw.School school = const zw.School()]) {
  final b = cast['birth'] as Map;
  final savedSchool = cast['chartSchool'];
  final chart = zw.chartFromSolar(b['y'] as int, b['m'] as int, b['d'] as int, b['h'] as int, b['mi'] as int,
      b['gender'] as String, school: savedSchool is Map ? zw.School.fromJson(Map<String, dynamic>.from(savedSchool)) : school);
  if (cast['method'] != 'time') {
    final br = cast['branch'] as int;
    for (var i = 0; i < 12; i++) {
      chart.palaces[i].name = zw.palaceNames[((br - i) % 12 + 12) % 12];
    }
  }
  return chart;
}

/// 建立起卦紀錄的核心欄位；time 起卦時 birth 取 [now]、性別依種子隨機
Map<String, dynamic>? makeCast({
  required String method,
  String input = '',
  required int seed,
  required String topic,
  String school = 'jian',
  Map<String, int>? now,
  String range = '',
  List<String>? palaces,
  zw.School? chartSchool,
  Map<String, dynamic>? natalBirth,
  Map<String, dynamic>? natal,
}) {
  final s = seed & 0xFFFFFFFF;
  var branch = -1;
  var steps = <int>[];
  Map<String, dynamic> birth;
  Map<String, dynamic>? natalInfo;
  if (method == 'natal') {
    // 大耕命盤起卦只在大耕版；要有命主自己的生辰
    if (school != 'dageng' || natalBirth == null || natal == null) return null;
    birth = {for (final k in const ['y', 'm', 'd', 'h', 'mi', 'gender']) k: natalBirth[k]};
    final nc = natalCastOf(
        ziguaChart({'birth': birth, 'method': 'time', if (chartSchool != null) 'chartSchool': chartSchool.toJson()}), natal);
    if (nc == null) return null;
    branch = nc['branch'] as int;
    natalInfo = nc['natal'] as Map<String, dynamic>;
    input = natalInfo['label'] as String;
  } else if (method == 'time') {
    final t = now!;
    birth = {'y': t['y'], 'm': t['m'], 'd': t['d'], 'h': t['h'], 'mi': t['mi'], 'gender': ziguaRng(s)() < 0.5 ? '男' : '女'};
  } else {
    final cb = castBranch(method, input);
    if (cb == null) return null;
    branch = cb['branch'] as int;
    steps = (cb['steps'] as List).cast<int>();
    birth = ziguaRandomBirth(s);
  }
  final t = ziguaTopicById(topic);
  // 命盤起卦：卦盤命宮代表對方（外顯）、遷移看另一面（內心）（大耕進階班 p16；內外雙宮：超準紫微牌 1 p016）
  final ps = palaces != null && palaces.isNotEmpty
      ? [...palaces]
      : method == 'natal'
          ? ['命宮', '遷移']
          : [t.palace, ...t.withPalaces];
  final dg = school == 'dageng';
  final c = <String, dynamic>{
    'v': 2,
    'school': dg ? 'dageng' : 'jian',
    'method': method,
    'input': method == 'time' ? '' : input,
    'steps': steps,
    'branch': branch,
    'seed': s,
    'birth': birth,
    'topic': t.id,
    'eventPalaces': ps,
    'range': dg ? range : '',
    if (chartSchool != null) 'chartSchool': chartSchool.toJson(),
    if (natalInfo != null) 'natal': natalInfo,
  };
  if (method == 'time') {
    c['branch'] = ziguaChart(c).mingIndex;
  }
  return c;
}

// ---------------------------------------------------------------- 大耕命盤起卦（大耕進階班 p16）
/// 運限官祿宮起卦可選的運限層
const List<String> ziguaNatalLayers = ['大限', '流年', '流月'];

/// 命盤起卦：在命主自己的本命盤上立極（大耕進階班 p16）。
/// - taisui（太歲入卦）：對方生肖的地支當卦的命宮；知道對方生年天干時，把對方生年四化入卦。
/// - career（運限官祿宮起卦）：選定時間點的運限（大限／流年／流月）官祿宮當卦的命宮，該運限四化入卦。
///   p16：「認識的時間點判讀對方是什麼樣子的人」「當下的時間點判讀對方當前的狀態」。
/// 回傳 {branch, natal}；缺生肖、年份不在大限範圍等不合法時回傳 null
Map<String, dynamic>? natalCastOf(zw.Chart chart, Map<String, dynamic> o) {
  final mode = o['mode'];
  if (mode == 'taisui') {
    final z = ziguaZodiac.indexOf('${o['zodiac'] ?? ''}');
    if (z < 0) return null;
    final g = o['gan'];
    final gan = g is int && g >= 0 && g < 10 ? g : null;
    return {
      'branch': z,
      'natal': {
        'mode': 'taisui',
        'zodiac': ziguaZodiac[z],
        'gan': gan,
        'overlayGan': gan,
        'overlayLabel': gan == null ? '' : '對方生年四化（${zw.ganChars[gan]}干）',
        'label': '太歲入卦：對方屬${ziguaZodiac[z]}${gan == null ? '' : '、${zw.ganChars[gan]}年生'}',
      },
    };
  }
  if (mode == 'career') {
    final layer = o['layer'];
    final year = o['year'];
    final month = o['month'];
    final leap = o['leap'] == true;
    if (!ziguaNatalLayers.contains(layer) || year is! int) return null;
    if (layer == '流月' && (month is! int || month < 1 || month > 12)) return null;
    final zw.Period p;
    try {
      p = switch (layer) {
        '大限' => zw.decadeOf(chart, year - chart.lunar.year + 1),
        '流年' => zw.yearPeriod(year, geng: chart.geng, school: chart.school),
        _ => zw.monthPeriod(chart, year, month as int, leap: leap),
      };
    } catch (_) {
      return null;
    }
    final guan = (p.mingIndex + 4) % 12; // 該運限的官祿宮
    final when = layer == '流月' ? '$year年${leap ? '閏' : ''}$month月' : '$year年';
    return {
      'branch': guan,
      'natal': {
        'mode': 'career',
        'layer': layer,
        'year': year,
        'month': layer == '流月' ? month : null,
        'leap': layer == '流月' && leap,
        'overlayGan': p.gan,
        'overlayLabel': '$layer四化（${zw.ganChars[p.gan]}干）',
        'label': '運限官祿宮起卦：$when的$layer官祿宮（${zw.zhiChars[guan]}）',
      },
    };
  }
  return null;
}

// ---------------------------------------------------------------- 解卦共用
int _idxOf(zw.Chart c, String name) => c.palaces.indexWhere((p) => p.name == name);
List<String> _mainsAt(zw.Chart c, int i) => c.palaces[i].stars.where(zw.mainStars.contains).toList();
List<String> _natalQuad(zw.Chart c) => zw.sihuaQuad(c.yearGan, c.geng, c.school);
List<(String, String)> _natalHuaAt(zw.Chart c, int i) {
  final q = _natalQuad(c);
  return [
    for (var k = 0; k < 4; k++)
      if (c.palaces[i].stars.contains(q[k])) (_hua[k], q[k]),
  ];
}

String _fullPalace(String p) => p == '交友' ? '僕役宮' : (p.endsWith('宮') ? p : '$p宮');
String _joinText(Map e) => e['text'] is List ? (e['text'] as List).join('；') : (e['summary'] ?? '').toString();
String _srcText(Map? src) {
  if (src == null) return '';
  final pages = src['pages'] is List
      ? (src['pages'] as List).join('、')
      : (src['page'] != null ? '${src['page']}' : '');
  final teacher = (src['teacher'] ?? '').toString();
  if (src['book'] != null) return '$teacher${teacher.isEmpty ? '' : ' '}${src['book']}${pages.isEmpty ? '' : ' p$pages'}';
  if (src['video'] != null) {
    return '${teacher.isEmpty ? '吳明光' : teacher} 影片 ${src['video']}${src['time'] != null ? ' ${src['time']}' : ''}';
  }
  return teacher;
}

const Map<String, String> _huaTone = {'祿': '吉', '權': '中', '科': '吉', '忌': '凶'};

Map<String, dynamic> _quote(String teacher, String title, String text, String source) =>
    {'teacher': teacher, 'title': title, 'text': text, 'source': source};

/// 原句：簡少年、吳明光星曜入宮（teachers.json），單星或雙星組合
List<Map<String, dynamic>> _teacherStarQuotes(
    List<Map<String, dynamic>> teachers, String teacher, List<String> mains, String palace) {
  final out = <Map<String, dynamic>>[];
  final sorted = ([...mains]..sort()).join(',');
  for (final e in teachers) {
    if (e['teacher'] != teacher || e['type'] != 'star_palace' || e['palace'] != palace) continue;
    final st = e['stars'] is List ? (e['stars'] as List).cast<String>() : <String>['${e['star']}'];
    final hit = st.length > 1 ? (([...st]..sort()).join(',') == sorted) : mains.contains(e['star']);
    if (hit) {
      final t = st.join('').isEmpty ? '${e['star']}' : st.join('');
      out.add(_quote(teacher, '$t在${_fullPalace(palace)}', _joinText(e),
          _srcText((e['source'] as Map?) ?? {'teacher': teacher})));
    }
  }
  return out;
}

String _kbSrc(Map e) {
  final s = e['source'] as Map?;
  return '大耕${s != null ? '${s['book']} p${s['page']}' : ''}';
}

/// 原句：大耕主星入宮、星性與雙星組合（kb.json）
List<Map<String, dynamic>> _dagengStarQuotes(Map<String, Map<String, dynamic>> kb, List<String> mains, String palace) {
  final out = <Map<String, dynamic>>[];
  if (mains.length >= 2) {
    final want = ([...mains]..sort()).join(',');
    final combo = kb.values.where((e) =>
        e['type'] == 'combo' &&
        e['kind'] == 'same_palace' &&
        e['stars'] is List &&
        (([...(e['stars'] as List).cast<String>()]..sort()).join(',') == want)).firstOrNull;
    if (combo != null) out.add(_quote('大耕', '${combo['title']}', '${combo['summary']}', _kbSrc(combo)));
  }
  for (final s in mains) {
    final e = kb['star.$s.${_fullPalace(palace)}'];
    if (e != null) out.add(_quote('大耕', '$s在${_fullPalace(palace)}', '${e['summary']}', _kbSrc(e)));
  }
  return out;
}

List<Map<String, dynamic>> _sihuaQuotes(List<Map<String, dynamic>> teachers, Map<String, Map<String, dynamic>> kb,
    String teacher, String hua, String palace) {
  if (teacher == '大耕') {
    final e = kb['sihua.化$hua'];
    return e == null ? const [] : [_quote('大耕', '化$hua', '${e['summary']}', _kbSrc(e))];
  }
  return [
    for (final e in teachers)
      if (e['teacher'] == teacher && e['type'] == 'sihua_palace' && e['star'] == '化$hua' && e['palace'] == palace)
        _quote(teacher, '化$hua在${_fullPalace(palace)}', _joinText(e), _srcText((e['source'] as Map?) ?? {'teacher': teacher})),
  ];
}

// ---- 簡少年宮位規則的條件比對（只比對單純條件；運限條件不比對）
const List<String> _neg = ['不', '是非', '破', '問題', '差', '傷', '病', '劫', '拖', '損', '衝動', '壓力', '痛苦', '困擾', '意外', '麻煩',
  '爆', '刑', '官司', '背叛', '負面', '鑽牛角尖', '倒楣', '淡薄', '疏遠', '弱勢', '流產', '火災', '嫌惡', '消失', '花光'];
const List<String> _pos = ['好', '旺', '出名', '幫', '快樂', '吉利', '賺', '加薪', '貴人', '順', '享受', '有錢', '權力', '爽', '多條財路',
  '兩條財路', '額外', '富有', '賞識', '強'];

/// 關鍵字判斷不準的幾條，直接指定（宮名|條件）；程式整理
const Map<String, String> _toneOverride = {
  '田宅|有祿存': '吉', '田宅|有化祿': '吉', '財帛|空劫': '中', '財帛|火鈴': '凶', '福德|祿存': '吉',
  '福德|貪狼祿': '吉', '福德|武曲祿': '吉', '父母|祿存': '中', '子女|煞星多、星星多': '中', '官祿|文昌文曲': '吉',
};

String ziguaToneOfText(String t) {
  if (_neg.any(t.contains)) return '凶';
  if (_pos.any(t.contains)) return '吉';
  return '中';
}

const List<String> _named = ['天刑', '天姚', '紅鸞', '天喜', '咸池', '陰煞', '天哭', '天虛', '截空', '旬空', '大耗'];

/// 條件字串 → 這一宮是否符合；無法判斷回傳 null
bool? ziguaCondHolds(zw.Chart c, int i, String cond) {
  final raw = cond.replaceFirst(RegExp(r'^有'), '').trim();
  if (RegExp(r'流年|大限|流月|兩個大限|限').hasMatch(raw)) return null;
  final stars = c.palaces[i].stars;
  final hua = [for (final (h, _) in _natalHuaAt(c, i)) '化$h'];
  final allNamed = [...zw.mainStars, ..._good, ..._bad, ..._named];
  bool? one(String tok) {
    final t = tok.trim();
    if (t.isEmpty) return null;
    if (_hua.map((h) => '化$h').contains(t)) return hua.contains(t);
    if (t == '空劫') return stars.contains('地空') || stars.contains('地劫');
    if (t == '火鈴') return stars.contains('火星') || stars.contains('鈴星');
    if (t == '羊陀') return stars.contains('擎羊') || stars.contains('陀羅');
    if (t == '煞星多') return _bad.where(stars.contains).length >= 2;
    if (t == '煞忌多') return _bad.where(stars.contains).length + (hua.contains('化忌') ? 1 : 0) >= 2;
    if (t == '吉祿多') return _good.where(stars.contains).length + (hua.contains('化祿') ? 1 : 0) >= 2;
    if (allNamed.contains(t)) return stars.contains(t);
    final m = RegExp(r'^(.+?)(祿|權|科|忌)$').firstMatch(t);
    if (m != null && [...zw.mainStars, ..._good].contains(m.group(1))) {
      return stars.contains(m.group(1)) &&
          hua.contains('化${m.group(2)}') &&
          _natalQuad(c)[_hua.indexOf(m.group(2)!)] == m.group(1);
    }
    return null;
  }

  if (raw.contains('+')) {
    final r = raw.split('+').map(one).toList();
    if (r.any((x) => x == null)) return null;
    return r.every((x) => x!);
  }
  if (raw.contains('、')) {
    final r = raw.split('、').map(one).toList();
    if (r.any((x) => x == null)) return null;
    return r.any((x) => x!);
  }
  final m2 = RegExp(r'^化(祿|權|科|忌)(空劫|火鈴|羊陀)$').firstMatch(raw);
  if (m2 != null) {
    final a = one('化${m2.group(1)}'), b = one(m2.group(2)!);
    return (a ?? false) && (b ?? false);
  }
  return one(raw);
}

/// 簡少年宮位規則中，條件符合這一宮的原句
List<Map<String, dynamic>> ziguaRuleMatches(zw.Chart c, int i, List<Map<String, dynamic>> teachers) {
  final name = c.palaces[i].name;
  final out = <Map<String, dynamic>>[];
  final head = RegExp(r'^[（(]([^）)]+)[）)](.*)$');
  for (final e in teachers) {
    if (e['teacher'] != '簡少年' || e['type'] != 'palace_rule' || e['palace'] != name) continue;
    final lines = ((e['text'] as List?) ?? const []).cast<String>();
    for (var k = 0; k < lines.length; k++) {
      final m = head.firstMatch(lines[k]);
      if (m == null) continue;
      var result = m.group(2)!.trim();
      var j = k + 1;
      while (result.isEmpty && j < lines.length && !RegExp(r'^[（(]').hasMatch(lines[j])) {
        result = lines[j].trim();
        j++;
      }
      if (result.isEmpty) continue;
      final cond = m.group(1)!;
      if (ziguaCondHolds(c, i, cond) == true) {
        out.add({
          'rule': e['title'],
          'cond': cond,
          'text': result,
          'tone': _toneOverride['$name|$cond'] ?? ziguaToneOfText(result),
          'source': _srcText(e['source'] as Map?),
        });
      }
    }
  }
  return out;
}

// ---------------------------------------------------------------- 跡象
Map<String, dynamic> _sign(String palace, String role, String part, String text, String tone, double weight, String source) =>
    {'palace': palace, 'role': role, 'part': part, 'text': text, 'tone': tone, 'weight': weight, 'source': source};

class ZiguaData {
  const ZiguaData({required this.kb, required this.teachers, this.patterns});
  final Map<String, Map<String, dynamic>> kb;
  final List<Map<String, dynamic>> teachers;
  final Map<String, dynamic>? patterns;
}

List<Map<String, dynamic>> _starSigns(
    zw.Chart c, int i, String role, double w, String school, ZiguaData data, bool withQuotes) {
  final out = <Map<String, dynamic>>[];
  final name = c.palaces[i].name;
  final mains = _mainsAt(c, i);
  final br = c.palaces[i].brightness;
  final opp = zw.opposite(i);
  if (mains.isNotEmpty) {
    out.add(_sign(
        name,
        role,
        '主星',
        '${mains.map((s) => '$s${br[s] != null ? '（${br[s]}）' : ''}').join('、')}'
            '${school == 'dageng' && br.isNotEmpty ? '；旺陷不代表好壞（超準紫微牌 p015）' : ''}',
        '中',
        w,
        ''));
  } else {
    final om = _mainsAt(c, opp);
    out.add(_sign(name, role, '主星', '空宮，借對宮 ${om.isEmpty ? '—' : om.join('、')}', '中', w, ''));
  }
  final qMains = mains.isNotEmpty ? mains : _mainsAt(c, opp);
  if (withQuotes) {
    final quotes = school == 'dageng'
        ? _dagengStarQuotes(data.kb, qMains, name)
        : _teacherStarQuotes(data.teachers, '簡少年', qMains, name);
    for (final q in quotes) {
      out.add(_sign(name, role, '原句', '${q['title']}：${q['text']}', '中', w, '${q['source']}'));
    }
  }
  for (final s in _good.where(c.palaces[i].stars.contains)) {
    out.add(_sign(name, role, '輔星', s, '吉', w, ''));
  }
  for (final s in _bad.where(c.palaces[i].stars.contains)) {
    out.add(_sign(name, role, '煞星', s, '凶', w, ''));
  }
  for (final (h, s) in _natalHuaAt(c, i)) {
    out.add(_sign(name, role, '生年四化', '$s化$h', _huaTone[h]!, w, ''));
    if (withQuotes) {
      for (final q in _sihuaQuotes(data.teachers, data.kb, school == 'dageng' ? '大耕' : '簡少年', h, name)) {
        out.add(_sign(name, role, '原句', '${q['title']}：${q['text']}', '中', w, '${q['source']}'));
      }
    }
  }
  return out;
}

/// 宮干飛出與自化（只看事件宮與一起看的宮）
List<Map<String, dynamic>> _flySigns(zw.Chart c, int i, String role, double w, List<int> focus) {
  final out = <Map<String, dynamic>>[];
  final name = c.palaces[i].name;
  for (final m in pt.flyingFrom(c, i)) {
    if (m.self) continue;
    final to = c.palaces[m.target].name;
    final clash = zw.opposite(m.target);
    var tone = '中';
    if (m.hua == '祿' && focus.contains(m.target)) tone = '吉';
    if (m.hua == '忌' && (focus.contains(m.target) || focus.contains(clash))) tone = '凶';
    out.add(_sign(name, role, '宮干飛出',
        '${c.palaces[i].gan}干${m.star}化${m.hua}入$to${m.hua == '忌' ? '（沖${c.palaces[clash].name}）' : ''}', tone, w, ''));
  }
  for (final x in pt.selfHuaOf(c).where((x) => x.palace == i)) {
    final bad = x.hua == '忌' || !x.centripetal;
    out.add(_sign(name, role, '自化', '${x.kind}自化${x.hua}（${x.star}）${x.centripetal ? '' : '：力量外洩'}', bad ? '凶' : '吉', w, ''));
  }
  return out;
}

List<Map<String, dynamic>> _patternSigns(zw.Chart c, int i, String role, double w, Map<String, dynamic>? patterns) {
  if (patterns == null) return const [];
  return [
    for (final h in pat.findPatterns(c, patterns).where((h) => h.index == i))
      _sign(c.palaces[i].name, role, '格局', '${h.name}：${h.reading}', h.kind == '吉' ? '吉' : h.kind == '凶' ? '凶' : '中', w,
          _srcText(h.source)),
  ];
}

const Map<String, String> _anheText = {
  '祿': '暗祿：不為人知的錢',
  '權': '暗權：實際上權力很大但沒人知道',
  '科': '暗科：專業圈、小圈子出名',
  '忌': '暗忌：不為人知的痛苦',
};

double _r2(double x) => (x * 100).round() / 100;

// ---------------------------------------------------------------- 簡少年版
Map<String, dynamic> _readJian(zw.Chart c, List<String> palaces, ZiguaData data) {
  final e = _idxOf(c, palaces[0]);
  final focus = [for (final p in palaces) _idxOf(c, p)].where((i) => i >= 0).toList();
  final signs = <Map<String, dynamic>>[];
  final s3 = zw.sanhe(e);
  final roles = <(String, int, double)>[('本宮', e, 1), ('對宮', zw.opposite(e), 1), ('三方', s3[0], 0.5), ('三方', s3[1], 0.5), ('暗合', zw.anhe(e), 1)];
  for (final p in palaces.skip(1)) {
    final i = _idxOf(c, p);
    if (i >= 0 && !roles.any((r) => r.$2 == i)) roles.add(('一起看', i, 1));
  }
  for (final (role, i, w) in roles) {
    final full = focus.contains(i); // 事件宮與一起看的宮：完整列出原句、飛化、宮位規則、格局
    signs.addAll(_starSigns(c, i, role, w, 'jian', data, full));
    if (full) signs.addAll(_flySigns(c, i, role, w, focus));
    if (role == '暗合') {
      for (final (h, _) in _natalHuaAt(c, i)) {
        signs.add(_sign(c.palaces[i].name, role, '暗合四化', _anheText[h]!, _huaTone[h]!, w, '簡少年 ch11-26 p131'));
      }
    }
    if (full) {
      for (final r in ziguaRuleMatches(c, i, data.teachers)) {
        signs.add(_sign(c.palaces[i].name, role, '宮位規則', '(${r['cond']})${r['text']}（${r['rule']}）', r['tone'] as String, w,
            r['source'] as String));
      }
      signs.addAll(_patternSigns(c, i, role, w, data.patterns));
    }
  }
  // 夾宮：格局已列出的同名夾不重複
  final named = {for (final x in signs.where((x) => x['part'] == '格局')) (x['text'] as String).split('：')[0]};
  for (final f in rl.palaceRelations(c, e).flank.where((f) => f.ok && !named.contains(f.name))) {
    signs.add(_sign(c.palaces[e].name, '夾', '夾宮', f.name, f.kind == '吉' ? '吉' : f.kind == '凶' ? '凶' : '中', 1, ''));
  }
  double sum(String t) => _r2(signs.where((s) => s['tone'] == t).fold(0.0, (a, s) => a + (s['weight'] as double)));
  final others = <Map<String, dynamic>>[];
  for (final i in focus) {
    final qm = _mainsAt(c, i).isNotEmpty ? _mainsAt(c, i) : _mainsAt(c, zw.opposite(i));
    others
      ..addAll(_dagengStarQuotes(data.kb, qm, c.palaces[i].name))
      ..addAll(_teacherStarQuotes(data.teachers, '吳明光', qm, c.palaces[i].name));
  }
  return {
    'school': 'jian',
    'signs': signs,
    'good': sum('吉'),
    'bad': sum('凶'),
    'weighted': true,
    'note': '吉、凶依簡少年能量影響比例加權：本宮、對宮、暗合宮各 100%，三方各 50%（簡少年 ch11-26 p130）。',
    'highlights': _highlightsOf(c, e),
    'others': others,
  };
}

// ---------------------------------------------------------------- 大耕版
Map<String, dynamic> _readDageng(zw.Chart c, List<String> palaces, ZiguaData data, String topicId, [Map? natal]) {
  final e = _idxOf(c, palaces[0]);
  final inner = palaces.length > 1 ? _idxOf(c, palaces[1]) : zw.opposite(e);
  final focus = [for (final p in palaces) _idxOf(c, p)].where((i) => i >= 0).toList();
  final topic = ziguaTopics.where((t) => t.id == topicId).firstOrNull;
  final signs = <Map<String, dynamic>>[];
  void step(int i, String role) {
    final name = c.palaces[i].name;
    if (natal != null) {
      signs.add(_sign(name, role, '宮位', '命盤起卦（${natal['label']}）：看卦盤${_fullPalace(name)}', '中', 1, '大耕進階班 p16'));
    } else if (topic != null) {
      signs.add(_sign(name, role, '宮位', '問「${topic.label}」看${_fullPalace(name)}（${topic.source}）', '中', 1, ''));
    }
    signs.addAll(_starSigns(c, i, role, 1, 'dageng', data, true));
    final o = zw.opposite(i);
    if (!focus.contains(o)) {
      final om = _mainsAt(c, o);
      signs.add(_sign(name, role, '對宮', '${c.palaces[o].name}：${om.isEmpty ? '空宮' : om.join('、')}', '中', 1, ''));
      for (final (h, s) in _natalHuaAt(c, o)) {
        if (h == '忌') signs.add(_sign(name, role, '對宮', '對宮$s化忌沖本宮', '凶', 1, ''));
      }
    }
    signs.addAll(_flySigns(c, i, role, 1, focus));
    signs.addAll(_patternSigns(c, i, role, 1, data.patterns));
  }

  step(e, '外顯');
  if (inner >= 0 && inner != e) step(inner, '內心');
  // 三方四正（基本局勢結構）、暗合宮（潛在因素）：超準紫微牌 p016
  for (final i in zw.sanhe(e)) {
    final name = c.palaces[i].name;
    final m = _mainsAt(c, i);
    signs.add(_sign(name, '結構', '三方', '$name：${m.isEmpty ? '空宮' : m.join('、')}', '中', 1, ''));
    for (final s in _bad.where(c.palaces[i].stars.contains)) {
      signs.add(_sign(name, '結構', '煞星', s, '凶', 1, ''));
    }
    for (final s in _good.where(c.palaces[i].stars.contains)) {
      signs.add(_sign(name, '結構', '輔星', s, '吉', 1, ''));
    }
    for (final (h, s) in _natalHuaAt(c, i)) {
      signs.add(_sign(name, '結構', '生年四化', '$s化$h', _huaTone[h]!, 1, ''));
    }
  }
  final ah = zw.anhe(e);
  final am = _mainsAt(c, ah);
  signs.add(_sign(c.palaces[ah].name, '潛在', '暗合', '${c.palaces[ah].name}：${am.isEmpty ? '空宮' : am.join('、')}', '中', 1, ''));
  for (final (h, s) in _natalHuaAt(c, ah)) {
    signs.add(_sign(c.palaces[ah].name, '潛在', '暗合四化', '$s化$h', _huaTone[h]!, 1, ''));
  }
  final overlay = natal == null ? const <(String, String, int)>[] : _overlayHua(c, natal);
  if (natal != null) signs.addAll(_natalSigns(c, e, inner, natal, overlay));
  final others = <Map<String, dynamic>>[];
  for (final i in focus) {
    final qm = _mainsAt(c, i).isNotEmpty ? _mainsAt(c, i) : _mainsAt(c, zw.opposite(i));
    others
      ..addAll(_teacherStarQuotes(data.teachers, '簡少年', qm, c.palaces[i].name))
      ..addAll(_teacherStarQuotes(data.teachers, '吳明光', qm, c.palaces[i].name));
  }
  return {
    'school': 'dageng',
    'signs': signs,
    'good': signs.where((s) => s['tone'] == '吉').length,
    'bad': signs.where((s) => s['tone'] == '凶').length,
    'weighted': false,
    'note': natal != null
        ? '命盤起卦：在命主本命盤上立極（大耕進階班 p16），論卦要參詳「時」「空」環境因子。跡象同時存在，無所謂抵銷（大耕進階班 p6）；只列項數，不加權、不互相比較。'
        : '跡象同時存在，無所謂抵銷（大耕進階班 p6）；只列項數，不加權、不互相比較。疊宮（前因後果）要用運限盤，占卦盤只有一張，這次不看。',
    'highlights': [..._overlayHighlights(c, e, natal, overlay), ..._highlightsOf(c, e)],
    'others': others,
  };
}

// ---- 命盤起卦的入卦四化與 p16 檢查項
const List<String> _peachStars = ['貪狼', '廉貞', '紅鸞', '天喜', '天姚', '咸池'];
// 官非星與帶官非性質的化忌：同合盤關係判讀（大耕初階班 p90；簡少年天刑；吳明光第 19 節）
const List<String> _guanfeiStars = ['廉貞', '天相', '破軍', '天刑'];
const List<String> _guanfeiJi = ['廉貞', '巨門', '天相', '文昌'];

/// 入卦四化：[化, 星, 所在宮]（對方生年干或運限干；星不在盤上的略過）
List<(String, String, int)> _overlayHua(zw.Chart c, Map natal) {
  final g = natal['overlayGan'];
  if (g is! int) return const [];
  final q = zw.sihuaQuad(g, c.geng, c.school);
  final out = <(String, String, int)>[];
  for (final (k, h) in _hua.indexed) {
    final i = c.palaces.indexWhere((p) => p.stars.contains(q[k]));
    if (i >= 0) out.add((h, q[k], i));
  }
  return out;
}

String _roleOf(int i, int e, int inner) => i == e
    ? '外顯'
    : i == inner
        ? '內心'
        : zw.sanhe(e).contains(i)
            ? '結構'
            : i == zw.anhe(e)
                ? '潛在'
                : '入卦';

List<Map<String, dynamic>> _natalSigns(zw.Chart c, int e, int inner, Map natal, List<(String, String, int)> overlay) {
  const src = '大耕進階班 p16';
  final out = <Map<String, dynamic>>[];
  final label = '${natal['overlayLabel']}';
  for (final (h, s, i) in overlay) {
    final name = c.palaces[i].name;
    out.add(_sign(name, _roleOf(i, e, inner), '入卦四化',
        '$label：$s化$h入$name${h == '忌' ? '（沖${c.palaces[zw.opposite(i)].name}）' : ''}', _huaTone[h]!, 1, src));
  }
  // p16 論卦檢查：桃花星、吉星的風險、化祿／祿存、官非星曜的組成（範圍：卦命宮的三方四正）
  final eName = c.palaces[e].name;
  final quad = [e, zw.opposite(e), ...zw.sanhe(e)];
  String at(Iterable<(String, int)> xs) => xs.map((x) => '${x.$1}（${c.palaces[x.$2].name}）').join('、');
  final peach = <(String, int)>[
    for (final i in quad)
      for (final s in _peachStars)
        if (c.palaces[i].stars.contains(s)) (s, i),
  ];
  out.add(_sign(eName, '檢查', '桃花星', peach.isEmpty ? '三方四正沒有桃花星' : '桃花星：${at(peach)}', '中', 1, src));
  final good = <(String, int)>[
    for (final i in [e, zw.opposite(e)])
      for (final s in _good)
        if (c.palaces[i].stars.contains(s)) (s, i),
  ];
  if (good.isNotEmpty) {
    out.add(_sign(eName, '檢查', '吉星的風險', '吉星：${at(good)}——吉星也有風險，別只看好的一面', '中', 1, src));
  }
  final lu = <(String, int)>[];
  for (final i in quad) {
    for (final (h, s) in _natalHuaAt(c, i)) {
      if (h == '祿') lu.add(('生年$s化祿', i));
    }
    for (final (h, s, j) in overlay) {
      if (h == '祿' && j == i) lu.add(('入卦$s化祿', i));
    }
    if (c.palaces[i].stars.contains('祿存')) lu.add(('祿存', i));
  }
  out.add(_sign(eName, '檢查', '化祿祿存', lu.isEmpty ? '三方四正沒有化祿、祿存' : at(lu), lu.isEmpty ? '中' : '吉', 1, src));
  for (final i in quad) {
    final stars = c.palaces[i].stars;
    final gf = [for (final s in _guanfeiStars) if (stars.contains(s)) s];
    final ji = <String>[
      for (final (h, s) in _natalHuaAt(c, i))
        if (h == '忌') s,
      for (final (h, s, j) in overlay)
        if (h == '忌' && j == i) s,
    ];
    final jiGf = [for (final s in ji) if (_guanfeiJi.contains(s)) s];
    if (gf.isEmpty && jiGf.isEmpty) continue;
    final ys = [for (final s in const ['擎羊', '陀羅']) if (stars.contains(s)) s];
    final heavy = ji.isNotEmpty || ys.isNotEmpty;
    final parts = <String>[
      if (gf.isNotEmpty) '官非星：${gf.join('、')}',
      if (jiGf.isNotEmpty) '${jiGf.join('、')}化忌',
      if (heavy) '同宮有${{...ji.map((s) => '$s化忌'), ...ys}.join('、')}，組合起來有官非風險（程式整理）',
    ];
    out.add(_sign(c.palaces[i].name, '檢查', '官非星', parts.join('；'), heavy ? '凶' : '中', 1, src));
  }
  return out;
}

List<String> _overlayHighlights(zw.Chart c, int e, Map? natal, List<(String, String, int)> overlay) {
  if (natal == null) return const [];
  final ol = natal['overlayLabel'];
  final out = <String>['${natal['label']}（大耕進階班 p16）：卦盤${c.palaces[e].name}代表所問的對象或事。'];
  for (final (h, s, i) in overlay) {
    if (i == e && h == '祿') out.add('$ol的$s化祿入${c.palaces[e].name}：對方帶來資源、好處。');
    if (i == e && h == '忌') out.add('$ol的$s化忌入${c.palaces[e].name}：在意、卡住的點在這裡。');
    if (i == zw.opposite(e) && h == '忌') out.add('$ol的$s化忌入${c.palaces[i].name}，沖${c.palaces[e].name}。');
  }
  return out;
}

List<String> _highlightsOf(zw.Chart c, int e) {
  final out = <String>[];
  for (final (h, s) in _natalHuaAt(c, e)) {
    if (h == '忌') out.add('化忌（$s）在事件宮${c.palaces[e].name}：這件事的卡點與在意之處在這裡。');
    if (h == '祿') out.add('化祿（$s）在事件宮${c.palaces[e].name}：這件事有資源、有機會。');
  }
  final o = zw.opposite(e);
  for (final (h, s) in _natalHuaAt(c, o)) {
    if (h == '忌') out.add('對宮${c.palaces[o].name}的化忌（$s）沖事件宮。');
  }
  if (out.isEmpty) out.add('事件宮沒有生年祿、忌，看下方的星曜與宮干飛化。');
  return out;
}

/// 解卦：school 'jian' | 'dageng'
Map<String, dynamic> ziguaRead(zw.Chart chart, Map<String, dynamic> cast, String school, ZiguaData data) {
  final palaces = (cast['eventPalaces'] as List).cast<String>();
  return school == 'dageng'
      ? _readDageng(chart, palaces, data, cast['topic'] as String, cast['natal'] as Map?)
      : _readJian(chart, palaces, data);
}

// ---------------------------------------------------------------- 一事不二問
String _normQ(String? q) => (q ?? '').replaceAll(RegExp(r'[\s，。、？！?!,.；;：:「」『』（）()]'), '');

/// Dice 係數（以字元多重集合計算）
double ziguaSimilarity(String? a, String? b) {
  final x = _normQ(a), y = _normQ(b);
  if (x.isEmpty || y.isEmpty) return 0;
  final cnt = <int, int>{};
  for (final ch in x.runes) {
    cnt[ch] = (cnt[ch] ?? 0) + 1;
  }
  var common = 0;
  for (final ch in y.runes) {
    if ((cnt[ch] ?? 0) > 0) {
      cnt[ch] = cnt[ch]! - 1;
      common++;
    }
  }
  return 2 * common / (x.runes.length + y.runes.length);
}

/// 依版本找出重複的舊卦：簡少年版比對問題文字（未回饋、相似度 ≥ 0.8）；大耕版一個月內同一問題類型
List<Map<String, dynamic>> ziguaRepeatCheck(
    String school, String question, String topic, List<Map<String, dynamic>> records, String nowIso) {
  final now = DateTime.parse(nowIso).millisecondsSinceEpoch;
  return [
    for (final r in records)
      if (school == 'dageng'
          ? (() {
              final t = DateTime.tryParse('${r['time']}')?.millisecondsSinceEpoch;
              return r['topicId'] == topic && t != null && now - t >= 0 && now - t <= 30 * 86400000;
            })()
          : ((r['outcome'] ?? '未回饋') == '未回饋' && ziguaSimilarity(question, r['question']?.toString()) >= 0.8))
        {'id': r['id'], 'time': r['time'], 'question': r['question']},
  ];
}

String _num(Object v) {
  final d = (v as num).toDouble();
  return d == d.roundToDouble() ? '${d.toInt()}' : '$d';
}

/// 起卦結果 → 占卦紀錄（v2；舊欄位 verdict 留空、verdictTitle 放版本與吉凶數，讓舊的紀錄庫畫面照常列出）
Map<String, dynamic> ziguaRecordOf(
    Map<String, dynamic> cast, Map<String, dynamic> reading, String question, String timeIso, String id) {
  final topic = ziguaTopicById(cast['topic'] as String?);
  return {
    'id': id,
    'time': timeIso,
    'topic': topic.label,
    'topicId': topic.id,
    'question': question,
    'v': 2,
    'school': reading['school'],
    'method': cast['method'],
    'input': cast['input'],
    'steps': cast['steps'],
    'branch': cast['branch'],
    'seed': cast['seed'],
    'birth': cast['birth'],
    if (cast['chartSchool'] != null) 'chartSchool': cast['chartSchool'],
    if (cast['natal'] != null) 'natal': cast['natal'],
    'eventPalaces': cast['eventPalaces'],
    'range': cast['range'],
    'tone': {'good': reading['good'], 'bad': reading['bad']},
    'verdict': '',
    'verdictTitle': '${reading['school'] == 'dageng' ? '大耕版' : '簡少年版'}　吉 ${_num(reading['good'] as Object)}／凶 ${_num(reading['bad'] as Object)}',
    'palace': (cast['eventPalaces'] as List).first,
    'explanation': (reading['highlights'] as List).join('\n'),
    'signs': [
      for (final s in (reading['signs'] as List).cast<Map>()) '[${s['role']}｜${s['part']}｜${s['tone']}] ${s['palace']}：${s['text']}',
    ],
    'advice': <String>[],
    'category': topic.label,
    'group': '',
    'tags': <String>[],
    'notes': '',
    'outcome': '未回饋',
  };
}

/// 判讀摘要文字（複製、AI 用；宮名用內部名稱）
List<String> ziguaReadingLines(Map<String, dynamic> cast, Map<String, dynamic> reading, String question) {
  final steps = (cast['steps'] as List).join(' → ');
  final how = switch (cast['method']) {
    'zodiac' => '生肖起卦 ${cast['input']}',
    'number' => '數字起卦 ${cast['input']}（$steps）',
    'natal' => '命盤起卦 ${cast['input']}（大耕進階班 p16）',
    _ => '時間起卦（非教材做法）',
  };
  final lines = <String>[
    '【紫微占卦（${reading['school'] == 'dageng' ? '大耕版' : '簡少年版'}）】',
    '問題：$question',
    '起卦：$how',
    '命宮：${zw.zhiChars[cast['branch'] as int]}；事件宮：${(cast['eventPalaces'] as List).join('、')}',
    '吉 ${_num(reading['good'] as Object)}／凶 ${_num(reading['bad'] as Object)}（${reading['note']}）',
    for (final h in (reading['highlights'] as List)) '・$h',
    for (final s in (reading['signs'] as List).cast<Map>())
      '- [${s['role']}｜${s['part']}｜${s['tone']}] ${s['palace']}：${s['text']}${(s['source'] as String).isEmpty ? '' : '（${s['source']}）'}',
  ];
  return lines;
}

// ---------------------------------------------------------------- 數字推算（大耕進階班 p72；規劃文件第七節）
/// 數字推算的單位（「自訂」由畫面另填）；時間單位換算成天數，用來比對問題的時間範圍
const List<String> ziguaUnits = ['天', '週', '月', '年', '萬元', '%'];
const Map<String, int> _unitDays = {'天': 1, '週': 7, '月': 30, '年': 365};
const Map<String, int> _rangeDays = {'一個月內': 30, '三個月內': 90, '半年內': 180};

/// 預設取數宮位：進財看財帛、福德；留財看子女、田宅；其他看事件宮與一起看的宮
List<String> ziguaNumberPalaces(String? topicId, List<String> eventPalaces) => switch (topicId) {
      'income' => const ['財帛', '福德'],
      'saving' => const ['子女', '田宅'],
      _ => [...{...eventPalaces}],
    };

/// 時間範圍在該單位下的上限；不是時間單位或「一年以上」回傳 null
double? ziguaRangeLimit(String range, String unit) {
  final r = _rangeDays[range], u = _unitDays[unit];
  return r == null || u == null ? null : r / u;
}

/// 取數宮位的地支與洛書數，及相加、相乘、相減（大減小）；[range]、[unit] 標出超出問題時間範圍的結果
Map<String, dynamic> ziguaNumbers(zw.Chart c, List<String> palaces, {String range = '', String unit = ''}) {
  final rows = <Map<String, dynamic>>[];
  for (final p in palaces) {
    final i = _idxOf(c, p);
    if (i < 0 || rows.any((r) => r['palace'] == p)) continue;
    rows.add({'palace': p, 'zhi': zw.zhiChars[i], 'n': ziguaLuoshu[i]});
  }
  final ns = [for (final r in rows) r['n'] as int];
  final limit = ziguaRangeLimit(range, unit);
  final combos = <Map<String, dynamic>>[];
  void add(String kind, String expr, int v) =>
      combos.add({'kind': kind, 'expr': expr, 'value': v, 'over': limit != null && v > limit});
  if (ns.length == 1) add('本數', '${ns[0]}', ns[0]);
  if (ns.length >= 2) {
    add('相加', ns.join(' + '), ns.fold(0, (a, b) => a + b));
    add('相乘', ns.join(' × '), ns.fold(1, (a, b) => a * b));
    for (var a = 0; a < ns.length; a++) {
      for (var b = a + 1; b < ns.length; b++) {
        final hi = ns[a] >= ns[b] ? ns[a] : ns[b], lo = ns[a] >= ns[b] ? ns[b] : ns[a];
        if (hi > lo) add('相減', '$hi − $lo', hi - lo);
      }
    }
  }
  return {
    'palaces': rows,
    'combos': combos,
    'limit': limit,
    'notes': [
      '依事件大小判斷用哪一張盤、依客觀事實調整，不可一概而論（大耕進階班 p72）。',
      '洛書數：子1、丑8、寅8、卯3、辰4、巳4、午9、未2、申2、酉7、戌6、亥6；辰、未、戌、丑依後天八卦方位補齊。',
    ],
  };
}

// ---------------------------------------------------------------- 回饋提醒與應驗統計（規劃文件 8.2）
/// 回饋提醒預設天數：依問題時間範圍（一個月內 30、三個月內 90、半年內 180、一年以上 365；沒選範圍 30）
int ziguaRemindDays(String? range) => switch (range) {
      '三個月內' => 90,
      '半年內' => 180,
      '一年以上' => 365,
      _ => 30,
    };

const List<String> _outcomeKeys = ['應驗', '部分應驗', '不準'];

/// 應驗統計：只算新版（v2）已回饋的紀錄，依版本、起卦方式、問題類型分組；少於 5 筆不算比例（pct 為 null）
Map<String, dynamic> ziguaOutcomeStats(List<Map<String, dynamic>> records) {
  final v2 = records.where((r) => r['v'] == 2).toList();
  final judged = v2.where((r) => _outcomeKeys.contains(r['outcome'])).toList();
  Map<String, dynamic> row(String key, String label, List<Map<String, dynamic>> rs) {
    final n = rs.length;
    final counts = {for (final o in _outcomeKeys) o: rs.where((r) => r['outcome'] == o).length};
    return {
      'key': key,
      'label': label,
      'n': n,
      'counts': counts,
      'pct': n < 5 ? null : {for (final o in _outcomeKeys) o: (counts[o]! * 100 / n).round()},
    };
  }

  List<Map<String, dynamic>> group(String field, List<(String, String)> keys) => [
        for (final (k, label) in keys)
          if (judged.any((r) => r[field] == k)) row(k, label, judged.where((r) => r[field] == k).toList()),
      ];
  return {
    'judged': judged.length,
    'pending': v2.length - judged.length,
    'legacy': records.length - v2.length,
    'total': row('all', '全部', judged),
    'groups': [
      {'by': 'school', 'label': '版本', 'rows': group('school', const [('jian', '簡少年版'), ('dageng', '大耕版')])},
      {'by': 'method', 'label': '起卦方式', 'rows': group('method', const [('zodiac', '生肖'), ('number', '數字'), ('time', '時間'), ('natal', '命盤')])},
      {'by': 'topicId', 'label': '問題類型', 'rows': group('topicId', [for (final t in ziguaTopics) (t.id, t.label)])},
    ],
  };
}

// ---------------------------------------------------------------- 問 AI（規劃文件 6.4）
const List<String> ziguaAiPrompts = [
  '請依這張卦盤與事件宮，綜合解讀這件事的走向與關鍵卡點。',
  '吉象與凶象同時出現時，這件事該怎麼取捨與因應？',
  '依卦盤，這件事要注意哪些時機與人事？應期大約落在什麼時候？',
];

/// 帶給 AI 助教的卦盤文字：問題、派別、事件宮、吉凶跡象、數字推算（大耕版）與卦盤本身（[chartText] 由畫面以 chart_text 產生）
String ziguaAiDoc(Map<String, dynamic> cast, Map<String, dynamic> reading, String question, String chartText,
    {Map<String, dynamic>? numbers}) {
  final lines = <String>[
    cast['method'] == 'natal'
        ? '以下是一次紫微占卦的卦盤：用命主自己的本命盤依起卦地支重新立極（大耕進階班 p16，${cast['input']}），'
            '卦盤命宮代表所問的對象或事；請只就這個問題解卦，不要當成命主本人的本命盤論個性或一生。'
        : '以下是一次紫微占卦的卦盤，不是任何人的本命盤：${cast['method'] == 'time' ? '以起卦當下時間排盤' : '亂序盤依起卦地支重新立極'}，'
            '請只就這個問題解卦，不要當成本命盤論個性或一生。',
    '',
    ...ziguaReadingLines(cast, reading, question),
    if (numbers != null && (numbers['combos'] as List).isNotEmpty) ...[
      '',
      '【數字推算（洛書九宮數，大耕進階班 p72）】',
      for (final p in (numbers['palaces'] as List).cast<Map>()) '${p['palace']}（${p['zhi']}）＝${p['n']}',
      for (final x in (numbers['combos'] as List).cast<Map>()) '${x['kind']}：${x['expr']} = ${x['value']}',
    ],
    '',
    '【卦盤】',
    // 亂序盤的命盤文字「命宮」一行是原盤命宮，改成起卦立極後的命宮
    if (cast['method'] == 'time')
      chartText
    else
      [
        for (final l in chartText.split('\n'))
          l.startsWith('命宮：') ? '命宮（依起卦地支立極）：${zw.zhiChars[cast['branch'] as int]}' : l,
      ].join('\n'),
  ];
  return lines.join('\n');
}
