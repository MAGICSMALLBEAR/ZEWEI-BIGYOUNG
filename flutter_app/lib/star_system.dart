// 三合派與中州派星系架構深化引擎（Dart 端）
// 涵蓋中州派 60 星系原型解構、三方四正星曜能量權重量化、百官朝拱評估、主煞互涉特殊格局。
import 'ziwei.dart' as zw;

/// 中州派星系原型資訊
class StarSystemProfile {
  const StarSystemProfile({
    required this.palaceIndex,
    required this.palaceName,
    required this.systemName,
    required this.mainStars,
    required this.isBorrowed,
    required this.archetype,
    required this.essence,
    required this.auspiciousTraits,
    required this.inauspiciousTraits,
  });

  final int palaceIndex;
  final String palaceName;
  final String systemName;
  final List<String> mainStars;
  final bool isBorrowed;
  final String archetype;
  final String essence;
  final String auspiciousTraits;
  final String inauspiciousTraits;
}

/// 60 星系原型定義庫
const _starSystemEssences = <String, (String archetype, String essence, String aus, String inaus)>{
  '紫微獨坐': (
    '北極帝王・至尊統領型',
    '具高貴自尊與威儀氣度，包容大度，企圖心強。若在午宮為極向離明，氣派恢宏；在子宮則力圖振作，需借外力。',
    '見輔弼魁鉞昌曲，如群臣朝拱，君臣同德，掌大權、領重任。',
    '無吉星相隨又見空劫煞忌，為孤君在野，性情孤僻猜忌，懷才不遇。',
  ),
  '紫微破軍': (
    '開疆拓土・銳意破舊型',
    '破軍為先鋒猛將，紫微為帝座親征。具極強破壞後重建之魄力，一生動盪多變，起伏劇烈。',
    '逢祿權吉化與輔弼會合，能打破既定僵局，開創新天地，位居要津。',
    '見四煞刑耗，易行險僥倖、橫暴冒進，恐遭重大挫敗或橫生枝節。',
  ),
  '紫微天府': (
    '雙帝同尊・老成制衡型',
    '北斗主星紫微與南斗主星天府齊聚，尊榮厚重，穩健中求格局，重體面、重物質防守。',
    '見祿存昌曲魁鉞，名利雙收，守成開創兼備，德高望重。',
    '紫微主進、天府主守，若無吉曜反見煞忌，內心矛盾掙扎，眼高手低。',
  ),
  '紫微貪狼': (
    '桃符之首・情智交融型',
    '文藝氣質與慾望交織，善於交際周旋，靈敏多才，擅於捕捉機遇與人情往來。',
    '見火星鈴星成火貪、鈴貪格，爆發躍升；逢祿科，才華名利雙收。',
    '逢咸池天姚羊陀空劫，易流於酒色浮華、沉溺情感或半空折翅；晚年易向佛道。',
  ),
  '紫微天相': (
    '官印相隨・出仕入閣型',
    '紫微帝座遇天相宰印，氣度溫和清貴，處事進退得宜，善策劃協調與組織。辰戌為天羅地網，多有受制之感。',
    '得輔弼財蔭夾持，能受長官賞識，位居高幕，執掌重權。',
    '逢刑忌煞夾，容易受制於人、左右為難，遭部屬背叛或公文官非受累。',
  ),
  '紫微七殺': (
    '化殺為權・將帥統御型',
    '七殺肅殺為大將，紫微帝星臨御能化敵為友、化殺為權，剛柔並濟，極具魄力與領導力。',
    '見輔弼魁鉞祿星，為將相之材，能於危難中力挽狂瀾、創下大業。',
    '四煞衝會無吉，性格過於剛烈獨斷，易有血光刑傷或商場重挫。',
  ),
  '天機獨坐': (
    '深謀遠慮・智慧機變型',
    '思維敏銳敏捷，善於策劃、分析、設計與技術，多才多藝，善隨機應變。',
    '見昌曲祿科，智謀超群，善策劃幕僚與高智商創作，名揚業界。',
    '見煞忌空劫，多思多慮、神經質、操心過度，易有精神失眠或動盪不寧。',
  ),
  '天機太陰': (
    '探花才藝・水木清秀型',
    '機敏與柔美並存，聰明內斂，心思縝密，極具才藝品味與人情世故敏銳度。',
    '得祿權昌曲，為探花格，利文化藝術、公職外務或涉外商貿。',
    '煞重無吉，感情多波折，心思過於深沉，多疑善變。',
  ),
  '天機巨門': (
    '巨機同臨・思辨論難型',
    '天機之智遇巨門之辨，思維縝密、口才極佳、論理深刻，極具研究與行銷演說天賦。在卯優於酉。',
    '逢吉星祿權，巨機同臨大富大貴，利法政、演講、商業談判。',
    '煞星同宮反主口舌是非，心神飄蕩，奔波勞碌，成敗反覆。',
  ),
  '天機天梁': (
    '神機妙算・善談兵戎型',
    '天機之謀遇天梁之老練，善謀略策劃、高瞻遠矚、能言善道、具名士風範。居辰戌為機梁善談兵。',
    '得左右昌曲會照，文職官貴，適合管理諮詢、學術研究與律政顧問。',
    '煞忌混雜，易流於空談、鑽牛角尖或孤芳自賞，知易行難。',
  ),
  '太陽獨坐': (
    '普照光明・雄心博愛型',
    '熱情洋溢、磊落無私、志向高遠，好施惠他人，具領袖開拓氣質。午宮日正當中，子宮則暗昧需磨礪。',
    '午宮得祿權魁鉞，名噪四海，富貴超群，先名後利。',
    '落陷見煞忌，勞碌奔波，為人作嫁，易患眼疾心血管疾，感情多波折。',
  ),
  '太陽太陰': (
    '日月同輝・陰陽調和型',
    '陽剛熱烈與陰柔內斂交融，具雙重性格與全方位適應力，兼具大局觀與細膩心。丑未宮交匯。',
    '日月並明或得吉化昌曲，政商兩宜，富貴綿長，利國際性事務。',
    '煞星破耗，刑剋父母，心緒矛盾不定，忽冷忽熱，婚姻多慮。',
  ),
  '太陽巨門': (
    '光明化暗・揚名海外型',
    '太陽普照破巨門之暗，化口舌為名氣，具宏大國際視野與傳播天分，利異地發跡。寅申二宮。',
    '逢化祿化權昌曲，名播異鄉，適合跨國企業、公關傳媒、法界菁英。',
    '見煞忌空劫，口舌官非不斷，與長輩主管易起衝突，先成後敗。',
  ),
  '太陽天梁': (
    '陽梁昌祿・監察明鏡型',
    '卯宮為日照雷門，正氣凜然、執法嚴明、貴顯正直，極具長者照拂風範。酉宮則日落西山晚景多照料。',
    '會文昌祿存，成「陽梁昌祿格」，考運官運亨通，公門或大型專業權威。',
    '遇煞忌，原則過強難變通，易遭小人讒言或捲入體制鬥爭。',
  ),
  '武曲天府': (
    '富庶持重・文武兼濟型',
    '武曲財帛金星配天府庫位財庫，乃大富大貴之格局基石，重信義、處事穩健周密。子午二宮。',
    '見祿存化祿昌曲，富甲一方，實業大亨或金融巨擘。',
    '見煞忌或空劫破庫，財多耗損，慳吝成癖，防官司合約波折。',
  ),
  '武曲貪狼': (
    '威鎮邊夷・大器晚成型',
    '武曲剛毅逢貪狼圓融，少年多磨礪，三十歲後漸入佳境。丑未二宮同度。',
    '逢火星鈴星成「火貪、鈴貪格」，突飛猛進橫發利市；逢祿權大富。',
    '逢擎羊陀羅化忌，防因財持刀、好賭投機致傾家蕩產。',
  ),
  '武曲天相': (
    '成印持衡・穩健幹練型',
    '武曲剛金得天相水柔化，剛柔並濟，執行力超群，擅長財務審計與行政管理。寅申二宮。',
    '逢財蔭夾印或見吉化魁鉞，位居副手核心，受主官極度信任。',
    '逢刑忌夾印或四煞沖照，受連累背黑鍋，合約詐欺受損。',
  ),
  '武曲七殺': (
    '橫戈躍馬・金戈鐵馬型',
    '雙金肅殺，個性剛毅決斷、白手起家，擅武職、開創或高技術實業。卯酉二宮。',
    '見化祿化權與火星（火煉金成器），殺伐果決，實力超群。',
    '煞忌混雜，易有血光意外、開刀或破祖離鄉，須防剛愎自用。',
  ),
  '武曲破軍': (
    '破浪前行・翻天覆地型',
    '剛星遇耗星，勇往直前、不守陳規，喜開創新模式，財富動盪大起大落。巳亥二宮。',
    '見祿星輔弼，具大刀闊斧之改革能量，商海翻騰成就驚人。',
    '無祿見煞忌空劫，東成西敗、財來財去、投機失敗或破祖離宗。',
  ),
  '武曲獨坐': (
    '將星正財・剛果果決型',
    '行事果敢堅毅，信守承諾，善於生財理財，具實業家特質。辰戌入廟為庫守。',
    '得祿馬交馳或魁鉞同會，財源廣進，開創基業。',
    '見四煞化忌，性格暴躁寡情，防財務斷流或肢體刑傷。',
  ),
  '天同太陰': (
    '水澄桂萼・溫良文雅型',
    '清秀儒雅，富同理心，享受生活，注重品味美感，人緣極佳。子宮水澄桂萼極貴，午宮較勞心。',
    '子宮逢吉化祿科，才子佳人，名利雙收，生活優裕福厚。',
    '煞重無制，沉溺安樂消極拖延，感情世界繁複多變。',
  ),
  '天同巨門': (
    '暗自圖強・勞心費神型',
    '天同求安逸遇巨門多疑慮，表面平靜內心翻湧，多思慮疑慮，凡事親力親為。丑未二宮。',
    '得化權化祿昌曲激發，專精特定技術研發，苦盡甘來。',
    '見煞忌，多感情隱痛、口舌爭執，防人際猜忌與精神隱患。',
  ),
  '天同天梁': (
    '蔭庇厚德・逢凶化吉型',
    '福星遇蔭星，一生多貴人相助，遇難呈祥，長壽有福，具長者道德關懷。寅申二宮。',
    '見昌曲魁鉞，文貴兼備，適合教育公益、文化醫療顧問。',
    '煞忌空劫混雜，多漂泊不定，易退隱隱逸或感情波折。',
  ),
  '天同獨坐': (
    '天真福相・平易樂活型',
    '性情溫和，知足常樂，富幽默感，不與人爭，具藝術品味。卯酉入廟福厚。',
    '遇吉星化祿，福祿康寧，享受人生，晚年富足。',
    '煞重易怠惰享樂，缺乏進取魄力，防被動隨波逐流。',
  ),
  '廉貞天相': (
    '端正嚴謹・公門執掌型',
    '次桃花遇印星，轉為嚴明端正之氣，重合約守信，擅長協調溝通與組織體制。子午二宮。',
    '逢財蔭夾印或左右魁鉞，政商亨通，清廉掌權，備受推崇。',
    '逢刑忌夾印或擎羊同度（刑囚夾印），多文書官非，受小人牽累陷害。',
  ),
  '廉貞七殺': (
    '雄宿朝元・威震河山型',
    '火金相剋相成，大開大闔，冒險果敢，擅統御開拓，具強烈競爭心。丑未二宮。未宮名「雄宿朝元」。',
    '未宮見吉化無煞，雄宿朝元格，富貴雙全，建功立業。',
    '逢四煞衝破（路上埋屍、廉殺逢羊），性格暴烈，易遭重大意外刑傷。',
  ),
  '廉貞破軍': (
    '赴湯蹈火・創新先鋒型',
    '極具顛覆性與開創力，不安現狀，勇於冒險破格，生活與事業常大翻新。卯酉二宮。',
    '見祿星輔弼，改革能手，能在破壞中建立龐大實業王國。',
    '見煞忌（祖業耗散），行險僥倖，暴起暴落，易涉非法爭議。',
  ),
  '廉貞天府': (
    '文武同體・沉雄持重大局型',
    '廉貞聰穎遇天府深沉厚重，謀略深邃，兼具進攻與守成，行事有度。辰戌二宮。',
    '見祿存昌曲魁鉞，名利卓著，德高威重，大企業家或高官棟樑。',
    '見煞忌空劫，多暗中權謀算計，面善心剛，內心孤獨。',
  ),
  '廉貞貪狼': (
    '絕處逢生・風流才子型',
    '雙桃花星同宮，情商極高，藝術感性與社交魅力過人，具靈性感悟。巳亥二宮。',
    '逢火鈴成暴發格；遇祿存空亡文藝精湛，可脫俗出塵入空門。',
    '見煞忌桃花重疊，沉淪聲色情感風波，多情反被多情誤。',
  ),
  '廉貞獨坐': (
    '烈火剛骨・才幹卓絕型',
    '廉潔正直，自律甚嚴，負責盡職，擅長公關社交與外交經貿。寅申宮入廟。',
    '見祿權昌曲，經商或仕途皆能成大器，獨當一面。',
    '見四煞化忌，剛烈過頭，防官非囚獄、情緒暴躁致禍。',
  ),
  '天府獨坐': (
    '南斗令星・庫藏穩健型',
    '天生具包容力與掌管能力，行事穩妥周密，重視物質保障與名譽聲威。',
    '見祿存化祿左右魁鉞，成富豪或高官，庫藏豐盈，福澤子孫。',
    '逢空劫（天府空庫）或見煞忌（天府露庫），虛有其表，巧取豪奪。',
  ),
  '太陰獨坐': (
    '月華清輝・溫婉明智型',
    '溫柔內秀，富文藝情懷，細膩周密，擅長理財、策劃與家庭照顧。亥宮為「月朗天門」大貴。',
    '亥宮太陰見祿昌曲，富貴雙全，才高志遠，儒雅風範。',
    '落陷（卯辰巳午）見煞忌，奔波漂泊，刑剋母妻，感情易受創。',
  ),
  '巨門獨坐': (
    '化暗生光・法理權威型',
    '洞察秋毫，分析透徹，口才與法律思維過人，適合研究、教學、談判。子午為「石中隱玉」。',
    '子午巨門逢祿權，石中隱玉大發富貴，才學卓絕。',
    '見四煞化忌，口舌是非多端，人際互信不足，防是非官非。',
  ),
  '天相獨坐': (
    '宰相之印・敦厚輔弼型',
    '注重誠信，氣度安詳，擅長協調人際與行政公務，為最佳幕僚副手。',
    '得財蔭夾印或左右相隨，位尊權重，受人敬愛。',
    '逢刑忌夾印或煞衝破，易受牽連受過，代人受罪。',
  ),
  '天梁獨坐': (
    '蔭星長老・清高孤拔型',
    '老成持重，具長者風範與公義心，重視名節與道德，喜庇護弱小。午宮「壽星入廟」。',
    '逢文昌祿存，陽梁昌祿大發官運，名揚學術司法公門。',
    '見煞忌孤寡，性格孤僻挑剔，難與人親近，晚景孤單。',
  ),
  '七殺獨坐': (
    '孤膽將軍・開路先鋒型',
    '勇猛剛毅，冒險求勝，敢為人先，具強大衝勁與獨立魄力。寅申子午極吉。',
    '見紫微或左右魁鉞吉化，威權萬里，開闢嶄新局面。',
    '見四煞刑耗，橫衝直撞易遭折損，防血光車禍刑傷。',
  ),
  '破軍獨坐': (
    '破浪先鋒・顛覆改革型',
    '破舊立新，敢於破壞舊體制，冒險進取，一生多重大轉折突破。子午入廟為吉。',
    '見祿星輔弼，大破大立，成為各行各業變革領袖。',
    '無祿見煞忌，狂飆妄動，先破後敗，財散人離。',
  ),
};

