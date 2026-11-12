// mobile/divination.js - 簡少年紫微占卜（紫卦速斷）引擎與介面
// 對應 flutter_app/lib/divination_engine.dart 與 divination_ui.dart

(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(require('./ziwei.js'));
  } else {
    root.Divination = factory(root.Ziwei);
  }
})(typeof self !== 'undefined' ? self : this, function (Z) {
  'use strict';
  /** 顯示用宮名（顯示設定的宮名切換；prefs.js 未載入時照原名） */
  const pn = (n) => { const P = globalThis.ZiweiPrefs; return P ? P.pn(n) : n; };

  const TOPICS = [
    { id: 'career', name: '💼 事業工作', palace: '官祿', desc: '工作發展、求職跳槽、升遷專案' },
    { id: 'wealth', name: '💰 財富求財', palace: '財帛', desc: '投資買賣、資金周轉、生意利潤' },
    { id: 'romance', name: '❤️ 感情姻緣', palace: '夫妻', desc: '桃花緣分、告白脫單、婚姻感情' },
    { id: 'partnership', name: '🤝 合夥合作', palace: '子女', desc: '合夥共事、團隊擴張、新項目合作' },
    { id: 'health', name: '🏥 健康平安', palace: '疾厄', desc: '體質調養、平安出行、病痛預警' },
    { id: 'realEstate', name: '🏠 房產家宅', palace: '田宅', desc: '買房租屋、房產交易、家宅運勢' },
    { id: 'general', name: '⚖️ 綜合決策', palace: '命宮', desc: '整體運勢、心中大事、兩難抉擇' },
  ];

  const DEFAULT_QUESTIONS = {
    career: '近期工作事業發展與求職/專案前景如何？',
    wealth: '當前這筆財務投資或金錢交易是否順利得利？',
    romance: '與心儀對象或伴侶的感情發展與緣分走向如何？',
    partnership: '本次合夥合作、團隊擴張或新專案是否可信可行？',
    health: '近期的身心健康體質與出行平安狀況如何？',
    realEstate: '當前的買房租屋、房產交易或家宅變動是否順心？',
    general: '當前心中掛念之事吉凶態勢如何？',
  };

  const VERDICTS = {
    greatAuspicious: { level: 5, label: '大吉', color: '#2e7d32', title: '大吉 · 勢如破竹，良機在手' },
    auspicious: { level: 4, label: '吉', color: '#1565c0', title: '吉 · 順水推舟，積極推進' },
    neutral: { level: 3, label: '平', color: '#e65100', title: '平 · 持平蓄力，謀定後動' },
    inauspicious: { level: 2, label: '凶', color: '#c2185b', title: '凶 · 暗藏波折，審慎避坑' },
    greatInauspicious: { level: 1, label: '大凶', color: '#d32f2f', title: '大凶 · 局勢不利，宜退守止損' },
  };

  function evaluateVerdict(mains, auxs, hasLu, hasJi, hasClash) {
    let score = 50;
    if (hasLu) score += 30;
    if (hasJi) score -= 30;
    if (hasClash) score -= 25;

    const luckyStars = new Set(['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存']);
    auxs.forEach(s => { if (luckyStars.has(s)) score += 10; });

    const shaStars = new Set(['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫']);
    auxs.forEach(s => { if (shaStars.has(s)) score -= 12; });

    if (mains.some(s => ['紫微', '天府', '太陽', '太陰'].includes(s))) {
      score += 8;
    }

    if (score >= 75) return VERDICTS.greatAuspicious;
    if (score >= 60) return VERDICTS.auspicious;
    if (score >= 45) return VERDICTS.neutral;
    if (score >= 30) return VERDICTS.inauspicious;
    return VERDICTS.greatInauspicious;
  }

  function generateExplanation(topic, verdict, palaceName, mains, hasLu, hasJi, hasClash) {
    const starNames = mains.length === 0 ? '空宮（引借對宮氣場）' : mains.join('、');
    let text = `【卦象核心】以【${pn(palaceName)}】為太極立極，宮內坐守星曜為：${starNames}。\n`;

    if (hasLu) text += '• 吉兆顯現：宮內帶有「化祿」，代表機遇已然成熟，外在有源源不絕的助力與資源主動靠近！\n';
    if (hasJi) text += '• 警示提醒：宮內帶有「化忌」，代表事情表面看似平靜，內部實則暗藏溝通不良、卡關延誤或誤判風險。\n';
    if (hasClash) text += '• 對宮沖照：對宮化忌直沖本宮！外在競爭對手或環境突發變化容易直接衝擊此事的穩定性。\n';

    text += '\n';
    if (verdict.label === '大吉') {
      text += '簡少年斷曰：此卦為乘風破浪之象！所問之事目前處於能量高點，應把握良機大膽行動，只要主動爭取，多半能收穫超出預期的成果！';
    } else if (verdict.label === '吉') {
      text += '簡少年斷曰：此卦為順水推舟之象！整體態勢平順向上，只要按部就班、維護好人際關係，便能化解小波折，順利達成目標。';
    } else if (verdict.label === '平') {
      text += '簡少年斷曰：此卦為持平蓄力之象！當前局勢不明朗，雙方仍在觀望試探，不宜急於求成或過早下定論，宜多方蒐集資訊。';
    } else if (verdict.label === '凶') {
      text += '簡少年斷曰：此卦為暗潮洶湧之象！所問之事容易遇到卡關拖延、利益分配不均或意見分歧，務必留存白紙黑字，勿輕信口頭承諾。';
    } else {
      text += '簡少年斷曰：此卦為宜守不宜攻之象！當前坑多路滑，若強行推進容易蒙受實質損失或精神打擊，以退為進、及時停損方為上策。';
    }
    return text;
  }

  function generateAdvice(topicId, verdict) {
    const isGood = verdict.level >= 4;
    switch (topicId) {
      case 'career':
        return isGood ? [
          '【主動出擊】積極向上司或客戶匯報進度，展現個人專業優勢。',
          '【借力使力】尋求團隊內有資歷的同事或貴人背書，勝算更高。',
          '【把握時間】在未來一至兩週內敲定關鍵合約或專案方向。',
        ] : [
          '【低調防守】收斂鋒芒，暫時不要在公開場合與主管同事爭執對立。',
          '【文件留痕】工作交接與決策務必留存 Email 或文字記錄，防背黑鍋。',
          '【暫緩跳槽】若考慮換工作，目前不是最佳時機，先在現有職位蓄力。',
        ];
      case 'wealth':
        return isGood ? [
          '【適度加碼】在風險可控的前提下，可依原定計畫進行投資或採購。',
          '【見好就收】獲利達到預期目標時及時止盈入袋，落袋為安。',
          '【善用人脈】多與具備專業財務背景的友人交流，獲取一手資訊。',
        ] : [
          '【嚴格停損】切勿意氣用事攤平虧損，設定停損點果斷執行。',
          '【拒絕借貸】近期嚴禁借錢給任何人，避免人財兩失。',
          '【看緊荷包】克制衝動性高價消費，資金盡量保留在流動性高的帳戶。',
        ];
      case 'romance':
        return isGood ? [
          '【真誠溝通】主動邀約對方出遊或共進晚餐，創造浪漫放鬆的交流氛圍。',
          '【傾聽優先】多傾聽對方的心聲與需求，給予溫暖包容與肯定。',
          '【情感升溫】適時表達內心好感，讓關係自然向前邁進。',
        ] : [
          '【冷靜抽離】吵架時先各自冷靜半小時，切勿在氣頭上說氣話。',
          '【降低期待】不要試圖在短時間內改變對方的習慣或價值觀。',
          '【專注自我】把重心放回自己的生活與工作，給彼此適度呼吸空間。',
        ];
      default:
        return isGood ? [
          '【順勢而為】當前運勢正旺，保持樂觀心態，勇敢實踐心中想法。',
          '【廣結善緣】以誠待人，樂於助人，將好運勢擴大轉化為長久助力。',
          '【感恩謙虛】處於順境時切忌自滿，穩紮穩打才能持久。',
        ] : [
          '【事緩則圓】急事慢做，重大決策先擱置三天再做複盤決定。',
          '【多聽少說】多聽取身邊長輩或客觀第三者的意見，避免一意孤行。',
          '【修身養心】保持充足睡眠，運動流汗，讓身心磁場重新回穩。',
        ];
    }
  }

  /**
   * 執行紫微占卜推算
   */
  function cast(topicId, question, number, givenTime) {
    const time = givenTime || new Date();
    const chosenNum = (number >= 1 && number <= 12) ? number : Math.floor(Math.random() * 12) + 1;
    const tObj = TOPICS.find(t => t.id === topicId) || TOPICS[0];

    // 排當下時空盤
    const chart = Z.chartFromSolar(
      {
        y: time.getFullYear(),
        m: time.getMonth() + 1,
        d: time.getDate(),
        h: time.getHours(),
        mi: time.getMinutes(),
      },
      '男'
    );

    const baseIdx = chart.palaces.findIndex(p => p.name === tObj.palace);
    const focusIdx = ((baseIdx + (chosenNum - 1)) % 12 + 12) % 12;
    const focusPalace = chart.palaces[focusIdx];

    const oppIdx = (focusIdx + 6) % 12;
    const oppPalace = chart.palaces[oppIdx];

    const MAIN_SET = new Set([
      '紫微', '天機', '太陽', '武曲', '天同', '廉貞', '天府', '太陰', '貪狼', '巨門', '天相', '天梁', '七殺', '破軍'
    ]);
    const mains = focusPalace.stars.filter(s => MAIN_SET.has(s));
    const auxs = focusPalace.stars.filter(s => !MAIN_SET.has(s));
    const oppMains = oppPalace.stars.filter(s => MAIN_SET.has(s));

    const effectiveMains = mains.length > 0
      ? mains
      : (oppMains.length > 0 ? oppMains.map(s => '借' + s) : ['天相']);

    const huaList = Object.entries(focusPalace.sihuaMarks || {}).map(([k, v]) => `${k}化${v}`);
    const hasJi = Object.values(focusPalace.sihuaMarks || {}).includes('忌');
    const hasLu = Object.values(focusPalace.sihuaMarks || {}).includes('祿');
    const hasClash = Object.values(oppPalace.sihuaMarks || {}).includes('忌');

    const verdict = evaluateVerdict(effectiveMains, auxs, hasLu, hasJi, hasClash);
    const explanation = generateExplanation(tObj, verdict, tObj.palace, effectiveMains, hasLu, hasJi, hasClash);
    const advice = generateAdvice(topicId, verdict);

    return {
      topic: tObj,
      question: (question && question.trim()) ? question.trim() : (DEFAULT_QUESTIONS[topicId] || DEFAULT_QUESTIONS.career),
      time: time,
      numberChosen: chosenNum,
      focusPalaceIndex: focusIdx,
      focusPalaceName: focusPalace.name,
      focusPalaceZhi: focusPalace.zhi,
      focusPalaceGan: focusPalace.gan,
      mainStars: effectiveMains,
      auxStars: auxs,
      huaList: huaList,
      hasJi: hasJi,
      hasLu: hasLu,
      hasClash: hasClash,
      verdict: verdict,
      explanation: explanation,
      actionAdvice: advice,
    };
  }

  return {
    TOPICS: TOPICS,
    DEFAULT_QUESTIONS: DEFAULT_QUESTIONS,
    cast: cast,
  };
});
