import 'dart:math' as math;

/// 大耕老師超準紫微牌卡資料庫與抽牌邏輯
///
/// 依據大耕老師《為自己打一手人生好牌：超準紫微牌1》
/// 包含：主星牌組（14單星+24雙星+空宮）、輔星牌組（四化/六吉/六煞/雜曜）、十二長生牌組。

class ZiweiCard {
  final String id;
  final String name;
  final String deck; // 'main' (主星), 'aux' (輔星), 'life' (長生)
  final String category; // '單星', '雙星', '空宮', '四化', '吉星', '煞星', '雜曜', '長生'
  final String keywords;
  final String uprightReading; // 正位解讀
  final String reversedReading; // 倒位解讀
  final int? number; // 長生牌應期數字 1~12 / 數理象徵
  final String advice; // 大耕老師行動建議

  const ZiweiCard({
    required this.id,
    required this.name,
    required this.deck,
    required this.category,
    required this.keywords,
    required this.uprightReading,
    required this.reversedReading,
    this.number,
    required this.advice,
  });
}

class DrawnCard {
  final ZiweiCard card;
  final bool isUpright;
  final String positionName;

  const DrawnCard({
    required this.card,
    required this.isUpright,
    required this.positionName,
  });

  String get orientationLabel => isUpright ? '正位' : '倒位';
  String get activeReading =>
      isUpright ? card.uprightReading : card.reversedReading;
}