/// 識別宮位之星系原型
StarSystemProfile identifyStarSystem(zw.Chart chart, int palaceIndex) {
  final palace = chart.palaces[palaceIndex];
  final mains = palace.stars.where(zw.mainStars.contains).toList();
  var isBorrowed = false;
  var targetMains = mains;

  if (targetMains.isEmpty) {
    final oppIdx = zw.opposite(palaceIndex);
    final oppMains = chart.palaces[oppIdx].stars.where(zw.mainStars.contains).toList();
    if (oppMains.isNotEmpty) {
      targetMains = oppMains;
      isBorrowed = true;
    }
  }

  late final String sysKey;
  if (targetMains.length >= 2) {
    final s1 = targetMains[0];
    final s2 = targetMains[1];
    if (_starSystemEssences.containsKey('$s1$s2')) {
      sysKey = '$s1$s2';
    } else if (_starSystemEssences.containsKey('$s2$s1')) {
      sysKey = '$s2$s1';
    } else {
      sysKey = '$s1$s2';
    }
  } else if (targetMains.length == 1) {
    sysKey = '${targetMains[0]}獨坐';
  } else {
    sysKey = '空宮無正曜';
  }

  final def = _starSystemEssences[sysKey] ?? (
    '空宮借象・靈活變化型',
    '本宮無主星坐守，對外在環境敏銳度極高，可塑性強，吉凶隨三方四正與大限流年借力而行。',
    '三方四正吉星匯聚，借對宮星曜發越，借力使力成大格局。',
    '逢煞忌空劫交射，隨波逐流，身心漂蕩，自我認同易搖擺。',
  );

  final fullName = '${targetMains.join("")}${targetMains.length == 1 ? "獨坐" : ""}在${palace.zhi}'
      '${isBorrowed ? "（借對宮）" : ""}';

  return StarSystemProfile(
    palaceIndex: palaceIndex,
    palaceName: palace.name,
    systemName: fullName,
    mainStars: targetMains,
    isBorrowed: isBorrowed,
    archetype: def.$1,
    essence: def.$2,
    auspiciousTraits: def.$3,
    inauspiciousTraits: def.$4,
  );
}

