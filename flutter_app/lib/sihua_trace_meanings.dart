import 'sihua_trace.dart';
import 'ziwei.dart' show PalaceNaming, pn;

/// 大耕白話因果轉譯與避坑錦囊詞庫
class SihuaTraceMeanings {
  /// 宮位白話起因（起心動念與執著源頭）
  static const Map<String, Map<String, String>> palaceMotives = {
    '命宮': {
      '忌': '你自身的自我要求高、缺乏安全感，凡事親力親為，容易因為過度操心而將壓力轉嫁他人。',
      '祿': '你天生樂觀熱情，渴望展現才華與自我價值，願意主動向外開拓、廣結善緣。',
    },
    '兄弟': {
      '忌': '對手足、親信朋友或現金調度過度擔憂與執著，容易因人情往來或金錢借貸引起心理負擔。',
      '祿': '看重同儕手足之情，樂於在朋友兄弟間分享利益，希望建立互利共贏的夥伴關係。',
    },
    '夫妻': {
      '忌': '對感情另一半極為在意、有強烈的掌控欲或患得患失，常常因小事疑神疑鬼。',
      '祿': '對愛情滿懷憧憬與浪漫，願意為伴侶無條件付出，重視兩人的甜蜜互動。',
    },
    '子女': {
      '忌': '對小孩教育、合夥事業或下屬團隊過度嚴格與焦慮，容易操心勞碌，總覺得別人做不好。',
      '祿': '疼愛晚輩子女、喜愛合夥結盟，對新興投資或合夥項目抱持開放樂觀的態度。',
    },
    '財帛': {
      '忌': '對賺錢與財務狀況有深層的不安全感，害怕貧窮或收入中斷，容易為了追逐利益過度冒進。',
      '祿': '具備敏銳的賺錢嗅覺，花錢大方、懂得用錢滾錢，渴望創造多元的收入來源。',
    },
    '疾厄': {
      '忌': '情緒長期壓抑在心底，脾氣悶在體內轉成身心負擔，或者健康體質容易拉警報。',
      '祿': '生性隨和懶散、重視享受與身心舒暢，容易在生活細節上善待自己。',
    },
    '遷移': {
      '忌': '出門在外容易緊張、在意外在眼光與社交形象，在不熟悉的環境中壓力倍增。',
      '祿': '喜歡出門闖蕩、拓展外在人脈，外在機遇多，在公眾場合自帶親和力。',
    },
    '交友': {
      '忌': '太在意朋友同事的評價，對人際圈缺乏防備心或過度重義氣，常為他人的問題背黑鍋。',
      '祿': '朋友交際廣闊，樂於施惠於眾人，在團隊與社群中人緣好、助力多。',
    },
    '官祿': {
      '忌': '對事業工作責任心極強、工作狂傾向，害怕失敗與失業，工作壓力過載。',
      '祿': '熱愛自己的事業與追求，在職場上企圖心旺盛，積極爭取專案與升遷機會。',
    },
    '田宅': {
      '忌': '對家庭安定、房產土地與庫存資產有強烈的危機感，家中氛圍容易嚴肅緊張。',
      '祿': '重視家庭生活品質與房產積累，樂於為家人置產添磚加瓦。',
    },
    '福德': {
      '忌': '心思細膩敏感、容易胡思亂想、精神內耗嚴重，常常因為心情低落而做出衝動決策。',
      '祿': '懂得享受人生樂趣、興趣嗜好廣泛，精神世界富足豁達。',
    },
    '父母': {
      '忌': '與長輩、父母或上司主管相處有壓力隔閡，容易在體制規範中感受到束縛與委屈。',
      '祿': '受長輩上司庇蔭多，懂事知禮，在體制機構內容易得到官方與前輩的青睞。',
    },
  };