// ------------------------------------------------------------------ 牌卡資料
const List<ZiweiCard> allZiweiCards = [
  // ===== 14 主星單牌 =====
  ZiweiCard(
    id: 'main.紫微',
    name: '紫微星',
    deck: 'main',
    category: '單星',
    keywords: '尊貴、領導、自尊、包容',
    uprightReading: '具備君王般的掌控力與自信，貴人提攜，局勢明朗，能以宏觀視野主導全局。',
    reversedReading: '孤高自傲、剛愎自用，容易受小人逢迎蒙蔽，面臨孤立無援或威信受損的局面。',
    advice: '放下高傲身段，多傾聽身邊夥伴或專家的客觀意見，廣納善言方能成大事。',
  ),
  ZiweiCard(
    id: 'main.天機',
    name: '天機星',
    deck: 'main',
    category: '單星',
    keywords: '智慧、策劃、靈動、多變',
    uprightReading: '思維敏捷、機謀過人，靈活變通，適合策劃、談判、學習新技能與佈局新方案。',
    reversedReading: '思慮過度、鑽牛角尖，容易精神焦慮、猶豫不決，計謀反被聰明誤。',
    advice: '切莫空想，擬定明確時程表並立即付諸小步行動，以行動化解焦慮。',
  ),
  ZiweiCard(
    id: 'main.太陽',
    name: '太陽星',
    deck: 'main',
    category: '單星',
    keywords: '光明、熱情、付出、聲譽',
    uprightReading: '陽光普照、正派光明，貴人運旺盛，行事積極主動，受人矚目且聲名遠播。',
    reversedReading: '太陽西下、光芒受挫，勞心勞力卻常徒勞無功，容易過度燃燒自己而精疲力竭。',
    advice: '適度收斂鋒芒，設立界線，不要為面子承攬超出負荷的責任，注意適時休息。',
  ),
  ZiweiCard(
    id: 'main.武曲',
    name: '武曲星',
    deck: 'main',
    category: '單星',
    keywords: '剛毅、開拓、財富、執行',
    uprightReading: '果斷堅毅、執行力爆發，具備強大的金錢開創力與實事求是的實踐態度。',
    reversedReading: '剛烈孤僻、缺乏人情圓融，容易因利益或急躁而與人產生摩擦，財務面臨壓力。',
    advice: '做人重於做事，柔能克剛；多留情面予人，將利益共享方能細水長流。',
  ),
  ZiweiCard(
    id: 'main.天同',
    name: '天同星',
    deck: 'main',
    category: '單星',
    keywords: '溫柔、福氣、知足、休閒',
    uprightReading: '福星高照、赤子之心，人際氛圍祥和，容易遇難呈祥，享受生活的美好與安逸。',
    reversedReading: '懶散逃避、依賴性強、缺乏進取心，遇到壓力容易退縮或沉溺於短暫逸樂。',
    advice: '給自己設定具體挑戰，主動跨出舒適圈，莫讓隨順演變成被動怠惰。',
  ),
  ZiweiCard(
    id: 'main.廉貞',
    name: '廉貞星',
    deck: 'main',
    category: '單星',
    keywords: '次桃花、規則、直覺、魄力',
    uprightReading: '眼光敏銳、極具個人魅力與洞察力，嚴守原則底線，公關人脈與開創力俱佳。',
    reversedReading: '情緒波動劇烈、心浮氣躁，容易深陷是非爭執、官司條約或複雜的感情糾葛。',
    advice: '嚴守法律道德紅線，凡事白紙黑字記載清楚；修剪心中過度膨脹的慾望。',
  ),
  ZiweiCard(
    id: 'main.天府',
    name: '天府星',
    deck: 'main',
    category: '單星',
    keywords: '厚重、財庫、穩健、守成',
    uprightReading: '庫存豐足、行事周密沉穩，深受眾人信賴，具備優異的理財與後勤統籌能力。',
    reversedReading: '保守僵化、缺乏開拓野心，容易擺闊偽善，看似風光但庫底可能漸漸虧空。',
    advice: '落實盤點盤查，防微杜漸；守成之餘也應適度嘗試穩健型的新嘗試。',
  ),
  ZiweiCard(
    id: 'main.太陰',
    name: '太陰星',
    deck: 'main',
    category: '單星',
    keywords: '柔順、母性、積累、內斂',
    uprightReading: '水之溫潤、溫良恭儉，善於深思熟慮與資產默默累積，人際關係細膩優雅。',
    reversedReading: '多愁善感、悲觀內耗、疑心病重，容易受外界情緒感染而裹足不前。',
    advice: '把焦點轉向生活具體的美好事物，多曬太陽或運動，釋放內心積壓的負面能量。',
  ),
  ZiweiCard(
    id: 'main.貪狼',
    name: '貪狼星',
    deck: 'main',
    category: '單星',
    keywords: '慾望、才藝、交際、靈性',
    uprightReading: '才華洋溢、交際手腕高超，對新事物充滿渴望，能敏銳捕捉時代潮流與商機。',
    reversedReading: '慾求不滿、好高騖遠，可能沉迷於酒色財氣或投機取巧，導致精力耗散。',
    advice: '將強大的慾望轉化為求知學習與技能深造的動力，專注單一目標不可分心。',
  ),
  ZiweiCard(
    id: 'main.巨門',
    name: '巨門星',
    deck: 'main',
    category: '單星',
    keywords: '暗曜、言詞、分析、追根',
    uprightReading: '口才出眾、洞察暗處，善於深入剖析本質，靠專業技術與精準溝通立足。',
    reversedReading: '口舌招尤、多疑猜忌、內心幽暗，容易因為口無遮攔或偏激觀點得罪他人。',
    advice: '多言數窮，不如守中；說話前停頓三秒，以善意與正面詞彙代替批判諷刺。',
  ),
  ZiweiCard(
    id: 'main.天相',
    name: '天相星',
    deck: 'main',
    category: '單星',
    keywords: '印星、熱心、誠信、協調',
    uprightReading: '待人真誠熱忱、講求公理正義，注重儀表名節，是絕佳的幕僚、協調者與中介橋樑。',
    reversedReading: '隨波逐流、粉飾太平、缺乏定見，過度在乎外人眼光而委屈自己，甚至誤入騙局。',
    advice: '堅持自己的立場與核心原則，切勿做爛好人，對不合理的要求果斷拒絕。',
  ),
  ZiweiCard(
    id: 'main.天梁',
    name: '天梁星',
    deck: 'main',
    category: '單星',
    keywords: '庇蔭、長老、原則、解厄',
    uprightReading: '長者風範、逢凶化吉，得長輩庇佑與老天相助，樂善好施且具崇高聲譽。',
    reversedReading: '倚老賣老、說教嘮叨、孤芳自賞，往往要先經歷一場驚滔駭浪才能化解。',
    advice: '放下說教態度，以身作則；坦然面對眼前的小麻煩，自能逢凶化吉。',
  ),
  ZiweiCard(
    id: 'main.七殺',
    name: '七殺星',
    deck: 'main',
    category: '單星',
    keywords: '將星、肅殺、衝勁、突破',
    uprightReading: '敢作敢當、勇往直前，具備無與倫比的突破力與魄力，能於逆境中開疆闢土。',
    reversedReading: '魯莽衝動、剛愎好勝，樹敵過多，容易經歷急轉直下的挫敗與孤單孤立。',
    advice: '謀定而後動，在衝鋒陷陣前先預留退路與防禦機制，切忌孤注一擲。',
  ),
  ZiweiCard(
    id: 'main.破軍',
    name: '破軍星',
    deck: 'main',
    category: '單星',
    keywords: '革新、先鋒、大破、大立',
    uprightReading: '勇於顛覆傳統、敢於打破陳規，在廢墟上建立新秩序，極具改革創新精神。',
    reversedReading: '破壞無常、耗損劇烈、喜新厭舊，容易把現成的好基礎親手拆毀卻未能重建。',
    advice: '先立再破，明確確立了新方案再逐步替換舊機制，避免盲目的全面崩解。',
  ),

  // ===== 雙星牌組 =====
  ZiweiCard(
    id: 'main.紫微天府',
    name: '紫微天府',
    deck: 'main',
    category: '雙星',
    keywords: '至高尊貴、厚重雙帝、穩固基業',
    uprightReading: '雙帝同宮，格局龐大無比，兼具開創魄力與守成實力，名利雙收的吉兆。',
    reversedReading: '眼高手低、自尊心過重，容易因為面子問題不敢求助而錯失良機。',
    advice: '格局雖大仍須腳踏實地，從小事做起，方能撐起宏大格局。',
  ),
  ZiweiCard(
    id: 'main.紫微貪狼',
    name: '紫微貪狼',
    deck: 'main',
    category: '雙星',
    keywords: '桃花帝皇、才藝權謀、靈動風流',
    uprightReading: '人際魅力無限，善於運用交際與才藝達成目標，靈活多變且兼具領導風範。',
    reversedReading: '酒色財氣、心性浮動，容易在感情與金錢利益中迷失方向、名譽受損。',
    advice: '將桃花轉化為工作人脈，並接觸哲學宗教以安頓內心靈魂。',
  ),
  ZiweiCard(
    id: 'main.紫微天相',
    name: '紫微天相',
    deck: 'main',
    category: '雙星',
    keywords: '君臣慶會、威儀端正、輔弼之才',
    uprightReading: '行事光明正大，深受長官器重與下屬愛戴，具備絕佳的行政管理實力。',
    reversedReading: '愛惜羽毛過甚、過度在意外界評價，面對重大抉擇猶豫不決而失先機。',
    advice: '做對的事而非討好所有人，勇於承擔責任才是真正的領袖氣度。',
  ),
  ZiweiCard(
    id: 'main.紫微七殺',
    name: '紫微七殺',
    deck: 'main',
    category: '雙星',
    keywords: '將帥親征、威權肅穆、開天闢地',
    uprightReading: '氣吞萬里、魄力驚人，敢於直面最強大的對手，能成就一番驚天動地的事業。',
    reversedReading: '殺伐過重、脾氣暴躁，身邊缺乏真心朋友，容易在盛極之時遭遇突發挫敗。',
    advice: '愛惜兵卒將士，切忌嚴苛待人；學會適時休兵養息。',
  ),
  ZiweiCard(
    id: 'main.紫微破軍',
    name: '紫微破軍',
    deck: 'main',
    category: '雙星',
    keywords: '帝王革新、大權在握、推陳出新',
    uprightReading: '敢於掀起變革狂瀾，具備強大的政治或組織重塑能力，化被動為主動。',
    reversedReading: '動盪不安、破壞多於建設，耗盡身邊所有資源卻未能如期結出碩果。',
    advice: '改革需要耐心與細緻的配套步驟，切莫急於一日見效。',
  ),
  ZiweiCard(
    id: 'main.天機太陰',
    name: '天機太陰',
    deck: 'main',
    category: '雙星',
    keywords: '心思深沉、謀定後動、財智雙全',
    uprightReading: '計謀周密、感性與理性兼備，適合企劃研究、藝術創作與資產穩健配置。',
    reversedReading: '情緒陰晴不定、猜忌暗算，容易因心理內耗過甚導致失眠與神經衰弱。',
    advice: '走出封閉思維，找信任的朋友傾訴，讓陽光照進內心深處。',
  ),
  ZiweiCard(
    id: 'main.天機巨門',
    name: '天機巨門',
    deck: 'main',
    category: '雙星',
    keywords: '辯才無礙、深謀遠慮、專業權威',
    uprightReading: '口若懸河、一針見血，分析問題精闢入理，靠專業知識與言詞脫穎而出。',
    reversedReading: '刻薄多疑、好辯不服輸，容易惹是生非遭致口舌官非或朋友反目。',
    advice: '得理要饒人，理直氣要和；把言詞天賦用在建設性建議而非針鋒相對。',
  ),
  ZiweiCard(
    id: 'main.天機天梁',
    name: '天機天梁',
    deck: 'main',
    category: '雙星',
    keywords: '神機妙算、老成持重、逢凶化吉',
    uprightReading: '智慧超群且具備長者慈悲，善於規劃人生大局，遇有災厄定有高人或天意解危。',
    reversedReading: '自以為是、思想頑固老舊，過度依賴過往經驗而與現實脫節。',
    advice: '保持空杯心態，尊重年輕世代的新思維，智慧才能與時俱進。',
  ),
  ZiweiCard(
    id: 'main.太陽太陰',
    name: '太陽太陰',
    deck: 'main',
    category: '雙星',
    keywords: '日月同輝、陰陽和合、內外兼備',
    uprightReading: '剛柔並濟、兼顧事業與家庭，人脈通達四方，能靈活扮演多種社會角色。',
    reversedReading: '心性雙重矛盾、白天熱情夜晚悲觀，面臨兩難境地不知該何去何從。',
    advice: '分清輕重緩急，白天專注衝刺事業，夜晚徹底放鬆陪伴自我與家人。',
  ),
  ZiweiCard(
    id: 'main.太陽巨門',
    name: '太陽巨門',
    deck: 'main',
    category: '雙星',
    keywords: '光驅暗曜、化解是非、名揚異域',
    uprightReading: '陽光照亮陰霾，將口舌是非化為名望聲量，極利跨國交流、大眾傳播與外交談判。',
    reversedReading: '熱臉貼冷屁股，為人勞碌奔波卻得不到感激，反而惹來一身非議。',
    advice: '付出前先看清對象是否值得，把精力放在真正尊重你的知己身上。',
  ),
  ZiweiCard(
    id: 'main.太陽天梁',
    name: '太陽天梁',
    deck: 'main',
    category: '雙星',
    keywords: '陽梁昌祿、名重當世、清高無私',
    uprightReading: '貴氣非凡、官運名聲極佳，熱心公益與社會公理，在學術或仕途易得厚賞。',
    reversedReading: '過度清高脫俗、不知人間煙火，容易在利益現實中感到格格不入。',
    advice: '在堅持原則的前提下，理解世俗運作邏輯，做到和光同塵。',
  ),
  ZiweiCard(
    id: 'main.武曲天府',
    name: '武曲天府',
    deck: 'main',
    category: '雙星',
    keywords: '金玉滿堂、財庫鼎盛、穩中求勝',
    uprightReading: '正財金星配財庫令星，具備極強的致富運勢與守成實力，財運亨通的代表。',
    reversedReading: '守財奴性格、斤斤計較，因小失大，甚至可能因為過於苛刻引發合夥糾紛。',
    advice: '取之於社會用之於社會，適度布施饋贈，財富之水流動方能長生不絕。',
  ),
  ZiweiCard(
    id: 'main.武曲貪狼',
    name: '武曲貪狼',
    deck: 'main',
    category: '雙星',
    keywords: '大器晚成、商場馳騁、財藝兼收',
    uprightReading: '經歷磨礪後爆發力驚人，善於交際與商場談判，能在商海中開闢大財源。',
    reversedReading: '急功近利、過早貪大，容易在早年因投機冒險而蒙受巨大金錢損失。',
    advice: '沉住氣先打底子，不賺快錢與險錢，等待時機成熟再發動進攻。',
  ),
  ZiweiCard(
    id: 'main.武曲天相',
    name: '武曲天相',
    deck: 'main',
    category: '雙星',
    keywords: '文武兼備、剛正不阿、實業成名',
    uprightReading: '行事有板有眼，具備強大執行力與誠信招牌，在實業、金融或技術領域獨領風騷。',
    reversedReading: '原則過於刻板缺乏彈性，在人際關係上顯得生硬冰冷，合作易生摩擦。',
    advice: '在不違背法規底線下，多給他人留轉圜餘地，溫和的態度能讓成事更順。',
  ),
  ZiweiCard(
    id: 'main.武曲七殺',
    name: '武曲七殺',
    deck: 'main',
    category: '雙星',
    keywords: '刀光劍影、殺伐果決、開拓先鋒',
    uprightReading: '白手起家、敢打硬仗，能在極度艱困或高競爭的環境中硬生生殺出一條血路。',
    reversedReading: '剛愎過甚、易招血光或重大財務打擊，身心處於高度緊繃透支邊緣。',
    advice: '注意身體安全與情緒調節，重大投資切忌孤注一擲，留有救命錢。',
  ),
  ZiweiCard(
    id: 'main.武曲破軍',
    name: '武曲破軍',
    deck: 'main',
    category: '雙星',
    keywords: '大破大立、財經轉折、另闢新路',
    uprightReading: '敢於在危局中砸碎甌瓴重新洗牌，具備強大的重組重整與資金翻轉能力。',
    reversedReading: '破財如流水、耗費巨資卻成空，衝動投資導致資金鏈嚴重斷裂。',
    advice: '嚴格控管現金流，在舊業務尚未穩定前，切勿過早切斷後路。',
  ),
  ZiweiCard(
    id: 'main.天同太陰',
    name: '天同太陰',
    deck: 'main',
    category: '雙星',
    keywords: '水之情懷、溫柔浪漫、平穩富足',
    uprightReading: '生活充滿情調與福氣，人緣極佳，心思體貼入微，情感生活豐富甜蜜。',
    reversedReading: '軟弱妥協、優柔寡斷，容易在多角感情中糾葛不清或沉湎於逃避消沉。',
    advice: '理智面對情感問題，長痛不如短痛，給自己一個清爽純淨的人生起點。',
  ),
  ZiweiCard(
    id: 'main.天同巨門',
    name: '天同巨門',
    deck: 'main',
    category: '雙星',
    keywords: '苦盡甘來、言說深情、暗中萌芽',
    uprightReading: '細膩敏感，能在繁複溝通中發現真相，經歷一番口舌波折後終得圓滿福分。',
    reversedReading: '隱忍抱怨、說話帶刺，內心積怨爆發時對至親好友造成深深傷害。',
    advice: '有話好好說，及時溝通化解誤會，別讓微小的猜忌堆積成心頭巨石。',
  ),
  ZiweiCard(
    id: 'main.天同天梁',
    name: '天同天梁',
    deck: 'main',
    category: '雙星',
    keywords: '福蔭相扶、化險為夷、悠遊自在',
    uprightReading: '天賜福氣與貴人庇護，心胸豁達，無論遇到多大難關都能奇蹟般平穩度過。',
    reversedReading: '怠惰安逸、不求上進，遇到考驗總想依賴長輩或運氣蒙混過關。',
    advice: '上天給予福分是為了讓你有餘力回饋他人，主動擔當方能福澤綿延。',
  ),
  ZiweiCard(
    id: 'main.廉貞天府',
    name: '廉貞天府',
    deck: 'main',
    category: '雙星',
    keywords: '富貴雙全、精明幹練、厚德載物',
    uprightReading: '兼具廉貞的機敏眼界與天府的穩重格局，是不可多得的商場將才與領導者。',
    reversedReading: '過於精明算計、防備心過重，讓人感到難以接近，缺乏能推心置腹的朋友。',
    advice: '厚道是最好的風水，在關鍵利益上稍微讓利給夥伴，會換來更大的忠誠。',
  ),
  ZiweiCard(
    id: 'main.廉貞貪狼',
    name: '廉貞貪狼',
    deck: 'main',
    category: '雙星',
    keywords: '大桃花星、魅力四射、機敏多藝',
    uprightReading: '魅力無人能敵，公關交際如魚得水，極具藝術、公關與行銷開創天賦。',
    reversedReading: '陷入複雜曖昧與慾望深淵，容易為情所困或為色所傷，招致滿城風雨。',
    advice: '保持生活作息純淨，把熱情投入於藝術創作或熱愛的事業領域。',
  ),
  ZiweiCard(
    id: 'main.廉貞天相',
    name: '廉貞天相',
    deck: 'main',
    category: '雙星',
    keywords: '公事公辦、正義威儀、幕僚良臣',
    uprightReading: '講求原則紀律、處事公正嚴謹，在行政機關、司法或大型企業深獲重用。',
    reversedReading: '容易捲入職場派系爭鬥或合約糾紛，成為權力鬥爭中的替罪羔羊。',
    advice: '潔身自好、遠離是非圈子，簽字蓋章前務必反覆核對合約細節。',
  ),
  ZiweiCard(
    id: 'main.廉貞七殺',
    name: '廉貞七殺',
    deck: 'main',
    category: '雙星',
    keywords: '雄心萬丈、白手拼搏、鐵血手腕',
    uprightReading: '具備剛猛毅力與過人膽識，敢於在混亂局勢中立規矩，開拓新市場。',
    reversedReading: '剛愎極端、積勞成疾，容易因過度高壓導致身心崩潰或意外災害。',
    advice: '學會給自己降溫，切莫爭一時之氣，健康和平安才是最堅實的底牌。',
  ),
  ZiweiCard(
    id: 'main.廉貞破軍',
    name: '廉貞破軍',
    deck: 'main',
    category: '雙星',
    keywords: '浴火重生、徹底顛覆、開創先河',
    uprightReading: '打破舊有枷鎖的急先鋒，能在舊環境瀕臨淘汰之際帶領團隊浴火重生。',
    reversedReading: '動盪波折不斷、家庭關係緊張，事業大起大落難以積聚穩定成果。',
    advice: '在變革中尋找穩定錨點，照顧好親人的感受，家和才能萬事興。',
  ),

  // ===== 空宮牌 =====
  ZiweiCard(
    id: 'main.空宮',
    name: '空宮牌',
    deck: 'main',
    category: '空宮',
    keywords: '借力使力、彈性中空、環境依存',
    uprightReading: '宮中無主星，具備極強的吸收力與彈性，善於借用外在資源與對宮光芒成事。',
    reversedReading: '缺乏主心骨、隨波逐流，身心漂泊無依，容易受不良環境牽著鼻子走。',
    advice: '依傍良師益友，找到值得信賴的核心目標做定海神針，切莫盲目跟風。',
  ),

  // ===== 輔星牌組 =====
  ZiweiCard(
    id: 'aux.化祿',
    name: '化祿',
    deck: 'aux',
    category: '四化',
    keywords: '機遇增加、緣分天成、財祿進益',
    uprightReading: '多出來的機會、資金或善緣，環境提供豐沛養分，各項事物處處生機。',
    reversedReading: '過度樂觀、期待落空、資源分散浪費，或是因得意忘形而漏財。',
    advice: '把握豐收良機，但不可貪多嚼不爛，珍惜眼前每一份善緣。',
  ),
  ZiweiCard(
    id: 'aux.化權',
    name: '化權',
    deck: 'aux',
    category: '四化',
    keywords: '掌控力道、強勢主導、雙倍成果',
    uprightReading: '握有決定權與主導力，能有效排除萬難掌控大局，推動力道十足。',
    reversedReading: '霸道專橫、給人壓迫感太重，容易引發抗拒反彈，背負沉重壓力。',
    advice: '以德服人而非以力壓人，適度授權分擔，大權在握時更需謙遜低調。',
  ),
  ZiweiCard(
    id: 'aux.化科',
    name: '化科',
    deck: 'aux',
    category: '四化',
    keywords: '名望聲譽、貴人化解、逢考必過',
    uprightReading: '名聲遠揚、得遇良師貴人提攜，在考試、評鑑或專業領域獲得正面殊榮。',
    reversedReading: '虛有其表、曇花一現，過度追求外在虛名而忽略實質內涵。',
    advice: '充實真才實學，把名聲視為行善服務的途徑而非炫耀的資本。',
  ),
  ZiweiCard(
    id: 'aux.化忌',
    name: '化忌',
    deck: 'aux',
    category: '四化',
    keywords: '空缺渴望、需用力填補、修煉考驗',
    uprightReading: '因內心空缺而激發出不屈不撓的拚搏鬥志，能在嚴苛考驗中磨礪出真本事。',
    reversedReading: '執念難消、煩躁沮喪，鑽牛角尖於得不到的事物，引發是非與損耗。',
    advice: '承認不足，接納不完美；把精力專注在自我提升，化忌之處正是人生開悟之所。',
  ),
  ZiweiCard(
    id: 'aux.左輔',
    name: '左輔',
    deck: 'aux',
    category: '吉星',
    keywords: '同儕臂膀、忠實相助、穩固同盟',
    uprightReading: '平輩同儕或合作夥伴全力挺身相助，群策群力，成事有堅實後盾。',
    reversedReading: '助力分散、朋友愛莫能助，或是各持己見反而拖慢了進度。',
    advice: '善待團隊夥伴，明確分工職責，團結就是致勝的最大法寶。',
  ),
  ZiweiCard(
    id: 'aux.右弼',
    name: '右弼',
    deck: 'aux',
    category: '吉星',
    keywords: '暗中策應、貼心幫手、溫和協調',
    uprightReading: '得力助手暗中大力支持，能細膩補足盲點，帶來意想不到的溫柔助力。',
    reversedReading: '助手能力受限或溝通出現延遲，默契不足造成小失誤。',
    advice: '及時給予合作夥伴明確指示與感謝反饋，維持良善互信。',
  ),
  ZiweiCard(
    id: 'aux.文昌',
    name: '文昌',
    deck: 'aux',
    category: '吉星',
    keywords: '文筆考運、正式合約、規矩章法',
    uprightReading: '文思泉湧、考試合約順遂，講究規章制度，能順利簽訂具法律效益的協議。',
    reversedReading: '文書疏漏、簽約條款藏有陷阱，需嚴防合約爭端或證書遺失。',
    advice: '簽署重要文件前務必字斟句酌，切莫憑口頭承諾草率行事。',
  ),
  ZiweiCard(
    id: 'aux.文曲',
    name: '文曲',
    deck: 'aux',
    category: '吉星',
    keywords: '口才創意、感性靈感、大眾魅力',
    uprightReading: '創意無限、言談風趣生動，極具感性渲染力與公眾演說魅力。',
    reversedReading: '浮誇不實、感情用事，容易因甜言蜜語招致感情是非或財務欺瞞。',
    advice: '以實力為底，讓口才為輔；在金錢與承諾面前保持客觀清醒。',
  ),
  ZiweiCard(
    id: 'aux.天魁',
    name: '天魁',
    deck: 'aux',
    category: '吉星',
    keywords: '陽面貴人、長官提拔、明路指引',
    uprightReading: '長輩、師長或主管明面公開給予重用與提拔，機會明擺在眼前。',
    reversedReading: '貴人尚未到位，或對長輩好意理解錯誤而錯失提拔良機。',
    advice: '展現敬業勤勉的態度，主動向優秀前輩請益，貴人自會現身。',
  ),
  ZiweiCard(
    id: 'aux.天鉞',
    name: '天鉞',
    deck: 'aux',
    category: '吉星',
    keywords: '陰面貴人、暗中相助、異性良緣',
    uprightReading: '關鍵時刻總有看不見的援手暗中穿針引線，常得異性長官或朋友關照化吉。',
    reversedReading: '誤解貴人用心，或因暗中牽線引發閒言碎語。',
    advice: '心懷感恩，行事低調光明，讓良善的力量在暗中自然運作。',
  ),
  ZiweiCard(
    id: 'aux.擎羊',
    name: '擎羊',
    deck: 'aux',
    category: '煞星',
    keywords: '快刀斬亂、明槍衝突、衝動受傷',
    uprightReading: '具備斷然處置的殺伐決斷力，敢於斬斷爛攤子，快刀斬亂麻。',
    reversedReading: '正面硬碰硬引發激烈衝突，或面臨刀刃外傷、手術及急性官非。',
    advice: '退一步海闊天空，切莫意氣用事；出入行動注意自身安全。',
  ),
  ZiweiCard(
    id: 'aux.陀羅',
    name: '陀羅',
    deck: 'aux',
    category: '煞星',
    keywords: '暗中糾纏、拖延磨難、暗箭難防',
    uprightReading: '在反覆磨礪中培養超凡毅力，慢工出細活，考驗深層定力。',
    reversedReading: '事情久拖不決、小人暗箭頻頻，陷入原地打轉的泥淖難以自拔。',
    advice: '設定停損點，對不合理的糾纏果斷切割，尋求第三方仲裁。',
  ),
  ZiweiCard(
    id: 'aux.火星',
    name: '火星',
    deck: 'aux',
    category: '煞星',
    keywords: '烈火燎原、速戰速決、脾氣暴躁',
    uprightReading: '爆發力超群，可在極短時間內點燃局面，速戰速決達成目標。',
    reversedReading: '一把火把辛苦成果燒盡，脾氣暴躁引發不可收拾的破壞。',
    advice: '三思而後行，火氣上來時先離開現場深呼吸，切莫在盛怒下做任何決定。',
  ),
  ZiweiCard(
    id: 'aux.鈴星',
    name: '鈴星',
    deck: 'aux',
    category: '煞星',
    keywords: '暗火慢燒、沉著算計、悶在心頭',
    uprightReading: '沉著冷靜、暗中謀劃，善於在逆境中悄無聲息地布局逆襲。',
    reversedReading: '記恨記仇、暗箭傷人，精神緊繃焦慮，長期內耗折損健康。',
    advice: '學會真正寬恕與放下，釋放積壓已久的怨氣，讓陽光進入心靈。',
  ),
  ZiweiCard(
    id: 'aux.空劫',
    name: '空劫',
    deck: 'aux',
    category: '煞星',
    keywords: '力量架空、破損中斷、到頭一場空',
    uprightReading: '主星的力量被全面架空，無論好事或壞事皆難以落實成形，目標受阻。',
    reversedReading: '僅遇地空星，衝擊減半，主星力量受到部分削弱，雖波折仍有一線生機。',
    advice: '看淡得失，不執著於物質成就；重新規劃路線，繞開破損的阻礙之路。',
  ),
  ZiweiCard(
    id: 'aux.祿存',
    name: '祿存',
    deck: 'aux',
    category: '雜曜',
    keywords: '天賜厚祿、正財累積、穩健福分',
    uprightReading: '命中天賜之財祿進門，安穩累積，具備自保與抵禦風浪的能量。',
    reversedReading: '前後受羊陀包夾，容易保守過度裹足不前，或面臨漏財危機。',
    advice: '珍惜既有資源，穩扎穩打；不可貪圖暴利鋌而走險。',
  ),
  ZiweiCard(
    id: 'aux.紅鸞天喜',
    name: '紅鸞天喜',
    deck: 'aux',
    category: '雜曜',
    keywords: '喜慶添丁、浪漫姻緣、人見人愛',
    uprightReading: '喜慶臨門，婚嫁良緣、添丁發財或人緣好感度大增。',
    reversedReading: '樂極生悲，或因情感虛幻衝動而做出不成熟決定。',
    advice: '享受喜悅氛圍，但面對終身大事仍需審慎觀察彼此品行。',
  ),
  ZiweiCard(
    id: 'aux.天刑',
    name: '天刑',
    deck: 'aux',
    category: '雜曜',
    keywords: '天降警示、守法自律、法規官非',
    uprightReading: '嚴以律己、公正無私，能以強大意志力戒除惡習或渡過難關。',
    reversedReading: '老天忽降小刀，無預兆之災厄、罰單、官非糾紛或身體外傷。',
    advice: '凡事嚴守法紀道德，切莫存有僥倖心理，多行善積德。',
  ),
  ZiweiCard(
    id: 'aux.陰煞',
    name: '陰煞',
    deck: 'aux',
    category: '雜曜',
    keywords: '暗中小人、疑神疑鬼、潛在心魔',
    uprightReading: '直覺敏銳，能及早嗅出暗處的不尋常跡象，提早做好防範。',
    reversedReading: '小人作祟造謠生事，或是自己疑神疑鬼、陷入無謂的心魔折磨。',
    advice: '不做虧心事，半夜不怕鬼敲門；行事坦蕩光明，小人自會退散。',
  ),

  // ===== 十二長生牌組 =====
  ZiweiCard(
    id: 'life.長生',
    name: '長生',
    deck: 'life',
    category: '長生',
    keywords: '誕生萌發、喜氣洋洋、生生不息',
    uprightReading: '如同嬰兒出生，萬事欣欣向榮，充滿活力與全新開端。',
    reversedReading: '胎死腹中、開頭受挫，力量尚未具足便倉促推出。',
    number: 1,
    advice: '珍惜剛起步的新契機，小心呵護幼苗，一步一腳印開展。',
  ),
  ZiweiCard(
    id: 'life.沐浴',
    name: '沐浴',
    deck: 'life',
    category: '長生',
    keywords: '洗滌淨化、桃花人緣、美麗綻放',
    uprightReading: '展現純真魅力，桃花人緣極佳，適於重塑形象或淨化重來。',
    reversedReading: '情感浮躁不安、曖昧糾纏，容易因注重表象而招致是非。',
    number: 2,
    advice: '潔身自好，享受美麗風采的同時保持理智清醒。',
  ),
  ZiweiCard(
    id: 'life.冠帶',
    name: '冠帶',
    deck: 'life',
    category: '長生',
    keywords: '成年加冠、蓄勢待發、初露鋒芒',
    uprightReading: '成熟邁入新階段，獲得眾人肯定，能獨當一面承擔責任。',
    reversedReading: '缺乏支持奧援、猶豫不決，對未來感到迷茫徬徨。',
    number: 3,
    advice: '相信自己已具備實力，勇敢戴上桂冠迎接更大挑戰。',
  ),
  ZiweiCard(
    id: 'life.臨官',
    name: '臨官',
    deck: 'life',
    category: '長生',
    keywords: '登台掌權、科名榮顯、建功立業',
    uprightReading: '登上重要事業舞台，獲得權力榮譽與升遷，春風得意。',
    reversedReading: '責任重壓喘不過氣，或因自大傲慢而在重要關頭失利。',
    number: 4,
    advice: '居安思危，在光鮮亮麗的同時做好危機應變預案。',
  ),
  ZiweiCard(
    id: 'life.帝旺',
    name: '帝旺',
    deck: 'life',
    category: '長生',
    keywords: '如日中天、頂峰盛世、勢如破竹',
    uprightReading: '運勢登上最高巔峰，掌握核心命脈，成就非凡霸業。',
    reversedReading: '物極必反、高處不勝寒，即將迎來下坡轉折卻不自知。',
    number: 5,
    advice: '盛極之時正是佈局退路與傳承交棒的最佳時機。',
  ),
  ZiweiCard(
    id: 'life.衰',
    name: '衰',
    deck: 'life',
    category: '長生',
    keywords: '運勢放緩、休養生息、轉守為攻',
    uprightReading: '步調放緩，正好回顧總結，轉為守勢調養生息。',
    reversedReading: '體力精神持續下滑，力不從心，感到沮喪無奈。',
    number: 6,
    advice: '順應節奏休養，切勿逞強衝動，留得青山在不怕沒柴燒。',
  ),
  ZiweiCard(
    id: 'life.病',
    name: '病',
    deck: 'life',
    category: '長生',
    keywords: '問題顯現、百病叢生、尋求良方',
    uprightReading: '潛藏的漏洞被及早發現，正是對症下藥大掃除的好時機。',
    reversedReading: '問題爆發蔓延、拖延不治，沉疴難癒雪上加霜。',
    number: 7,
    advice: '正視痛點切勿粉飾太平，及早求助專家進行徹底整治。',
  ),
  ZiweiCard(
    id: 'life.死',
    name: '死',
    deck: 'life',
    category: '長生',
    keywords: '徹底了結、走到盡頭、死後重生',
    uprightReading: '一段舊階段已徹底告終，放下執念，準備迎來重生的洗禮。',
    reversedReading: '苟延殘喘、難以割捨，在無可挽回的事情上浪費生命。',
    number: 8,
    advice: '勇敢放手宣告終結，唯有騰出雙手才能擁抱嶄新未來。',
  ),
  ZiweiCard(
    id: 'life.墓',
    name: '墓',
    deck: 'life',
    category: '長生',
    keywords: '安穩封存、鎖定財庫、平穩不變',
    uprightReading: '事情落定安穩，守成護庫，沒有劇烈風浪威脅。',
    reversedReading: '庫門大開、動盪破財，原本安穩的局面突生變卦。',
    number: 9,
    advice: '鎖緊金庫與口風，不隨便更動既成合約或安排。',
  ),
  ZiweiCard(
    id: 'life.絕',
    name: '絕',
    deck: 'life',
    category: '長生',
    keywords: '一切歸零、絕處逢生、破繭重生',
    uprightReading: '觸底反彈，在看似絕望的盡頭忽然迎來奇蹟般的生機。',
    reversedReading: '陷入迷宮困局、走投無路，萬籟俱寂缺乏奧援。',
    number: 10,
    advice: '谷底就是上升的起點，安靜守拙，靜候天時破局。',
  ),
  ZiweiCard(
    id: 'life.胎',
    name: '胎',
    deck: 'life',
    category: '長生',
    keywords: '暗中孕育、希望萌芽、無中生有',
    uprightReading: '全新想法與希望在暗中醞釀，具備無窮潛力等待發酵。',
    reversedReading: '謀事不成、胎息不足，急於求成導致構想夭折。',
    number: 11,
    advice: '保密防諜，在構想尚未茁壯前切勿過早大肆宣揚。',
  ),
  ZiweiCard(
    id: 'life.養',
    name: '養',
    deck: 'life',
    category: '長生',
    keywords: '悉心呵護、厚植實力、靜待時機',
    uprightReading: '母體護持、溫柔滋養，實力與人脈在日積月累中穩步增強。',
    reversedReading: '拔苗助長、耐心不足，因急躁而毀壞了即將長成的果實。',
    number: 12,
    advice: '多一點耐心與溫柔，時間會給予用心耕耘者最美好的回饋。',
  ),
];

