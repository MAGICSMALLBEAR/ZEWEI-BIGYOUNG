import 'ziwei.dart' as zw;

class FlyingMark {
  FlyingMark(this.source, this.target, this.hua, this.star);
  final int source, target;
  final String hua, star;
  bool get self => source == target;
}

List<FlyingMark> flyingFrom(zw.Chart chart, int source) {
  if (source < 0 || source > 11) throw RangeError.range(source, 0, 11);
  final gan = zw.ganChars.indexOf(chart.palaces[source].gan);
  final stars = zw.sihuaQuad(gan, chart.geng, chart.school);
  return [
    for (var k = 0; k < 4; k++)
      FlyingMark(
          source,
          chart.palaces.firstWhere((p) => p.stars.contains(stars[k])).index,
          ['祿', '權', '科', '忌'][k],
          stars[k])
  ];
}

List<FlyingMark> flyingInto(zw.Chart chart, int target) => [
      for (var i = 0; i < 12; i++)
        ...flyingFrom(chart, i).where((m) => m.target == target),
    ];

// ------------------------------------------------------------ 十二宮飛化總表
const huaOrder = ['祿', '權', '科', '忌'];

/// 全盤 12 宮宮干四化：每宮飛出到哪裡、每宮被飛入幾次（含自化）。
class FlyingTable {
  FlyingTable(this.chart) : out = [for (var i = 0; i < 12; i++) flyingFrom(chart, i)];
  final zw.Chart chart;

  /// out[來源宮地支序] = 祿權科忌四筆
  final List<List<FlyingMark>> out;

  /// 命宮起逆排（命、兄、夫、子…）的地支序，表格列順序
  List<int> get order => [for (var k = 0; k < 12; k++) (chart.mingIndex - k) % 12];

  /// 飛入 target 的某化（hua 為 null 時四化都算）
  List<FlyingMark> into(int target, [String? hua]) => [
        for (final row in out)
          for (final m in row)
            if (m.target == target && (hua == null || m.hua == hua)) m
      ];

  int count(int target, String hua) => into(target, hua).length;

  /// 生年四化落在此宮的化（依祿權科忌排序）
  List<String> birthHua(int palace) {
    final marks = chart.palaces[palace].sihuaMarks.values.toSet();
    return [for (final h in huaOrder) if (marks.contains(h)) h];
  }

  /// 被某化飛入最多次的宮（可能並列）；最多 0 次時回空
  List<int> mostHit(String hua) {
    final n = [for (var i = 0; i < 12; i++) count(i, hua)];
    final top = n.reduce((a, b) => a > b ? a : b);
    return top == 0 ? [] : [for (final i in order) if (n[i] == top) i];
  }

  /// 忌沖：哪些宮位飛「忌」到本宮的對宮，直沖本宮
  List<FlyingMark> clashInto(int target) {
    final opp = zw.opposite(target);
    return [
      for (final row in out)
        for (final m in row)
          if (m.hua == '忌' && m.target == opp) m,
    ];
  }

  int clashCount(int target) => clashInto(target).length;

  /// 被對宮忌沖最多次的宮（可能並列）；最多 0 次時回空
  List<int> mostClashed() {
    final n = [for (var i = 0; i < 12; i++) clashCount(i)];
    final top = n.reduce((a, b) => a > b ? a : b);
    return top == 0 ? [] : [for (final i in order) if (n[i] == top) i];
  }
}

// ------------------------------------------------------------ 來因宮
/// 來因宮：宮干與生年天干相同的宮位。子、丑兩宮不作來因宮
/// （壬年寅、子同為壬，取寅；辛年卯、丑同為辛，取卯）。
int laiyinIndex(zw.Chart chart) {
  final g = zw.ganChars[chart.yearGan];
  for (var i = 2; i < 12; i++) {
    if (chart.palaces[i].gan == g) return i;
  }
  throw StateError('找不到來因宮');
}

/// 來因宮落在各宮的白話（依宮名）
const Map<String, String> laiyinMeaning = {
  '命宮': '此生為自己而來：凡事靠自己，自我意識強，一生課題在修身立己。',
  '兄弟': '為兄弟、母親與合作夥伴而來：手足、母親緣深，也重視同儕與現金周轉。',
  '夫妻': '為感情與配偶而來：一生多為伴侶操心，婚姻是重要課題。',
  '子女': '為子女與晚輩而來：重視子女、學生，也與合夥、性生活、外出有關。',
  '財帛': '為錢財而來：一生重視賺錢與理財，以財為用。',
  '疾厄': '為身體與自身狀態而來：重視健康，也代表凡事親力親為。',
  '遷移': '為外出與人際舞台而來：適合往外發展，在外的表現決定成就。',
  '交友': '為朋友、眾生而來：一生人際往來多，受朋友影響大。',
  '官祿': '為事業而來：工作與成就是人生重心，以事業為用。',
  '田宅': '為家庭與家業而來：重視家、不動產與家族責任。',
  '福德': '為精神享受與福報而來：重視興趣、心靈與因果，有祖蔭。',
  '父母': '為父母長輩而來：與父母、長官、讀書、文書緣深。',
};

