// 看盤題庫：從命盤自動出選擇題、答案由排盤程式算出（與 mobile/quiz.js 同規則，app/fixtures/quiz_questions.json 對跑）
// 題目只用排盤結果，不用人工出題；同一個種子永遠出同一題。
import 'bazi.dart' as bz;
import 'cards_data.dart';
import 'kb.dart';
import 'overlay_rules.dart';
import 'palace_tools.dart' as pt;
import 'patterns.dart' as pat;
import 'relations.dart' as rl;
import 'shensha.dart' as sh;
import 'sihua_trace.dart';
import 'star_system.dart' as ss;
import 'ziwei.dart' as zw;

class QuizType {
  const QuizType(this.id, this.name, this.level, [this.category = '']);
  final String id, name, level, category;
}

/// 教材／格局題型需額外載入的 JSON 資產；未提供時該類題型回傳 null。
class QuizAssets {
  const QuizAssets({this.patterns, this.overlayRules, this.kb});
  final Map<String, dynamic>? patterns;
  final Map<String, dynamic>? overlayRules;
  final Kb? kb;
}

class QuizQuestion {
  const QuizQuestion({
    required this.type,
    required this.typeName,
    required this.level,
    required this.seed,
    required this.prompt,
    required this.options,
    required this.answer,
    required this.basis,
    required this.source,
  });
  final String type, typeName, level, prompt, basis, source;
  final int seed, answer;
  final List<String> options;

  Map<String, Object> toJson() => {
        'type': type,
        'typeName': typeName,
        'level': level,
        'seed': seed,
        'prompt': prompt,
        'options': options,
        'answer': answer,
        'basis': basis,
        'source': source,
      };
}

typedef _Q = ({String prompt, List<String> options, int answer, String basis, String source});

class Quiz {
  static QuizAssets assets = const QuizAssets();

  static const types = [
    QuizType('mingSystem', '命宮主星與星系', '初', '盤面基礎'),
    QuizType('birthHua', '生年四化落宮', '初', '四化飛星'),
    QuizType('flyJi', '宮干化忌沖哪宮', '中', '四化飛星'),
    QuizType('selfHua', '自化', '中', '四化飛星'),
    QuizType('sanfangSha', '三方四正的煞', '中', '宮位四面'),
    QuizType('flank', '夾宮', '中', '宮位四面'),
    QuizType('annualMing', '流年命宮', '初', '運限'),
    QuizType('decadeJi', '大限化忌', '中', '運限'),
    // 盤面基礎（10）
    QuizType('shenPalace', '身宮所在', '初', '盤面基礎'),
    QuizType('bureau', '五行局', '初', '盤面基礎'),
    QuizType('mingZhu', '命主星', '初', '盤面基礎'),
    QuizType('shenZhu', '身主星', '初', '盤面基礎'),
    QuizType('starBrightness', '星曜廟旺平陷', '中', '盤面基礎'),
    QuizType('starPalace', '某主星在何宮', '初', '盤面基礎'),
    QuizType('emptyBorrow', '空宮借對宮主星', '初', '盤面基礎'),
    QuizType('laiyinPalace', '來因宮', '中', '盤面基礎'),
    QuizType('twelveGods', '十二神煞位置', '中', '盤面基礎'),
    QuizType('kongWang', '旬空與截空', '進', '盤面基礎'),
    // 四化飛星（7）
    QuizType('flyLu', '某宮化祿飛入何宮', '中', '四化飛星'),
    QuizType('birthSelfReact', '生年與自化同宮互動', '進', '四化飛星'),
    QuizType('luJiSame', '雙象／祿忌同宮', '中', '四化飛星'),
    QuizType('traceStep', '忌轉忌／祿轉祿落點', '進', '四化飛星'),
    QuizType('faxiang', '自化歸生年法象', '進', '四化飛星'),
    QuizType('specialJi', '特殊忌格辨識', '進', '四化飛星'),
    QuizType('sixInOut', '六內六外判讀', '中', '四化飛星'),
    // 宮位四面（3）
    QuizType('sanheGong', '三方雙星拱', '中', '宮位四面'),
    QuizType('anhePalace', '暗合宮位置', '初', '宮位四面'),
    QuizType('anheHua', '暗祿／暗忌', '進', '宮位四面'),
    // 運限（7）
    QuizType('decadeAge', '幾歲進入哪個大限', '初', '運限'),
    QuizType('xiaoxianPalace', '今年小限在哪一宮', '中', '運限'),
    QuizType('tongxianPalace', '童限在哪一宮', '進', '運限'),
    QuizType('annualHua', '今年流年四化在何星', '中', '運限'),
    QuizType('annualOverlay', '流年某宮疊本命何宮', '中', '運限'),
    QuizType('lunarMonthMing', '農曆流月命宮', '中', '運限'),
    QuizType('timeStackLayer', '三層疊宮落點判斷', '進', '運限'),
    // 格局（2）
    QuizType('patternMatch', '命盤成格判斷', '中', '格局'),
    QuizType('zhongzhouPattern', '中州派格局掃描', '進', '格局'),
    // 教材內容（3）
    QuizType('starInPalaceKb', '星曜落宮講義重點', '中', '教材內容'),
    QuizType('sihuaCardMeaning', '四化牌卡象義', '初', '教材內容'),
    QuizType('overlayRuleText', '進階疊宮規則對應', '進', '教材內容'),
    // 八字輔助（4）
    QuizType('baziDayMaster', '日主五行與強弱', '中', '八字輔助'),
    QuizType('baziTenGod', '八字天干十神', '中', '八字輔助'),
    QuizType('baziNayin', '年柱六十甲子納音', '進', '八字輔助'),
    QuizType('baziLuckAge', '八字起運歲數與順逆', '中', '八字輔助'),
  ];
  /// 題庫小盤只列答題用得到的星：14 主星、六吉、祿存天馬、六煞（同 PWA BOARD_STARS）
  static const boardStars = [
    ...zw.mainStars,
    '左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬',
    '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫',
  ];
  static const _hua = ['祿', '權', '科', '忌'];
  static const _flankNames = ['紫府夾', '日月夾', '昌曲夾', '左右夾', '魁鉞夾', '火鈴夾', '空劫夾', '羊陀夾'];
  static const _noFlank = '沒有成對相夾';
  static const _srcRel = '簡少年 ch11-1 宮位四面（三方四正、夾宮）';

  static int _imul(int a, int b) => (a * b) & 0xFFFFFFFF;

  /// mulberry32：兩端同一串亂數
  static double Function() rng(int seed) {
    var a = seed & 0xFFFFFFFF;
    return () {
      a = (a + 0x6D2B79F5) & 0xFFFFFFFF;
      var t = a;
      t = _imul(t ^ (t >>> 15), t | 1);
      t = (t ^ (t + _imul(t ^ (t >>> 7), t | 61))) & 0xFFFFFFFF;
      return ((t ^ (t >>> 14)) & 0xFFFFFFFF) / 4294967296;
    };
  }

  static int _pick(double Function() r, int n) => (r() * n).floor();

  static List<T> _shuffle<T>(double Function() r, List<T> arr) {
    final a = [...arr];
    for (var i = a.length - 1; i > 0; i--) {
      final j = _pick(r, i + 1);
      final t = a[i];
      a[i] = a[j];
      a[j] = t;
    }
    return a;
  }