// ------------------------------------------------------------------ 牌卡過濾與抽牌工具
List<ZiweiCard> get mainDeck =>
    allZiweiCards.where((c) => c.deck == 'main').toList();
List<ZiweiCard> get auxDeck =>
    allZiweiCards.where((c) => c.deck == 'aux').toList();
List<ZiweiCard> get lifeDeck =>
    allZiweiCards.where((c) => c.deck == 'life').toList();

/// 隨機抽牌（使用安全隨機數）
DrawnCard drawRandomCard(List<ZiweiCard> pool, String positionName) {
  final rng = math.Random();
  final card = pool[rng.nextInt(pool.length)];
  final isUpright = rng.nextBool(); // 50% 正位、50% 倒位
  return DrawnCard(
    card: card,
    isUpright: isUpright,
    positionName: positionName,
  );
}

/// 抽單牌
List<DrawnCard> drawSingleSpread() {
  return [drawRandomCard(mainDeck, '核心直斷牌')];
}

/// 大耕經典三牌占（主星 + 輔星 + 長生）
List<DrawnCard> drawClassicThreeSpread() {
  return [
    drawRandomCard(mainDeck, '主星牌（心態與核心）'),
    drawRandomCard(auxDeck, '輔星牌（外力與變化）'),
    drawRandomCard(lifeDeck, '長生牌（時空與應期）'),
  ];
}