// ------------------------------------------------------------ 向心自化、離心自化
/// 自化標記：離心＝本宮宮干化本宮星（力量往外洩）；向心＝對宮宮干化本宮星（力量灌入本宮）
class SelfHua {
  const SelfHua(this.palace, this.hua, this.star, {required this.centripetal});
  final int palace; // 星曜所在宮
  final String hua, star;
  final bool centripetal; // true＝向心、false＝離心
  String get kind => centripetal ? '向心' : '離心';
}

/// 全盤自化，依宮位地支序、再依祿權科忌排序（離心在前）
List<SelfHua> selfHuaOf(zw.Chart chart) => [
      for (var i = 0; i < 12; i++) ...[
        for (final m in flyingFrom(chart, i).where((m) => m.self))
          SelfHua(i, m.hua, m.star, centripetal: false),
        for (final m in flyingFrom(chart, zw.opposite(i)).where((m) => m.target == i))
          SelfHua(i, m.hua, m.star, centripetal: true),
      ],
    ];

// ------------------------------------------------------------ 星曜男女陰陽（欽天四化）
/// 欽天四化星曜陰陽（男女星）歸類，便於合參應人／應事性別與剛柔屬性
const Map<String, String> starYinYang = {
  '紫微': '男（陽）',
  '天機': '男（陽）',
  '太陽': '男（陽）',
  '天同': '男（陽）',
  '廉貞': '男（陽）',
  '七殺': '男（陽）',
  '破軍': '男（陽）',
  '左輔': '男（陽）',
  '文昌': '男（陽）',
  '武曲': '女（陰）',
  '太陰': '女（陰）',
  '貪狼': '女（陰）',
  '巨門': '女（陰）',
  '天府': '女（陰）',
  '天相': '女（陰）',
  '天梁': '男（陽）',
  '右弼': '女（陰）',
  '文曲': '女（陰）',
};

String starGenderLabel(String star) => starYinYang[star] ?? '中性';

// ------------------------------------------------------------ 生年四化 × 自化交感
class BirthSelfReaction {
  const BirthSelfReaction({
    required this.palace,
    required this.birthStar,
    required this.birthHua,
    required this.selfHua,
    required this.kind,
    required this.summary,
  });

  final int palace;
  final String birthStar, birthHua;
  final SelfHua selfHua;
  final String kind; // 同象出／同象聚／祿忌交戰／雙象交感
  final String summary;
}

/// 掃描全盤「生年四化」與「本宮離心／向心自化」的同宮交感
List<BirthSelfReaction> birthSelfReactions(zw.Chart chart) {
  final allSelf = selfHuaOf(chart);
  final out = <BirthSelfReaction>[];
  for (var i = 0; i < 12; i++) {
    final births = chart.palaces[i].sihuaMarks;
    if (births.isEmpty) continue;
    final selfs = allSelf.where((s) => s.palace == i).toList();
    if (selfs.isEmpty) continue;
    for (final entry in births.entries) {
      final bStar = entry.key;
      final bHua = entry.value;
      for (final sh in selfs) {
        late final String kind;
        late final String summary;
        final pair = {bHua, sh.hua};
        if (bHua == sh.hua) {
          if (sh.centripetal) {
            kind = '同象聚氣';
            summary = '生年$bHua（$bStar）逢對宮向心自化${sh.hua}（${sh.star}）：氣聚本宮、疊象加強，應在實質落實。';
          } else {
            kind = '同象$bHua出';
            summary = bHua == '忌'
                ? '生年忌（$bStar）逢離心自化忌（${sh.star}）：為「忌出」，主消散、破耗或心態放手不執著。'
                : '生年$bHua（$bStar）逢離心自化${sh.hua}（${sh.star}）：為「$bHua出」，有資源外流、付出不留之象。';
          }
        } else if (pair.contains('祿') && pair.contains('忌')) {
          kind = '祿忌交戰';
          summary = sh.centripetal
              ? '生年$bHua（$bStar）逢向心自化${sh.hua}（${sh.star}）：祿忌對沖後折衷或先成後破，須看飛忌最終落點。'
              : '生年$bHua（$bStar）逢離心自化${sh.hua}（${sh.star}）：祿隨忌走、由有變無或雙忌破象，需防反覆耗損。';
        } else {
          kind = '雙象交感';
          summary = '生年$bHua（$bStar）遇${sh.kind}自化${sh.hua}（${sh.star}）：「$bHua×${sh.hua}」聯動，事象隨大限流年引動而顯化。';
        }
        out.add(BirthSelfReaction(
          palace: i,
          birthStar: bStar,
          birthHua: bHua,
          selfHua: sh,
          kind: kind,
          summary: summary,
        ));
      }
    }
  }
  return out;
}