  /// 正解＋從 pool 挑 3 個不同的錯誤選項，再打亂
  static (List<String>, int) _options(double Function() r, String answer, List<String> pool) {
    final uniq = <String>[];
    for (final x in pool) {
      if (x != answer && !uniq.contains(x)) uniq.add(x);
    }
    final wrong = _shuffle(r, uniq).take(3).toList();
    final opts = _shuffle(r, [answer, ...wrong]);
    return (opts, opts.indexOf(answer));
  }

  /// 隨機生辰（1940–2009 年，日期 1–28 日），同一個種子同一個人
  static ({int y, int m, int d, int h, int mi, String gender}) randomBirth(int seed) {
    final r = rng(seed);
    final y = 1940 + _pick(r, 70), m = 1 + _pick(r, 12), d = 1 + _pick(r, 28), h = _pick(r, 24), mi = _pick(r, 60);
    return (y: y, m: m, d: d, h: h, mi: mi, gender: r() < 0.5 ? '男' : '女');
  }

  static String _name(zw.Chart c, int i) => c.palaces[i].name;

  /// 宮名加「宮」：命宮不重複（命宮、夫妻宮）
  static String palaceLabel(zw.Chart c, int i) => c.palaces[i].name == '命宮' ? '命宮' : '${c.palaces[i].name}宮';
  static String _pn(zw.Chart c, int i) => palaceLabel(c, i);
  static List<String> _names(zw.Chart c) => [for (final p in c.palaces) p.name];
  static List<String> _mains(zw.Chart c, int i) => c.palaces[i].stars.where(zw.mainStars.contains).toList();

  static String systemLabel(zw.Chart c, int i) {
    final p = ss.identifyStarSystem(c, i);
    if (p.mainStars.isEmpty) return '空宮無正曜';
    return p.mainStars.join() + (p.mainStars.length == 1 ? '獨坐' : '') + (p.isBorrowed ? '（借對宮）' : '');
  }

  static int _starPalace(zw.Chart c, String star) =>
      c.palaces.where((p) => p.stars.contains(star)).firstOrNull?.index ?? -1;

  static _Q? _mingSystem(zw.Chart c, double Function() r, int year, int? focus) {
    final i = focus ?? c.mingIndex;
    final answer = systemLabel(c, i);
    final pool = [for (var j = 0; j < 12; j++) if (j != i) systemLabel(c, j)];
    final prof = ss.identifyStarSystem(c, i);
    final (opts, ans) = _options(r, answer, pool);
    final own = _mains(c, i);
    return (
      prompt: '${_pn(c, i)}是哪一個星系？（${i == c.mingIndex ? '命宮' : '本宮'}沒有主星時借對宮）',
      options: opts,
      answer: ans,
      basis: '${_pn(c, i)}在${c.palaces[i].zhi}，'
          '${own.isNotEmpty ? '主星${own.join('、')}' : '本宮沒有主星，借對宮${_name(c, zw.opposite(i))}的${prof.mainStars.isEmpty ? '（對宮也沒有主星）' : prof.mainStars.join('、')}'}'
          '，是「$answer」，中州派原型「${prof.archetype}」。',
      source: '中州派 60 星系',
    );
  }

  static _Q? _birthHua(zw.Chart c, double Function() r, int year, int? focus) {
    final hua = _hua[_pick(r, 4)];
    String? star;
    var at = -1;
    for (final p in c.palaces) {
      for (final s in p.sihuaMarks.keys) {
        if (at < 0 && p.sihuaMarks[s] == hua) {
          star = s;
          at = p.index;
        }
      }
    }
    if (at < 0) return null;
    final (opts, ans) = _options(r, _name(c, at), _names(c));
    return (
      prompt: '生年化$hua在哪一宮？',
      options: opts,
      answer: ans,
      basis: '${zw.ganChars[c.yearGan]}年生，生年化$hua是$star，$star坐${_pn(c, at)}（${c.palaces[at].zhi}）。',
      source: '生年四化',
    );
  }

  static _Q? _flyJi(zw.Chart c, double Function() r, int year, int? focus) {
    final s = focus ?? _pick(r, 12);
    final ji = pt.flyingFrom(c, s).where((m) => m.hua == '忌').firstOrNull;
    if (ji == null) return null;
    final chong = zw.opposite(ji.target);
    final (opts, ans) = _options(r, _name(c, chong), _names(c));
    final gan = c.palaces[s].gan;
    return (
      prompt: '${_pn(c, s)}宮干$gan化忌，沖哪一宮？',
      options: opts,
      answer: ans,
      basis: '$gan干化忌是${ji.star}，${ji.star}在${_pn(c, ji.target)}，忌入${_name(c, ji.target)}、沖對宮${_name(c, chong)}。'
          '${ji.target == s ? '（忌星就在本宮，是自化忌）' : ''}',
      source: '宮干飛化（忌沖對宮）',
    );
  }

  static _Q? _selfHua(zw.Chart c, double Function() r, int year, int? focus) {
    final own = pt.selfHuaOf(c).where((x) => x.kind == '離心').toList();
    if (own.isEmpty) return null;
    final hit = own[_pick(r, own.length)];
    final has = {for (final x in own) if (x.hua == hit.hua) x.palace};
    final pool = [for (var j = 0; j < 12; j++) if (!has.contains(j)) _name(c, j)];
    if (pool.length < 3) return null;
    final (opts, ans) = _options(r, _name(c, hit.palace), pool);
    return (
      prompt: '下列哪一宮有自化${hit.hua}（本宮宮干化出本宮的星，離心自化）？',
      options: opts,
      answer: ans,
      basis: '${_pn(c, hit.palace)}宮干${c.palaces[hit.palace].gan}，化${hit.hua}是${hit.star}，${hit.star}就在本宮，所以是自化${hit.hua}。',
      source: '自化（離心）',
    );
  }

  static _Q? _sanfangSha(zw.Chart c, double Function() r, int year, int? focus) {
    final i = focus ?? _pick(r, 12);
    final rel = rl.palaceRelations(c, i);
    final parts = [for (final x in rel.szz) '${x.role}${_name(c, x.index)}：${x.bad.isEmpty ? '無' : x.bad.join('、')}'];
    final n = rel.szz.fold<int>(0, (a, x) => a + x.bad.length);
    final (opts, ans) = _options(r, '$n', const ['0', '1', '2', '3', '4', '5', '6']);
    return (
      prompt: '${_pn(c, i)}的三方四正（本宮、對宮、兩個三合宮）共有幾顆六煞（擎羊、陀羅、火星、鈴星、地空、地劫）？',
      options: opts,
      answer: ans,
      basis: '${parts.join('；')}，共 $n 顆。',
      source: _srcRel,
    );
  }

  static List<rl.RelFlank> _starFlanks(rl.PalaceRelations rel) =>
      rel.flank.where((p) => _flankNames.any(p.name.startsWith)).toList();

