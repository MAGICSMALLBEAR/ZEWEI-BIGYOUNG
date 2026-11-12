import 'dart:math' as math;
import 'ziwei.dart' as zw;

/// 占卜問事主題
enum DivinationTopic {
  career,     // 💼 事業 / 工作 / 求職 / 升遷
  wealth,     // 💰 財運 / 投資 / 借貸 / 買賣
  romance,    // ❤️ 感情 / 婚姻 / 告白 / 桃花
  partnership,// 🤝 合夥 / 團隊 / 簽約 / 下屬
  health,     // 🏥 健康 / 體質 / 平安 / 出行
  realEstate, // 🏠 房產 / 置產 / 搬家 / 家宅
  general,    // ⚖️ 總體運勢 / 綜合抉擇
}

/// 占卜吉凶評級
enum DivinationVerdict {
  greatAuspicious, // 大吉（事事順遂，把握良機）
  auspicious,      // 吉（順境多助，積極推進）
  neutral,         // 平（持平蓄力，謹慎應對）
  inauspicious,    // 凶（波折阻礙，切勿冒進）
  greatInauspicious,// 大凶（暗藏陷阱，宜退守避坑）
}

/// 占卜結果資料模型
class DivinationResult {
  final DivinationTopic topic;          // 問事主題
  final String question;                 // 使用者輸入的問題或預設問題
  final DateTime divinationTime;         // 占卜當下時間
  final int numberChosen;                // 取數 (1~12)
  final int focusPalaceIndex;            // 主題鎖定宮位索引 (0~11)
  final String focusPalaceName;          // 主題宮名（如官祿、財帛、夫妻）
  final String focusPalaceZhi;           // 主題宮地支（子~亥）
  final String focusPalaceGan;           // 主題宮天干
  final List<String> mainStars;          // 該宮主星
  final List<String> auxStars;           // 該宮輔星與吉凶星
  final List<String> huaList;            // 該宮四化標籤
  final bool hasJi;                      // 是否有化忌
  final bool hasLu;                      // 是否有化祿
  final bool hasClashFromOpposite;       // 對宮是否化忌對沖本宮
  final DivinationVerdict verdict;       // 吉凶評級
  final String verdictTitle;             // 評級大字（如：大吉 · 乘風破浪）
  final String plainExplanation;         // 白話解讀
  final List<String> actionAdvice;       // 簡少年與大耕老師行動錦囊

  DivinationResult({
    required this.topic,
    required this.question,
    required this.divinationTime,
    required this.numberChosen,
    required this.focusPalaceIndex,
    required this.focusPalaceName,
    required this.focusPalaceZhi,
    required this.focusPalaceGan,
    required this.mainStars,
    required this.auxStars,
    required this.huaList,
    required this.hasJi,
    required this.hasLu,
    required this.hasClashFromOpposite,
    required this.verdict,
    required this.verdictTitle,
    required this.plainExplanation,
    required this.actionAdvice,
  });
}

/// 簡少年紫微占卜（紫卦速斷）計算引擎
class DivinationEngine {
  /// 依主題對應的核心關鍵宮位名稱
  static String topicToPalaceName(DivinationTopic topic) {
    switch (topic) {
      case DivinationTopic.career:
        return '官祿';
      case DivinationTopic.wealth:
        return '財帛';
      case DivinationTopic.romance:
        return '夫妻';
      case DivinationTopic.partnership:
        return '子女'; // 簡少年：子女宮兼看合夥與新投資
      case DivinationTopic.health:
        return '疾厄';
      case DivinationTopic.realEstate:
        return '田宅';
      case DivinationTopic.general:
        return '命宮';
    }
  }