/// 時間之流牌陣（過去、現在、未來）
List<DrawnCard> drawTimeFlowSpread() {
  return [
    drawRandomCard(mainDeck, '過去（因由與起點）'),
    drawRandomCard(mainDeck, '現在（瓶頸與局勢）'),
    drawRandomCard(mainDeck, '未來（走向與結果）'),
  ];
}

// ------------------------------------------------------------------ 圖卡抽牌（0.67.0）
// 洗牌、牌陣抽牌位置、牌面圖檔名與程式繪製牌面的樣式；與 PWA mobile/cards.js 逐欄相同（app/fixtures/cards_draw.json 對跑）

/// 牌陣的每個抽牌位置：位置名稱與從哪一組牌抽
List<({String position, String deck})> cardSpreadPlan(String mode) => switch (mode) {
      'single' => const [(position: '核心直斷牌', deck: 'main')],
      'timeFlow' => const [
          (position: '過去（因由與起點）', deck: 'main'),
          (position: '現在（瓶頸與局勢）', deck: 'main'),
          (position: '未來（走向與結果）', deck: 'main'),
        ],
      // 內外雙主星牌組（《超準紫微牌 1》p016）：外顯主星＋輔星、內心第二主星＋第二輔星，最後長生牌看狀況與數字
      'innerOuter' => const [
          (position: '外顯主星（表面狀態）', deck: 'main'),
          (position: '外顯輔星（外在助力或阻力）', deck: 'aux'),
          (position: '內心主星（隱藏的內心）', deck: 'main'),
          (position: '內心輔星（內心的牽動）', deck: 'aux'),
          (position: '長生牌（狀況與數字）', deck: 'life'),
        ],
      _ => const [
          (position: '主星牌（心態與核心）', deck: 'main'),
          (position: '輔星牌（外力與變化）', deck: 'aux'),
          (position: '長生牌（時空與應期）', deck: 'life'),
        ],
    };

