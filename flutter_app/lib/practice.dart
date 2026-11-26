// 講義範例盤練習：範例盤排盤（講義派別）、重點宮位的檢核題、結論提示的重點與關鍵字比對、練習紀錄
// 與 mobile/practice.js 同規則，app/fixtures/practice.json 對跑。
// 講義只有題目與命盤、完整解法在課程影音（專案沒有），所以這裡不自稱有老師解答：對照的是排盤事實、講義原字與實戰提示。
import 'dart:convert';

import 'package:flutter/services.dart';

import 'palace_tools.dart' as pt;
import 'quiz.dart';
import 'relations.dart' as rl;
import 'star_system.dart' as ss;
import 'ziwei.dart' as zw;

class PracticePoint {
  const PracticePoint(this.label, this.groups);
  final String label;
  final List<List<String>> groups;
  Map<String, Object> toJson() => {'label': label, 'groups': groups};
}

class Practice {
  /// 講義（文墨天機）的庚干四化；其餘同本 App 預設
  static const school = zw.School(geng: '陽武陰同');
  static const checkTypes = ['mingSystem', 'flyJi', 'sanfangSha', 'flank', 'birthHua'];
  static const prefix = 'practice:';
  static const selfRatings = ['會', '部分', '不會'];
  static const _flankNames = ['紫府夾', '日月夾', '昌曲夾', '左右夾', '魁鉞夾', '火鈴夾', '空劫夾', '羊陀夾'];

  /// 宮名的常見寫法（結論提示比對用）
  static const _alias = {
    '命宮': ['命宮'], '兄弟': ['兄弟', '兄宮'], '夫妻': ['夫妻', '夫宮', '配偶'], '子女': ['子女', '子宮', '小孩'], //
    '財帛': ['財帛', '財宮'], '疾厄': ['疾厄', '疾宮'], '遷移': ['遷移', '遷宮'], '交友': ['交友', '僕役', '朋友'],
    '官祿': ['官祿', '事業', '官宮'], '田宅': ['田宅', '田宮'], '福德': ['福德', '福宮'], '父母': ['父母', '父宮'],
  };

  static Future<List<Map<String, dynamic>>>? _loading;

  /// 範例盤資產（assets/jian_examples.json，由 tools/build_jian_examples.py 產生）
  static Future<List<Map<String, dynamic>>> load([AssetBundle? bundle]) => _loading ??= (bundle ?? rootBundle)
      .loadString('assets/jian_examples.json')
      .then((s) => [for (final e in (jsonDecode(s) as Map)['examples'] as List) Map<String, dynamic>.from(e as Map)]);

  static void reset() => _loading = null;

  static zw.Chart chartOf(Map ex) {
    final dt = (ex['dt'] as List).cast<int>();
    return zw.chartFromSolar(dt[0], dt[1], dt[2], dt[3], dt[4], ex['gender'] as String,
        school: school, twinOrder: (ex['twin'] as int?) ?? 1);
  }

  static int focusIndex(zw.Chart chart, Map ex) {
    final i = chart.palaces.indexWhere((p) => p.name == ex['focus']);
    return i < 0 ? chart.mingIndex : i;
  }

  /// 這張盤和講義不同的地方（tests：app/test_stars.py 第 2 節）
  static List<String> diffs(zw.Chart chart) => [
        if (chart.yearGan == 7) '辛年天魁天鉞：講義天魁在寅、天鉞在午，本 App 天魁在午、天鉞在寅',
        if (chart.palaces[5].stars.contains('天梁')) '天梁在巳：講義亮度為「得」，本 App 為「陷」',
      ];

  /// 檢核題：重點宮位的星系、宮干化忌沖、三方四正的煞、夾宮，加生年四化（種子＝頁碼×10＋序號）
  static List<QuizQuestion> checkpoints(zw.Chart chart, Map ex) {
    final f = focusIndex(chart, ex);
    final page = ex['page'] as int;
    return [
      for (var k = 0; k < checkTypes.length; k++)
        if (Quiz.question(chart, checkTypes[k], page * 10 + k, focus: checkTypes[k] == 'birthHua' ? null : f) case final q?) q
    ];
  }

