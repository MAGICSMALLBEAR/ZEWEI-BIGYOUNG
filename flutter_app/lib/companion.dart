/// 紫微斗數導覽伴侶與守護寵物控制器 (Flutter)
/// 提供 7 款導覽伴侶資料、5 種狀態、宮位智能錦囊與主星契合推薦
library;

import 'package:material_ui/material_ui.dart';
import 'ziwei.dart' as zw;

/// 伴侶表情/動作狀態
enum CompanionState {
  idle,     // 常態待機
  thinking, // 思考翻書
  speaking, // 講解指路
  alert,    // 避坑預警
  happy,    // 吉星慶祝
}

/// 新手村導覽步驟
class OnboardingTourStep {
  final String id;
  final String title;
  final String content;
  final CompanionState state;
  final String buttonText;

  const OnboardingTourStep({
    required this.id,
    required this.title,
    required this.content,
    this.state = CompanionState.speaking,
    this.buttonText = '下一步',
  });
}

/// 伴侶角色基本資料
class CompanionCharacter {
  final String id;
  final String name;
  final String title;
  final String star;
  final Color themeColor;
  final Color badgeBg;
  final String intro;
  final String persona;
  final String idleQuote;
  final double voicePitch;
  final double voiceRate;

  const CompanionCharacter({
    required this.id,
    required this.name,
    required this.title,
    required this.star,
    required this.themeColor,
    required this.badgeBg,
    required this.intro,
    required this.persona,
    required this.idleQuote,
    this.voicePitch = 1.0,
    this.voiceRate = 1.0,
  });
}

/// 伴侶控制器與資料管理
class CompanionController extends ChangeNotifier {
  static final CompanionController instance = CompanionController._internal();
  factory CompanionController() => instance;
  CompanionController._internal();

  static const Map<String, CompanionCharacter> characters = {
    'xiaogeng': CompanionCharacter(
      id: 'xiaogeng',
      name: '小耕童子',
      title: '命理小書僮',
      star: '天機星',
      themeColor: Color(0xFF2E7D32),
      badgeBg: Color(0xFFE8F5E9),
      intro: '主人你好！我是小耕，有任何看不懂的星曜或宮位，小耕隨時為你翻書找答案！',
      persona: '認真、勤奮、熱心指路，善於解釋基礎術語與三方四正架構。',
      idleQuote: '勤能補拙，紫微斗數是人生的氣候地圖，讓我們看清風向再出發！',
      voicePitch: 1.25,
      voiceRate: 1.05,
    ),
    'wenqu_cat': CompanionCharacter(
      id: 'wenqu_cat',
      name: '文曲喵',
      title: '墨韻筆記貓',
      star: '文曲星',
      themeColor: Color(0xFF303F9F),
      badgeBg: Color(0xFFE8EAF6),
      intro: '喵嗚～我是文曲喵，戴著單邊眼鏡看盤最仔細，專門幫你管理筆記與抽考口訣！',
      persona: '優雅、毒舌心軟、注重邏輯與條理，喜歡隨手做精華筆記。',
      idleQuote: '光看盤不動腦可不行，好記性不如本喵爪下的爛筆頭，記得隨手寫筆記喵～',
      voicePitch: 1.2,
      voiceRate: 1.0,
    ),
    'xuanjia_turtle': CompanionCharacter(
      id: 'xuanjia_turtle',
      name: '玄甲阿龜',
      title: '避坑防禦龜',
      star: '玄武 / 陀羅',
      themeColor: Color(0xFF37474F),
      badgeBg: Color(0xFFECEFF1),
      intro: '走路慢慢走，看盤看因果。只要遇到化忌或煞星疊衝，龜龜替你頂著！',
      persona: '沉著、穩健、居安思危，專門在遇到風險時給出最務實的防守策略。',
      idleQuote: '大耕老師常說：忌是執念。不要怕踩坑，把步調放慢，龜殼能擋萬重浪。',
      voicePitch: 0.85,
      voiceRate: 0.9,
    ),
    'golden_crow': CompanionCharacter(
      id: 'golden_crow',
      name: '太陽金烏',
      title: '晨曦打氣鳥',
      star: '太陽星',
      themeColor: Color(0xFFE65100),
      badgeBg: Color(0xFFFFF3E0),
      intro: '啾啾！我是金烏！今天也是充滿光明能量的一天，有目標就大步向前衝！',
      persona: '朝氣蓬勃、樂觀熱情、行動派，負責每日運勢提醒與動力激勵。',
      idleQuote: '烏雲遮不住太陽的光芒，就算運限有波折，只要心態正向，貴人自來！',
      voicePitch: 1.05,
      voiceRate: 1.1,
    ),
    'moon_rabbit': CompanionCharacter(
      id: 'moon_rabbit',
      name: '太陰月兔',
      title: '心靈解語兔',
      star: '太陰星',
      themeColor: Color(0xFF6A1B9A),
      badgeBg: Color(0xFFF3E5F5),
      intro: '心裡有困惑或疲累的時候，月兔抱著月光石在這裡聽你說說話。',
      persona: '溫柔、同理、注重情感與人際關係，以心理學角度撫慰心靈。',
      idleQuote: '命盤的起伏不是給人算命恐慌的，而是在教我們如何溫柔地接納自己。',
      voicePitch: 1.15,
      voiceRate: 0.95,
    ),
    'master_gengyun': CompanionCharacter(
      id: 'master_gengyun',
      name: '耕雲先生',
      title: '核心 AI 導師',
      star: '天梁 / 破局',
      themeColor: Color(0xFF212121),
      badgeBg: Color(0xFFF5F5F5),
      intro: '知命者不怨天，知己者不怨人。讓我們以科學實證的態度，拆解這張命盤。',
      persona: '理性嚴謹、幽默睿智、講究邏輯因果鏈與人生破局策略。',
      idleQuote: '算命不是為了等著好事發生，而是知道明天要下雨，今天就備好傘。',
      voicePitch: 0.8,
      voiceRate: 0.9,
    ),
    'fortune_fox': CompanionCharacter(
      id: 'fortune_fox',
      name: '貪狼聚寶狐',
      title: '商機嗅覺狐',
      star: '貪狼星',
      themeColor: Color(0xFFBF360C),
      badgeBg: Color(0xFFFBE9E7),
      intro: '嗅到了財氣與機遇的味道！哪裡有人脈與資源，狐狐第一時間拉你出發！',
      persona: '機智淘氣、對商機極度敏銳、擅長交際與出外拓展。',
      idleQuote: '財富藏在流動的機會裡，多往外走動拓展視野，狐狐看好你的眼光！',
      voicePitch: 1.2,
      voiceRate: 1.1,
    ),
  };