  static _Q? _flank(zw.Chart c, double Function() r, int year, int? focus) {
    if (focus != null) {
      // 指定宮位（範例盤練習）：沒有成對相夾時正解就是「沒有成對相夾」
      final rel = rl.palaceRelations(c, focus);
      final pairs = _starFlanks(rel);
      if (pairs.isEmpty) {
        final (opts, ans) = _options(r, _noFlank, _flankNames);
        return (
          prompt: '${_pn(c, focus)}被哪些星成對相夾？',
          options: opts,
          answer: ans,
          basis: '左右鄰宮是${_name(c, rel.flankIndex[0])}、${_name(c, rel.flankIndex[1])}，沒有成對相夾的星。',
          source: _srcRel,
        );
      }
      return _flankQuestion(c, r, focus, rel, pairs);
    }
    final cand = <(int, rl.PalaceRelations, List<rl.RelFlank>)>[];
    for (var j = 0; j < 12; j++) {
      final rel = rl.palaceRelations(c, j);
      final pairs = _starFlanks(rel);
      if (pairs.isNotEmpty) cand.add((j, rel, pairs));
    }
    if (cand.isEmpty) return null;
    final (i, rel, pairs) = cand[_pick(r, cand.length)];
    return _flankQuestion(c, r, i, rel, pairs);
  }

  static _Q _flankQuestion(zw.Chart c, double Function() r, int i, rl.PalaceRelations rel, List<rl.RelFlank> pairs) {
    final base = [for (final p in pairs) _flankNames.firstWhere(p.name.startsWith)];
    final answer = base.join('、');
    final (opts, ans) = _options(r, answer, [..._flankNames.where((f) => !base.contains(f)), _noFlank]);
    final left = rel.flankIndex[0], right = rel.flankIndex[1];
    return (
      prompt: '${_pn(c, i)}被哪些星成對相夾？',
      options: opts,
      answer: ans,
      basis: '左右鄰宮是${_name(c, left)}、${_name(c, right)}：'
          '${[for (final p in pairs) '${p.pair.join('與')}成${p.name}${p.ok ? '' : '（本宮沒有煞忌，羊陀夾不成立）'}'].join('；')}。',
      source: _srcRel,
    );
  }

  static _Q? _annualMing(zw.Chart c, double Function() r, int year, int? focus) {
    final y = year - 5 + _pick(r, 11);
    final per = zw.yearPeriod(y, geng: c.geng, school: c.school);
    final at = per.mingIndex;
    final (opts, ans) = _options(r, _name(c, at), _names(c));
    final zhi = zw.zhiChars[per.zhi];
    return (
      prompt: '$y 年（${per.gz}年）流年命宮在本命哪一宮？',
      options: opts,
      answer: ans,
      basis: '${per.gz}年地支$zhi，流年命宮在$zhi宮，本命這一格是${_name(c, at)}。',
      source: '流年命宮（以流年地支起）',
    );
  }

  static _Q? _decadeJi(zw.Chart c, double Function() r, int year, int? focus) {
    final ps = c.palaces.where((p) => p.decade != null && p.decade![0] <= 80).toList();
    if (ps.isEmpty) return null;
    final p = ps[_pick(r, ps.length)];
    final per = zw.decadeOf(c, p.decade![0]);
    final star = per.sihuaMap['忌']!;
    final at = _starPalace(c, star);
    if (at < 0) return null;
    final (opts, ans) = _options(r, _name(c, at), _names(c));
    return (
      prompt: '${per.label}大限（大限命宮在本命${p.name}，宮干${p.gan}）的大限化忌入本命哪一宮？',
      options: opts,
      answer: ans,
      basis: '${p.gan}干化忌是$star，$star在本命${_pn(c, at)}。',
      source: '大限四化',
    );
  }

  static _Q? _shenPalace(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final ans = _name(c, c.shenIndex);
    final (opts, idx) = _options(r, ans, _names(c));
    return (
      prompt: '這張命盤的「身宮」落在哪一個宮位？',
      options: opts,
      answer: idx,
      basis: '身宮與$ans同宮（${c.palaces[c.shenIndex].zhi}宮）。',
      source: '簡少年 ch9-10 p10–14（身宮依出生時辰定）',
    );
  }

  static _Q? _bureau(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final mp = c.palaces[c.mingIndex];
    const pool = ['水二局', '木三局', '金四局', '土五局', '火六局'];
    final (opts, idx) = _options(r, c.bureau, pool);
    return (
      prompt: '這張命盤的「五行局」是哪一局？',
      options: opts,
      answer: idx,
      basis: '命宮干支為${mp.gan}${mp.zhi}，納音定局為「${c.bureau}」。',
      source: '安星法（命宮干支納音定五行局）',
    );
  }

  static _Q? _mingZhu(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final ans = sh.mingZhu(c);
    const pool = ['貪狼', '巨門', '祿存', '文曲', '廉貞', '武曲', '破軍'];
    final (opts, idx) = _options(r, ans, pool);
    return (
      prompt: '這張命盤的「命主」是哪一顆星？',
      options: opts,
      answer: idx,
      basis: '命宮地支為「${c.palaces[c.mingIndex].zhi}」，依全書安星表對應命主為「$ans」。',
      source: '紫微斗數全書（命主以命宮地支起）',
    );
  }

  static _Q? _shenZhu(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final ans = sh.shenZhu(c);
    const pool = ['火星', '天相', '天梁', '天同', '文昌', '天機'];
    final (opts, idx) = _options(r, ans, pool);
    return (
      prompt: '這張命盤的「身主」是哪一顆星？',
      options: opts,
      answer: idx,
      basis: '生年地支為「${zw.zhiChars[c.yearZhi]}」，依全書安星表對應身主為「$ans」。',
      source: '紫微斗數全書（身主以生年地支起）',
    );
  }

  static _Q? _starBrightness(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final items = <(int i, String star, String br)>[];
    for (var i = 0; i < 12; i++) {
      final p = c.palaces[i];
      for (final s in p.stars) {
        final b = p.brightness[s];
        if (b != null && b.isNotEmpty && b != '-') items.add((i, s, b));
      }
    }
    if (items.isEmpty) return null;
    final it = items[_pick(r, items.length)];
    final p = c.palaces[it.$1];
    final pool = c.school.brightnessSchool == '中州'
        ? const ['廟', '旺', '平', '閒', '陷']
        : const ['廟', '旺', '得', '利', '平', '不', '陷'];
    final (opts, idx) = _options(r, it.$3, pool);
    return (
      prompt: '落在${p.name}（${p.zhi}宮）的「${it.$2}」亮度為何？',
      options: opts,
      answer: idx,
      basis: '${it.$2}在${p.zhi}宮為「${it.$3}」（${c.school.brightnessSchool}亮度表）。',
      source: '星曜亮度表（${c.school.brightnessSchool}）',
    );
  }

  static _Q? _starPalaceQ(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final star = zw.mainStars[_pick(r, zw.mainStars.length)];
    final i = _starPalace(c, star);
    if (i < 0) return null;
    final ans = _name(c, i);
    final (opts, idx) = _options(r, ans, _names(c));
    return (
      prompt: '這張命盤的「$star」落在哪一個宮位？',
      options: opts,
      answer: idx,
      basis: '$star在本命盤的$ans（${c.palaces[i].gan}${c.palaces[i].zhi}）。',
      source: '十四主星安星',
    );
  }