  /// 重點宮位該看的事實：每則有說明與關鍵字組（每一組至少提到一個才算有提到）
  static List<PracticePoint> keyPoints(zw.Chart chart, int f) {
    String pn(int i) => Quiz.palaceLabel(chart, i);
    final p = chart.palaces[f];
    final out = <PracticePoint>[];
    final prof = ss.identifyStarSystem(chart, f);
    if (prof.mainStars.isNotEmpty) {
      out.add(PracticePoint('${pn(f)}主星：${prof.mainStars.join('、')}${prof.isBorrowed ? '（借對宮）' : ''}', [List.of(prof.mainStars)]));
    } else {
      out.add(PracticePoint('${pn(f)}空宮，對宮也沒有主星', const [
        ['空宮', '無主星', '沒有主星']
      ]));
    }
    for (final s in p.sihuaMarks.keys) {
      out.add(PracticePoint('生年化${p.sihuaMarks[s]}（$s）在${pn(f)}', [
        [s],
        [p.sihuaMarks[s]!]
      ]));
    }
    for (final x in pt.selfHuaOf(chart).where((x) => x.palace == f && x.kind == '離心')) {
      out.add(PracticePoint('${pn(f)}自化${x.hua}（${x.star}）', [
        const ['自化'],
        [x.hua]
      ]));
    }
    final ji = pt.flyingFrom(chart, f).where((m) => m.hua == '忌').firstOrNull;
    if (ji != null) {
      final chong = zw.opposite(ji.target);
      out.add(PracticePoint('${pn(f)}宮干化忌${ji.target == f ? '在本宮（自化忌）' : '入${pn(ji.target)}'}、沖${pn(chong)}', [
        const ['忌'],
        [..._alias[chart.palaces[ji.target].name]!, ..._alias[chart.palaces[chong].name]!]
      ]));
    }
    final rel = rl.palaceRelations(chart, f);
    final bad = <String>[];
    for (final x in rel.szz) {
      for (final s in x.bad) {
        if (!bad.contains(s)) bad.add(s);
      }
    }
    if (bad.isNotEmpty) out.add(PracticePoint('三方四正的煞：${bad.join('、')}', [bad]));
    for (final fl in rel.flank) {
      final base = _flankNames.where(fl.name.startsWith).firstOrNull;
      out.add(PracticePoint('${fl.name}（${fl.pair.join('、')}）${fl.ok ? '' : '，本宮沒有煞忌所以不成立'}', [
        base != null ? [base, base.substring(0, 2)] : [fl.name]
      ]));
    }
    return out;
  }

  /// 結論提示：有提到／可以再看看（只當提示，不計分）
  static ({List<String> hit, List<String> miss}) match(List<PracticePoint> points, String text) {
    final t = text.replaceAll(RegExp(r'\s+'), '');
    final hit = <String>[], miss = <String>[];
    for (final p in points) {
      (p.groups.every((g) => g.any(t.contains)) ? hit : miss).add(p.label);
    }
    return (hit: hit, miss: miss);
  }

  // ---------------------------------------------------------------- 練習紀錄 practice:<冊>:<頁>
  static String keyOf(Map ex) => '$prefix${ex['book']}:${ex['page']}';
  static bool _okInt(Object? v, int lo, int hi) => v is int && v >= lo && v <= hi;

  static bool validRecord(Object? v) {
    if (v is! Map) return false;
    final c = v['conclusion'], a = v['answers'], total = v['total'];
    if (c is! String || c.length > 5000) return false;
    if (a is! List || a.length > 10 || !a.every((x) => _okInt(x, -1, 3))) return false;
    if (!_okInt(total, 0, 10) || !_okInt(v['score'], 0, total as int) || !_okInt(v['attempts'], 1, 100000)) return false;
    if (v['self'] != null && !selfRatings.contains(v['self'])) return false;
    if (v['after'] != null && (v['after'] is! String || (v['after'] as String).length > 3000)) return false;
    final u = v['updatedAt'];
    return u is String && DateTime.tryParse(u) != null;
  }

  /// 翻開對照時記一次（newAttempt）；之後補自評、看完課程的正解只更新內容
  static Map<String, dynamic> record(Object? prev,
      {required String conclusion,
      required List<int?> answers,
      required int score,
      required int total,
      String? self,
      String? after,
      DateTime? now,
      bool newAttempt = false}) {
    final old = validRecord(prev) ? prev as Map : null;
    final a = (after ?? '').trim();
    return {
      'conclusion': conclusion.length > 5000 ? conclusion.substring(0, 5000) : conclusion,
      'answers': [for (final x in answers) x ?? -1],
      'score': score,
      'total': total,
      'attempts': ((old?['attempts'] as int?) ?? 0) + (newAttempt || old == null ? 1 : 0),
      'updatedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      if (selfRatings.contains(self)) 'self': self,
      if (a.isNotEmpty) 'after': a.length > 3000 ? a.substring(0, 3000) : a,
    };
  }

  /// 清單上每張的狀態
  static Map<String, Object?> status(Map learning, Map ex) {
    final v = learning[keyOf(ex)];
    if (!validRecord(v)) return {'done': false};
    final m = v as Map;
    return {'done': true, 'score': m['score'], 'total': m['total'], 'self': m['self'], 'attempts': m['attempts']};
  }

  static String _p2(int n) => n.toString().padLeft(2, '0');

  /// 自評「不會」的範例盤加入複習卡（與教材複習卡同格式）
  static Map<String, dynamic> cardOf(Map ex, List<PracticePoint> points, Map? rec, {DateTime? now}) {
    final at = now ?? DateTime.now();
    final d = DateTime(at.year, at.month, at.day + 1);
    final after = rec?['after'];
    return {
      'question': '【講義範例盤】${ex['book']} p${ex['page']}：${ex['title']}\n（${ex['chapter']}，重點看${ex['focus']}）',
      'answer': '重點：\n${points.map((p) => '・${p.label}').join('\n')}${after != null ? '\n看完課程後的正解：$after' : ''}',
      'source': '講義範例盤練習・${ex['chapter']}（簡少年講義 ${ex['book']} p${ex['page']}）',
      'due': '${d.year}-${_p2(d.month)}-${_p2(d.day)}',
      'streak': 0,
      'mistakes': 1,
      'attempts': 1,
      'lastResult': 'wrong',
      'updatedAt': at.toUtc().toIso8601String(),
    };
  }

  static String cardKey(Map ex) => 'study-card:practice-${ex['id']}';
}