// ------------------------------------------------------------ 同組／同象自化串聯與並聯
class SelfHuaChain {
  const SelfHuaChain({
    required this.group,
    required this.items,
    required this.summary,
  });

  final String group; // 同象祿／同象權／同象科／同象忌／祿忌組／權科組
  final List<SelfHua> items;
  final String summary;
}

/// 欽天同象並聯與同組（祿忌、權科）自化串聯
List<SelfHuaChain> selfHuaChains(zw.Chart chart) {
  final all = selfHuaOf(chart);
  final out = <SelfHuaChain>[];
  String placeNames(List<SelfHua> list) =>
      list.map((s) => '${zw.pn(chart.palaces[s.palace].name)}(${s.kind}${s.hua})').join(' ↔ ');

  for (final h in huaOrder) {
    final hits = all.where((s) => s.hua == h).toList();
    if (hits.length >= 2) {
      out.add(SelfHuaChain(
        group: '同象$h串聯',
        items: hits,
        summary: '${hits.length} 宮同見自化$h（${placeNames(hits)}）：同象共振，相關宮位事件容易連動發生。',
      ));
    }
  }

  void addPairGroup(String title, String a, String b, String note) {
    final hasA = all.any((s) => s.hua == a);
    final hasB = all.any((s) => s.hua == b);
    if (!hasA || !hasB) return;
    final hits = all.where((s) => s.hua == a || s.hua == b).toList();
    out.add(SelfHuaChain(
      group: title,
      items: hits,
      summary: '$title串聯（${placeNames(hits)}）：$note',
    ));
  }

  addPairGroup('祿忌組', '祿', '忌', '陰陽消長、財福得失與破耗因果相連');
  addPairGroup('權科組', '權', '科', '名實相權、制度掌控與貴人解厄相依');
  return out;
}

// ------------------------------------------------------------ 來因宮體用展開
class LaiyinDetail {
  const LaiyinDetail({
    required this.palace,
    required this.palaceName,
    required this.meaning,
    required this.oppositePalace,
    required this.qishuPalace,
    required this.birthStars,
    required this.tiYongSummary,
  });

  final int palace;
  final String palaceName;
  final String meaning;
  final int oppositePalace; // 對宮（為用／外顯舞台）
  final int qishuPalace; // 來因宮之官祿位（氣數位）
  final List<(String star, String hua, String yinYang)> birthStars;
  final String tiYongSummary;
}

LaiyinDetail laiyinDetail(zw.Chart chart) {
  final idx = laiyinIndex(chart);
  final opp = zw.opposite(idx);
  final qishu = (idx - 8) % 12; // 本宮之第 9 宮＝官祿氣數位
  final pName = chart.palaces[idx].name;
  final oppName = chart.palaces[opp].name;
  final qsName = chart.palaces[qishu].name;

  final birthList = <(String, String, String)>[];
  for (final p in chart.palaces) {
    for (final e in p.sihuaMarks.entries) {
      birthList.add((e.key, e.value, starGenderLabel(e.key)));
    }
  }
  const orderMap = {'祿': 0, '權': 1, '科': 2, '忌': 3};
  birthList.sort((a, b) => (orderMap[a.$2] ?? 9).compareTo(orderMap[b.$2] ?? 9));

  final hasOpp = birthList.map((b) => '${b.$2}:${b.$1}(${b.$3})').join('、');
  final summary =
      '體位為「${zw.pn(pName)}」，對宮用位在「${zw.pn(oppName)}」，氣數位在「${zw.pn(qsName)}」；來因四化主導（$hasOpp）。';

  return LaiyinDetail(
    palace: idx,
    palaceName: pName,
    meaning: laiyinMeaning[pName] ?? '',
    oppositePalace: opp,
    qishuPalace: qishu,
    birthStars: birthList,
    tiYongSummary: summary,
  );
}

// ------------------------------------------------------------ 運限活盤宮干跨層飛化
class PeriodFlyingMark {
  const PeriodFlyingMark({
    required this.mark,
    required this.sourceRoles,
    required this.targetRoles,
    required this.clashRoles,
  });

  final FlyingMark mark;
  final List<(String layer, String palaceName)> sourceRoles;
  final List<(String layer, String palaceName)> targetRoles;
  final List<(String layer, String palaceName)> clashRoles;
}