  /// 宮位承接轉折之現實行為
  static String getStepAction({
    required String sourceName,
    required String targetName,
    required String hua,
    required String star,
  }) {
    // 參數是內部宮名（也用來查表），顯示時換成設定的宮名
    sourceName = pn(sourceName);
    targetName = pn(targetName);
    if (hua == '忌') {
      return '由【$sourceName】的壓力和執念，轉移化為對【$targetName】的過度干預與投入（以 $star 星具體體現），導致資源在此處受困或焦灼。';
    } else if (hua == '祿') {
      return '由【$sourceName】的好意與機遇，順勢引流投入到【$targetName】（以 $star 星具體體現），在此宮位開啟新的機緣與合作。';
    } else if (hua == '權') {
      return '由【$sourceName】爭取掌控權，將影響力推進至【$targetName】（以 $star 星具體體現），在此處確立主導地位。';
    } else {
      return '由【$sourceName】的名聲與貴人，延伸庇護至【$targetName】（以 $star 星具體體現），在此處得到化解與協助。';
    }
  }

  /// 忌轉忌最終受沖宮位之衝擊解讀
  static String getClashImpact(String clashPalaceName) =>
      PalaceNaming.text(_clashImpact(clashPalaceName));

  static String _clashImpact(String clashPalaceName) {
    switch (clashPalaceName) {
      case '命宮':
        return '💥【反沖命宮·重大自傷】：這一切糾葛最終反傷到自己！不僅心情受創、健康耗損，連帶全盤運勢都會受到衝擊，典型「自己搬石頭砸自己腳」。';
      case '兄弟':
        return '💥【沖兄弟宮·現金斷裂】：衝擊到現金流庫存與核心手足關係！注意短期的周轉不靈或與合作親信撕破臉。';
      case '夫妻':
        return '💥【沖夫妻宮·感情裂痕】：衝擊到另一半或感情婚姻！容易因外在問題導致兩人爭吵不休，甚至面臨分居冷戰危機。';
      case '子女':
        return '💥【沖子女宮·合夥破局】：衝擊合夥事業、團隊下屬或子女關係！合夥容易拆夥背叛，投資的新項目容易血本無歸。';
      case '財帛':
        return '💥【沖財帛宮·直接破大財】：衝擊到直接的金錢收入！容易發生實質性的重大金錢損失、被倒債、投資套牢或收入驟降。';
      case '疾厄':
        return '💥【沖疾厄宮·身體亮紅燈】：衝擊到實質健康！身心長期處於高壓臨界點，容易引發隱疾或突發性意外疲勞。';
      case '遷移':
        return '💥【沖遷移宮·出外碰壁】：外出運勢受阻，社交名聲與在外形象受損，出差或出外求謀容易徒勞無功。';
      case '交友':
        return '💥【沖交友宮·遭友背叛】：衝擊一般人際朋友圈！容易遭到朋友、同事背後議論背刺，或社交圈發生嚴重割席。';
      case '官祿':
        return '💥【沖官祿宮·工作危機】：衝擊到職位與事業前途！職場上容易被降職、被迫離職、專案失敗或官非糾紛。';
      case '田宅':
        return '💥【沖田宅宮·家宅不寧/損老本】：衝擊到家庭庫存與不動產！家中雞犬不寧，可能面臨搬家動盪、被迫變賣資產填補漏洞。';
      case '福德':
        return '💥【沖福德宮·精神崩潰】：衝擊到內心安寧與老運福報！容易徹夜難眠、嚴重焦慮抑鬱，喪失生活樂趣。';
      case '父母':
        return '💥【沖父母宮·觸犯權威/名譽受損】：與主管、父母長輩發生嚴重衝突，或在文書契約、法律訴訟上遭遇嚴厲制裁。';
      default:
        return '💥【沖$clashPalaceName宮】：對$clashPalaceName宮產生直接強烈之震盪與破耗。';
    }
  }

