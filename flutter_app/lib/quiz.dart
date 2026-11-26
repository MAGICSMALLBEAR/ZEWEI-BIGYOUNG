// 看盤題庫：從命盤自動出選擇題、答案由排盤程式算出（與 mobile/quiz.js 同規則，app/fixtures/quiz_questions.json 對跑）
// 題目只用排盤結果，不用人工出題；同一個種子永遠出同一題。
import 'palace_tools.dart' as pt;
import 'relations.dart' as rl;
import 'star_system.dart' as ss;
import 'ziwei.dart' as zw;

class QuizType {
  const QuizType(this.id, this.name, this.level);
  final String id, name, level;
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
  static const types = [
    QuizType('mingSystem', '命宮主星與星系', '初'),
    QuizType('birthHua', '生年四化落宮', '初'),
    QuizType('flyJi', '宮干化忌沖哪宮', '中'),
    QuizType('selfHua', '自化', '中'),
    QuizType('sanfangSha', '三方四正的煞', '中'),
    QuizType('flank', '夾宮', '中'),
    QuizType('annualMing', '流年命宮', '初'),
    QuizType('decadeJi', '大限化忌', '中'),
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

  static final Map<String, _Q? Function(zw.Chart, double Function(), int, int?)> _makers = {
    'mingSystem': _mingSystem,
    'birthHua': _birthHua,
    'flyJi': _flyJi,
    'selfHua': _selfHua,
    'sanfangSha': _sanfangSha,
    'flank': _flank,
    'annualMing': _annualMing,
    'decadeJi': _decadeJi,
  };

  /// 出一題；這張盤出不了這種題時回傳 null。year 是流年題的中心年份；focus 指定宮位（星系、化忌沖、三方四正、夾宮題）
  static QuizQuestion? question(zw.Chart chart, String type, int seed, {int year = 2026, int? focus}) {
    final make = _makers[type];
    if (make == null) throw ArgumentError('沒有這種題型：$type');
    final q = make(chart, rng(seed), year, focus);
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
  static QuizQuestion? next(zw.Chart chart, List<String> typeIds, int seed, {int year = 2026}) {
    for (var k = 0; k < 30; k++) {
      final s = (seed + k * 7919) & 0xFFFFFFFF;
      final type = typeIds[_pick(rng(s ^ 0x9E3779B9), typeIds.length)];
      final q = question(chart, type, s, year: year);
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