/// 由物理宮位 source 的宮干飛出四化，同時標註「本命／大限／流年／流月／流日／流時」活盤角色與忌沖位
List<PeriodFlyingMark> periodFlyingFrom(
  zw.Chart chart,
  int source,
  List<(String, zw.Period?)> layers,
) {
  final marks = flyingFrom(chart, source);
  List<(String, String)> rolesAt(int palaceIdx) => [
        for (final (layer, period) in layers)
          (
            layer,
            period == null
                ? chart.palaces[palaceIdx].name
                : (period.names[palaceIdx] ?? chart.palaces[palaceIdx].name),
          ),
      ];
  return [
    for (final m in marks)
      PeriodFlyingMark(
        mark: m,
        sourceRoles: rolesAt(m.source),
        targetRoles: rolesAt(m.target),
        clashRoles: rolesAt(zw.opposite(m.target)),
      ),
  ];
}

// ------------------------------------------------------------ 河洛共宗與暗合互照
const Map<int, (int partner, String label)> _heluoRolePairs = {
  0: (5, '一六共宗（命宮↔疾厄：身心一體、體用互通）'),
  5: (0, '一六共宗（疾厄↔命宮：身心一體、體用互通）'),
  1: (6, '二七同道（兄弟↔遷移：人脈與外出表現連動）'),
  6: (1, '二七同道（遷移↔兄弟：外緣與手足朋友互映）'),
  2: (7, '三八為朋（夫妻↔交友：伴侶與異性眾生緣牽動）'),
  7: (2, '三八為朋（交友↔夫妻：人際圈影響婚姻感情）'),
  3: (8, '四九作友（子女↔官祿：合夥投資與事業氣數共振）'),
  8: (3, '四九作友（官祿↔子女：事業擴張與晚輩合夥互應）'),
  4: (9, '五十同途（財帛↔田宅：現金流與家產庫位一線牽）'),
  9: (4, '五十同途（田宅↔財帛：資產守成與營收用度互通）'),
};

class PalaceRelationDetail {
  const PalaceRelationDetail({
    required this.palace,
    this.heluoPartner,
    this.heluoLabel,
    required this.heluoLinks,
    required this.anhePartner,
    required this.anheLinks,
    required this.sharedTargets,
  });

  final int palace;
  final int? heluoPartner;
  final String? heluoLabel;
  final List<FlyingMark> heluoLinks; // 本宮↔河洛共宗宮互飛
  final int anhePartner;
  final List<FlyingMark> anheLinks; // 本宮↔暗合宮互飛
  final List<String> sharedTargets; // 暗合或河洛兩宮飛入同宮位／同化共振說明
}

PalaceRelationDetail heluoAndAnheOf(zw.Chart chart, int palaceIndex) {
  final roleIdx = zw.palaceNames.indexOf(chart.palaces[palaceIndex].name);
  final heluoInfo = _heluoRolePairs[roleIdx];
  final int? heluoPartner = heluoInfo == null
      ? null
      : (chart.mingIndex - heluoInfo.$1) % 12;
  final heluoLinks = <FlyingMark>[
    if (heluoPartner != null) ...[
      ...flyingFrom(chart, palaceIndex).where((m) => m.target == heluoPartner),
      ...flyingFrom(chart, heluoPartner).where((m) => m.target == palaceIndex),
    ],
  ];

  final anhePartner = zw.anhe(palaceIndex);
  final anheLinks = <FlyingMark>[
    ...flyingFrom(chart, palaceIndex).where((m) => m.target == anhePartner),
    ...flyingFrom(chart, anhePartner).where((m) => m.target == palaceIndex),
  ];

  final sharedTargets = <String>[];
  final selfOut = flyingFrom(chart, palaceIndex);
  final anheOut = flyingFrom(chart, anhePartner);
  for (final m in selfOut) {
    for (final n in anheOut) {
      if (m.target == n.target && (m.hua == n.hua || {m.hua, n.hua}.containsAll({'祿', '忌'}))) {
        sharedTargets.add(
          '與暗合宮同飛入【${zw.pn(chart.palaces[m.target].name)}】（本宮化${m.hua}、暗合化${n.hua}）',
        );
      }
    }
  }
  if (heluoPartner != null) {
    final heluoOut = flyingFrom(chart, heluoPartner);
    for (final m in selfOut) {
      for (final n in heluoOut) {
        if (m.target == n.target && m.hua == n.hua) {
          sharedTargets.add(
            '與共宗宮同化${m.hua}入【${zw.pn(chart.palaces[m.target].name)}】',
          );
        }
      }
    }
  }

  return PalaceRelationDetail(
    palace: palaceIndex,
    heluoPartner: heluoPartner,
    heluoLabel: heluoInfo?.$2,
    heluoLinks: heluoLinks,
    anhePartner: anhePartner,
    anheLinks: anheLinks,
    sharedTargets: sharedTargets,
  );
}