  /// 執行紫微占卜推算
  /// [topic] 問事主題
  /// [question] 問題自訂描述
  /// [number] 隨機報數 1~12（若 null 則隨機生成）
  /// [now] 占卜時間（預設 DateTime.now()）
  static DivinationResult cast({
    required DivinationTopic topic,
    String? question,
    int? number,
    DateTime? now,
  }) {
    final time = now ?? DateTime.now();
    final chosenNum = number ?? (math.Random().nextInt(12) + 1);

    // 1. 以當前時間排時空盤
    final hour = time.hour;
    final minute = time.minute;
    final chart = zw.chartFromSolar(time.year, time.month, time.day, hour, minute, '男');

    // 2. 簡少年立極法：以選中的數字（1~12，對應地支子=1, 丑=2...）作為問事焦點立極
    // 或以當前時空盤的對應主題宮位進行精確取象
    final targetPalaceName = topicToPalaceName(topic);

    // 找到該主題宮位在時空盤上的位置
    // 再結合問事者取的數字偏移（太極移動）
    final baseIdx = chart.palaces.indexWhere((p) => p.name == targetPalaceName);
    final focusIdx = (baseIdx + (chosenNum - 1)) % 12;
    final focusPalace = chart.palaces[focusIdx];

    // 對宮（沖照）
    final oppIdx = (focusIdx + 6) % 12;
    final oppPalace = chart.palaces[oppIdx];

    // 分析星曜（若為空宮則依紫微斗數規則借對宮主星）
    final mains = focusPalace.stars.where(zw.mainStars.contains).toList();
    final auxs = focusPalace.stars.where((s) => !zw.mainStars.contains(s)).toList();
    final effectiveMains = mains.isNotEmpty
        ? mains
        : (oppPalace.stars.where(zw.mainStars.contains).isNotEmpty
            ? oppPalace.stars.where(zw.mainStars.contains).map((s) => '借$s').toList()
            : <String>['天相']);

    // 分析四化（生年四化 + 當日流時四化）
    final huaMarks = focusPalace.sihuaMarks.entries.map((e) => '${e.key}化${e.value}').toList();
    final hasJi = focusPalace.sihuaMarks.values.contains('忌');
    final hasLu = focusPalace.sihuaMarks.values.contains('祿');
    final hasClash = oppPalace.sihuaMarks.values.contains('忌'); // 對宮化忌反沖

    // 評定吉凶
    final (verdict, verdictTitle) = _evaluateVerdict(
      mains: mains,
      auxs: auxs,
      hasLu: hasLu,
      hasJi: hasJi,
      hasClash: hasClash,
    );

    // 產出白話故事與錦囊
    final explanation = _generateExplanation(
      topic: topic,
      verdict: verdict,
      palaceName: targetPalaceName,
      mains: mains,
      hasLu: hasLu,
      hasJi: hasJi,
      hasClash: hasClash,
    );

    final advice = _generateAdvice(topic: topic, verdict: verdict);

    final defaultQ = _defaultQuestion(topic);

    return DivinationResult(
      topic: topic,
      question: question?.trim().isNotEmpty == true ? question!.trim() : defaultQ,
      divinationTime: time,
      numberChosen: chosenNum,
      focusPalaceIndex: focusIdx,
      focusPalaceName: focusPalace.name,
      focusPalaceZhi: focusPalace.zhi,
      focusPalaceGan: focusPalace.gan,
      mainStars: effectiveMains,
      auxStars: auxs,
      huaList: huaMarks,
      hasJi: hasJi,
      hasLu: hasLu,
      hasClashFromOpposite: hasClash,
      verdict: verdict,
      verdictTitle: verdictTitle,
      plainExplanation: explanation,
      actionAdvice: advice,
    );
  }

  static (DivinationVerdict, String) _evaluateVerdict({
    required List<String> mains,
    required List<String> auxs,
    required bool hasLu,
    required bool hasJi,
    required bool hasClash,
  }) {
    int score = 50; // 基準 50 分

    if (hasLu) score += 30;
    if (hasJi) score -= 30;
    if (hasClash) score -= 25;

    // 吉星加分
    final luckyStars = {'左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存'};
    for (final s in auxs) {
      if (luckyStars.contains(s)) score += 10;
    }

    // 煞星扣分
    final shaStars = {'擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'};
    for (final s in auxs) {
      if (shaStars.contains(s)) score -= 12;
    }

    if (mains.contains('紫微') || mains.contains('天府') || mains.contains('太陽') || mains.contains('太陰')) {
      score += 8;
    }

    if (score >= 75) {
      return (DivinationVerdict.greatAuspicious, '大吉 · 勢如破竹，良機在手');
    } else if (score >= 60) {
      return (DivinationVerdict.auspicious, '吉 · 順水推舟，積極推進');
    } else if (score >= 45) {
      return (DivinationVerdict.neutral, '平 · 持平蓄力，謀定後動');
    } else if (score >= 30) {
      return (DivinationVerdict.inauspicious, '凶 · 暗藏波折，審慎避坑');
    } else {
      return (DivinationVerdict.greatInauspicious, '大凶 · 局勢不利，宜退守止損');
    }
  }

  static String _defaultQuestion(DivinationTopic topic) {
    switch (topic) {
      case DivinationTopic.career:
        return '近期工作事業發展與求職/專案前景如何？';
      case DivinationTopic.wealth:
        return '當前這筆財務投資或金錢交易是否順利得利？';
      case DivinationTopic.romance:
        return '與心儀對象或伴侶的感情發展與緣分走向如何？';
      case DivinationTopic.partnership:
        return '本次合夥合作、團隊擴張或新專案是否可信可行？';
      case DivinationTopic.health:
        return '近期的身心健康體質與出行平安狀況如何？';
      case DivinationTopic.realEstate:
        return '當前的買房租屋、房產交易或家宅變動是否順心？';
      case DivinationTopic.general:
        return '當前心中掛念之事吉凶態勢如何？';
    }
  }