// ------------------------------------------------------------ 三方四正力量量化與星曜加權
class SanfangEnergyEvaluation {
  const SanfangEnergyEvaluation({
    required this.palaceIndex,
    required this.palaceName,
    required this.baiguanScore,
    required this.shajiScore,
    required this.netScore,
    required this.baiguanTier,
    required this.structureGrade,
    required this.details,
    required this.auspiciousStars,
    required this.inauspiciousStars,
  });

  final int palaceIndex;
  final String palaceName;
  final double baiguanScore;
  final double shajiScore;
  final double netScore;
  final String baiguanTier;
  final String structureGrade;
  final List<String> details;
  final List<String> auspiciousStars;
  final List<String> inauspiciousStars;
}

/// 計算指定宮位三方四正吉煞星曜加權分數
SanfangEnergyEvaluation evaluateSanfangWeights(zw.Chart chart, int palaceIndex) {
  final p = chart.palaces[palaceIndex];
  final opp = zw.opposite(palaceIndex);
  final sanhe = zw.sanhe(palaceIndex);
  final flanks = zw.flanking(palaceIndex);

  final weights = <(int index, double weight, String role)>[
    (palaceIndex, 1.0, '本宮'),
    (opp, 0.6, '對宮'),
    (sanhe[0], 0.4, '三合'),
    (sanhe[1], 0.4, '三合'),
    (flanks[0], 0.3, '夾宮'),
    (flanks[1], 0.3, '夾宮'),
  ];

  const auspiciousBase = <String, double>{
    '左輔': 1.5, '右弼': 1.5,
    '天魁': 1.2, '天鉞': 1.2,
    '文昌': 1.0, '文曲': 1.0,
    '祿存': 1.6, '天馬': 0.8,
    '化祿': 1.8, '化權': 1.5, '化科': 1.2,
    '三台': 0.3, '八座': 0.3, '恩光': 0.3, '天貴': 0.3,
    '台輔': 0.3, '封誥': 0.3, '龍池': 0.2, '鳳閣': 0.2,
  };

  const inauspiciousBase = <String, double>{
    '擎羊': 1.5, '陀羅': 1.4,
    '火星': 1.4, '鈴星': 1.4,
    '地空': 1.3, '地劫': 1.3,
    '化忌': 2.0,
    '天刑': 0.8, '天哭': 0.4, '天虛': 0.4, '孤辰': 0.4, '寡宿': 0.4,
  };

  double baiguan = 0.0;
  double shaji = 0.0;
  final ausList = <String>[];
  final inausList = <String>[];
  final details = <String>[];

  for (final (idx, w, role) in weights) {
    final palaceStars = chart.palaces[idx].stars;
    final palaceHuas = chart.palaces[idx].sihuaMarks;

    for (final e in auspiciousBase.entries) {
      if (palaceStars.contains(e.key) || palaceHuas.values.contains(e.key.replaceFirst('化', ''))) {
        final pts = e.value * w;
        baiguan += pts;
        ausList.add('$role${e.key}(+${pts.toStringAsFixed(1)})');
      }
    }
    for (final e in inauspiciousBase.entries) {
      if (palaceStars.contains(e.key) || (e.key == '化忌' && palaceHuas.values.contains('忌'))) {
        final pts = e.value * w;
        shaji += pts;
        inausList.add('$role${e.key}(-${pts.toStringAsFixed(1)})');
      }
    }
  }

  final net = baiguan - shaji;
  final mains = p.stars.where(zw.mainStars.contains).toList();
  final isImperial = mains.contains('紫微') || mains.contains('天府') || mains.contains('太陽') || mains.contains('天相');

  late final String baiguanTier;
  if (baiguan >= 5.5) {
    baiguanTier = '百官群聚・威權極盛';
  } else if (baiguan >= 3.5) {
    baiguanTier = '輔佐得力・機遇廣聚';
  } else if (baiguan >= 1.8) {
    baiguanTier = '良佐相隨・平穩有持';
  } else if (isImperial && shaji >= 2.5) {
    baiguanTier = '孤君在野・群臣不應';
  } else {
    baiguanTier = '單打獨鬥・自力謀劃';
  }

  late final String structureGrade;
  if (net >= 4.0 && shaji <= 2.0) {
    structureGrade = '極盛貴格（吉聚福深，順風開創）';
  } else if (net >= 1.5) {
    structureGrade = '吉多成局（根基穩固，得道多助）';
  } else if (shaji >= 3.5 && baiguan >= 3.0) {
    structureGrade = '開拓磨礪（吉凶交戰，大起大落後大成）';
  } else if (net <= -2.5) {
    structureGrade = '煞重破局（凶煞聚集，宜守戒燥防破耗）';
  } else {
    structureGrade = '中平穩健（依流年運勢靈活發揮）';
  }

  return SanfangEnergyEvaluation(
    palaceIndex: palaceIndex,
    palaceName: p.name,
    baiguanScore: double.parse(baiguan.toStringAsFixed(2)),
    shajiScore: double.parse(shaji.toStringAsFixed(2)),
    netScore: double.parse(net.toStringAsFixed(2)),
    baiguanTier: baiguanTier,
    structureGrade: structureGrade,
    details: details,
    auspiciousStars: ausList,
    inauspiciousStars: inausList,
  );
}