  static _Q? _emptyBorrow(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final cands = <(int i, int opp, String ans)>[];
    for (var i = 0; i < 12; i++) {
      if (_mains(c, i).isNotEmpty) continue;
      final opp = zw.opposite(i);
      final om = _mains(c, opp);
      if (om.isNotEmpty) cands.add((i, opp, om.join('、')));
    }
    if (cands.isEmpty) return null;
    final hit = cands[_pick(r, cands.length)];
    final pool = <String>{
      for (var k = 0; k < 12; k++)
        if (_mains(c, k).isNotEmpty) _mains(c, k).join('、'),
      '紫微、天府', '天機、太陰', '太陽、巨門', '武曲、貪狼', '天同、天梁',
    }.where((x) => x != hit.$3).toList();
    if (pool.length < 3) return null;
    final (opts, idx) = _options(r, hit.$3, pool);
    return (
      prompt: '${_pn(c, hit.$1)}沒有主星（空宮），借對宮（${_pn(c, hit.$2)}）哪幾顆主星來用？',
      options: opts,
      answer: idx,
      basis: '${_pn(c, hit.$1)}對宮為${_pn(c, hit.$2)}，內有主星「${hit.$3}」，空宮時借入判讀。',
      source: '簡少年 ch11-1（空宮借對宮）',
    );
  }

  static _Q? _laiyinPalace(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final i = pt.laiyinIndex(c);
    final p = c.palaces[i];
    final (opts, idx) = _options(r, p.name, _names(c));
    return (
      prompt: '這張命盤的「來因宮」是哪一個宮位？',
      options: opts,
      answer: idx,
      basis: '生年天干為「${zw.ganChars[c.yearGan]}」，本命盤同干「${p.gan}」在${p.name}（${p.gan}${p.zhi}），即來因宮。',
      source: '欽天四化（來因宮＝與生年同干之宮）',
    );
  }

  static _Q? _twelveGods(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final groups = sh.twelveGodsOf(c);
    final gInfo = sh.twelveGodGroups[_pick(r, sh.twelveGodGroups.length)];
    final ring = groups[gInfo.key]!;
    final gName = gInfo.names[_pick(r, gInfo.names.length)];
    final pos = ring.indexOf(gName);
    if (pos < 0) return null;
    final ans = _name(c, pos);
    final (opts, idx) = _options(r, ans, _names(c));
    return (
      prompt: '十二神煞的「$gName」（${gInfo.label}）落在這張命盤哪一個宮位？',
      options: opts,
      answer: idx,
      basis: '${gInfo.label}依規則排布，「$gName」位於${c.palaces[pos].zhi}宮（本命${_pn(c, pos)}）。',
      source: '十二神煞（${gInfo.label}）',
    );
  }

  static _Q? _kongWang(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final pos = sh.shenshaOf(c);
    final kind = _pick(r, 2) == 0 ? '截空' : '旬空';
    final posIdx = pos[kind];
    if (posIdx == null) return null;
    final ans = _name(c, posIdx);
    final (opts, idx) = _options(r, ans, _names(c));
    return (
      prompt: '這張命盤的「$kind」落在哪一個宮位？',
      options: opts,
      answer: idx,
      basis: '生年干支為${zw.ganChars[c.yearGan]}${zw.zhiChars[c.yearZhi]}，正$kind落在${c.palaces[posIdx].zhi}宮（本命${_pn(c, posIdx)}）。',
      source: '雜曜空亡（五鼠遁定截空／六十甲子旬中空亡）',
    );
  }

  static _Q? _flyLu(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final i = focus ?? _pick(r, 12);
    final lu = pt.flyingFrom(c, i).where((m) => m.hua == '祿').first;
    final ans = _name(c, lu.target);
    final (opts, idx) = _options(r, ans, _names(c));
    return (
      prompt: '${_pn(c, i)}（宮干${c.palaces[i].gan}）飛出的「化祿（${lu.star}）」落在哪一個宮位？',
      options: opts,
      answer: idx,
      basis: '${c.palaces[i].gan}干化祿在${lu.star}，${lu.star}位於${_pn(c, lu.target)}。',
      source: '飛星四化（宮干四化）',
    );
  }

  static _Q? _birthSelfReact(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final list = pt.birthSelfReactions(c);
    if (list.isEmpty) return null;
    final rx = list[_pick(r, list.length)];
    final kind = rx.kind.startsWith('同象') && rx.kind.endsWith('出') ? '同象流出' : rx.kind;
    const pool = ['同象聚氣', '同象流出', '祿忌交戰', '雙象交感'];
    final (opts, idx) = _options(r, kind, pool);
    return (
      prompt: '${_pn(c, rx.palace)}有生年${rx.birthStar}化${rx.birthHua}，又逢${rx.selfHua.kind}自化${rx.selfHua.star}化${rx.selfHua.hua}，這屬於哪一種四化感應？',
      options: opts,
      answer: idx,
      basis: rx.summary,
      source: '欽天四化（生年與自化同宮互動）',
    );
  }

  static _Q? _luJiSame(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final mingFly = pt.flyingFrom(c, c.mingIndex);
    final mingLu = mingFly.where((m) => m.hua == '祿').first;
    final mingJi = mingFly.where((m) => m.hua == '忌').first;
    final hits = <(int i, String why)>[];
    for (var i = 0; i < 12; i++) {
      final marks = c.palaces[i].sihuaMarks;
      final bLu = [for (final e in marks.entries) if (e.value == '祿') e.key];
      final bJi = [for (final e in marks.entries) if (e.value == '忌') e.key];
      final hasLu = bLu.isNotEmpty || mingLu.target == i;
      final hasJi = bJi.isNotEmpty || mingJi.target == i;
      if (hasLu && hasJi) {
        final luText = bLu.isNotEmpty ? '生年${bLu.first}化祿' : '命宮飛${mingLu.star}化祿';
        final jiText = bJi.isNotEmpty ? '生年${bJi.first}化忌' : '命宮飛${mingJi.star}化忌';
        hits.add((i, '$luText與$jiText同會於${_pn(c, i)}'));
      }
    }
    if (hits.isEmpty) return null;
    final h = hits[_pick(r, hits.length)];
    final ans = _name(c, h.$1);
    final (opts, idx) = _options(r, ans, _names(c));
    return (
      prompt: '哪一個宮位同時會集了「化祿」與「化忌」（生年四化或命宮飛星疊合）？',
      options: opts,
      answer: idx,
      basis: '${h.$2}，形成祿忌雙象交會。',
      source: '四化象義（雙象／祿忌同宮）',
    );
  }

  static _Q? _traceStep(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final hua = _pick(r, 2) == 0 ? '忌' : '祿';
    final i = focus ?? _pick(r, 12);
    final res = SihuaTraceEngine.trace(chart: c, startPalace: i, hua: hua);
    if (res.steps.isEmpty) return null;
    final ans = _name(c, res.finalPalace);
    final (opts, idx) = _options(r, ans, _names(c));
    final path = [
      for (final s in res.steps) '${s.sourceName}(${s.sourceGanZhi})化${s.hua}[${s.star}]→${s.targetName}',
    ].join('；');
    return (
      prompt: '從${_pn(c, i)}發動「$hua轉$hua」（追到底），最終落點停在哪一個宮位？',
      options: opts,
      answer: idx,
      basis: '$path。',
      source: '飛星四化追蹤（四化轉化追蹤）',
    );
  }