  String _activeId = 'xiaogeng';
  bool _enabled = true;
  CompanionState _state = CompanionState.idle;
  String _currentTip = '';
  bool _bubbleOpen = false;
  bool _hasOnboarded = false;
  String? _lastPalaceName;

  /// 設定變更持久化回呼（由主畫面掛載，寫入 LibraryData.settings）
  void Function(Map<String, dynamic> patch)? onPersist;

  static const List<OnboardingTourStep> onboardingSteps = [
    OnboardingTourStep(
      id: 'step_summary',
      title: '第一步：生辰與命主設定',
      content: '歡迎來到紫微斗數！上方顯示命主的生辰八字與五行局。點選這行摘要，即可隨時叫出生辰輸入面板，切換不同命盤或重新排盤！',
      state: CompanionState.happy,
      buttonText: '下一步',
    ),
    OnboardingTourStep(
      id: 'step_board',
      title: '第二步：命宮與三方四正',
      content: '命宮是整張盤的核心！點擊任意宮位，右下角伴侶會即時為你提供「宮位錦囊」，還能查看三方四正、暗合與筆記！',
      state: CompanionState.speaking,
      buttonText: '下一步',
    ),
    OnboardingTourStep(
      id: 'step_period',
      title: '第三步：大限流年與疊盤體驗',
      content: '點選「十年大限」或「流年」，命盤會自動疊上該層運限與四化，讓你洞悉不同年歲的吉凶起伏與引動契機！',
      state: CompanionState.thinking,
      buttonText: '下一步',
    ),
    OnboardingTourStep(
      id: 'step_dock',
      title: '第四步：五大功能與伴侶工坊',
      content: '底部功能列提供「運勢」、「分析」、「占卜」、「學習」與「我的」。右下角就是我的伴侶工坊，點擊頭像隨時可以換人或抽錦囊喔！',
      state: CompanionState.happy,
      buttonText: '完成探索',
    ),
  ];

  String get activeId => _activeId;
  CompanionCharacter get active => characters[_activeId] ?? characters['xiaogeng']!;
  bool get enabled => _enabled;
  CompanionState get state => _state;
  String get currentTip => _currentTip.isEmpty ? active.intro : _currentTip;
  bool get bubbleOpen => _bubbleOpen;
  bool get hasOnboarded => _hasOnboarded;
  String? get lastPalaceName => _lastPalaceName;