  static String _generateExplanation({
    required DivinationTopic topic,
    required DivinationVerdict verdict,
    required String palaceName,
    required List<String> mains,
    required bool hasLu,
    required bool hasJi,
    required bool hasClash,
  }) {
    final sb = StringBuffer();
    final starNames = mains.isEmpty ? '空宮（引借對宮氣場）' : mains.join('、');

    sb.writeln('【卦象核心】以【${zw.pn(palaceName)}】為太極立極，宮內坐守星曜為：$starNames。');

    if (hasLu) {
      sb.writeln('• 吉兆顯現：宮內帶有「化祿」，代表機遇已然成熟，外在有源源不絕的助力與資源主動靠近！');
    }
    if (hasJi) {
      sb.writeln('• 警示提醒：宮內帶有「化忌」，代表事情表面看似平靜，內部實則暗藏溝通不良、卡關延誤或誤判風險。');
    }
    if (hasClash) {
      sb.writeln('• 對宮沖照：對宮化忌直沖本宮！外在競爭對手或環境突發變化容易直接衝擊此事的穩定性。');
    }

    sb.writeln();
    switch (verdict) {
      case DivinationVerdict.greatAuspicious:
        sb.write('簡少年斷曰：此卦為乘風破浪之象！所問之事目前處於能量高點，應把握良機大膽行動，只要主動爭取，多半能收穫超出預期的成果！');
      case DivinationVerdict.auspicious:
        sb.write('簡少年斷曰：此卦為順水推舟之象！整體態勢平順向上，只要按部就班、維護好人際關係，便能化解小波折，順利達成目標。');
      case DivinationVerdict.neutral:
        sb.write('簡少年斷曰：此卦為持平蓄力之象！當前局勢不明朗，雙方仍在觀望試探，不宜急於求成或過早下定論，宜多方蒐集資訊。');
      case DivinationVerdict.inauspicious:
        sb.write('簡少年斷曰：此卦為暗潮洶湧之象！所問之事容易遇到卡關拖延、利益分配不均或意見分歧，務必留存白紙黑字，勿輕信口頭承諾。');
      case DivinationVerdict.greatInauspicious:
        sb.write('簡少年斷曰：此卦為宜守不宜攻之象！當前坑多路滑，若強行推進容易蒙受實質損失或精神打擊，以退為進、及時停損方為上策。');
    }

    return sb.toString();
  }

  static List<String> _generateAdvice({
    required DivinationTopic topic,
    required DivinationVerdict verdict,
  }) {
    final isGood = verdict == DivinationVerdict.greatAuspicious || verdict == DivinationVerdict.auspicious;

    switch (topic) {
      case DivinationTopic.career:
        return isGood
            ? [
                '【主動出擊】積極向上司或客戶匯報進度，展現個人專業優勢。',
                '【借力使力】尋求團隊內有資歷的同事或貴人背書，勝算更高。',
                '【把握時間】在未來一至兩週內敲定關鍵合約或專案方向。',
              ]
            : [
                '【低調防守】收斂鋒芒，暫時不要在公開場合與主管同事爭執對立。',
                '【文件留痕】工作交接與決策務必留存 Email 或文字記錄，防背黑鍋。',
                '【暫緩跳槽】若考慮換工作，目前不是最佳時機，先在現有職位蓄力。',
              ];
      case DivinationTopic.wealth:
        return isGood
            ? [
                '【適度加碼】在風險可控的前提下，可依原定計畫進行投資或採購。',
                '【見好就收】獲利達到預期目標時及時止盈入袋，落袋為安。',
                '【善用人脈】多與具備專業財務背景的友人交流，獲取一手資訊。',
              ]
            : [
                '【嚴格停損】切勿意氣用事攤平虧損，設定停損點果斷執行。',
                '【拒絕借貸】近期嚴禁借錢給任何人，避免人財兩失。',
                '【看緊荷包】克制衝動性高價消費，資金盡量保留在流動性高的帳戶。',
              ];
      case DivinationTopic.romance:
        return isGood
            ? [
                '【真誠溝通】主動邀約對方出遊或共進晚餐，創造浪漫放鬆的交流氛圍。',
                '【傾聽優先】多傾聽對方的心聲與需求，給予溫暖包容與肯定。',
                '【情感升溫】適時表達內心好感，讓關係自然向前邁進。',
              ]
            : [
                '【冷靜抽離】吵架時先各自冷靜半小時，切勿在氣頭上說氣話。',
                '【降低期待】不要試圖在短時間內改變對方的習慣或價值觀。',
                '【專注自我】把重心放回自己的生活與工作，給彼此適度呼吸空間。',
              ];
      default:
        return isGood
            ? [
                '【順勢而為】當前運勢正旺，保持樂觀心態，勇敢實踐心中想法。',
                '【廣結善緣】以誠待人，樂於助人，將好運勢擴大轉化為長久助力。',
                '【感恩謙虛】處於順境時切忌自滿，穩紮穩打才能持久。',
              ]
            : [
                '【事緩則圓】急事慢做，重大決策先擱置三天再做複盤決定。',
                '【多聽少說】多聽取身邊長輩或客觀第三者的意見，避免一意孤行。',
                '【修身養心】保持充足睡眠，運動流汗，讓身心磁場重新回穩。',
              ];
    }
  }
}