  static _Q? _faxiang(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final list = pt.faxiangOf(c);
    if (list.isEmpty) return null;
    final fx = list[_pick(r, list.length)];
    final (opts, idx) = _options(r, fx.birthPalaceName, _names(c));
    return (
      prompt: '${_pn(c, fx.palace)}自化${fx.selfHua.star}化${fx.selfHua.hua}（用位），往生年盤「法象歸體」會對應到哪一個宮位？',
      options: opts,
      answer: idx,
      basis: '${_pn(c, fx.palace)}自化${fx.selfHua.hua}法象歸回生年${fx.birthStar}化${fx.selfHua.hua}所在的${_pn(c, fx.birthPalace)}（${fx.relationType}）。',
      source: '欽天四化（體用對待與法象歸體）',
    );
  }

  static _Q? _specialJi(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final hits = pt.scanSpecialJiPatterns(c);
    if (hits.isEmpty) return null;
    String norm(String n) => n.startsWith('絕命忌') ? '絕命忌' : n;
    final present = {for (final h in hits) norm(h.name)};
    final pool = const ['逆水忌', '順水忌', '拆馬忌', '絕命忌', '糾纏忌', '破庫忌', '庫忌']
        .where((n) => !present.contains(n))
        .toList();
    if (pool.length < 3) return null;
    final sp = hits[_pick(r, hits.length)];
    final ans = norm(sp.name);
    final (opts, idx) = _options(r, ans, pool);
    return (
      prompt: '這張命盤在${_pn(c, sp.sourcePalace)}（相關星曜：${sp.stars.join('、')}）出現了哪一種特殊化忌格局？',
      options: opts,
      answer: idx,
      basis: sp.summary,
      source: '飛星忌格（逆水／順水／拆馬／破庫等）',
    );
  }

  static _Q? _sixInOut(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final src = focus ?? _pick(r, 12);
    final hua = _pick(r, 2) == 0 ? '忌' : '祿';
    final mark = pt.flyingFrom(c, src).where((m) => m.hua == hua).first;
    final sIn = pt.isInternalPalaceName(_name(c, src));
    final tIn = pt.isInternalPalaceName(_name(c, mark.target));
    final ans = '${sIn ? '我宮' : '他宮'}飛${tIn ? '我宮' : '他宮'}（${sIn ? '六內' : '六外'}→${tIn ? '六內' : '六外'}）';
    const pool = [
      '我宮飛我宮（六內→六內）',
      '我宮飛他宮（六內→六外）',
      '他宮飛我宮（六外→六內）',
      '他宮飛他宮（六外→六外）',
    ];
    final (opts, idx) = _options(r, ans, pool);
    return (
      prompt: '${_pn(c, src)}化$hua（${mark.star}）飛入${_pn(c, mark.target)}，依六內六外體系屬於哪一種流向？',
      options: opts,
      answer: idx,
      basis: '六內（我宮）為命、兄、財、疾、官、田；六外（他宮）為夫、子、遷、友、福、父。${_name(c, src)}為${sIn ? '六內' : '六外'}、${_name(c, mark.target)}為${tIn ? '六內' : '六外'}。',
      source: '六內六外（我宮／他宮對待）',
    );
  }

  static _Q? _sanheGong(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    String canon(String n) => switch (n) {
          '左右拱' => '左右拱（左輔右弼）',
          '昌曲拱' => '昌曲拱（文昌文曲）',
          '魁鉞拱' => '魁鉞拱（天魁天鉞）',
          '祿馬拱' => '祿馬拱（祿存天馬）',
          _ => n.startsWith('三奇拱') ? '三奇拱（祿權科）' : n,
        };
    const allCanon = ['左右拱（左輔右弼）', '昌曲拱（文昌文曲）', '魁鉞拱（天魁天鉞）', '祿馬拱（祿存天馬）', '三奇拱（祿權科）'];
    final cands = <(int i, String ans, List<String> pool)>[];
    for (var i = 0; i < 12; i++) {
      final rel = rl.palaceRelations(c, i);
      final goods = [for (final g in rel.gong) if (g.kind == '吉') canon(g.name)];
      if (goods.isEmpty) continue;
      final present = goods.toSet();
      final pool = [for (final x in allCanon) if (!present.contains(x)) x];
      if (pool.length < 3) continue;
      for (final g in goods) {
        cands.add((i, g, pool));
      }
    }
    if (cands.isEmpty) return null;
    final h = cands[_pick(r, cands.length)];
    final (opts, idx) = _options(r, h.$2, h.$3);
    return (
      prompt: '在${_pn(c, h.$1)}的三方四正中，出現了哪一種吉格（雙星拱／三奇拱）？',
      options: opts,
      answer: idx,
      basis: '${_pn(c, h.$1)}的三方四正同時集齊${h.$2}。',
      source: '簡少年 ch11-1（三方雙星拱）',
    );
  }

  static _Q? _anhePalace(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final i = focus ?? _pick(r, 12);
    final j = zw.anhe(i);
    final ans = _name(c, j);
    final (opts, idx) = _options(r, ans, _names(c));
    return (
      prompt: '這張命盤的「${_pn(c, i)}（${c.palaces[i].zhi}）」暗合（六合）哪一個宮位？',
      options: opts,
      answer: idx,
      basis: '地支六合（子丑、寅亥、卯戌、辰酉、巳申、午未），與${c.palaces[i].zhi}相合為${c.palaces[j].zhi}宮（${_pn(c, j)}）。',
      source: '簡少年 ch10-1 p125（暗合宮六合）',
    );
  }

  static _Q? _anheHua(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final cands = <(int i, int partner, String star, String hua)>[];
    for (var i = 0; i < 12; i++) {
      final rel = rl.palaceRelations(c, i);
      for (final h in rel.anheHua) {
        if (h.$1 == '本命' && _hua.contains(h.$3)) {
          cands.add((i, rel.anheIndex, h.$2, h.$3));
        }
      }
    }
    if (cands.isEmpty) return null;
    final it = cands[_pick(r, cands.length)];
    final ansKey = '暗${it.$4}';
    const mapDesc = {
      '暗祿': '暗祿（不為人知的財源或助力）',
      '暗權': '暗權（幕後實際掌握的權力）',
      '暗科': '暗科（小圈子或專業領域出名）',
      '暗忌': '暗忌（不為人知的煩惱或執著）',
    };
    final ans = mapDesc[ansKey]!;
    final (opts, idx) = _options(r, ans, mapDesc.values.toList());
    return (
      prompt: '${_pn(c, it.$1)}的暗合宮（${_pn(c, it.$2)}）帶有${it.$3}生年四化，稱為哪一種「暗化」？',
      options: opts,
      answer: idx,
      basis: '${_pn(c, it.$1)}暗合${_pn(c, it.$2)}，對側${it.$3}化${it.$4}形成「$ansKey」：${rl.anheMeaning[ansKey] ?? ''}。',
      source: '簡少年 ch10-1 p131（暗合宮四化）',
    );
  }

  static _Q? _decadeAge(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final withDec = [for (final p in c.palaces) if (p.decade != null) p];
    if (withDec.isEmpty) return null;
    final p = withDec[_pick(r, withDec.length)];
    final age = (p.decade![0] + p.decade![1]) ~/ 2;
    final (opts, idx) = _options(r, p.name, _names(c));
    return (
      prompt: '這張命盤在虛歲 $age 歲時，大限命宮走進哪一個宮位？',
      options: opts,
      answer: idx,
      basis: '${_pn(c, p.index)}大限區間為 ${p.decade![0]}–${p.decade![1]} 虛歲，$age 歲正落於此限。',
      source: '大限起運與順逆（${c.dayunDirection > 0 ? '順行' : '逆行'}）',
    );
  }

