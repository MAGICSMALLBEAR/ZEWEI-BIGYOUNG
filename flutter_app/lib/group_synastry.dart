/// 多人關係圖：三人以上家庭或團隊兩兩合盤評分矩陣與雙向太歲入卦。
library;

import 'extra.dart' as ex;
import 'similar_charts.dart' show chartFromRecord;
import 'ziwei.dart' as zw;

class GroupMember {
  const GroupMember({
    required this.id,
    required this.label,
    required this.date,
    required this.time,
    required this.gender,
    required this.chart,
  });

  final String id;
  final String label;
  final String date;
  final String time;
  final String gender;
  final zw.Chart chart;

  static GroupMember? fromRecord(
    Map<String, dynamic> rec, {
    zw.School fallbackSchool = const zw.School(),
  }) {
    final chart = chartFromRecord(rec, fallbackSchool: fallbackSchool);
    if (chart == null) return null;
    final date = (rec['date'] ?? '').toString().trim();
    final time = (rec['time'] ?? '').toString().trim();
    final gender = (rec['gender'] ?? '').toString().trim();
    final name = (rec['name'] ?? '').toString().trim();
    final id = (rec['id'] ?? '$date|$time|$gender').toString();
    final label = name.isNotEmpty ? name : '$date($gender)';
    return GroupMember(
      id: id,
      label: label,
      date: date,
      time: time,
      gender: gender,
      chart: chart,
    );
  }
}

class PairSynastryScore {
  const PairSynastryScore({
    required this.from,
    required this.to,
    required this.synastry,
    required this.score,
    required this.tier,
    required this.highlights,
  });

  /// 被入卦的一方（我方盤）
  final GroupMember from;

  /// 主動入卦的一方（對方柱）
  final GroupMember to;

  /// [to] 的干支入 [from] 盤的太歲入卦結果
  final ex.Synastry synastry;

  /// 單向契合評分（0..100）
  final int score;
  final String tier;
  final List<String> highlights;
}

class GroupPairSummary {
  const GroupPairSummary({
    required this.i,
    required this.j,
    required this.aToB,
    required this.bToA,
    required this.mutualScore,
  });

  final int i;
  final int j;
  final PairSynastryScore aToB;
  final PairSynastryScore bToA;
  final int mutualScore;
}

class GroupSynastryMatrix {
  const GroupSynastryMatrix({
    required this.members,
    required this.cells,
    required this.averageScore,
    this.bestPair,
    this.cautionPair,
  });

  final List<GroupMember> members;

  /// [cells[i][j]] 代表 members[j] 入 members[i] 的盤（對角線為 null）
  final List<List<PairSynastryScore?>> cells;
  final int averageScore;
  final GroupPairSummary? bestPair;
  final GroupPairSummary? cautionPair;
}

const Set<String> _keyGoodPalaces = {
  '命宮',
  '財帛',
  '官祿',
  '夫妻',
  '交友',
  '遷移',
  '福德',
  '田宅',
};

const Set<String> _sensitiveJiPalaces = {
  '命宮',
  '夫妻',
  '財帛',
  '官祿',
  '交友',
  '疾厄',
  '田宅',
};

/// 依關係類型看重宮位（general 時維持原預設評分，不動舊行為）
const Map<String, Set<String>> _typePalaces = {
  'partner': {'命宮', '夫妻', '子女'},
  'business': {'命宮', '財帛', '官祿', '田宅', '福德'},
  'boss': {'官祿', '父母'},
  'colleague': {'交友', '官祿'},
  'friend': {'交友', '遷移'},
  'sibling': {'兄弟', '田宅'},
  'child': {'子女', '田宅'},
  'parent': {'父母', '命宮'},
};

/// 針對「對方干支太歲入我方盤」計算單向合盤契合分數與重點標籤。
({int score, String tier, List<String> highlights}) scoreDirectionalSynastry(
  ex.Synastry s, {
  String type = 'general',
}) {
  var score = 62;
  final highlights = <String>[];
  final custom = _typePalaces[type];
  final directSet = custom ?? const {'命宮', '夫妻', '交友', '官祿', '財帛'};
  final goodSet = custom ?? _keyGoodPalaces;
  final jiSet = custom ?? _sensitiveJiPalaces;

  if (directSet.contains(s.palace)) {
    score += 5;
    highlights.add('太歲直入${zw.pn(s.palace)}');
  }
  if (s.palaceStars.isNotEmpty) {
    score += 3;
  }

  for (final (hua, star, palace) in s.sihua) {
    if (palace.isEmpty) continue;
    final pLabel = zw.pn(palace);
    switch (hua) {
      case '祿':
        final delta = goodSet.contains(palace) ? 13 : 8;
        score += delta;
        highlights.add('化祿($star)入$pLabel');
      case '權':
        final delta = (custom != null ? custom.contains(palace) : const {'官祿', '財帛', '命宮'}.contains(palace)) ? 7 : 4;
        score += delta;
        if (delta >= 7) highlights.add('化權($star)入$pLabel');
      case '科':
        final delta = goodSet.contains(palace) ? 9 : 5;
        score += delta;
        highlights.add('化科($star)入$pLabel');
      case '忌':
        final penalty = jiSet.contains(palace) ? 13 : 7;
        score -= penalty;
        highlights.add('化忌($star)入$pLabel');
    }
  }

  final clamped = score.clamp(20, 99);
  final String tier;
  if (clamped >= 80) {
    tier = '相生契合';
  } else if (clamped >= 68) {
    tier = '互補協力';
  } else if (clamped >= 55) {
    tier = '平順相處';
  } else {
    tier = '磨合留意';
  }

  return (score: clamped, tier: tier, highlights: highlights);
}

GroupSynastryMatrix buildGroupMatrix(List<GroupMember> members, {String type = 'general'}) {
  final n = members.length;
  final cells = List<List<PairSynastryScore?>>.generate(
    n,
    (_) => List<PairSynastryScore?>.filled(n, null),
  );

  for (var i = 0; i < n; i++) {
    for (var j = 0; j < n; j++) {
      if (i == j) continue;
      final s = ex.synastry(members[i].chart, members[j].chart);
      final eval = scoreDirectionalSynastry(s, type: type);
      cells[i][j] = PairSynastryScore(
        from: members[i],
        to: members[j],
        synastry: s,
        score: eval.score,
        tier: eval.tier,
        highlights: eval.highlights,
      );
    }
  }

  var sum = 0;
  var count = 0;
  GroupPairSummary? best;
  GroupPairSummary? caution;

  for (var i = 0; i < n; i++) {
    for (var j = i + 1; j < n; j++) {
      final a = cells[i][j]!;
      final b = cells[j][i]!;
      final mutual = ((a.score + b.score) / 2).round();
      sum += mutual;
      count++;
      final summary = GroupPairSummary(
        i: i,
        j: j,
        aToB: a,
        bToA: b,
        mutualScore: mutual,
      );
      if (best == null || mutual > best.mutualScore) best = summary;
      if (caution == null || mutual < caution.mutualScore) caution = summary;
    }
  }

  return GroupSynastryMatrix(
    members: members,
    cells: cells,
    averageScore: count == 0 ? 0 : (sum / count).round(),
    bestPair: best,
    cautionPair: caution,
  );
}