  Map<String, dynamic> toSettings() => {
        'companionId': _activeId,
        'companionEnabled': _enabled,
        'companionOnboarded': _hasOnboarded,
      };

  /// 從已載入的設定套用伴侶狀態（不觸發回寫）
  void applySettings(Map<String, dynamic> settings) {
    final id = settings['companionId'];
    _activeId = id is String && characters.containsKey(id) ? id : 'xiaogeng';
    final en = settings['companionEnabled'];
    _enabled = en is bool ? en : true;
    _hasOnboarded = settings['companionOnboarded'] == true;
    if (!_enabled) _bubbleOpen = false;
    notifyListeners();
  }

  void _emitPersist() => onPersist?.call(toSettings());

  void completeOnboarding() {
    _hasOnboarded = true;
    notifyListeners();
    _emitPersist();
  }

  void resetOnboarding() {
    _hasOnboarded = false;
    notifyListeners();
    _emitPersist();
  }

  void setCompanion(String id) {
    if (characters.containsKey(id)) {
      _activeId = id;
      _state = CompanionState.happy;
      _currentTip = '已切換為【${active.name}】（${active.title}）！\n${active.intro}';
      _bubbleOpen = true;
      notifyListeners();
      _emitPersist();
    }
  }

  void toggleEnabled() {
    _enabled = !_enabled;
    if (!_enabled) _bubbleOpen = false;
    notifyListeners();
    _emitPersist();
  }

  void toggleBubble() {
    _bubbleOpen = !_bubbleOpen;
    if (_bubbleOpen && _currentTip.isEmpty) {
      _currentTip = active.idleQuote;
      _state = CompanionState.speaking;
    }
    notifyListeners();
  }

  void closeBubble() {
    _bubbleOpen = false;
    _state = CompanionState.idle;
    notifyListeners();
  }

  /// 依據命宮主星契合推薦
  String recommendCompanion(zw.Chart? chart) {
    if (chart == null || chart.palaces.isEmpty) return 'xiaogeng';
    final idx = (chart.mingIndex >= 0 && chart.mingIndex < chart.palaces.length)
        ? chart.mingIndex
        : 0;
    final ming = chart.palaces[idx];
    final stars = ming.stars.join('');
    if (stars.contains('文曲') || stars.contains('文昌')) return 'wenqu_cat';
    if (stars.contains('紫微') || stars.contains('廉貞')) return 'master_gengyun';
    if (stars.contains('太陽') || stars.contains('七殺')) return 'golden_crow';
    if (stars.contains('武曲') || stars.contains('天府') || stars.contains('陀羅')) return 'xuanjia_turtle';
    if (stars.contains('太陰') || stars.contains('天同')) return 'moon_rabbit';
    if (stars.contains('貪狼') || stars.contains('破軍')) return 'fortune_fox';
    if (stars.contains('天機') || stars.contains('巨門')) return 'xiaogeng';
    return 'xiaogeng';
  }

  /// 點選宮位時產生專屬錦囊
  void onPalaceTap(zw.Palace palace, zw.Chart? chart, [zw.Overlay? overlay]) {
    if (!_enabled) return;
    _lastPalaceName = palace.name;
    final pName = palace.name.replaceAll('宮', '');
    final stars = palace.stars;
    final natalVals = palace.sihuaMarks.values;
    bool hasLayerHua(String hua) {
      if (natalVals.contains(hua)) return true;
      if (overlay != null) {
        final decStar = overlay.decade.sihuaMap[hua];
        if (decStar != null && stars.contains(decStar)) return true;
        final annStar = overlay.annual.sihuaMap[hua];
        if (annStar != null && stars.contains(annStar)) return true;
      }
      return stars.any((s) => s == '化$hua' || s.endsWith('化$hua'));
    }
    final hasJi = hasLayerHua('忌');
    final hasLu = hasLayerHua('祿');

    if (hasJi) {
      _state = CompanionState.alert;
    } else if (hasLu) {
      _state = CompanionState.happy;
    } else {
      _state = CompanionState.speaking;
    }

    _currentTip = _generateAdvice(_activeId, pName, stars, hasJi, hasLu);
    _bubbleOpen = true;
    notifyListeners();
  }