/// 內外雙主星：問事主題對應的外顯宮與內心宮。
/// 《超準紫微牌 1》p016：所有宮位至少由內外兩個宮位表示，一個外顯、一個內心；
/// 論感情除了夫妻宮還要看對面的官祿宮（「愛情的隱藏宮位是工作」）。其他主題依同一原則取對宮（程式整理）。
({String outer, String inner, String source}) cardInnerOuterPalaces(String topic) => switch (topic) {
      '感情桃花' => (outer: '夫妻', inner: '官祿', source: '超準紫微牌 1 p016'),
      '工作事業' => (outer: '官祿', inner: '夫妻', source: '夫官一線（依 p016 原則，程式整理）'),
      '個人理財' => (outer: '財帛', inner: '福德', source: '財福一線（依 p016 原則，程式整理）'),
      '健康心靈' => (outer: '疾厄', inner: '父母', source: '疾父一線（依 p016 原則，程式整理）'),
      _ => (outer: '命宮', inner: '遷移', source: '命遷一線（依 p016 原則，程式整理）'),
    };

/// 內外雙主星的合論（依抽牌順序：外顯主星、外顯輔星、內心主星、內心輔星、長生）
List<String> cardInnerOuterSummary(String topic, List<({String name, bool upright, int? number, String keywords})> cards) {
  final p = cardInnerOuterPalaces(topic);
  String ori(bool up) => up ? '正位' : '倒位';
  final o1 = cards[0], o2 = cards[1], i1 = cards[2], i2 = cards[3], life = cards[4];
  return [
    '外顯（${p.outer}宮）：${o1.name}（${ori(o1.upright)}）＋${o2.name}（${ori(o2.upright)}）——事情表面上呈現的狀態，以及外在的助力或阻力。',
    '內心（${p.inner}宮）：${i1.name}（${ori(i1.upright)}）＋${i2.name}（${ori(i2.upright)}）——不容易說出口的內心狀況，常是表面現象的真正原因。',
    '狀況與數字：${life.name}（${ori(life.upright)}${life.number == null ? '' : '，數字 ${life.number}'}），事情目前處於「${life.keywords}」的階段。',
    '看法：內外兩組一起看，外顯與內心一致時跡象較明確；不一致時以內心那組找癥結（${p.source}）。',
  ];
}

