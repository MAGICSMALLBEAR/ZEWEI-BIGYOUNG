import 'ziwei.dart' as zw;
import 'yindong.dart' as yd;
import 'dart:isolate';

// 在頂層建立工作函式，只傳 JSON 資料，避免閉包意外攜帶 Widget／Future 到 isolate。
Future<List<RectifyCandidate>> scheduleRectification(
        Map<String, dynamic> input) =>
    Isolate.run(() => compareBirthHours(
        input['year'] as int,
        input['month'] as int,
        input['day'] as int,
        input['gender'] as String,
        zw.School.fromJson(Map<String, dynamic>.from(input['school'] as Map)),
        (input['events'] as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()));

class RectifyEvidence {
  RectifyEvidence(this.event, this.rules);
  final Map<String, dynamic> event;
  final List<yd.Rule> rules;
  int get score => rules.where((r) => r.ok).length;
}

class RectifyCandidate {
  RectifyCandidate(this.hour, this.label, this.chart, this.evidence);
  final int hour;
  final String label;
  final zw.Chart chart;
  final List<RectifyEvidence> evidence;
  int get score => evidence.fold(0, (n, e) => n + e.score);
  int get total => evidence.fold(0, (n, e) => n + e.rules.length);
}

List<RectifyCandidate> compareBirthHours(int y, int m, int d, String gender,
    zw.School school, List<Map<String, dynamic>> events) {
  final result = <RectifyCandidate>[];
  for (final hour in [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 23]) {
    final chart = zw.chartFromSolar(y, m, d, hour, 30, gender, school: school);
    final evidence = <RectifyEvidence>[];
    for (final e in events) {
      final year = e['year'];
      if (year is! int || year < y || year > 2100) {
        throw ArgumentError('事件年份必須介於出生年與 2100');
      }
      final topic = zw.palaceName(e['palace'] as String);
      final direction = e['direction'];
      if (!['吉', '凶'].contains(direction)) throw ArgumentError('事件方向不正確');
      evidence.add(RectifyEvidence(
          e, yd.topicCheck(chart, year, topic, direction as String).rules));
    }
    result.add(RectifyCandidate(
        hour,
        hour == 0
            ? '子時（早子）'
            : hour == 23
                ? '子時（晚子）'
                : '${zw.zhiChars[zw.hourZhi(hour)]}時',
        chart,
        evidence));
  }
  result.sort((a, b) {
    final c = b.score.compareTo(a.score);
    return c == 0 ? a.hour.compareTo(b.hour) : c;
  });
  return result;
}

class AppearanceProfile {
  const AppearanceProfile({
    required this.mains,
    required this.borrowed,
    required this.build,
    required this.face,
    required this.traits,
    required this.summary,
  });

  final List<String> mains;
  final bool borrowed;
  final String build;
  final String face;
  final List<String> traits;
  final String summary;
}

class RectifyProfile {
  const RectifyProfile({
    required this.appearance,
    required this.siblingsNote,
    required this.marriageNote,
    required this.careerNote,
  });

  final AppearanceProfile appearance;
  final String siblingsNote;
  final String marriageNote;
  final String careerNote;
}

const Map<String, (String build, String face)> _starAppearance = {
  '紫微': ('中高勻稱、體格穩重厚實', '方圓飽滿、神態端重'),
  '天機': ('偏清瘦靈活、手腳修長', '瓜子或長圓清秀、眼神活絡'),
  '太陽': ('中等壯實（廟旺舒展、陷偏單薄）', '方圓紅潤、額頭寬廣有神'),
  '武曲': ('骨架結實精悍、偏實幹型', '方毅輪廓、下頜與眉骨明顯'),
  '天同': ('圓潤豐勻、線條柔和顯幼態', '圓臉和藹、眼神溫和親切'),
  '廉貞': ('修長帶骨感、姿態挺拔', '顴骨立體、眉眼深邃鮮明'),
  '天府': ('豐厚穩實、中高個頭有氣勢', '方圓豐潤、鼻相較挺實'),
  '太陰': ('偏清秀柔勻、膚質多偏白淨', '鵝蛋或瓜子臉、眼神柔和'),
  '貪狼': ('勻稱有曲線、動靜皆帶活力', '五官立體有神、眉眼富魅力'),
  '巨門': ('中等或偏清瘦、體格帶韌性', '下巴線條分明、眼神深沉敏銳'),
  '天相': ('中正修長、舉止儀態端整', '方圓比例均衡、五官端秀'),
  '天梁': ('修長高挑、骨架清朗明顯', '長方清癯、氣質沉著偏成熟'),
  '七殺': ('瘦長或精實、肌肉線條分明', '稜角剛毅、目光銳利直接'),
  '破軍': ('精壯帶衝勁（廟旺厚實、平陷較瘦小）', '骨相鮮明、神色帶果斷感'),
};

AppearanceProfile describeAppearance(zw.Chart chart) {
  final mingP = chart.palaces[chart.mingIndex];
  var mains = mingP.stars.where(zw.mainStars.contains).toList();
  var borrowed = false;
  if (mains.isEmpty) {
    borrowed = true;
    mains = chart.palaces[zw.opposite(chart.mingIndex)].stars
        .where(zw.mainStars.contains)
        .toList();
  }
  final lead = mains.isEmpty ? '紫微' : mains.first;
  final (baseBuild, baseFace) =
      _starAppearance[lead] ?? ('中等勻稱', '比例平穩');
  final b = mains.isEmpty
      ? '平'
      : (mingP.brightness[lead] ??
          chart.palaces[zw.opposite(chart.mingIndex)].brightness[lead] ??
          '平');

  final traits = <String>[];
  if (borrowed) traits.add('命宮空宮借遷移主星論外貌');
  if (b == '廟' || b == '旺') {
    traits.add('$lead$b氣勢足，身材與五官輪廓多偏向舒展鮮明');
  } else if (b == '陷' || b == '不') {
    traits.add('$lead$b氣韻較內斂，體型多偏精瘦或易顯勞累神情');
  }
  final starsSet = mingP.stars.toSet();
  if (starsSet.any((s) => const {'擎羊', '火星', '七殺'}.contains(s))) {
    traits.add('見剛星煞氣，眉眼銳利、肌肉筋骨感明顯或帶小傷疤');
  }
  if (starsSet.any((s) => const {'紅鸞', '天喜', '天姚', '咸池'}.contains(s))) {
    traits.add('見桃花輔助，五官較柔和討喜、注重外在儀容');
  }
  if (starsSet.any((s) => const {'文昌', '文曲', '太陰'}.contains(s))) {
    traits.add('帶書卷清秀氣質、眼神細膩');
  }

  final starText = mains.isEmpty ? '空宮' : mains.join('、') + (borrowed ? '(借)' : '');
  final summary = '[$starText] 體型：$baseBuild；臉型：$baseFace';
  return AppearanceProfile(
    mains: mains,
    borrowed: borrowed,
    build: baseBuild,
    face: baseFace,
    traits: traits,
    summary: summary,
  );
}

RectifyProfile inspectCandidateProfile(zw.Chart chart) {
  zw.Palace byName(String n) => chart.palaces.firstWhere((p) => p.name == n);
  List<String> mainsOf(zw.Palace p) {
    final own = p.stars.where(zw.mainStars.contains).toList();
    return own.isNotEmpty ? own : zw.borrowedStars(chart, p.index);
  }

  final bro = byName('兄弟');
  final broSet = bro.stars.toSet();
  final broSha = broSet.where((s) => const {'擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'}.contains(s)).toList();
  final hasBroJi = bro.sihuaMarks.containsValue('忌');
  final siblingsNote = (broSha.isNotEmpty || hasBroJi)
      ? '手足：兄弟見${[...broSha, if (hasBroJi) '化忌'].join('、')}，常見手足較少／年距大或各奔東西少依賴'
      : broSet.any((s) => const {'天府', '太陰', '天同', '左輔', '右弼'}.contains(s))
          ? '手足：兄弟星情穩和（${mainsOf(bro).join('、')}），手足緣較厚或同輩互動多'
          : '手足：主星 ${mainsOf(bro).join('、')}，手足各具個性或立場易有討論';

  final mar = byName('夫妻');
  final marSet = mar.stars.toSet();
  final marHard = marSet.any((s) => const {'七殺', '破軍', '武曲', '巨門', '天梁', '地空', '地劫'}.contains(s)) ||
      mar.sihuaMarks.containsValue('忌');
  final marSoft = marSet.any((s) => const {'貪狼', '天同', '太陰', '紅鸞', '天喜', '天姚'}.contains(s)) ||
      mar.sihuaMarks.containsValue('祿') ||
      mar.sihuaMarks.containsValue('科');
  final isShenMar = chart.shenIndex == mar.index;
  final marriageNote = [
    '婚姻：夫妻 ${mainsOf(mar).join('、')}',
    if (marHard) '伴侶主見強或經歷磨合，常見晚婚較穩',
    if (marSoft && !marHard) '感情重互動氛圍與情調，異性緣佳',
    if (isShenMar) '身宮落夫妻（極重伴侶與婚姻關係）',
  ].join('；');

  final car = byName('官祿');
  final carMains = mainsOf(car);
  String track;
  if (carMains.any((s) => const {'紫微', '天府', '天相'}.contains(s))) {
    track = '管理統籌、行政公職或組織營運';
  } else if (carMains.any((s) => const {'武曲', '七殺', '破軍'}.contains(s))) {
    track = '金融財會、技術實業、軍警工程或開創型業務';
  } else if (carMains.any((s) => const {'天機', '巨門', '太陽'}.contains(s))) {
    track = '企劃顧問、文字溝通、貿易講師或法務研究';
  } else {
    track = '人文照護、教育設計、醫護美學或穩健幕僚';
  }
  final moveHint = car.stars.contains('天馬') ? '（官祿天馬：工作易走動出差或異動）' : '';
  final careerNote = '職業：官祿 ${carMains.join('、')} → 傾向$track$moveHint';

  return RectifyProfile(
    appearance: describeAppearance(chart),
    siblingsNote: siblingsNote,
    marriageNote: marriageNote,
    careerNote: careerNote,
  );
}