// ------------------------------------------------------------ 主煞互涉與中州派特殊格局
class ZhongzhouPatternItem {
  const ZhongzhouPatternItem({
    required this.name,
    required this.isAuspicious,
    required this.palaces,
    required this.palaceNames,
    required this.stars,
    required this.summary,
  });

  final String name;
  final bool isAuspicious;
  final List<int> palaces;
  final List<String> palaceNames;
  final List<String> stars;
  final String summary;
}

/// 掃描全盤中州派與三合派核心主煞互涉格局
List<ZhongzhouPatternItem> scanZhongzhouPatterns(zw.Chart chart) {
  final patterns = <ZhongzhouPatternItem>[];

  // 1. 天相生死夾局：刑忌夾印 vs 財蔭夾印
  for (var i = 0; i < 12; i++) {
    final p = chart.palaces[i];
    if (!p.stars.contains('天相')) continue;

    final left = (i - 1 + 12) % 12;
    final right = (i + 1) % 12;
    final pLeft = chart.palaces[left];
    final pRight = chart.palaces[right];

    final hasLeftJi = pLeft.sihuaMarks.values.contains('忌') || pLeft.stars.contains('擎羊');
    final hasRightJi = pRight.sihuaMarks.values.contains('忌') || pRight.stars.contains('擎羊');
    final hasLeftLu = pLeft.sihuaMarks.values.contains('祿') || pLeft.stars.contains('祿存');
    final hasRightLu = pRight.sihuaMarks.values.contains('祿') || pRight.stars.contains('祿存');
    final hasTianliang = pLeft.stars.contains('天梁') || pRight.stars.contains('天梁');

    final leftXing = pLeft.stars.contains('天梁') || pLeft.stars.contains('天刑');
    final rightXing = pRight.stars.contains('天梁') || pRight.stars.contains('天刑');
    if ((hasLeftJi && rightXing) || (hasRightJi && leftXing)) {
      patterns.add(ZhongzhouPatternItem(
        name: '刑忌夾印格',
        isAuspicious: false,
        palaces: [i, left, right],
        palaceNames: [p.name, pLeft.name, pRight.name],
        stars: ['天相', '化忌/擎羊', '天梁/天刑'],
        summary: '【刑忌夾印】天相在【${zw.pn(p.name)}】被左右刑星與忌煞所夾，主公文過失、受人搆陷、合約官司是非破耗。',
      ));
    }

    if (hasTianliang && (hasLeftLu || hasRightLu)) {
      patterns.add(ZhongzhouPatternItem(
        name: '財蔭夾印格',
        isAuspicious: true,
        palaces: [i, left, right],
        palaceNames: [p.name, pLeft.name, pRight.name],
        stars: ['天相', '祿存/化祿', '天梁'],
        summary: '【財蔭夾印】天相在【${zw.pn(p.name)}】被化祿/祿存與天梁左右吉夾，主承接祖業長輩庇蔭，貴人扶持掌印重權。',
      ));
    }
  }

  // 2. 火貪格與鈴貪格（暴發質變）
  for (var i = 0; i < 12; i++) {
    final p = chart.palaces[i];
    if (!p.stars.contains('貪狼')) continue;
    final opp = zw.opposite(i);
    final oppStars = chart.palaces[opp].stars;
    final sanhe = zw.sanhe(i);
    final sanheStars = [...chart.palaces[sanhe[0]].stars, ...chart.palaces[sanhe[1]].stars];
    final allEncounter = [...p.stars, ...oppStars, ...sanheStars];

    final hasHuo = allEncounter.contains('火星');
    final hasLing = allEncounter.contains('鈴星');
    final hasKongJie = p.stars.contains('地空') || p.stars.contains('地劫');

    if (hasHuo && !hasKongJie) {
      patterns.add(ZhongzhouPatternItem(
        name: '火貪格',
        isAuspicious: true,
        palaces: [i],
        palaceNames: [p.name],
        stars: ['貪狼', '火星'],
        summary: '【火貪格】貪狼會火星於【${zw.pn(p.name)}】三方四正無空劫破壞，主突發暴發、開拓建功，文武雙全速發橫財。',
      ));
    }
    if (hasLing && !hasKongJie) {
      patterns.add(ZhongzhouPatternItem(
        name: '鈴貪格',
        isAuspicious: true,
        palaces: [i],
        palaceNames: [p.name],
        stars: ['貪狼', '鈴星'],
        summary: '【鈴貪格】貪狼會鈴星於【${zw.pn(p.name)}】三方四正無空劫，主運勢長虹暗發、沉潛後突飛猛進。',
      ));
    }
  }

  // 3. 火金鑄劍（火羊格）與 暗金琢磨（鈴陀格）
  for (var i = 0; i < 12; i++) {
    final p = chart.palaces[i];
    final hasHuo = p.stars.contains('火星');
    final hasYang = p.stars.contains('擎羊');
    final hasLing = p.stars.contains('鈴星');
    final hasTuo = p.stars.contains('陀羅');

    if (hasHuo && hasYang) {
      patterns.add(ZhongzhouPatternItem(
        name: '火羊格（火金鑄劍）',
        isAuspicious: true,
        palaces: [i],
        palaceNames: [p.name],
        stars: ['火星', '擎羊'],
        summary: '【火羊格】火星遇擎羊同宮於【${zw.pn(p.name)}】，剛金得烈火鍛鍊成神兵，主性格剛毅果斷，武職或極限開創大器。',
      ));
    }
    if (hasLing && hasTuo) {
      patterns.add(ZhongzhouPatternItem(
        name: '鈴陀格（暗金琢磨）',
        isAuspicious: true,
        palaces: [i],
        palaceNames: [p.name],
        stars: ['鈴星', '陀羅'],
        summary: '【鈴陀格】鈴星與陀羅同宮於【${zw.pn(p.name)}】，磨礪心性、心思縝密極深，善深層技術、專注攻堅。',
      ));
    }
  }

  // 4. 祿馬交馳格
  for (var i = 0; i < 12; i++) {
    final p = chart.palaces[i];
    final hasLu = p.stars.contains('祿存') || p.sihuaMarks.values.contains('祿');
    final hasMa = p.stars.contains('天馬');
    final opp = zw.opposite(i);
    final oppLu = chart.palaces[opp].stars.contains('祿存') || chart.palaces[opp].sihuaMarks.values.contains('祿');
    final oppMa = chart.palaces[opp].stars.contains('天馬');

    if ((hasLu && hasMa) || (hasLu && oppMa) || (hasMa && oppLu)) {
      patterns.add(ZhongzhouPatternItem(
        name: '祿馬交馳格',
        isAuspicious: true,
        palaces: [i, opp],
        palaceNames: [p.name, chart.palaces[opp].name],
        stars: ['祿存/化祿', '天馬'],
        summary: '【祿馬交馳】祿星與天馬在【${zw.pn(p.name)}】與【${zw.pn(chart.palaces[opp].name)}】交會，主奔波中大發橫財、動中求財越動越旺。',
      ));
    }
  }

  return patterns;
}