List<ZiweiCard> cardDeckOf(String deck) => allZiweiCards.where((c) => c.deck == deck).toList();

/// mulberry32（同占卦 ziguaRng、題庫 quiz）
double Function() cardRng(int seed) {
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

/// 洗牌：Fisher–Yates 打亂一組牌，每張再決定正位或倒位（各半）。牌背朝上攤開後，使用者點第幾張就抽到那張
/// [times]：心裡想的數字就洗幾次（《超準紫微牌 1》p014、p016；1–99，預設洗一次，與 0.67.0 結果相同）
List<({String id, bool upright})> cardShuffle(String deck, int seed, [int times = 1]) {
  final r = cardRng(seed);
  final ids = [for (final c in cardDeckOf(deck)) c.id];
  for (var n = cardShuffleTimes(times); n > 0; n--) {
    for (var i = ids.length - 1; i > 0; i--) {
      final j = (r() * (i + 1)).floor();
      final t = ids[i];
      ids[i] = ids[j];
      ids[j] = t;
    }
  }
  return [for (final id in ids) (id: id, upright: r() >= 0.5)];
}

/// 洗牌次數：心裡想的數字限 1–99，沒填或不是數字就洗一次
int cardShuffleTimes(int? n) => n == null || n < 1 ? 1 : (n > 99 ? 99 : n);

ZiweiCard cardById(String id) => allZiweiCards.firstWhere((c) => c.id == id);

/// 牌面插畫檔名（不含副檔名）：主星 main_01–39、輔星 aux_01–20、長生 life_01–12，依牌卡資料順序；牌背 back
String cardArtFile(ZiweiCard c) {
  final i = cardDeckOf(c.deck).indexWhere((x) => x.id == c.id) + 1;
  return '${c.deck}_${'$i'.padLeft(2, '0')}';
}

const String cardBackArtFile = 'back';

/// 主星五行（顏色用；雙星取第一顆）
const Map<String, String> cardStarElement = {
  '紫微': '土', '天機': '木', '太陽': '火', '武曲': '金', '天同': '水', '廉貞': '火', '天府': '土',
  '太陰': '水', '貪狼': '木', '巨門': '水', '天相': '水', '天梁': '土', '七殺': '金', '破軍': '水',
};

/// 五行與各組牌的配色：[底色深, 底色淺, 字色, 點綴]
const Map<String, List<String>> _cardPalettes = {
  '木': ['#1F4D3A', '#3F7D5C', '#F4EBD0', '#C8E6A0'],
  '火': ['#6E1E1E', '#B0413E', '#FFF1DC', '#FFC46B'],
  '土': ['#5A4220', '#9C7A3C', '#FFF6DE', '#F2D27A'],
  '金': ['#3E4650', '#7B8794', '#FAFAF5', '#E6E1C5'],
  '水': ['#1B2F55', '#3D5A8C', '#EEF3FF', '#9EC3FF'],
  '空': ['#4A4A52', '#7D7D88', '#F5F5F7', '#C9C9D6'],
  '祿': ['#1E5B3A', '#2F8F5B', '#F2FFF5', '#9FE3B8'],
  '權': ['#4B2A6B', '#7E52A8', '#F8F0FF', '#D6B8F5'],
  '科': ['#1D4A73', '#3C7DB8', '#EFF7FF', '#A8D4FF'],
  '忌': ['#5E1220', '#A3243A', '#FFF0F2', '#FF9EAE'],
  '吉': ['#6B4E12', '#B08A2E', '#FFF8E1', '#FFE08A'],
  '煞': ['#3A1F1F', '#6E3B33', '#FBEDE7', '#E0A08A'],
  '雜': ['#5A2448', '#93407A', '#FFF0FA', '#F5B5DF'],
  '生': ['#2E4A3E', '#5E8A6E', '#F3FAF0', '#CDEBB8'],
  '旺': ['#6B3A12', '#B86B2A', '#FFF4E6', '#FFC98A'],
  '衰': ['#3B3550', '#6B6288', '#F4F2FA', '#C9C0E8'],
};

/// 長生十二神的色調：長生到帝旺為「生」「旺」，衰到絕為「衰」，胎、養回到「生」
const Map<String, String> _lifeTone = {
  '長生': '生', '沐浴': '生', '冠帶': '生', '臨官': '旺', '帝旺': '旺',
  '衰': '衰', '病': '衰', '死': '衰', '墓': '衰', '絕': '衰', '胎': '生', '養': '生',
};

/// 程式繪製牌面的樣式（沒有插畫或插畫載入失敗時使用；有插畫時只用 title、seal、number、palette 畫名牌）
Map<String, dynamic> cardFaceSpec(ZiweiCard c) {
  final key = c.id.split('.').last;
  String tone;
  String mark;
  if (c.deck == 'main') {
    final first = key == '空宮' ? '' : key.substring(0, 2);
    tone = key == '空宮' ? '空' : cardStarElement[first]!;
    mark = key == '空宮' ? '空' : tone;
  } else if (c.deck == 'aux') {
    tone = switch (c.category) {
      '四化' => key.substring(1),
      '吉星' => '吉',
      '煞星' => '煞',
      _ => '雜',
    };
    mark = c.category == '四化' ? key.substring(1) : c.category.substring(0, 1);
  } else {
    tone = _lifeTone[key]!;
    mark = '${c.number}';
  }
  final title = c.deck == 'main' && key.length == 4 ? [key.substring(0, 2), key.substring(2)] : [c.name];
  return {
    'id': c.id,
    'art': cardArtFile(c),
    'title': title,
    'seal': const {'main': '主星', 'aux': '輔星', 'life': '長生'}[c.deck],
    'category': c.category,
    'mark': mark,
    'number': c.number,
    'palette': _cardPalettes[tone],
    'keywords': c.keywords.split('、').take(3).toList(),
  };
}

/// 牌背樣式
const Map<String, dynamic> cardBackSpec = {
  'art': cardBackArtFile,
  'palette': ['#2A1B3D', '#4A306D', '#F3E7C9', '#E8C66A'],
  'title': '紫微',
};