  /// 大耕老師避坑化解錦囊（落地具體行動）
  static List<String> getRemedyTips(String clashPalaceName) {
    switch (clashPalaceName) {
      case '命宮':
        return [
          '【心態轉念】凡事降低掌控欲，學會放手「由他去」，不要把所有人的責任都扛在自己肩膀上。',
          '【行為避坑】遇到矛盾時先抽離現場，切勿在憤怒或焦慮時做任何重大決定。',
          '【主動化解】規律運動流汗、靜坐冥想，或主動安排放空旅行，讓過載的心智冷卻。',
        ];
      case '財帛':
        return [
          '【心態轉念】認清「留得青山在不怕沒柴燒」，對於已虧損的項目設定嚴格停損點。',
          '【行為避坑】未來半年內嚴禁借錢給任何人，拒絕所有保證獲利或看不懂的投資標的。',
          '【主動化解】以「主動破耗」化解「被動破財」：主動添購剛需用品、進修付費，或捐款行善。',
        ];
      case '官祿':
        return [
          '【心態轉念】低調做事、收斂鋒芒，暫時不要爭搶功勞或鋒頭，退居二線當幕僚最安全。',
          '【行為避坑】工作上所有承諾與交辦必須留存白紙黑字與 Email，避免口說無憑替人背鍋。',
          '【主動化解】若想換工作先暫緩，利用這段時間考取專業證照或學習新技能，為下一波蓄力。',
        ];
      case '夫妻':
        return [
          '【心態轉念】多看另一半的優點，少挑剔生活細節，把注意力放回充實自己的生活。',
          '【行為避坑】吵架時切勿把「離婚」、「分手」掛在嘴邊，不要把原生家庭或朋友拉進兩人的爭端。',
          '【主動化解】適度保有各自的獨立空間（小別勝新婚），定期安排只有兩個人的浪漫約會。',
        ];
      case '田宅':
        return [
          '【心態轉念】家庭是講愛的地方不是講理的法庭，對家人多點包容、少點說教。',
          '【行為避坑】切勿將自住房產拿去抵押或做高槓桿信貸，資金留存半年以上之生活預備金。',
          '【主動化解】主動為家中整修老舊水電、汰換壞掉傢俱，修繕修補亦是化解家宅煞氣之妙法。',
        ];
      case '疾厄':
        return [
          '【心態轉念】身體是靈魂唯一的殿堂，不要拿健康的身體去換不值得的人事物。',
          '【行為避坑】嚴禁日夜顛倒與過度熬夜，減少高油高糖與酒精攝取。',
          '【主動化解】主動至大醫院安排一次完整健康檢查，該抽血就抽血，以檢查之皮肉痛應劫。',
        ];
      default:
        return [
          '【心態轉念】事緩則圓，當運勢受沖時，以退為進、以守代攻是最高明的智慧。',
          '【行為避坑】謹言慎行，避免涉足是非紛爭場所，不簽署未看清條款的文件。',
          '【主動化解】多親近大自然、讀經修心，將心思聚焦於自我成長與家庭和睦。',
        ];
    }
  }

  /// 產生整體故事劇本
  static String buildNarrativeStory(SihuaTraceResult result) {
    if (result.steps.isEmpty) return '未能解析路徑。';

    final sb = StringBuffer();
    final first = result.steps.first;
    final last = result.steps.last;

    // 起因
    final motive = palaceMotives[first.sourceName]?[result.hua] ??
        '因對【${pn(first.sourceName)}】的強烈期待與關注。';
    sb.writeln('【① 起心動念】$motive\n');

    // 過程
    sb.writeln('【② 行為傳遞】');
    for (final step in result.steps) {
      final act = getStepAction(
        sourceName: step.sourceName,
        targetName: step.targetName,
        hua: step.hua,
        star: step.star,
      );
      sb.writeln('• 第 ${step.stepIndex} 步：$act');
    }
    sb.writeln();

    // 結局
    if (result.endReason == TraceEndReason.selfHua) {
      sb.writeln('【③ 最終落幕】最終在【${pn(last.targetName)}】同宮自化！代表此事件最終由本宮自我吸收或自行消化，雖然有情緒波折，但未進一步擴大牽連其他宮位。');
    } else if (result.endReason == TraceEndReason.cycle) {
      sb.writeln('【③ 最終落幕】最終回到第 ${result.cycleBackToStep} 步形成「閉環死結」！這代表你在此問題上容易陷入反覆打轉、難以自拔的盲點循環中。');
    } else {
      sb.writeln('【③ 最終落幕】最終落入【${pn(last.targetName)}】！');
      if (result.hasClashWarning) {
        sb.writeln(getClashImpact(result.finalClashPalaceName));
      }
    }

    return PalaceNaming.text(sb.toString().trim());
  }
}