  static _Q? _xiaoxianPalace(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final y = year + _pick(r, 11) - 5;
    final age = y - c.lunar.year + 1;
    if (age < 1) return null;
    final sm = zw.xiaoxian(c, age);
    final ans = _name(c, sm.mingIndex);
    final (opts, idx) = _options(r, ans, _names(c));
    return (
      prompt: '$y 年（虛歲 $age 歲）這張命盤的「小限命宮」落在哪一個本命宮位？',
      options: opts,
      answer: idx,
      basis: '$y 年虛歲 $age 歲，依「${c.school.xiaoxian}」推算，小限命宮在${c.palaces[sm.mingIndex].zhi}宮（本命${_pn(c, sm.mingIndex)}）。',
      source: '小限運限',
    );
  }

  static _Q? _tongxianPalace(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final starts = [for (final p in c.palaces) if (p.decade != null) p.decade![0]];
    if (starts.isEmpty) return null;
    final start = starts.reduce((a, b) => a < b ? a : b);
    final maxAge = start - 1 < 6 ? start - 1 : 6;
    if (maxAge < 1) return null;
    final age = 1 + _pick(r, maxAge);
    final tx = zw.tongxianOf(c, age);
    if (tx == null) return null;
    final ans = _name(c, tx.mingIndex);
    final (opts, idx) = _options(r, ans, zw.tongxianPalaces);
    return (
      prompt: '依簡少年講義童限次序（1命2財3疾4夫5福6官），虛歲 $age 歲的「童限」應看本命哪一宮？',
      options: opts,
      answer: idx,
      basis: '童限虛歲 1–6 歲依序看命、財、疾、夫、福、官，故 $age 歲看「$ans」。',
      source: '簡少年講義童限（1命2財3疾4夫5福6官）',
    );
  }

  static _Q? _annualHua(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final y = year + _pick(r, 11) - 5;
    final yp = zw.yearPeriod(y, geng: c.geng, school: c.school);
    final hua = _hua[_pick(r, 4)];
    final ans = yp.sihuaMap[hua]!;
    const pool = [
      '紫微', '天機', '太陽', '武曲', '天同', '廉貞', '太陰', '貪狼', '巨門',
      '天梁', '破軍', '文昌', '文曲', '左輔', '右弼',
    ];
    final (opts, idx) = _options(r, ans, pool);
    final quad = [for (final h in _hua) '${yp.sihuaMap[h]}化$h'].join('、');
    return (
      prompt: '$y 年（流年干「${zw.ganChars[yp.gan]}」）的「流年化$hua」是哪一顆星？',
      options: opts,
      answer: idx,
      basis: '$y 年流年天干為${zw.ganChars[yp.gan]}，四化為$quad，故化$hua在$ans。',
      source: '十天干四化（流年四化）',
    );
  }

  static _Q? _annualOverlay(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final y = year + _pick(r, 11) - 5;
    final yp = zw.yearPeriod(y, geng: c.geng, school: c.school);
    const targets = ['夫妻', '財帛', '官祿', '遷移', '福德', '田宅', '疾厄'];
    final target = targets[_pick(r, targets.length)];
    var idxPal = -1;
    for (var k = 0; k < 12; k++) {
      if (yp.names[k] == target) {
        idxPal = k;
        break;
      }
    }
    if (idxPal < 0) return null;
    final ans = _name(c, idxPal);
    final (opts, idx) = _options(r, ans, _names(c));
    return (
      prompt: '$y 年的「流年$target」疊在本命盤的哪一個宮位？',
      options: opts,
      answer: idx,
      basis: '$y 年流年命宮在${zw.zhiChars[yp.zhi]}（本命${_pn(c, yp.mingIndex)}），逆排流年$target落於${c.palaces[idxPal].zhi}宮，即本命${_pn(c, idxPal)}。',
      source: '三盤疊宮（流年疊本命）',
    );
  }

  static _Q? _lunarMonthMing(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final y = year + _pick(r, 5) - 2;
    final m = 1 + _pick(r, 12);
    final mp = zw.monthPeriod(c, y, m);
    final ans = _name(c, mp.mingIndex);
    final (opts, idx) = _options(r, ans, _names(c));
    return (
      prompt: '$y 年「農曆 $m 月」的流月命宮落在這張命盤的哪一個本命宮位？',
      options: opts,
      answer: idx,
      basis: '$y 年斗君在${c.palaces[zw.doujun(c, y)].zhi}宮為正月，順推至農曆 $m 月在${c.palaces[mp.mingIndex].zhi}宮（本命${_pn(c, mp.mingIndex)}）。',
      source: '大耕入門班 p21–22（斗君起正月定流月）',
    );
  }

  static _Q? _timeStackLayer(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final y = year + _pick(r, 11) - 5;
    if (y - c.lunar.year + 1 < 1) return null;
    final ov = zw.overlay(c, y);
    final jiStar = ov.annual.sihuaMap['忌']!;
    final i = _starPalace(c, jiStar);
    if (i < 0) return null;
    final cell = overlayCell(c, ov, i);
    final ans = '本命${cell['natal']}・大限${cell['decade']}・流年${cell['annual']}';
    final pool = <String>[];
    for (var k = 1; k <= 6; k++) {
      final d = ov.decade.names[(i + k) % 12]!;
      final a = ov.annual.names[(i + k * 2) % 12]!;
      final cand = '本命${cell['natal']}・大限$d・流年$a';
      if (cand != ans && !pool.contains(cand)) pool.add(cand);
    }
    if (pool.length < 3) return null;
    final (opts, idx) = _options(r, ans, pool);
    return (
      prompt: '$y 年流年化忌星「$jiStar」落宮的三盤疊宮組合（本命・大限・流年）為何？',
      options: opts,
      answer: idx,
      basis: '$jiStar落於本命${cell['natal']}（${c.palaces[i].zhi}宮），$y 年該格同時疊大限${cell['decade']}與流年${cell['annual']}。',
      source: '時間疊併層（本命・大限・流年）',
    );
  }

  static _Q? _patternMatch(zw.Chart c, double Function() r, int year, int? focus, QuizAssets assets) {
    final data = assets.patterns;
    if (data == null) return null;
    final hits = pat.findPatterns(c, data);
    if (hits.isEmpty) return null;
    final hitNames = {for (final h in hits) h.name};
    final pool = <String>[];
    final seen = <String>{};
    for (final p in (data['patterns'] as List? ?? const [])) {
      final m = p as Map;
      if (m['enabled'] == false) continue;
      final name = m['name'] as String;
      if (!hitNames.contains(name) && seen.add(name)) pool.add(name);
    }
    if (pool.length < 3) return null;
    final h = hits[_pick(r, hits.length)];
    final (opts, idx) = _options(r, h.name, pool);
    return (
      prompt: '這張命盤符合下列哪一個傳統紫微格局（依星曜與四化條件判定）？',
      options: opts,
      answer: idx,
      basis: '${h.name}（${h.kind}・${h.palace}）：${h.reading}',
      source: '格局資料庫（patterns.json）',
    );
  }

