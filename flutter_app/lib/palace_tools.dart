import 'shensha.dart' as ss;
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
  FlyingTable(this.chart)
      : out = [for (var i = 0; i < 12; i++) flyingFrom(chart, i)];
  final zw.Chart chart;

  /// out[來源宮地支序] = 祿權科忌四筆
  final List<List<FlyingMark>> out;

  /// 命宮起逆排（命、兄、夫、子…）的地支序，表格列順序
  List<int> get order =>
      [for (var k = 0; k < 12; k++) (chart.mingIndex - k) % 12];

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
    return [
      for (final h in huaOrder)
        if (marks.contains(h)) h
    ];
  }

  /// 被某化飛入最多次的宮（可能並列）；最多 0 次時回空
  List<int> mostHit(String hua) {
    final n = [for (var i = 0; i < 12; i++) count(i, hua)];
    final top = n.reduce((a, b) => a > b ? a : b);
    return top == 0
        ? []
        : [
            for (final i in order)
              if (n[i] == top) i
          ];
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
    return top == 0
        ? []
        : [
            for (final i in order)
              if (n[i] == top) i
          ];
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
        for (final m
            in flyingFrom(chart, zw.opposite(i)).where((m) => m.target == i))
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
            summary =
                '生年$bHua（$bStar）逢對宮向心自化${sh.hua}（${sh.star}）：氣聚本宮、疊象加強，應在實質落實。';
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
          summary =
              '生年$bHua（$bStar）遇${sh.kind}自化${sh.hua}（${sh.star}）：「$bHua×${sh.hua}」聯動，事象隨大限流年引動而顯化。';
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
  String placeNames(List<SelfHua> list) => list
      .map((s) => '${zw.pn(chart.palaces[s.palace].name)}(${s.kind}${s.hua})')
      .join(' ↔ ');

  for (final h in huaOrder) {
    final hits = all.where((s) => s.hua == h).toList();
    if (hits.length >= 2) {
      out.add(SelfHuaChain(
        group: '同象$h串聯',
        items: hits,
        summary:
            '${hits.length} 宮同見自化$h（${placeNames(hits)}）：同象共振，相關宮位事件容易連動發生。',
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
  birthList
      .sort((a, b) => (orderMap[a.$2] ?? 9).compareTo(orderMap[b.$2] ?? 9));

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
  final int? heluoPartner =
      heluoInfo == null ? null : (chart.mingIndex - heluoInfo.$1) % 12;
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
      if (m.target == n.target &&
          (m.hua == n.hua || {m.hua, n.hua}.containsAll({'祿', '忌'}))) {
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

// ------------------------------------------------------------ 六內六外宮分界
const internalPalaces = {'命宮', '兄弟', '財帛', '疾厄', '官祿', '田宅'};

bool isInternalPalaceName(String name) =>
    internalPalaces.contains(name.replaceAll('宮', ''));

// ------------------------------------------------------------ 欽天自化法象生年與歸元
class FaxiangItem {
  const FaxiangItem({
    required this.palace,
    required this.palaceName,
    required this.selfHua,
    required this.birthPalace,
    required this.birthPalaceName,
    required this.birthStar,
    required this.isSelfPalace,
    required this.useInternal,
    required this.bodyInternal,
    required this.relationType,
    required this.summary,
  });

  final int palace; // 用位（自化所在宮）
  final String palaceName;
  final SelfHua selfHua;
  final int birthPalace; // 體位（生年四化所在宮）
  final String birthPalaceName;
  final String birthStar;
  final bool isSelfPalace;
  final bool useInternal;
  final bool bodyInternal;
  final String relationType; // 內用內體 / 內用外體 / 外用內體 / 外用外體
  final String summary;
}

/// 欽天門核心：自化必法象生年。尋找全盤所有向心與離心自化所對應的生年同類化，並剖析體用因果。
List<FaxiangItem> faxiangOf(zw.Chart chart) {
  final allSelf = selfHuaOf(chart);
  final out = <FaxiangItem>[];

  final birthMap = <String, (int palace, String star)>{};
  for (var i = 0; i < 12; i++) {
    for (final entry in chart.palaces[i].sihuaMarks.entries) {
      birthMap[entry.value] = (i, entry.key);
    }
  }

  for (final sh in allSelf) {
    final birthTarget = birthMap[sh.hua];
    if (birthTarget == null) continue;
    final bPalace = birthTarget.$1;
    final bStar = birthTarget.$2;
    final pName = chart.palaces[sh.palace].name;
    final bName = chart.palaces[bPalace].name;
    final useIn = isInternalPalaceName(pName);
    final bodyIn = isInternalPalaceName(bName);
    final isSelf = sh.palace == bPalace;

    final relType = (useIn && bodyIn)
        ? '內用內體'
        : (useIn && !bodyIn)
            ? '內用外體'
            : (!useIn && bodyIn)
                ? '外用內體'
                : '外用外體';

    late final String desc;
    if (isSelf) {
      desc =
          '【同宮自化同象法象】本宮坐生年${sh.hua}（$bStar）又逢${sh.kind}自化${sh.hua}：體用同宮、直接顯化，吉凶加倍顯露。';
    } else {
      switch (relType) {
        case '內用內體':
          desc =
              '自化在六內【${zw.pn(pName)}】（用），法象生年${sh.hua}在六內【${zw.pn(bName)}】（體·$bStar）：事物由自身資源發動，成果亦歸自身掌控，凡事靠自己落實。';
          break;
        case '內用外體':
          desc =
              '自化在六內【${zw.pn(pName)}】（用），法象生年${sh.hua}在六外【${zw.pn(bName)}】（體·$bStar）：自身所得或所受，根源來自外部人事牽引與機緣安排。';
          break;
        case '外用內體':
          desc =
              '自化在六外【${zw.pn(pName)}】（用），法象生年${sh.hua}在六內【${zw.pn(bName)}】（體·$bStar）：對外顯化的人際舞台與互動，發動機與根本底氣皆在於自身實質積累。';
          break;
        case '外用外體':
        default:
          desc =
              '自化在六外【${zw.pn(pName)}】（用），法象生年${sh.hua}在六外【${zw.pn(bName)}】（體·$bStar）：外部人事環境之間的互動自轉，隨緣應對，非個人主觀意願所能獨斷。';
          break;
      }
    }

    out.add(FaxiangItem(
      palace: sh.palace,
      palaceName: pName,
      selfHua: sh,
      birthPalace: bPalace,
      birthPalaceName: bName,
      birthStar: bStar,
      isSelfPalace: isSelf,
      useInternal: useIn,
      bodyInternal: bodyIn,
      relationType: relType,
      summary: desc,
    ));
  }
  return out;
}

// ------------------------------------------------------------ 飛星四化特殊忌格（十二忌論）
class SpecialJiPattern {
  const SpecialJiPattern({
    required this.name,
    required this.isAuspicious,
    required this.sourcePalace,
    required this.targetPalace,
    required this.stars,
    required this.summary,
  });

  final String name; // 逆水忌、順水忌、拆馬忌、絕命忌、糾纏忌、破庫忌、庫忌
  final bool isAuspicious; // true=吉格反發, false=凶格
  final int sourcePalace;
  final int targetPalace;
  final List<String> stars;
  final String summary;
}

/// 掃描全盤飛星特殊忌格
List<SpecialJiPattern> scanSpecialJiPatterns(zw.Chart chart) {
  final out = <SpecialJiPattern>[];
  final allFlying = [for (var i = 0; i < 12; i++) flyingFrom(chart, i)];

  // 1. 逆水忌：命、財、官（三合我宮）化忌入對宮（遷、福、夫），對宮有生年忌且無離心自化忌（大吉反彈大發格）
  final sanheMe = [
    chart.mingIndex,
    (chart.mingIndex - 4) % 12,
    (chart.mingIndex - 8) % 12,
  ];
  for (final src in sanheMe) {
    final opp = zw.opposite(src);
    final oppHasBirthJi = chart.palaces[opp].sihuaMarks.values.contains('忌');
    final oppHasSelfJi = allFlying[opp].any((m) => m.self && m.hua == '忌');
    final flyToOppJi =
        allFlying[src].where((m) => m.hua == '忌' && m.target == opp).toList();
    if (flyToOppJi.isNotEmpty && oppHasBirthJi && !oppHasSelfJi) {
      out.add(SpecialJiPattern(
        name: '逆水忌',
        isAuspicious: true,
        sourcePalace: src,
        targetPalace: opp,
        stars: flyToOppJi.map((m) => m.star).toList(),
        summary:
            '【逆水忌】${zw.pn(chart.palaces[src].name)}化忌入對宮【${zw.pn(chart.palaces[opp].name)}】，逢對宮生年忌阻擋反彈回本宮！主在逆境與異鄉暴發，絕處逢生大發橫財！',
      ));
    }
  }

  // 2. 順水忌：六內我宮（命財官田）化忌入對宮，對宮無生年忌且自化忌出（水流直洩）
  final internalFour = [
    chart.mingIndex,
    (chart.mingIndex - 4) % 12, // 財帛
    (chart.mingIndex - 8) % 12, // 官祿
    (chart.mingIndex - 9) % 12, // 田宅
  ];
  for (final src in internalFour) {
    final opp = zw.opposite(src);
    final oppHasBirthJi = chart.palaces[opp].sihuaMarks.values.contains('忌');
    final oppHasSelfJi = allFlying[opp].any((m) => m.self && m.hua == '忌');
    final flyToOppJi =
        allFlying[src].where((m) => m.hua == '忌' && m.target == opp).toList();
    if (flyToOppJi.isNotEmpty && !oppHasBirthJi && oppHasSelfJi) {
      out.add(SpecialJiPattern(
        name: '順水忌',
        isAuspicious: false,
        sourcePalace: src,
        targetPalace: opp,
        stars: flyToOppJi.map((m) => m.star).toList(),
        summary:
            '【順水忌】${zw.pn(chart.palaces[src].name)}化忌入對宮【${zw.pn(chart.palaces[opp].name)}】，對宮又自化忌洩出，水流直瀉無阻，主耗散外流、付出無報、為人作嫁。',
      ));
    }
  }

  // 3. 拆馬忌：四馬地（寅2, 申8, 巳5, 亥11）逢生年忌自化忌或四馬地互沖化忌
  const maPalaces = [2, 5, 8, 11];
  for (final p in maPalaces) {
    final hasBirthJi = chart.palaces[p].sihuaMarks.values.contains('忌');
    final selfJi = allFlying[p].where((m) => m.self && m.hua == '忌').toList();
    if (hasBirthJi && selfJi.isNotEmpty) {
      out.add(SpecialJiPattern(
        name: '拆馬忌',
        isAuspicious: false,
        sourcePalace: p,
        targetPalace: p,
        stars: selfJi.map((m) => m.star).toList(),
        summary:
            '【拆馬忌】四馬地（${chart.palaces[p].zhi}·${zw.pn(chart.palaces[p].name)}）坐生年忌又自化忌出，驛馬奔波多勞，手足/合夥易分道揚鑣，聚少離多。',
      ));
    }
  }
  for (var i = 0; i < maPalaces.length; i++) {
    for (var j = i + 1; j < maPalaces.length; j++) {
      final p1 = maPalaces[i];
      final p2 = maPalaces[j];
      final p1ToP2 = allFlying[p1].any((m) => m.hua == '忌' && m.target == p2);
      final p2ToP1 = allFlying[p2].any((m) => m.hua == '忌' && m.target == p1);
      if (p1ToP2 && p2ToP1) {
        out.add(SpecialJiPattern(
          name: '拆馬忌（四馬互沖）',
          isAuspicious: false,
          sourcePalace: p1,
          targetPalace: p2,
          stars: const [],
          summary:
              '【拆馬忌】四馬地【${zw.pn(chart.palaces[p1].name)}】與【${zw.pn(chart.palaces[p2].name)}】相互化忌對沖，驛動奔波、動盪不安之象。',
        ));
      }
    }
  }

  // 4. 絕命忌：引動健康光明肉體或床位劫數線
  final ming = chart.mingIndex;
  final jie = (ming - 5) % 12; // 疾厄
  final fumu = (ming - 11) % 12; // 父母
  final xiong = (ming - 1) % 12; // 兄弟
  // 疾厄化忌入父母（衝疾厄對宮光明身體線）
  final jieToFumuJi =
      allFlying[jie].where((m) => m.hua == '忌' && m.target == fumu).toList();
  if (jieToFumuJi.isNotEmpty) {
    out.add(SpecialJiPattern(
      name: '絕命忌（父疾線）',
      isAuspicious: false,
      sourcePalace: jie,
      targetPalace: fumu,
      stars: jieToFumuJi.map((m) => m.star).toList(),
      summary: '【絕命忌】疾厄宮化忌入父母宮，直沖對宮疾厄自身光明身體線，主病疾傷痛、手術或文書官非受創。',
    ));
  }
  // 命宮化忌入疾厄衝父母
  final mingToJieJi =
      allFlying[ming].where((m) => m.hua == '忌' && m.target == jie).toList();
  if (mingToJieJi.isNotEmpty) {
    out.add(SpecialJiPattern(
      name: '絕命忌（命入疾厄）',
      isAuspicious: false,
      sourcePalace: ming,
      targetPalace: jie,
      stars: mingToJieJi.map((m) => m.star).toList(),
      summary: '【絕命忌】命宮化忌入疾厄宮直沖父母宮，心性固執、親力親為易積勞成疾。',
    ));
  }
  // 命宮化忌入兄弟衝交友，且兄弟離心自化忌
  final mingToXiongJi =
      allFlying[ming].where((m) => m.hua == '忌' && m.target == xiong).toList();
  final xiongSelfJi =
      allFlying[xiong].where((m) => m.self && m.hua == '忌').toList();
  if (mingToXiongJi.isNotEmpty && xiongSelfJi.isNotEmpty) {
    out.add(SpecialJiPattern(
      name: '絕命忌（兄友線）',
      isAuspicious: false,
      sourcePalace: ming,
      targetPalace: xiong,
      stars: mingToXiongJi.map((m) => m.star).toList(),
      summary: '【絕命忌】命宮化忌入兄弟宮且兄弟自化忌出，衝破兄友劫數床位線，損耗現金財庫並傷及身體元氣。',
    ));
  }

  // 5. 糾纏忌：兩宮互化忌入對方
  for (var i = 0; i < 12; i++) {
    for (var j = i + 1; j < 12; j++) {
      final iToJ =
          allFlying[i].where((m) => m.hua == '忌' && m.target == j).toList();
      final jToI =
          allFlying[j].where((m) => m.hua == '忌' && m.target == i).toList();
      if (iToJ.isNotEmpty && jToI.isNotEmpty) {
        out.add(SpecialJiPattern(
          name: '糾纏忌',
          isAuspicious: false,
          sourcePalace: i,
          targetPalace: j,
          stars: [...iToJ.map((m) => m.star), ...jToI.map((m) => m.star)],
          summary:
              '【糾纏忌】${zw.pn(chart.palaces[i].name)}與${zw.pn(chart.palaces[j].name)}互化忌入對方，彼此牽扯糾葛難解，怨偶討債或合作死結。',
        ));
      }
    }
  }

  // 6. 破庫忌與庫忌（辰4, 戌10, 丑1, 未7 四庫地之財帛與田宅）
  const kuPalaces = [1, 4, 7, 10];
  final caibo = (ming - 4) % 12;
  final tianzhai = (ming - 9) % 12;
  for (final p in kuPalaces) {
    if (p == caibo || p == tianzhai) {
      final opp = zw.opposite(p);
      final oppJi =
          allFlying[p].where((m) => m.hua == '忌' && m.target == opp).toList();
      final selfJi = allFlying[p].where((m) => m.self && m.hua == '忌').toList();
      final hasBirthJi = chart.palaces[p].sihuaMarks.values.contains('忌');
      if (oppJi.isNotEmpty || selfJi.isNotEmpty) {
        out.add(SpecialJiPattern(
          name: '破庫忌',
          isAuspicious: false,
          sourcePalace: p,
          targetPalace: oppJi.isNotEmpty ? opp : p,
          stars: [...oppJi.map((m) => m.star), ...selfJi.map((m) => m.star)],
          summary:
              '【破庫忌】四庫地之${zw.pn(chart.palaces[p].name)}（${chart.palaces[p].zhi}）化忌衝對宮或自化忌出，庫藏外洩，財留不住、家產多破耗。',
        ));
      } else if (hasBirthJi && selfJi.isEmpty) {
        out.add(SpecialJiPattern(
          name: '庫忌',
          isAuspicious: true,
          sourcePalace: p,
          targetPalace: p,
          stars: chart.palaces[p].sihuaMarks.entries
              .where((e) => e.value == '忌')
              .map((e) => e.key)
              .toList(),
          summary:
              '【庫忌】生年忌坐四庫地之${zw.pn(chart.palaces[p].name)}（${chart.palaces[p].zhi}）且無自化，忌入庫位守成，為人極度節儉惜金，財入庫而不輕出。',
        ));
      }
    }
  }

  return out;
}

// ------------------------------------------------------------ 六內六外宮體用得失矩陣
class InternalExternalStats {
  const InternalExternalStats({
    required this.lu,
    required this.quan,
    required this.ke,
    required this.ji,
    required this.marks,
  });

  final int lu, quan, ke, ji;
  final List<FlyingMark> marks;
  int get total => lu + quan + ke + ji;
}

class InternalExternalMatrix {
  const InternalExternalMatrix({
    required this.inToIn,
    required this.inToOut,
    required this.outToIn,
    required this.outToOut,
    required this.netBenefit,
    required this.lossRisk,
    required this.archetype,
    required this.archetypeDesc,
  });

  final InternalExternalStats inToIn;
  final InternalExternalStats inToOut;
  final InternalExternalStats outToIn;
  final InternalExternalStats outToOut;
  final int netBenefit; // (outToIn 祿權) - (inToOut 祿權)
  final int lossRisk; // inToOut 忌 + outToIn 忌
  final String archetype;
  final String archetypeDesc;
}

/// 評估全盤 48 條飛化之六內（我宮）與六外（他宮）流動得失
InternalExternalMatrix evaluateInternalExternalMatrix(zw.Chart chart) {
  final allFlying = [for (var i = 0; i < 12; i++) ...flyingFrom(chart, i)];

  InternalExternalStats filterGroup(bool srcIn, bool tgtIn) {
    final list = allFlying.where((m) {
      final s = isInternalPalaceName(chart.palaces[m.source].name);
      final t = isInternalPalaceName(chart.palaces[m.target].name);
      return s == srcIn && t == tgtIn;
    }).toList();
    return InternalExternalStats(
      lu: list.where((m) => m.hua == '祿').length,
      quan: list.where((m) => m.hua == '權').length,
      ke: list.where((m) => m.hua == '科').length,
      ji: list.where((m) => m.hua == '忌').length,
      marks: list,
    );
  }

  final inToIn = filterGroup(true, true);
  final inToOut = filterGroup(true, false);
  final outToIn = filterGroup(false, true);
  final outToOut = filterGroup(false, false);

  final netBenefit = (outToIn.lu + outToIn.quan) - (inToOut.lu + inToOut.quan);
  final lossRisk = inToOut.ji + outToIn.ji;

  late final String archetype;
  late final String archetypeDesc;

  if ((outToIn.lu + outToIn.quan >= 4) && outToIn.ji <= 2) {
    archetype = '天生受福型';
    archetypeDesc = '外界貴人多助，社會與他人多方滋養，得道多助，機遇頻仍，利於合作與受惠。';
  } else if (inToIn.total >= 14) {
    archetype = '自立更生型';
    archetypeDesc = '我宮內部閉環強大，自力奮鬥、不假外求，凡事靠自己打造一片天地。';
  } else if (inToOut.lu + inToOut.quan >= 5) {
    archetype = '慈悲奉獻型';
    archetypeDesc = '資源熱心外溢，善待身邊眾生，多為他人鋪路著想，燃燒自己照亮他人。';
  } else if (inToOut.ji >= 4 || outToIn.ji >= 4) {
    archetype = '人情牽纏型';
    archetypeDesc = '人情糾葛與債務牽連較多，付出易招非議，宜明辨界線、修持內心定力。';
  } else {
    archetype = '中庸動態型';
    archetypeDesc = '內外流動適中平衡，依大限流年時空機緣靈活應變。';
  }

  return InternalExternalMatrix(
    inToIn: inToIn,
    inToOut: inToOut,
    outToIn: outToIn,
    outToOut: outToOut,
    netBenefit: netBenefit,
    lossRisk: lossRisk,
    archetype: archetype,
    archetypeDesc: archetypeDesc,
  );
}

// ------------------------------------------------------------ 運限活盤多層立體碰撞雷達
class CollisionItem {
  const CollisionItem({
    required this.kind,
    required this.isDanger,
    required this.palaces,
    required this.palaceNames,
    required this.stars,
    required this.layers,
    required this.summary,
  });

  final String kind;
  final bool isDanger;
  final List<int> palaces;
  final List<String> palaceNames;
  final List<String> stars;
  final List<String> layers;
  final String summary;
}

class CollisionRadarResult {
  const CollisionRadarResult({
    required this.items,
    this.decadeLabel,
    this.annualLabel,
    this.monthlyLabel,
    required this.dangerCount,
    required this.auspiciousCount,
  });

  final List<CollisionItem> items;
  final String? decadeLabel;
  final String? annualLabel;
  final String? monthlyLabel;
  final int dangerCount;
  final int auspiciousCount;
}

CollisionRadarResult scanCollisionRadar(
  zw.Chart chart, {
  zw.Period? decade,
  zw.Period? annual,
  zw.Period? monthly,
}) {
  final items = <CollisionItem>[];
  final layers = <(String layer, zw.Period? period)>[
    ('本命', null),
    if (decade != null) ('大限', decade),
    if (annual != null) ('流年', annual),
    if (monthly != null) ('流月', monthly),
  ];

  // 1. 各宮收集四化落點: palace -> List<(layer, hua, star)>
  final palaceHuas =
      List.generate(12, (_) => <(String layer, String hua, String star)>[]);
  for (var i = 0; i < 12; i++) {
    for (final e in chart.palaces[i].sihuaMarks.entries) {
      palaceHuas[i].add(('本命', e.value, e.key));
    }
  }
  for (final (layer, p) in layers) {
    if (p == null) continue;
    for (final e in p.sihuaMap.entries) {
      final targetIdx =
          chart.palaces.firstWhere((pl) => pl.stars.contains(e.value)).index;
      palaceHuas[targetIdx].add((layer, e.key, e.value));
    }
  }

  // 檢查忌重碰撞（三忌同宮、三忌會沖、雙忌同宮、雙忌對沖）
  for (var i = 0; i < 12; i++) {
    final jis = palaceHuas[i].where((x) => x.$2 == '忌').toList();
    final pName = chart.palaces[i].name;
    final opp = zw.opposite(i);
    final oppName = chart.palaces[opp].name;
    final oppJis = palaceHuas[opp].where((x) => x.$2 == '忌').toList();

    if (jis.length >= 3) {
      items.add(CollisionItem(
        kind: '三忌同宮',
        isDanger: true,
        palaces: [i],
        palaceNames: [pName],
        stars: jis.map((x) => '${x.$1}${x.$3}化忌').toList(),
        layers: jis.map((x) => x.$1).toSet().toList(),
        summary:
            '【三忌同宮】${jis.map((x) => "${x.$1}${x.$3}化忌").join("、")}齊聚【${zw.pn(pName)}】！忌重深陷，為極度凶險的重大破敗、傷病或變動應期，直沖對宮【${zw.pn(oppName)}】！',
      ));
    } else if (i < opp && (jis.length + oppJis.length >= 3)) {
      items.add(CollisionItem(
        kind: '三忌會沖',
        isDanger: true,
        palaces: [i, opp],
        palaceNames: [pName, oppName],
        stars: [
          ...jis.map((x) => '${x.$1}${x.$3}化忌'),
          ...oppJis.map((x) => '${x.$1}${x.$3}化忌')
        ],
        layers: <String>{...jis.map((x) => x.$1), ...oppJis.map((x) => x.$1)}
            .toList(),
        summary:
            '【三忌會沖】本宮【${zw.pn(pName)}】與對宮【${zw.pn(oppName)}】三代化忌互沖！雙線動盪，需格外防範突發災厄、官非或重大挫折。',
      ));
    } else if (jis.length == 2) {
      items.add(CollisionItem(
        kind: '雙忌同宮',
        isDanger: true,
        palaces: [i],
        palaceNames: [pName],
        stars: jis.map((x) => '${x.$1}${x.$3}化忌').toList(),
        layers: jis.map((x) => x.$1).toSet().toList(),
        summary:
            '【雙忌同宮】${jis.map((x) => "${x.$1}${x.$3}化忌").join("、")}匯聚於【${zw.pn(pName)}】，事端加倍糾結、阻滯反覆，直沖對宮【${zw.pn(oppName)}】。',
      ));
    } else if (i < opp && jis.length == 1 && oppJis.length == 1) {
      items.add(CollisionItem(
        kind: '雙忌對沖',
        isDanger: true,
        palaces: [i, opp],
        palaceNames: [pName, oppName],
        stars: [
          '${jis.first.$1}${jis.first.$3}化忌',
          '${oppJis.first.$1}${oppJis.first.$3}化忌'
        ],
        layers: {jis.first.$1, oppJis.first.$1}.toList(),
        summary:
            '【雙忌對沖】【${zw.pn(pName)}】（${jis.first.$1}忌）與【${zw.pn(oppName)}】（${oppJis.first.$1}忌）相沖對射，形成對立撕扯與不安之象。',
      ));
    }
  }

  // 檢查祿吉碰撞（三祿吉會、疊祿交馳、雙祿引動）
  for (var i = 0; i < 12; i++) {
    final lus = palaceHuas[i].where((x) => x.$2 == '祿').toList();
    final pName = chart.palaces[i].name;
    final opp = zw.opposite(i);
    final oppName = chart.palaces[opp].name;
    final oppLus = palaceHuas[opp].where((x) => x.$2 == '祿').toList();

    final hasNatalLucun = chart.palaces[i].stars.contains('祿存');
    final hasDecadeLucun = decade?.stars['大祿'] == i;
    final hasAnnualLucun = annual?.stars['年祿'] == i;
    final extraLuStars = [
      if (hasNatalLucun) '本命祿存',
      if (hasDecadeLucun) '大限祿存',
      if (hasAnnualLucun) '流年祿存',
    ];
    final totalLuCount = lus.length + extraLuStars.length;

    if (totalLuCount >= 3) {
      items.add(CollisionItem(
        kind: '三祿吉會',
        isDanger: false,
        palaces: [i],
        palaceNames: [pName],
        stars: [...lus.map((x) => '${x.$1}${x.$3}化祿'), ...extraLuStars],
        layers: <String>{
          ...lus.map((x) => x.$1),
          ...extraLuStars.map((s) => s.substring(0, 2))
        }.toList(),
        summary: '【三祿吉會】三代祿星交馳匯聚於【${zw.pn(pName)}】，財祿氣盛、貴人高照，為開創收益之大吉機遇！',
      ));
    } else if (totalLuCount >= 2) {
      items.add(CollisionItem(
        kind: '疊祿交馳',
        isDanger: false,
        palaces: [i],
        palaceNames: [pName],
        stars: [...lus.map((x) => '${x.$1}${x.$3}化祿'), ...extraLuStars],
        layers: <String>{
          ...lus.map((x) => x.$1),
          ...extraLuStars.map((s) => s.substring(0, 2))
        }.toList(),
        summary: '【疊祿交馳】多層祿星在【${zw.pn(pName)}】疊聚，財富與資源機遇疊加倍增。',
      ));
    } else if (i < opp && (totalLuCount >= 1 && oppLus.isNotEmpty)) {
      items.add(CollisionItem(
        kind: '雙祿引動',
        isDanger: false,
        palaces: [i, opp],
        palaceNames: [pName, oppName],
        stars: [
          ...lus.map((x) => '${x.$1}${x.$3}化祿'),
          ...oppLus.map((x) => '${x.$1}${x.$3}化祿')
        ],
        layers: <String>{...lus.map((x) => x.$1), ...oppLus.map((x) => x.$1)}
            .toList(),
        summary: '【雙祿引動】本宮【${zw.pn(pName)}】與對宮【${zw.pn(oppName)}】祿星相互照會，內外逢吉。',
      ));
    }
  }

  // 檢查流煞重逢（雙羊、雙陀）
  final yangPalaces = <String, int>{
    if (chart.palaces.any((p) => p.stars.contains('擎羊')))
      '本命擎羊': chart.palaces.indexWhere((p) => p.stars.contains('擎羊')),
    if (decade?.stars['大羊'] != null) '大限擎羊': decade!.stars['大羊']!,
    if (annual?.stars['年羊'] != null) '流年擎羊': annual!.stars['年羊']!,
  };
  final tuoPalaces = <String, int>{
    if (chart.palaces.any((p) => p.stars.contains('陀羅')))
      '本命陀羅': chart.palaces.indexWhere((p) => p.stars.contains('陀羅')),
    if (decade?.stars['大陀'] != null) '大限陀羅': decade!.stars['大陀']!,
    if (annual?.stars['年陀'] != null) '流年陀羅': annual!.stars['年陀']!,
  };

  for (var i = 0; i < 12; i++) {
    final matchedYangs = yangPalaces.entries
        .where((e) => e.value == i)
        .map((e) => e.key)
        .toList();
    if (matchedYangs.length >= 2) {
      items.add(CollisionItem(
        kind: '羊刃重逢',
        isDanger: true,
        palaces: [i],
        palaceNames: [chart.palaces[i].name],
        stars: matchedYangs,
        layers: matchedYangs.map((s) => s.substring(0, 2)).toList(),
        summary:
            '【羊刃重逢】${matchedYangs.join("與")}同宮於【${zw.pn(chart.palaces[i].name)}】！羊刃重疊凶煞倍增，防金屬利器血光、車禍開刀及心浮氣躁致災。',
      ));
    }
    final matchedTuos = tuoPalaces.entries
        .where((e) => e.value == i)
        .map((e) => e.key)
        .toList();
    if (matchedTuos.length >= 2) {
      items.add(CollisionItem(
        kind: '雙陀同宮',
        isDanger: true,
        palaces: [i],
        palaceNames: [chart.palaces[i].name],
        stars: matchedTuos,
        layers: matchedTuos.map((s) => s.substring(0, 2)).toList(),
        summary:
            '【雙陀同宮】${matchedTuos.join("與")}同宮於【${zw.pn(chart.palaces[i].name)}】！拖延阻力倍增，凡事暗中生變，防暗疾纏綿或小人算計。',
      ));
    }
  }

  // 凶煞夾忌（羊陀夾忌、火鈴夾忌）
  for (var i = 0; i < 12; i++) {
    final hasJi = palaceHuas[i].any((x) => x.$2 == '忌');
    if (!hasJi) continue;
    final left = (i - 1 + 12) % 12;
    final right = (i + 1) % 12;
    final leftHasYang = yangPalaces.values.contains(left);
    final rightHasYang = yangPalaces.values.contains(right);
    final leftHasTuo = tuoPalaces.values.contains(left);
    final rightHasTuo = tuoPalaces.values.contains(right);

    if ((leftHasYang && rightHasTuo) || (leftHasTuo && rightHasYang)) {
      items.add(CollisionItem(
        kind: '羊陀夾忌',
        isDanger: true,
        palaces: [i, left, right],
        palaceNames: [
          chart.palaces[i].name,
          chart.palaces[left].name,
          chart.palaces[right].name
        ],
        stars: ['擎羊', '陀羅', '化忌'],
        layers: ['本宮忌', '左鄰煞', '右鄰煞'],
        summary:
            '【羊陀夾忌】【${zw.pn(chart.palaces[i].name)}】坐化忌，左右鄰宮被擎羊與陀羅夾制，形成「羊陀夾忌」凶格，主孤立無援、進退維谷。',
      ));
    }

    final hasHuoLeft = chart.palaces[left].stars.contains('火星');
    final hasHuoRight = chart.palaces[right].stars.contains('火星');
    final hasLingLeft = chart.palaces[left].stars.contains('鈴星');
    final hasLingRight = chart.palaces[right].stars.contains('鈴星');
    if ((hasHuoLeft && hasLingRight) || (hasLingLeft && hasHuoRight)) {
      items.add(CollisionItem(
        kind: '火鈴夾忌',
        isDanger: true,
        palaces: [i, left, right],
        palaceNames: [
          chart.palaces[i].name,
          chart.palaces[left].name,
          chart.palaces[right].name
        ],
        stars: ['火星', '鈴星', '化忌'],
        layers: ['本宮忌', '左火星', '右鈴星'],
        summary:
            '【火鈴夾忌】【${zw.pn(chart.palaces[i].name)}】坐化忌，左右被火星與鈴星所夾，主突發意外、暴烈變故或火災驚擾。',
      ));
    }
  }

  // 歲前凶煞動態引動
  if (annual != null) {
    final suiqian = ss.suiqianOf(annual.zhi);
    final baihuIdx = suiqian.indexOf('白虎');
    if (baihuIdx != -1 && yangPalaces.values.contains(baihuIdx)) {
      items.add(CollisionItem(
        kind: '白虎逢羊',
        isDanger: true,
        palaces: [baihuIdx],
        palaceNames: [chart.palaces[baihuIdx].name],
        stars: ['流年白虎', '擎羊'],
        layers: ['流年歲前', '羊刃'],
        summary:
            '【白虎逢羊】流年白虎逢擎羊同度於【${zw.pn(chart.palaces[baihuIdx].name)}】，古訣「白虎逢羊，血光刑傷」，需格外防範車禍血光與開刀。',
      ));
    }

    final sangmenIdx = suiqian.indexOf('喪門');
    final diaokeIdx = suiqian.indexOf('弔客');
    for (final pIdx in [sangmenIdx, diaokeIdx]) {
      if (pIdx == -1) continue;
      final pStars = chart.palaces[pIdx].stars;
      final hasKuXu = pStars.contains('天哭') || pStars.contains('天虛');
      final hasJi = palaceHuas[pIdx].any((x) => x.$2 == '忌') ||
          palaceHuas[zw.opposite(pIdx)].any((x) => x.$2 == '忌');
      if (hasKuXu && hasJi) {
        items.add(CollisionItem(
          kind: '喪弔哭虛',
          isDanger: true,
          palaces: [pIdx],
          palaceNames: [chart.palaces[pIdx].name],
          stars: ['喪門/弔客', '天哭/天虛', '化忌'],
          layers: ['流年', '本命神煞', '化忌引動'],
          summary:
              '【喪弔哭虛】流年喪門/弔客會合天哭天虛並見化忌引動於【${zw.pn(chart.palaces[pIdx].name)}】，主家事多憂，宜多關照長輩安康。',
        ));
        break;
      }
    }

    final guanfuIdx = suiqian.indexOf('官符');
    if (guanfuIdx != -1) {
      final pStars = chart.palaces[guanfuIdx].stars;
      final hasXing = pStars.contains('天刑');
      final hasJi = palaceHuas[guanfuIdx].any((x) => x.$2 == '忌') ||
          palaceHuas[zw.opposite(guanfuIdx)].any((x) => x.$2 == '忌');
      if (hasXing && hasJi) {
        items.add(CollisionItem(
          kind: '官符天刑',
          isDanger: true,
          palaces: [guanfuIdx],
          palaceNames: [chart.palaces[guanfuIdx].name],
          stars: ['流年官符', '天刑', '化忌'],
          layers: ['流年歲前', '本命雜曜', '化忌'],
          summary:
              '【官符天刑】流年官符逢天刑且見化忌引動於【${zw.pn(chart.palaces[guanfuIdx].name)}】，防合約是非、官司訴訟或司法審查。',
        ));
      }
    }
  }

  final dangerCount = items.where((x) => x.isDanger).length;
  final auspiciousCount = items.where((x) => !x.isDanger).length;

  return CollisionRadarResult(
    items: items,
    decadeLabel: decade?.label,
    annualLabel: annual?.label,
    monthlyLabel: monthly?.label,
    dangerCount: dangerCount,
    auspiciousCount: auspiciousCount,
  );
}

// ------------------------------------------------------------ 六親全盤借宮立極（太極翻轉）
class TaijiPalaceInfo {
  const TaijiPalaceInfo({
    required this.index,
    required this.originalName,
    required this.taijiName,
    required this.gan,
    required this.zhi,
    required this.mainStars,
    required this.sihuaMarks,
    required this.relativeMeaning,
  });

  final int index;
  final String originalName;
  final String taijiName;
  final String gan;
  final String zhi;
  final List<String> mainStars;
  final Map<String, String> sihuaMarks;
  final String relativeMeaning;
}

class TaijiChart {
  const TaijiChart({
    required this.baseIndex,
    required this.baseOriginalName,
    required this.roleLabel,
    required this.roleDescription,
    required this.palaces,
  });

  final int baseIndex;
  final String baseOriginalName;
  final String roleLabel;
  final String roleDescription;
  final List<TaijiPalaceInfo> palaces;
}

const taijiRoleDefinitions = [
  (0, '本我（命宮）', '自我視角：觀照自身一生格局與修持'),
  (1, '母親／手足（兄弟宮）', '以兄弟宮立極：觀照母親或手足之命運、其配偶為田宅、身體為遷移'),
  (2, '配偶／伴侶（夫妻宮）', '以夫妻宮立極：觀照伴侶之一生、其工作事業為福德、財務為遷移'),
  (3, '子女／合夥（子女宮）', '以子女宮立極：觀照子女晚輩或合夥人、其事業為父母、身心為奴僕'),
  (4, '現金／財務（財帛宮）', '以財帛宮立極：觀照資金流動與營利實體、其庫位為田宅、氣數為命宮'),
  (5, '身心／肉體（疾厄宮）', '以疾厄宮立極：觀照深層體質與脾氣潛意識、其事業為兄弟、心神為田宅'),
  (6, '外出／舞台（遷移宮）', '以遷移宮立極：觀照出外機遇與海外社會舞台、其事業為夫妻、財運為福德'),
  (7, '眾生／人脈（交友宮）', '以交友宮立極：觀照朋友同事與客戶大眾、其事業為子女、財力為田宅'),
  (8, '事業／功名（官祿宮）', '以官祿宮立極：觀照工作成就與事業興衰、其資金為命宮、團隊為田宅'),
  (9, '家宅／店產（田宅宮）', '以田宅宮立極：觀照不動產、祖業、店鋪或實體公司之興衰運作'),
  (10, '精神／福德（福德宮）', '以福德宮立極：觀照心靈福分、因果造化與精神享受之本源'),
  (11, '父親／文書（父母宮）', '以父母宮立極：觀照父親、長輩長官或考運文書、其身心為命宮'),
];

TaijiChart rotateTaiji(zw.Chart chart, int baseIndex) {
  final roleDef = taijiRoleDefinitions.firstWhere(
    (r) => r.$1 == (chart.mingIndex - baseIndex + 12) % 12,
    orElse: () => (0, '自訂宮位', '以指定宮位立極'),
  );

  final list = <TaijiPalaceInfo>[];
  for (var i = 0; i < 12; i++) {
    final original = chart.palaces[i];
    final taijiNameIdx = (baseIndex - i + 12) % 12;
    final taijiName = zw.palaceNames[taijiNameIdx];

    late final String meaning;
    switch (taijiName) {
      case '命宮':
        meaning = '【立極核心】此對象之本質、性格與自我認同';
        break;
      case '兄弟':
        meaning = '此對象之手足同儕、親密合作夥伴與現金庫位';
        break;
      case '夫妻':
        meaning = '此對象之感情姻緣、配偶伴侶與異性相處';
        break;
      case '子女':
        meaning = '此對象之子女晚輩、下屬學生與合夥投資';
        break;
      case '財帛':
        meaning = '此對象之現金收入、財務運作與賺錢能力';
        break;
      case '疾厄':
        meaning = '此對象之身體健康、體質病厄與脾氣深層';
        break;
      case '遷移':
        meaning = '此對象之外出機遇、社會人脈與外在表現';
        break;
      case '交友':
        meaning = '此對象之人際圈、同事朋友與眾生對待';
        break;
      case '官祿':
        meaning = '此對象之工作事業、職位功名與行動氣數';
        break;
      case '田宅':
        meaning = '此對象之家庭房產、家族不動產與資產總庫';
        break;
      case '福德':
        meaning = '此對象之精神生活、興趣嗜好與因果福報';
        break;
      case '父母':
        meaning = '此對象之長輩長官、父母文書與法律名分';
        break;
      default:
        meaning = '';
        break;
    }

    list.add(TaijiPalaceInfo(
      index: i,
      originalName: original.name,
      taijiName: taijiName,
      gan: original.gan,
      zhi: original.zhi,
      mainStars: original.stars.where(zw.mainStars.contains).toList(),
      sihuaMarks: original.sihuaMarks,
      relativeMeaning: meaning,
    ));
  }

  return TaijiChart(
    baseIndex: baseIndex,
    baseOriginalName: chart.palaces[baseIndex].name,
    roleLabel: roleDef.$2,
    roleDescription: roleDef.$3,
    palaces: list,
  );
}