  String _generateAdvice(String charId, String pName, List<String> stars, bool hasJi, bool hasLu) {
    final mains = stars.where((s) => const [
      '紫微','天機','太陽','武曲','天同','廉貞','天府','太陰','貪狼','巨門','天相','天梁','七殺','破軍'
    ].contains(s)).toList();
    final starText = mains.isNotEmpty ? '有「${mains.join('、')}」坐守' : '無主星（借對宮看）';

    switch (charId) {
      case 'xuanjia_turtle':
        if (hasJi) return '⚠️【阿龜避坑預警】主人注意！$pName宮逢化忌，代表這方面的執念與考驗增加。大耕老師說：慢下腳步、守住底線、不衝動簽約或動怒，龜龜幫你頂著！';
        if (hasLu) return '★【阿龜點頭】不錯喔！$pName宮逢化祿，吉慶有餘！把基礎穩穩扎好，成果自然會留在身邊！';
        return '🐢【阿龜穩健看盤】點選了【$pName宮】（$starText）。先穩扎穩打，好運自然累積。';
      case 'golden_crow':
        if (hasJi) return '⚠️【金烏提醒】注意囉！$pName宮逢化忌，可能有一陣小逆風。但烏雲遮不住太陽，打起精神仔細應對，金烏替你照亮前路！';
        if (hasLu) return '★【金烏報喜】太棒了！$pName宮逢化祿，吉星高照！機遇就在眼前，拿出熱情大膽出擊，收穫會超乎預期喔！';
        return '🐦【金烏活力播報】這裡是【$pName宮】！$starText。今天也要充滿元氣，把好運磁場吸引過來！';
      case 'wenqu_cat':
        if (hasJi) return '⚠️【文曲喵警報】喵！$pName宮有化忌！大耕老師講義翻開：忌隨生年或自化而變，這個宮位的盲點快拿紅筆圈起來，考前重點複習喵～';
        if (hasLu) return '★【文曲喵點讚】喵嗚！$pName宮逢化祿！祿代表緣分與輕鬆，這個好格局值得寫進精華筆記裡，給自己蓋個貓爪印章！';
        return '🐾【文曲喵筆記】本喵翻開講義：【$pName宮】$starText。快把三方四正照會的星曜記在筆記裡喵～';
      case 'moon_rabbit':
        if (hasJi) return '⚠️【月兔撫慰】輕輕摸摸【$pName宮】的小波折（化忌）。有時候感到焦慮，只是因為太想把事情做好。別苛責自己，深呼吸，月兔陪伴著你。';
        if (hasLu) return '★【月兔喜悅】哇！【$pName宮】逢化祿，心靈暖暖的！好緣分與福氣正在萌芽，帶著溫柔的心情享受這份美好吧！';
        return '🌙【月兔傾聽】輕輕摸摸【$pName宮】。有時候感到壓力，只是因為太想把事情做好。別苛責自己，深呼吸，月兔陪伴著你。';
      case 'master_gengyun':
        if (hasJi) return '⚠️【耕雲先生警策】此宮逢化忌，乃因果鏈上的阻力與考驗。算命不是認命，知難而進需有策略，把注意力放在核心基本面，忌也能成鍛鍊之石。';
        if (hasLu) return '★【耕雲先生賞析】此宮逢化祿，天降甘霖。但切記「祿隨忌走、物極必反」，在順境中廣結善緣、未雨綢繆，方顯智慧。';
        return '🍵【耕雲先生拆解】我們看【$pName宮】（$starText）。知命是為了改命，策略永遠比焦慮更管用。';
      case 'fortune_fox':
        if (hasJi) return '⚠️【聚寶狐護財】嗅到了風險的氣味！$pName宮逢化忌，先把錢包抓緊，小心別被甜言蜜語或衝動消費騙走金幣喔！';
        if (hasLu) return '★【聚寶狐尋寶】哇哈哈！金光閃閃的化祿出現在【$pName宮】！財氣與貴人正在敲門，敏銳一點，狐狐看好你的眼光！';
        return '🦊【聚寶狐嗅商機】看過來！【$pName宮】藏著資源線索！$starText。多往外串聯走動，機會是留給嗅覺敏銳的人的！';
      default:
        if (hasJi) return '⚠️【小耕童子錦囊】主人注意！$pName宮有化忌星！別擔心，化忌代表功課與盲點，小耕提醒你凡事多看兩遍、沉著以對喔！';
        if (hasLu) return '★【小耕童子報喜】太棒了！$pName宮有化祿星吉照！好機會來臨，好好把握今天的順遂喔！';
        return '📖【小耕童子錦囊】主人點選了【$pName宮】！$starText。有任何看不懂的格局，隨時問小耕！';
    }
  }
}