  static _Q? _zhongzhouPattern(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final hits = ss.scanZhongzhouPatterns(c);
    if (hits.isEmpty) return null;
    const allNames = [
      '刑忌夾印格',
      '財蔭夾印格',
      '火貪格',
      '鈴貪格',
      '火羊格（火金鑄劍）',
      '鈴陀格（暗金琢磨）',
      '祿馬交馳格',
    ];
    final hitNames = {for (final h in hits) h.name};
    final pool = [for (final n in allNames) if (!hitNames.contains(n)) n];
    if (pool.length < 3) return null;
    final h = hits[_pick(r, hits.length)];
    final (opts, idx) = _options(r, h.name, pool);
    return (
      prompt: '以中州派格局條件掃描這張命盤，符合了下列哪一項特殊結構？',
      options: opts,
      answer: idx,
      basis: h.summary,
      source: '中州派格局（星系與夾局掃描）',
    );
  }

  static _Q? _starInPalaceKb(zw.Chart c, double Function() r, int year, int? focus, QuizAssets assets) {
    final kb = assets.kb;
    if (kb == null) return null;
    final hits = <({String star, String palace, String summary, int page})>[];
    for (var i = 0; i < 12; i++) {
      final p = c.palaces[i];
      for (final s in p.stars) {
        if (!zw.mainStars.contains(s)) continue;
        final e = kb.starPalace(s, p.name);
        if (e != null && e.summary.isNotEmpty) {
          hits.add((star: s, palace: p.name, summary: e.summary, page: e.page));
        }
      }
    }
    if (hits.isEmpty) return null;
    final hit = hits[_pick(r, hits.length)];
    final pool = <String>[];
    final seen = <String>{hit.summary};
    for (final e in kb.entries) {
      if (e.type != 'star_palace' || e.summary.isEmpty) continue;
      if (seen.add(e.summary)) pool.add(e.summary);
    }
    if (pool.length < 3) return null;
    final (opts, idx) = _options(r, hit.summary, pool);
    return (
      prompt: '在簡少年講義裡，「${hit.star}」落在「${hit.palace}」通常代表什麼重點？',
      options: opts,
      answer: idx,
      basis: '${hit.star}在${fullPalace(hit.palace)}：${hit.summary}',
      source: '簡少年講義（入門班 p${hit.page}）',
    );
  }

  static _Q? _sihuaCardMeaning(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final pairs = <(String star, String hua)>[];
    for (var i = 0; i < 12; i++) {
      final marks = c.palaces[i].sihuaMarks;
      for (final h in _hua) {
        for (final e in marks.entries) {
          if (e.value == h) pairs.add((e.key, h));
        }
      }
    }
    if (pairs.isEmpty) return null;
    final target = pairs[_pick(r, pairs.length)];
    final card = allZiweiCards.firstWhere((x) => x.id == 'aux.化${target.$2}');
    const pool = ['化祿', '化權', '化科', '化忌'];
    final (opts, idx) = _options(r, card.name, pool);
    return (
      prompt: '大耕老師紫微牌卡關鍵詞為「${card.keywords}」，這對應本命盤「${target.$1}」的哪一個生年四化？',
      options: opts,
      answer: idx,
      basis: '${card.name}（此盤在${target.$1}）：${card.uprightReading}',
      source: '大耕《超準紫微牌》（${card.id}）',
    );
  }

  static _Q? _overlayRuleText(zw.Chart c, double Function() r, int year, int? focus, QuizAssets assets) {
    final rules = assets.overlayRules;
    if (rules == null) return null;
    final y = year + _pick(r, 11) - 5;
    if (y - c.lunar.year + 1 < 1) return null;
    final ov = zw.overlay(c, y);
    final hits = overlayRuleHits(c, ov, rules);
    if (hits.isEmpty) return null;
    final chosen = hits[_pick(r, hits.length)];
    final rule = chosen.$2;
    final ans = rule['reading'] as String;
    final pool = <String>[];
    final seen = <String>{ans};
    for (final s in (rules['stack'] as List? ?? const [])) {
      final rd = (s as Map)['reading'] as String? ?? '';
      if (rd.isNotEmpty && seen.add(rd)) pool.add(rd);
    }
    if (pool.length < 3) return null;
    final when = rule['when'] as Map;
    final condParts = [
      if (when['annual'] != null) '流年${when['annual']}',
      if (when['decade'] != null) '大限${when['decade']}',
      if (when['natal'] != null) '本命${when['natal']}',
    ];
    final condText = condParts.join(' 疊 ');
    final page = ((rule['source'] as Map?)?['page'] ?? '').toString();
    final (opts, idx) = _options(r, ans, pool);
    return (
      prompt: '$y 年疊宮觸發「$condText」（${c.palaces[chosen.$1].zhi}宮），依大耕進階班疊宮規則對應下列哪一項解讀？',
      options: opts,
      answer: idx,
      basis: '「$condText」：$ans',
      source: '大耕進階班（疊宮規則 p$page）',
    );
  }

  static _Q? _baziDayMaster(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final p = bz.baziPillars(c);
    final ds = bz.dayStrength(c);
    final dm = '${zw.ganChars[p[2].$1]}${bz.wuxingNames[bz.ganElement(p[2].$1)]}';
    final ans = '$dm・${ds.label}';
    final pool = [
      for (final tier in const ['身強', '偏強', '偏弱', '身弱']) '$dm・$tier',
    ];
    final (opts, idx) = _options(r, ans, pool);
    return (
      prompt: '依這張命盤的八字四柱排盤，日主五行與身強弱判定為何？',
      options: opts,
      answer: idx,
      basis: '日柱干支為${bz.gz(p[2])}，日主為$dm，八字強弱計分 ${ds.score} 分，判為「${ds.label}」。',
      source: '八字日主強弱（四柱計分）',
    );
  }

  static _Q? _baziTenGod(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final p = bz.baziPillars(c);
    const cols = [0, 1, 3];
    const colNames = {0: '年柱', 1: '月柱', 3: '時柱'};
    final pi = cols[_pick(r, cols.length)];
    final tgIdx = bz.tenGodIndex(p[2].$1, p[pi].$1);
    final ans = bz.tenGodNames[tgIdx];
    final (opts, idx) = _options(r, ans, bz.tenGodNames);
    return (
      prompt: '這張命盤八字的「${colNames[pi]}天干（${zw.ganChars[p[pi].$1]}）」對日主（${zw.ganChars[p[2].$1]}）而言是什麼十神？',
      options: opts,
      answer: idx,
      basis: '日干為${zw.ganChars[p[2].$1]}，見${colNames[pi]}天干${zw.ganChars[p[pi].$1]}為「$ans」。',
      source: '八字十神（四柱天干）',
    );
  }

  static _Q? _baziNayin(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final p = bz.baziPillars(c);
    final ans = bz.nayinName(p[0]);
    final (opts, idx) = _options(r, ans, bz.nayinNames);
    return (
      prompt: '這張命盤八字年柱干支「${bz.gz(p[0])}」的六十甲子納音為何？',
      options: opts,
      answer: idx,
      basis: '生年柱${bz.gz(p[0])}對應六十甲子納音為「$ans」。',
      source: '六十甲子納音（年柱）',
    );
  }

  static _Q? _baziLuckAge(zw.Chart c, double Function() r, int year, int? focus, QuizAssets _) {
    final luck = bz.baziLuck(c);
    final dirText = luck.forward ? '順行' : '逆行';
    final oppText = luck.forward ? '逆行' : '順行';
    final ans = '虛歲 ${luck.startAge} 歲・$dirText';
    final pool = <String>[
      '虛歲 ${luck.startAge} 歲・$oppText',
      for (final d in const [1, -1, 2, -2])
        if (luck.startAge + d >= 1) ...[
          '虛歲 ${luck.startAge + d} 歲・$dirText',
          '虛歲 ${luck.startAge + d} 歲・$oppText',
        ],
    ];
    final (opts, idx) = _options(r, ans, pool);
    return (
      prompt: '這張命盤的八字大運約在虛歲幾歲起運，大運干支順行或逆行？',
      options: opts,
      answer: idx,
      basis: '${luck.startText}，故虛歲 ${luck.startAge} 歲起運；年柱${bz.gz(bz.baziPillars(c)[0])}${c.gender}，大運$dirText。',
      source: '八字大運起運（節氣三天折一年）',
    );
  }

  static final Map<String, _Q? Function(zw.Chart, double Function(), int, int?, QuizAssets)> _makers = {
    'mingSystem': (c, r, y, f, _) => _mingSystem(c, r, y, f),
    'birthHua': (c, r, y, f, _) => _birthHua(c, r, y, f),
    'flyJi': (c, r, y, f, _) => _flyJi(c, r, y, f),
    'selfHua': (c, r, y, f, _) => _selfHua(c, r, y, f),
    'sanfangSha': (c, r, y, f, _) => _sanfangSha(c, r, y, f),
    'flank': (c, r, y, f, _) => _flank(c, r, y, f),
    'annualMing': (c, r, y, f, _) => _annualMing(c, r, y, f),
    'decadeJi': (c, r, y, f, _) => _decadeJi(c, r, y, f),
    'shenPalace': _shenPalace,
    'bureau': _bureau,
    'mingZhu': _mingZhu,
    'shenZhu': _shenZhu,
    'starBrightness': _starBrightness,
    'starPalace': _starPalaceQ,
    'emptyBorrow': _emptyBorrow,
    'laiyinPalace': _laiyinPalace,
    'twelveGods': _twelveGods,
    'kongWang': _kongWang,
    'flyLu': _flyLu,
    'birthSelfReact': _birthSelfReact,
    'luJiSame': _luJiSame,
    'traceStep': _traceStep,
    'faxiang': _faxiang,
    'specialJi': _specialJi,
    'sixInOut': _sixInOut,
    'sanheGong': _sanheGong,
    'anhePalace': _anhePalace,
    'anheHua': _anheHua,
    'decadeAge': _decadeAge,
    'xiaoxianPalace': _xiaoxianPalace,
    'tongxianPalace': _tongxianPalace,
    'annualHua': _annualHua,
    'annualOverlay': _annualOverlay,
    'lunarMonthMing': _lunarMonthMing,
    'timeStackLayer': _timeStackLayer,
    'patternMatch': _patternMatch,
    'zhongzhouPattern': _zhongzhouPattern,
    'starInPalaceKb': _starInPalaceKb,
    'sihuaCardMeaning': _sihuaCardMeaning,
    'overlayRuleText': _overlayRuleText,
    'baziDayMaster': _baziDayMaster,
    'baziTenGod': _baziTenGod,
    'baziNayin': _baziNayin,
    'baziLuckAge': _baziLuckAge,
  };

  /// 出一題；這張盤出不了這種題時回傳 null。year 是流年題的中心年份；focus 指定宮位（星系、化忌沖、三方四正、夾宮題）
  static QuizQuestion? question(zw.Chart chart, String type, int seed,
      {int year = 2026, int? focus, QuizAssets? quizAssets}) {
    final make = _makers[type];
    if (make == null) throw ArgumentError('沒有這種題型：$type');
    final q = make(chart, rng(seed), year, focus, quizAssets ?? assets);
    if (q == null) return null;
    final t = types.firstWhere((x) => x.id == type);
    return QuizQuestion(
        type: type,
        typeName: t.name,
        level: t.level,
        seed: seed,
        prompt: q.prompt,
        options: q.options,
        answer: q.answer,
        basis: q.basis,
        source: q.source);
  }

  /// 依種子輪流挑題型；出不了就換下一個種子（最多 30 次）
  static QuizQuestion? next(zw.Chart chart, List<String> typeIds, int seed,
      {int year = 2026, QuizAssets? quizAssets}) {
    for (var k = 0; k < 30; k++) {
      final s = (seed + k * 7919) & 0xFFFFFFFF;
      final type = typeIds[_pick(rng(s ^ 0x9E3779B9), typeIds.length)];
      final q = question(chart, type, s, year: year, quizAssets: quizAssets);
      if (q != null) return q;
    }
    return null;
  }

  static String _p2(int n) => n.toString().padLeft(2, '0');

  /// 答錯變成複習卡（與教材複習卡同格式，source 標明題型）
  static Map<String, dynamic> cardOf(QuizQuestion q, String? label, {DateTime? now}) {
    final at = now ?? DateTime.now();
    final d = DateTime(at.year, at.month, at.day + 1);
    const abcd = 'ABCD';
    return {
      'question': '${label == null || label.isEmpty ? '' : '【$label】'}${q.prompt}\n'
          '${[for (var i = 0; i < q.options.length; i++) '${abcd[i]}. ${q.options[i]}'].join('\n')}',
      'answer': '${abcd[q.answer]}. ${q.options[q.answer]}\n${q.basis}',
      'source': '看盤題庫・${q.typeName}（${q.source}）',
      'due': '${d.year}-${_p2(d.month)}-${_p2(d.day)}',
      'streak': 0,
      'mistakes': 1,
      'attempts': 1,
      'lastResult': 'wrong',
      'updatedAt': at.toUtc().toIso8601String(),
    };
  }

  /// 各題型答對率：quiz-stat:<題型> { attempts, correct, updatedAt }
  static const statPrefix = 'quiz-stat:';

  static bool validStat(Object? v) {
    if (v is! Map) return false;
    final a = v['attempts'], c = v['correct'], u = v['updatedAt'];
    return a is int && a >= 0 && c is int && c >= 0 && c <= a && u is String && DateTime.tryParse(u) != null;
  }

  static Map<String, dynamic> recorded(Object? stat, bool correct, {DateTime? now}) {
    final s = validStat(stat) ? stat as Map : const {'attempts': 0, 'correct': 0};
    return {
      'attempts': (s['attempts'] as int) + 1,
      'correct': (s['correct'] as int) + (correct ? 1 : 0),
      'updatedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
    };
  }

  static List<({String id, String name, int attempts, int correct, int? rate})> stats(Map learning) => [
        for (final t in types)
          () {
            final v = learning['$statPrefix${t.id}'];
            final a = validStat(v) ? (v as Map)['attempts'] as int : 0, c = validStat(v) ? v['correct'] as int : 0;
            return (id: t.id, name: t.name, attempts: a, correct: c, rate: a == 0 ? null : (c * 100 / a).round());
          }()
      ];

  /// 最常錯的題型（至少答過 3 題、答對率最低；同率取答得多的）
  static ({String id, String name, int attempts, int correct, int? rate})? weakest(Map learning) {
    final rows = stats(learning).where((s) => s.attempts >= 3).toList()
      ..sort((a, b) => a.rate! != b.rate! ? a.rate! - b.rate! : b.attempts - a.attempts);
    return rows.isNotEmpty && rows.first.rate! < 100 ? rows.first : null;
  }
}
