/**
 * 四化追蹤鏈、反查尋盤、命盤標籤統計（PWA 版）
 * 逐條對應 flutter_app/lib/sihua_trace.dart、sihua_trace_meanings.dart、chart_search.dart、record_stats.dart；
 * 以 flutter_app/tool/export_tools.dart 產生的 app/fixtures/tools.json 對跑（tools_test.mjs）。
 * 純計算，依賴 ziwei.js；瀏覽器與 Node 都可執行。
 */
(function (root) {
  'use strict';
  /** 顯示用宮名（顯示設定的宮名切換；prefs.js 未載入時照原名） */
  const pn = (n) => { const P = globalThis.ZiweiPrefs; return P ? P.pn(n) : n; };

  const Z = (typeof module !== 'undefined' && module.exports) ? require('./ziwei.js') : root.Ziwei;
  const Shensha = (typeof module !== 'undefined' && module.exports) ? require('./shensha.js') : (root.Shensha || root.ZiweiShensha);
  const HUAS = ['祿', '權', '科', '忌'];

  // ------------------------------------------------------------ 飛化
  /** 某宮宮干飛出的祿權科忌：[{source, target, hua, star, self}] */
  function flyingFrom(chart, source) {
    if (source < 0 || source > 11) throw new RangeError('source 應在 0–11');
    const gan = Z.GAN.indexOf(chart.palaces[source].gan);
    const stars = Z.sihuaQuad(gan, chart.school || chart.geng);
    return stars.map((star, k) => {
      const target = chart.palaces.find((p) => p.stars.includes(star)).index;
      return { source, target, hua: HUAS[k], star, self: source === target };
    });
  }

  // ------------------------------------------------------------ 四化追蹤鏈
  /** 由 startPalace 起，以宮干飛 hua，落點再飛 hua…；同宮自化、回到走過的宮或達 maxSteps 即停 */
  function trace(chart, startPalace, hua, maxSteps) {
    hua = hua || '忌';
    maxSteps = maxSteps || 8;
    if (!(startPalace >= 0 && startPalace <= 11)) throw new RangeError('startPalace 應在 0–11');
    const P = chart.palaces;
    const steps = [];
    const visited = [startPalace];
    let cur = startPalace, endReason = 'maxSteps', cycleBackToStep = null;
    for (let i = 1; i <= maxSteps; i++) {
      const mark = flyingFrom(chart, cur).find((m) => m.hua === hua);
      const src = P[cur], tgt = P[mark.target];
      const clash = (mark.target + 6) % 12;
      steps.push({
        stepIndex: i, sourcePalace: cur, sourceName: src.name, sourceGanZhi: src.gan + src.zhi,
        hua, star: mark.star, targetPalace: mark.target, targetName: tgt.name, targetGanZhi: tgt.gan + tgt.zhi,
        isSelf: mark.self, clashPalace: clash, clashName: P[clash].name,
      });
      if (mark.self) { endReason = 'selfHua'; break; }
      const prev = visited.indexOf(mark.target);
      if (prev !== -1) { endReason = 'cycle'; cycleBackToStep = prev + 1; break; }
      visited.push(mark.target);
      cur = mark.target;
    }
    const last = steps[steps.length - 1];
    const mode = hua + '轉' + hua;
    return {
      mode, hua, initialPalace: startPalace, initialPalaceName: P[startPalace].name,
      steps, endReason, cycleBackToStep,
      finalPalace: last.targetPalace, finalPalaceName: last.targetName,
      finalClashPalace: last.clashPalace, finalClashPalaceName: last.clashName,
      hasClashWarning: hua === '忌' && !last.isSelf,
      storySummary: buildSummary(mode, P[startPalace].name, steps, endReason, cycleBackToStep),
    };
  }

  function buildSummary(mode, startName, steps, endReason, cycleStep) {
    if (!steps.length) return '未能推算路徑。';
    const last = steps[steps.length - 1];
    let s = '【' + mode + '因果脈絡】從' + pn(startName) + '出發，';
    s += '經由 ' + steps.map((x) => pn(x.sourceName) + '→' + pn(x.targetName)).join('，再由') + '。';
    if (endReason === 'selfHua') s += ' 最終在【' + pn(last.targetName) + '】同宮自化，能量自我消化終止。';
    else if (endReason === 'cycle') s += ' 最終形成閉環回圈，回到第 ' + cycleStep + ' 步之循環！';
    if (mode.includes('忌') && endReason !== 'selfHua') {
      s += ' 最終化忌落在【' + pn(last.targetName) + '】，直沖對宮【' + pn(last.clashName) + '】！';
    }
    return s;
  }

  /** 生活情境：wealth 財帛忌、career 官祿忌、romance 夫妻忌、opportunity 命宮祿 */
  const TRACE_TOPICS = {
    wealth: ['💰 錢財漏哪', '財帛', '忌'],
    career: ['💼 職場雷區', '官祿', '忌'],
    romance: ['❤️ 感情卡關', '夫妻', '忌'],
    opportunity: ['🍀 貴人發財', '命宮', '祿'],
  };
  function traceTopic(chart, topicKey) {
    const t = TRACE_TOPICS[topicKey];
    if (!t) return trace(chart, chart.mingIndex, '忌');
    if (topicKey === 'opportunity') return trace(chart, chart.mingIndex, '祿');
    const i = chart.palaces.findIndex((p) => p.name === t[1]);
    return trace(chart, i !== -1 ? i : 0, t[2]);
  }

  /** 大耕「祿隨忌走」：同一宮的祿轉祿與忌轉忌終點比對 */
  function compareLuJi(chart, startPalace) {
    const lu = trace(chart, startPalace, '祿'), ji = trace(chart, startPalace, '忌');
    const luTgt = lu.finalPalaceName, jiTgt = ji.finalPalaceName, jiClash = ji.finalClashPalaceName;
    if (luTgt === jiTgt) {
      return '【祿忌同宮】本宮化祿與化忌最終匯聚於同一宮（' + luTgt + '宮），此為吉凶並見、大起大落之象，先得後失或好事多磨！';
    }
    if (luTgt === jiClash) {
      return '【祿入被沖宮】化祿最終進入【' + luTgt + '宮】，但化忌恰好在對宮反沖此宮！代表此處得到的機遇、財物容易因對宮事務而遭波及破耗！';
    }
    return '【祿忌分途】化祿利益流向【' + luTgt + '宮】，而化忌破耗壓力流向【' + jiTgt + '宮】（沖' + jiClash + '宮）。好處在' + luTgt + '，防守重點在' + jiTgt + '。';
  }

  // 白話因果轉譯與避坑錦囊（與 sihua_trace_meanings.dart 相同）
  const PALACE_MOTIVES = {
    '命宮': { '忌': '你自身的自我要求高、缺乏安全感，凡事親力親為，容易因為過度操心而將壓力轉嫁他人。', '祿': '你天生樂觀熱情，渴望展現才華與自我價值，願意主動向外開拓、廣結善緣。' },
    '兄弟': { '忌': '對手足、親信朋友或現金調度過度擔憂與執著，容易因人情往來或金錢借貸引起心理負擔。', '祿': '看重同儕手足之情，樂於在朋友兄弟間分享利益，希望建立互利共贏的夥伴關係。' },
    '夫妻': { '忌': '對感情另一半極為在意、有強烈的掌控欲或患得患失，常常因小事疑神疑鬼。', '祿': '對愛情滿懷憧憬與浪漫，願意為伴侶無條件付出，重視兩人的甜蜜互動。' },
    '子女': { '忌': '對小孩教育、合夥事業或下屬團隊過度嚴格與焦慮，容易操心勞碌，總覺得別人做不好。', '祿': '疼愛晚輩子女、喜愛合夥結盟，對新興投資或合夥項目抱持開放樂觀的態度。' },
    '財帛': { '忌': '對賺錢與財務狀況有深層的不安全感，害怕貧窮或收入中斷，容易為了追逐利益過度冒進。', '祿': '具備敏銳的賺錢嗅覺，花錢大方、懂得用錢滾錢，渴望創造多元的收入來源。' },
    '疾厄': { '忌': '情緒長期壓抑在心底，脾氣悶在體內轉成身心負擔，或者健康體質容易拉警報。', '祿': '生性隨和懶散、重視享受與身心舒暢，容易在生活細節上善待自己。' },
    '遷移': { '忌': '出門在外容易緊張、在意外在眼光與社交形象，在不熟悉的環境中壓力倍增。', '祿': '喜歡出門闖蕩、拓展外在人脈，外在機遇多，在公眾場合自帶親和力。' },
    '交友': { '忌': '太在意朋友同事的評價，對人際圈缺乏防備心或過度重義氣，常為他人的問題背黑鍋。', '祿': '朋友交際廣闊，樂於施惠於眾人，在團隊與社群中人緣好、助力多。' },
    '官祿': { '忌': '對事業工作責任心極強、工作狂傾向，害怕失敗與失業，工作壓力過載。', '祿': '熱愛自己的事業與追求，在職場上企圖心旺盛，積極爭取專案與升遷機會。' },
    '田宅': { '忌': '對家庭安定、房產土地與庫存資產有強烈的危機感，家中氛圍容易嚴肅緊張。', '祿': '重視家庭生活品質與房產積累，樂於為家人置產添磚加瓦。' },
    '福德': { '忌': '心思細膩敏感、容易胡思亂想、精神內耗嚴重，常常因為心情低落而做出衝動決策。', '祿': '懂得享受人生樂趣、興趣嗜好廣泛，精神世界富足豁達。' },
    '父母': { '忌': '與長輩、父母或上司主管相處有壓力隔閡，容易在體制規範中感受到束縛與委屈。', '祿': '受長輩上司庇蔭多，懂事知禮，在體制機構內容易得到官方與前輩的青睞。' },
  };

  function stepAction(s) {
    const a = '【' + s.sourceName + '】', b = '【' + s.targetName + '】', star = '（以 ' + s.star + ' 星具體體現）';
    if (s.hua === '忌') return '由' + a + '的壓力和執念，轉移化為對' + b + '的過度干預與投入' + star + '，導致資源在此處受困或焦灼。';
    if (s.hua === '祿') return '由' + a + '的好意與機遇，順勢引流投入到' + b + star + '，在此宮位開啟新的機緣與合作。';
    if (s.hua === '權') return '由' + a + '爭取掌控權，將影響力推進至' + b + star + '，在此處確立主導地位。';
    return '由' + a + '的名聲與貴人，延伸庇護至' + b + star + '，在此處得到化解與協助。';
  }

  const CLASH_IMPACT = {
    '命宮': '💥【反沖命宮·重大自傷】：這一切糾葛最終反傷到自己！不僅心情受創、健康耗損，連帶全盤運勢都會受到衝擊，典型「自己搬石頭砸自己腳」。',
    '兄弟': '💥【沖兄弟宮·現金斷裂】：衝擊到現金流庫存與核心手足關係！注意短期的周轉不靈或與合作親信撕破臉。',
    '夫妻': '💥【沖夫妻宮·感情裂痕】：衝擊到另一半或感情婚姻！容易因外在問題導致兩人爭吵不休，甚至面臨分居冷戰危機。',
    '子女': '💥【沖子女宮·合夥破局】：衝擊合夥事業、團隊下屬或子女關係！合夥容易拆夥背叛，投資的新項目容易血本無歸。',
    '財帛': '💥【沖財帛宮·直接破大財】：衝擊到直接的金錢收入！容易發生實質性的重大金錢損失、被倒債、投資套牢或收入驟降。',
    '疾厄': '💥【沖疾厄宮·身體亮紅燈】：衝擊到實質健康！身心長期處於高壓臨界點，容易引發隱疾或突發性意外疲勞。',
    '遷移': '💥【沖遷移宮·出外碰壁】：外出運勢受阻，社交名聲與在外形象受損，出差或出外求謀容易徒勞無功。',
    '交友': '💥【沖交友宮·遭友背叛】：衝擊一般人際朋友圈！容易遭到朋友、同事背後議論背刺，或社交圈發生嚴重割席。',
    '官祿': '💥【沖官祿宮·工作危機】：衝擊到職位與事業前途！職場上容易被降職、被迫離職、專案失敗或官非糾紛。',
    '田宅': '💥【沖田宅宮·家宅不寧/損老本】：衝擊到家庭庫存與不動產！家中雞犬不寧，可能面臨搬家動盪、被迫變賣資產填補漏洞。',
    '福德': '💥【沖福德宮·精神崩潰】：衝擊到內心安寧與老運福報！容易徹夜難眠、嚴重焦慮抑鬱，喪失生活樂趣。',
    '父母': '💥【沖父母宮·觸犯權威/名譽受損】：與主管、父母長輩發生嚴重衝突，或在文書契約、法律訴訟上遭遇嚴厲制裁。',
  };
  const clashImpact = (name) => CLASH_IMPACT[name] || ('💥【沖' + name + '宮】：對' + name + '宮產生直接強烈之震盪與破耗。');

  const REMEDY_TIPS = {
    '命宮': ['【心態轉念】凡事降低掌控欲，學會放手「由他去」，不要把所有人的責任都扛在自己肩膀上。',
      '【行為避坑】遇到矛盾時先抽離現場，切勿在憤怒或焦慮時做任何重大決定。',
      '【主動化解】規律運動流汗、靜坐冥想，或主動安排放空旅行，讓過載的心智冷卻。'],
    '財帛': ['【心態轉念】認清「留得青山在不怕沒柴燒」，對於已虧損的項目設定嚴格停損點。',
      '【行為避坑】未來半年內嚴禁借錢給任何人，拒絕所有保證獲利或看不懂的投資標的。',
      '【主動化解】以「主動破耗」化解「被動破財」：主動添購剛需用品、進修付費，或捐款行善。'],
    '官祿': ['【心態轉念】低調做事、收斂鋒芒，暫時不要爭搶功勞或鋒頭，退居二線當幕僚最安全。',
      '【行為避坑】工作上所有承諾與交辦必須留存白紙黑字與 Email，避免口說無憑替人背鍋。',
      '【主動化解】若想換工作先暫緩，利用這段時間考取專業證照或學習新技能，為下一波蓄力。'],
    '夫妻': ['【心態轉念】多看另一半的優點，少挑剔生活細節，把注意力放回充實自己的生活。',
      '【行為避坑】吵架時切勿把「離婚」、「分手」掛在嘴邊，不要把原生家庭或朋友拉進兩人的爭端。',
      '【主動化解】適度保有各自的獨立空間（小別勝新婚），定期安排只有兩個人的浪漫約會。'],
    '田宅': ['【心態轉念】家庭是講愛的地方不是講理的法庭，對家人多點包容、少點說教。',
      '【行為避坑】切勿將自住房產拿去抵押或做高槓桿信貸，資金留存半年以上之生活預備金。',
      '【主動化解】主動為家中整修老舊水電、汰換壞掉傢俱，修繕修補亦是化解家宅煞氣之妙法。'],
    '疾厄': ['【心態轉念】身體是靈魂唯一的殿堂，不要拿健康的身體去換不值得的人事物。',
      '【行為避坑】嚴禁日夜顛倒與過度熬夜，減少高油高糖與酒精攝取。',
      '【主動化解】主動至大醫院安排一次完整健康檢查，該抽血就抽血，以檢查之皮肉痛應劫。'],
  };
  const DEFAULT_TIPS = ['【心態轉念】事緩則圓，當運勢受沖時，以退為進、以守代攻是最高明的智慧。',
    '【行為避坑】謹言慎行，避免涉足是非紛爭場所，不簽署未看清條款的文件。',
    '【主動化解】多親近大自然、讀經修心，將心思聚焦於自我成長與家庭和睦。'];
  const remedyTips = (name) => (REMEDY_TIPS[name] || DEFAULT_TIPS).slice();

  /** 起心動念 → 行為傳遞 → 最終落幕 */
  function narrative(r) {
    if (!r.steps.length) return '未能解析路徑。';
    const first = r.steps[0], last = r.steps[r.steps.length - 1];
    const motive = (PALACE_MOTIVES[first.sourceName] || {})[r.hua] || ('因對【' + first.sourceName + '】的強烈期待與關注。');
    let s = '【① 起心動念】' + motive + '\n\n';
    s += '【② 行為傳遞】\n';
    r.steps.forEach((x) => { s += '• 第 ' + x.stepIndex + ' 步：' + stepAction(x) + '\n'; });
    s += '\n';
    if (r.endReason === 'selfHua') {
      s += '【③ 最終落幕】最終在【' + pn(last.targetName) + '】同宮自化！代表此事件最終由本宮自我吸收或自行消化，雖然有情緒波折，但未進一步擴大牽連其他宮位。\n';
    } else if (r.endReason === 'cycle') {
      s += '【③ 最終落幕】最終回到第 ' + r.cycleBackToStep + ' 步形成「閉環死結」！這代表你在此問題上容易陷入反覆打轉、難以自拔的盲點循環中。\n';
    } else {
      s += '【③ 最終落幕】最終落入【' + last.targetName + '】！\n';
      if (r.hasClashWarning) s += clashImpact(r.finalClashPalaceName) + '\n';
    }
    return s.trim();
  }

  // ------------------------------------------------------------ 反查尋盤
  const SEARCH_STARS = Z.MAIN_STARS.concat(['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬',
    '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '紅鸞', '天喜', '天刑', '天姚', '咸池']);
  const SEARCH_TYPES = { starPalace: '星曜落宮', starZhi: '星曜在地支', hua: '生年四化', pattern: '格局',
    shen: '身宮落宮', bureau: '五行局', empty: '空宮' };
  const BUREAUS = ['水二局', '木三局', '金四局', '土五局', '火六局'];

  function criterionLabel(c, patternNames) {
    const names = patternNames || {};
    switch (c.type) {
      case 'starPalace': return c.star + ' 在' + pn(c.palace);
      case 'starZhi': return c.star + ' 在' + Z.ZHI[c.zhi] + '宮';
      case 'hua': return (c.star || '任一星') + '化' + c.hua + (c.palace == null ? '' : '坐' + pn(c.palace));
      case 'pattern': return (names[c.patternId] || c.patternId) + (c.palace == null ? '' : '在' + pn(c.palace));
      case 'shen': return '身宮在' + pn(c.palace);
      case 'bureau': return String(c.value);
      case 'empty': return pn(c.palace) + '空宮';
      default: return c.type;
    }
  }

  function matchCriterion(c, chart, matcher, patterns, board) {
    const P = chart.palaces;
    const palaceIdx = (name) => { if (name == null) return null; const p = P.find((q) => q.name === name); return p ? p.index : null; };
    const starIdx = (s) => { const p = P.find((q) => q.stars.includes(s)); return p ? p.index : null; };
    switch (c.type) {
      case 'starPalace': { const i = starIdx(c.star); return i != null && P[i].name === c.palace; }
      case 'starZhi': return starIdx(c.star) === c.zhi;
      case 'hua': {
        const want = palaceIdx(c.palace);
        return P.some((p) => (want == null || p.index === want) &&
          Object.keys(p.sihua).some((star) => p.sihua[star] === c.hua && (c.star == null || star === c.star)));
      }
      case 'pattern': {
        if (!matcher || !board) return false;
        const pat = patterns.patterns.find((p) => p.id === c.patternId);
        if (!pat) return false;
        const hits = matcher.match(pat, board, P.map((p) => p.name));
        const want = palaceIdx(c.palace);
        return want == null ? hits.length > 0 : hits.includes(want);
      }
      case 'shen': return P[chart.shenIndex].name === c.palace;
      case 'bureau': return chart.bureau === c.value;
      case 'empty': { const i = palaceIdx(c.palace); return i != null && !P[i].stars.some((s) => Z.MAIN_STARS.includes(s)); }
      default: return false;
    }
  }

  function matchAll(cs, chart, matcher, patterns) {
    const board = cs.some((c) => c.type === 'pattern') ? Z.boardOf(chart) : null;
    return cs.every((c) => matchCriterion(c, chart, matcher, patterns, board));
  }

  function monthsCovering(fromYear, toYear) {
    const seen = new Set(), out = [];
    for (let y = fromYear - 1; y <= toYear + 1; y++) {
      Z.labeledMonths(y).forEach((mo) => {
        const k = Math.round(mo.s * 10);
        if (!seen.has(k)) { seen.add(k); out.push(mo); }
      });
    }
    out.sort((a, b) => a.s - b.s);
    return out;
  }

  const pad2 = (n) => String(n).padStart(2, '0');
  function hourText(hz) {
    if (hz === 0) return '子時（23–01）';
    const s = hz * 2 - 1;
    return Z.ZHI[hz] + '時（' + pad2(s) + '–' + pad2(s + 2) + '）';
  }

  /**
   * 建立可分段執行的搜尋：q = {criteria, fromYear, toYear, gender, limit, school, patterns}。
   * step(n) 最多掃 n 天，回傳 true 表示已結束；result() 取 {hits, truncated, scannedDays, year}。
   * 命中：{y, m, d, hourZhi, hour, minute, lunar, dateText, hourText}，時刻取時辰中間（子時 00:30）。
   */
  function makeSearch(q) {
    const fromYear = q.fromYear || 1920, toYear = q.toYear || 2040;
    const gender = q.gender || '男', limit = q.limit || 500;
    const school = Z.schoolFrom(q.school || {});
    const matcher = q.patterns ? Z.makeMatcher(q.patterns) : null;
    const months = monthsCovering(fromYear, toYear);
    const cache = new Map();
    const hits = [];
    const DAY = 86400000;
    let t = Date.UTC(fromYear, 0, 1);
    const end = Date.UTC(toYear, 11, 31);
    let mi = 0, scanned = 0, truncated = false, done = false, year = fromYear;

    function step(n) {
      for (let k = 0; k < n && !done; k++) {
        if (t > end) { done = true; break; }
        const dt = new Date(t);
        const y = dt.getUTCFullYear(), m = dt.getUTCMonth() + 1, d = dt.getUTCDate();
        year = y;
        const jd = Z.jdFromYmd(y, m, d, 12) - 0.5;
        while (mi < months.length && months[mi].e <= jd) mi++;
        const mo = months[mi];
        const lunar = { year: mo.year, month: mo.month, day: Math.round(jd - mo.s) + 1, isLeap: mo.leap };
        const eff = Z.effectiveMonth(lunar.month, lunar.isLeap, lunar.day, school.leap);
        const key = ((((lunar.year - 4) % 60 + 60) % 60) * 13 + eff) * 31 + lunar.day;
        let flags = cache.get(key);
        if (!flags) {
          flags = [];
          for (let hz = 0; hz < 12; hz++) {
            const c = Z.chartFromLunar({ y, m, d, h: hz === 0 ? 0 : hz * 2 - 1, mi: 30 }, gender, lunar, school);
            flags.push(matchAll(q.criteria, c, matcher, q.patterns));
          }
          cache.set(key, flags);
        }
        for (let hz = 0; hz < 12; hz++) {
          if (!flags[hz]) continue;
          hits.push({ y, m, d, hourZhi: hz, hour: hz === 0 ? 0 : hz * 2 - 1, minute: 30, lunar,
                      dateText: y + '-' + pad2(m) + '-' + pad2(d), hourText: hourText(hz) });
          if (hits.length >= limit) { truncated = true; done = true; scanned++; return true; }
        }
        scanned++;
        t += DAY;
      }
      if (t > end) done = true;
      return done;
    }
    return { step, result: () => ({ hits, truncated, scannedDays: scanned, year }), total: Math.round((end - Date.UTC(fromYear, 0, 1)) / DAY) + 1 };
  }

  function runSearch(q) {
    const s = makeSearch(q);
    s.step(Infinity);
    return s.result();
  }

  // ------------------------------------------------------------ 標籤與統計
  const mainOf = (p) => p.stars.filter((s) => Z.MAIN_STARS.includes(s));

  /** 依命宮主星建議的標籤 */
  function suggestTags(c) {
    const ming = mainOf(c.palaces[c.mingIndex]);
    const out = [];
    if (!ming.length) out.push('空宮坐命');
    ming.forEach((s) => out.push(s + '坐命'));
    const any = (arr) => ming.some((s) => arr.includes(s));
    if (any(['七殺', '破軍', '貪狼'])) out.push('殺破狼');
    if (any(['天機', '太陰', '天同', '天梁'])) out.push('機月同梁');
    if (any(['紫微', '天府'])) out.push('紫府');
    if (any(['太陽', '太陰'])) out.push('日月');
    return out;
  }

  function huaPalace(c, hua) {
    const p = c.palaces.find((q) => Object.values(q.sihua).includes(hua));
    return p ? pn(p.name) : '（不在盤上）';
  }

  /** 統計維度：名稱 → 從命盤取出分類值（可多值，例如命宮雙主星） */
  const STAT_DIMENSIONS = {
    '命宮主星': (c) => { const s = mainOf(c.palaces[c.mingIndex]); return s.length ? s : ['空宮']; },
    '生年化祿落宮': (c) => [huaPalace(c, '祿')],
    '生年化權落宮': (c) => [huaPalace(c, '權')],
    '生年化科落宮': (c) => [huaPalace(c, '科')],
    '生年化忌落宮': (c) => [huaPalace(c, '忌')],
    '五行局': (c) => [c.bureau],
    '身宮落宮': (c) => [pn(c.palaces[c.shenIndex].name)],
    '命宮地支': (c) => [c.palaces[c.mingIndex].zhi + '宮'],
    '生年干': (c) => [Z.GAN[c.yearGan] + '年'],
  };

  /** 依維度分組計數，數量多者在前：[{value, count, total, ratio}] */
  function distribution(charts, dimension) {
    const f = STAT_DIMENSIONS[dimension];
    const counts = new Map();
    charts.forEach((c) => new Set(f(c)).forEach((v) => counts.set(v, (counts.get(v) || 0) + 1)));
    const rows = [...counts].map(([value, count]) => ({ value, count, total: charts.length,
      ratio: charts.length ? count / charts.length : 0 }));
    rows.sort((a, b) => b.count - a.count || (a.value < b.value ? -1 : a.value > b.value ? 1 : 0));
    return rows;
  }

  const tagsOf = (r) => (r && Array.isArray(r.tags) ? r.tags.filter((t) => typeof t === 'string') : []);

  /** 標籤整理：去頭尾空白、去空字串、去重複（保留順序） */
  function normalizeTags(raw) {
    const seen = new Set(), out = [];
    for (const t0 of raw) {
      const t = String(t0).trim();
      if (t && !seen.has(t)) { seen.add(t); out.push(t); }
    }
    return out;
  }

  // ------------------------------------------------------------ 來因宮、向心／離心自化
  /** 來因宮：宮干與生年天干相同的宮；子、丑不作來因（壬年取寅、辛年取卯） */
  function laiyinIndex(chart) {
    const g = Z.GAN[chart.yearGan];
    for (let i = 2; i < 12; i++) if (chart.palaces[i].gan === g) return i;
    throw new Error('找不到來因宮');
  }
  const LAIYIN_MEANING = {
    "命宮": "此生為自己而來：凡事靠自己，自我意識強，一生課題在修身立己。",
    "兄弟": "為兄弟、母親與合作夥伴而來：手足、母親緣深，也重視同儕與現金周轉。",
    "夫妻": "為感情與配偶而來：一生多為伴侶操心，婚姻是重要課題。",
    "子女": "為子女與晚輩而來：重視子女、學生，也與合夥、性生活、外出有關。",
    "財帛": "為錢財而來：一生重視賺錢與理財，以財為用。",
    "疾厄": "為身體與自身狀態而來：重視健康，也代表凡事親力親為。",
    "遷移": "為外出與人際舞台而來：適合往外發展，在外的表現決定成就。",
    "交友": "為朋友、眾生而來：一生人際往來多，受朋友影響大。",
    "官祿": "為事業而來：工作與成就是人生重心，以事業為用。",
    "田宅": "為家庭與家業而來：重視家、不動產與家族責任。",
    "福德": "為精神享受與福報而來：重視興趣、心靈與因果，有祖蔭。",
    "父母": "為父母長輩而來：與父母、長官、讀書、文書緣深。"
  };

  /** 全盤自化：離心＝本宮宮干化本宮星；向心＝對宮宮干化本宮星。依宮位、離心在前 */
  function selfHuaOf(chart) {
    const out = [];
    for (let i = 0; i < 12; i++) {
      flyingFrom(chart, i).filter((m) => m.self).forEach((m) => out.push({ palace: i, hua: m.hua, star: m.star, centripetal: false, kind: '離心' }));
      flyingFrom(chart, (i + 6) % 12).filter((m) => m.target === i).forEach((m) => out.push({ palace: i, hua: m.hua, star: m.star, centripetal: true, kind: '向心' }));
    }
    return out;
  }

  // ------------------------------------------------------------ 星曜男女陰陽（欽天四化）
  const STAR_YINYANG = {
    '紫微': '男（陽）', '天機': '男（陽）', '太陽': '男（陽）', '天同': '男（陽）',
    '廉貞': '男（陽）', '七殺': '男（陽）', '破軍': '男（陽）', '左輔': '男（陽）',
    '文昌': '男（陽）', '天梁': '男（陽）',
    '武曲': '女（陰）', '太陰': '女（陰）', '貪狼': '女（陰）', '巨門': '女（陰）',
    '天府': '女（陰）', '天相': '女（陰）', '右弼': '女（陰）', '文曲': '女（陰）',
  };
  const starGenderLabel = (star) => STAR_YINYANG[star] || '中性';

  // ------------------------------------------------------------ 生年四化 × 自化交感
  function birthSelfReactions(chart) {
    const allSelf = selfHuaOf(chart);
    const out = [];
    for (let i = 0; i < 12; i++) {
      const births = chart.palaces[i].sihua || {};
      const entries = Object.entries(births);
      if (!entries.length) continue;
      const selfs = allSelf.filter((s) => s.palace === i);
      if (!selfs.length) continue;
      for (const [bStar, bHua] of entries) {
        for (const sh of selfs) {
          let kind, summary;
          const pair = new Set([bHua, sh.hua]);
          if (bHua === sh.hua) {
            if (sh.centripetal) {
              kind = '同象聚氣';
              summary = '生年' + bHua + '（' + bStar + '）逢對宮向心自化' + sh.hua + '（' + sh.star + '）：氣聚本宮、疊象加強，應在實質落實。';
            } else {
              kind = '同象' + bHua + '出';
              summary = bHua === '忌'
                ? '生年忌（' + bStar + '）逢離心自化忌（' + sh.star + '）：為「忌出」，主消散、破耗或心態放手不執著。'
                : '生年' + bHua + '（' + bStar + '）逢離心自化' + sh.hua + '（' + sh.star + '）：為「' + bHua + '出」，有資源外流、付出不留之象。';
            }
          } else if (pair.has('祿') && pair.has('忌')) {
            kind = '祿忌交戰';
            summary = sh.centripetal
              ? '生年' + bHua + '（' + bStar + '）逢向心自化' + sh.hua + '（' + sh.star + '）：祿忌對沖後折衷或先成後破，須看飛忌最終落點。'
              : '生年' + bHua + '（' + bStar + '）逢離心自化' + sh.hua + '（' + sh.star + '）：祿隨忌走、由有變無或雙忌破象，需防反覆耗損。';
          } else {
            kind = '雙象交感';
            summary = '生年' + bHua + '（' + bStar + '）遇' + (sh.centripetal ? '向心' : '離心') + '自化' + sh.hua + '（' + sh.star + '）：「' + bHua + '×' + sh.hua + '」聯動，事象隨大限流年引動而顯化。';
          }
          out.push({ palace: i, birthStar: bStar, birthHua: bHua, selfHua: sh, kind, summary });
        }
      }
    }
    return out;
  }

  // ------------------------------------------------------------ 同組／同象自化串聯與並聯
  function selfHuaChains(chart) {
    const all = selfHuaOf(chart);
    const out = [];
    const placeNames = (list) => list.map((s) => pn(chart.palaces[s.palace].name) + '(' + (s.centripetal ? '向心' : '離心') + s.hua + ')').join(' ↔ ');
    for (const h of ['祿', '權', '科', '忌']) {
      const hits = all.filter((s) => s.hua === h);
      if (hits.length >= 2) {
        out.push({
          group: '同象' + h + '串聯',
          items: hits,
          summary: hits.length + ' 宮同見自化' + h + '（' + placeNames(hits) + '）：同象共振，相關宮位事件容易連動發生。',
        });
      }
    }
    const addPairGroup = (title, a, b, note) => {
      if (!all.some((s) => s.hua === a) || !all.some((s) => s.hua === b)) return;
      const hits = all.filter((s) => s.hua === a || s.hua === b);
      out.push({ group: title, items: hits, summary: title + '串聯（' + placeNames(hits) + '）：' + note });
    };
    addPairGroup('祿忌組', '祿', '忌', '陰陽消長、財福得失與破耗因果相連');
    addPairGroup('權科組', '權', '科', '名實相權、制度掌控與貴人解厄相依');
    return out;
  }

  // ------------------------------------------------------------ 來因宮體用展開
  function laiyinDetail(chart) {
    const idx = laiyinIndex(chart);
    const opp = Z.opposite(idx);
    const qishu = ((idx - 8) % 12 + 12) % 12;
    const pName = chart.palaces[idx].name;
    const oppName = chart.palaces[opp].name;
    const qsName = chart.palaces[qishu].name;
    const orderMap = { '祿': 0, '權': 1, '科': 2, '忌': 3 };
    const birthStars = [];
    for (const p of chart.palaces) {
      for (const [star, hua] of Object.entries(p.sihua || {})) {
        birthStars.push({ star, hua, yinYang: starGenderLabel(star) });
      }
    }
    birthStars.sort((a, b) => (orderMap[a.hua] ?? 9) - (orderMap[b.hua] ?? 9));
    const hasOpp = birthStars.map((b) => b.hua + ':' + b.star + '(' + b.yinYang + ')').join('、');
    return {
      palace: idx,
      palaceName: pName,
      meaning: LAIYIN_MEANING[pName] || '',
      oppositePalace: opp,
      qishuPalace: qishu,
      birthStars,
      tiYongSummary: '體位為「' + pn(pName) + '」，對宮用位在「' + pn(oppName) + '」，氣數位在「' + pn(qsName) + '」；來因四化主導（' + hasOpp + '）。',
    };
  }

  // ------------------------------------------------------------ 運限活盤宮干跨層飛化
  function periodFlyingFrom(chart, source, layers) {
    const marks = flyingFrom(chart, source);
    const rolesAt = (palaceIdx) => layers.map(([layer, period]) => ({
      layer,
      palaceName: period == null ? chart.palaces[palaceIdx].name : (period.names[palaceIdx] || chart.palaces[palaceIdx].name),
    }));
    return marks.map((mark) => ({
      mark,
      sourceRoles: rolesAt(mark.source),
      targetRoles: rolesAt(mark.target),
      clashRoles: rolesAt(Z.opposite(mark.target)),
    }));
  }

  // ------------------------------------------------------------ 河洛共宗與暗合互照
  const HELUO_ROLE_PAIRS = {
    0: [5, '一六共宗（命宮↔疾厄：身心一體、體用互通）'],
    5: [0, '一六共宗（疾厄↔命宮：身心一體、體用互通）'],
    1: [6, '二七同道（兄弟↔遷移：人脈與外出表現連動）'],
    6: [1, '二七同道（遷移↔兄弟：外緣與手足朋友互映）'],
    2: [7, '三八為朋（夫妻↔交友：伴侶與異性眾生緣牽動）'],
    7: [2, '三八為朋（交友↔夫妻：人際圈影響婚姻感情）'],
    3: [8, '四九作友（子女↔官祿：合夥投資與事業氣數共振）'],
    8: [3, '四九作友（官祿↔子女：事業擴張與晚輩合夥互應）'],
    4: [9, '五十同途（財帛↔田宅：現金流與家產庫位一線牽）'],
    9: [4, '五十同途（田宅↔財帛：資產守成與營收用度互通）'],
  };

  function heluoAndAnheOf(chart, palaceIndex) {
    const roleIdx = Z.PALACE_NAMES.indexOf(chart.palaces[palaceIndex].name);
    const heluoInfo = HELUO_ROLE_PAIRS[roleIdx] || null;
    const heluoPartner = heluoInfo == null ? null : ((chart.mingIndex - heluoInfo[0]) % 12 + 12) % 12;
    const heluoLinks = heluoPartner == null ? [] : [
      ...flyingFrom(chart, palaceIndex).filter((m) => m.target === heluoPartner),
      ...flyingFrom(chart, heluoPartner).filter((m) => m.target === palaceIndex),
    ];
    const anhePartner = Z.anhe(palaceIndex);
    const anheLinks = [
      ...flyingFrom(chart, palaceIndex).filter((m) => m.target === anhePartner),
      ...flyingFrom(chart, anhePartner).filter((m) => m.target === palaceIndex),
    ];
    const sharedTargets = [];
    const selfOut = flyingFrom(chart, palaceIndex);
    const anheOut = flyingFrom(chart, anhePartner);
    for (const m of selfOut) {
      for (const n of anheOut) {
        if (m.target === n.target && (m.hua === n.hua || (new Set([m.hua, n.hua]).has('祿') && new Set([m.hua, n.hua]).has('忌')))) {
          sharedTargets.push('與暗合宮同飛入【' + pn(chart.palaces[m.target].name) + '】（本宮化' + m.hua + '、暗合化' + n.hua + '）');
        }
      }
    }
    if (heluoPartner != null) {
      const heluoOut = flyingFrom(chart, heluoPartner);
      for (const m of selfOut) {
        for (const n of heluoOut) {
          if (m.target === n.target && m.hua === n.hua) {
            sharedTargets.push('與共宗宮同化' + m.hua + '入【' + pn(chart.palaces[m.target].name) + '】');
          }
        }
      }
    }
    return {
      palace: palaceIndex,
      heluoPartner,
      heluoLabel: heluoInfo ? heluoInfo[1] : null,
      heluoLinks,
      anhePartner,
      anheLinks,
      sharedTargets,
    };
  }

  // ------------------------------------------------------------ 六內六外宮分界
  const INTERNAL_PALACES = new Set(['命宮', '兄弟', '財帛', '疾厄', '官祿', '田宅']);
  function isInternalPalaceName(name) {
    return INTERNAL_PALACES.has((name || '').replace('宮', ''));
  }

  // ------------------------------------------------------------ 欽天自化法象生年與歸元
  function faxiangOf(chart) {
    const allSelf = selfHuaOf(chart);
    const out = [];
    const birthMap = {};
    for (let i = 0; i < 12; i++) {
      const marks = chart.palaces[i].sihuaMarks || chart.palaces[i].sihua || {};
      for (const [star, hua] of Object.entries(marks)) {
        birthMap[hua] = [i, star];
      }
    }
    for (const sh of allSelf) {
      const bt = birthMap[sh.hua];
      if (!bt) continue;
      const bPalace = bt[0], bStar = bt[1];
      const pName = chart.palaces[sh.palace].name;
      const bName = chart.palaces[bPalace].name;
      const useIn = isInternalPalaceName(pName);
      const bodyIn = isInternalPalaceName(bName);
      const isSelf = sh.palace === bPalace;
      const relType = (useIn && bodyIn) ? '內用內體'
        : (useIn && !bodyIn) ? '內用外體'
        : (!useIn && bodyIn) ? '外用內體'
        : '外用外體';

      let desc = '';
      if (isSelf) {
        desc = '【同宮自化同象法象】本宮坐生年' + sh.hua + '（' + bStar + '）又逢' + sh.kind + '自化' + sh.hua + '：體用同宮、直接顯化，吉凶加倍顯露。';
      } else if (relType === '內用內體') {
        desc = '自化在六內【' + pn(pName) + '】（用），法象生年' + sh.hua + '在六內【' + pn(bName) + '】（體·' + bStar + '）：事物由自身資源發動，成果亦歸自身掌控，凡事靠自己落實。';
      } else if (relType === '內用外體') {
        desc = '自化在六內【' + pn(pName) + '】（用），法象生年' + sh.hua + '在六外【' + pn(bName) + '】（體·' + bStar + '）：自身所得或所受，根源來自外部人事牽引與機緣安排。';
      } else if (relType === '外用內體') {
        desc = '自化在六外【' + pn(pName) + '】（用），法象生年' + sh.hua + '在六內【' + pn(bName) + '】（體·' + bStar + '）：對外顯化的人際舞台與互動，發動機與根本底氣皆在於自身實質積累。';
      } else {
        desc = '自化在六外【' + pn(pName) + '】（用），法象生年' + sh.hua + '在六外【' + pn(bName) + '】（體·' + bStar + '）：外部人事環境之間的互動自轉，隨緣應對，非個人主觀意願所能獨斷。';
      }

      out.push({
        palace: sh.palace,
        palaceName: pName,
        selfHua: [sh.palace, sh.hua, sh.star, sh.centripetal],
        birthPalace: bPalace,
        birthPalaceName: bName,
        birthStar: bStar,
        isSelfPalace: isSelf,
        useInternal: useIn,
        bodyInternal: bodyIn,
        relationType: relType,
        summary: desc,
      });
    }
    return out;
  }

  // ------------------------------------------------------------ 飛星四化特殊忌格
  function scanSpecialJiPatterns(chart) {
    const out = [];
    const allFlying = [];
    for (let i = 0; i < 12; i++) allFlying.push(flyingFrom(chart, i));
    const oppIdx = (idx) => (idx + 6) % 12;
    const hasBirth = (idx, hua) => {
      const marks = chart.palaces[idx].sihuaMarks || chart.palaces[idx].sihua || {};
      return Object.values(marks).includes(hua);
    };

    // 1. 逆水忌
    const sanheMe = [chart.mingIndex, (chart.mingIndex - 4 + 12) % 12, (chart.mingIndex - 8 + 12) % 12];
    for (const src of sanheMe) {
      const opp = oppIdx(src);
      const oppHasBirthJi = hasBirth(opp, '忌');
      const oppHasSelfJi = allFlying[opp].some((m) => m.self && m.hua === '忌');
      const flyToOppJi = allFlying[src].filter((m) => m.hua === '忌' && m.target === opp);
      if (flyToOppJi.length && oppHasBirthJi && !oppHasSelfJi) {
        out.push({
          name: '逆水忌',
          isAuspicious: true,
          sourcePalace: src,
          targetPalace: opp,
          stars: flyToOppJi.map((m) => m.star),
          summary: '【逆水忌】' + pn(chart.palaces[src].name) + '化忌入對宮【' + pn(chart.palaces[opp].name) + '】，逢對宮生年忌阻擋反彈回本宮！主在逆境與異鄉暴發，絕處逢生大發橫財！',
        });
      }
    }

    // 2. 順水忌
    const internalFour = [chart.mingIndex, (chart.mingIndex - 4 + 12) % 12, (chart.mingIndex - 8 + 12) % 12, (chart.mingIndex - 9 + 12) % 12];
    for (const src of internalFour) {
      const opp = oppIdx(src);
      const oppHasBirthJi = hasBirth(opp, '忌');
      const oppHasSelfJi = allFlying[opp].some((m) => m.self && m.hua === '忌');
      const flyToOppJi = allFlying[src].filter((m) => m.hua === '忌' && m.target === opp);
      if (flyToOppJi.length && !oppHasBirthJi && oppHasSelfJi) {
        out.push({
          name: '順水忌',
          isAuspicious: false,
          sourcePalace: src,
          targetPalace: opp,
          stars: flyToOppJi.map((m) => m.star),
          summary: '【順水忌】' + pn(chart.palaces[src].name) + '化忌入對宮【' + pn(chart.palaces[opp].name) + '】，對宮又自化忌洩出，水流直瀉無阻，主耗散外流、付出無報、為人作嫁。',
        });
      }
    }

    // 3. 拆馬忌
    const maPalaces = [2, 5, 8, 11];
    for (const p of maPalaces) {
      const birthJi = hasBirth(p, '忌');
      const selfJi = allFlying[p].filter((m) => m.self && m.hua === '忌');
      if (birthJi && selfJi.length) {
        out.push({
          name: '拆馬忌',
          isAuspicious: false,
          sourcePalace: p,
          targetPalace: p,
          stars: selfJi.map((m) => m.star),
          summary: '【拆馬忌】四馬地（' + chart.palaces[p].zhi + '·' + pn(chart.palaces[p].name) + '）坐生年忌又自化忌出，驛馬奔波多勞，手足/合夥易分道揚鑣，聚少離多。',
        });
      }
    }
    for (let i = 0; i < maPalaces.length; i++) {
      for (let j = i + 1; j < maPalaces.length; j++) {
        const p1 = maPalaces[i], p2 = maPalaces[j];
        const p1ToP2 = allFlying[p1].some((m) => m.hua === '忌' && m.target === p2);
        const p2ToP1 = allFlying[p2].some((m) => m.hua === '忌' && m.target === p1);
        if (p1ToP2 && p2ToP1) {
          out.push({
            name: '拆馬忌（四馬互沖）',
            isAuspicious: false,
            sourcePalace: p1,
            targetPalace: p2,
            stars: [],
            summary: '【拆馬忌】四馬地【' + pn(chart.palaces[p1].name) + '】與【' + pn(chart.palaces[p2].name) + '】相互化忌對沖，驛動奔波、動盪不安之象。',
          });
        }
      }
    }

    // 4. 絕命忌
    const ming = chart.mingIndex;
    const jie = (ming - 5 + 12) % 12;
    const fumu = (ming - 11 + 12) % 12;
    const xiong = (ming - 1 + 12) % 12;
    const jieToFumu = allFlying[jie].filter((m) => m.hua === '忌' && m.target === fumu);
    if (jieToFumu.length) {
      out.push({
        name: '絕命忌（父疾線）',
        isAuspicious: false,
        sourcePalace: jie,
        targetPalace: fumu,
        stars: jieToFumu.map((m) => m.star),
        summary: '【絕命忌】疾厄宮化忌入父母宮，直沖對宮疾厄自身光明身體線，主病疾傷痛、手術或文書官非受創。',
      });
    }
    const mingToJie = allFlying[ming].filter((m) => m.hua === '忌' && m.target === jie);
    if (mingToJie.length) {
      out.push({
        name: '絕命忌（命入疾厄）',
        isAuspicious: false,
        sourcePalace: ming,
        targetPalace: jie,
        stars: mingToJie.map((m) => m.star),
        summary: '【絕命忌】命宮化忌入疾厄宮直沖父母宮，心性固執、親力親為易積勞成疾。',
      });
    }
    const mingToXiong = allFlying[ming].filter((m) => m.hua === '忌' && m.target === xiong);
    const xiongSelfJi = allFlying[xiong].filter((m) => m.self && m.hua === '忌');
    if (mingToXiong.length && xiongSelfJi.length) {
      out.push({
        name: '絕命忌（兄友線）',
        isAuspicious: false,
        sourcePalace: ming,
        targetPalace: xiong,
        stars: mingToXiong.map((m) => m.star),
        summary: '【絕命忌】命宮化忌入兄弟宮且兄弟自化忌出，衝破兄友劫數床位線，損耗現金財庫並傷及身體元氣。',
      });
    }

    // 5. 糾纏忌
    for (let i = 0; i < 12; i++) {
      for (let j = i + 1; j < 12; j++) {
        const iToJ = allFlying[i].filter((m) => m.hua === '忌' && m.target === j);
        const jToI = allFlying[j].filter((m) => m.hua === '忌' && m.target === i);
        if (iToJ.length && jToI.length) {
          out.push({
            name: '糾纏忌',
            isAuspicious: false,
            sourcePalace: i,
            targetPalace: j,
            stars: iToJ.map((m) => m.star).concat(jToI.map((m) => m.star)),
            summary: '【糾纏忌】' + pn(chart.palaces[i].name) + '與' + pn(chart.palaces[j].name) + '互化忌入對方，彼此牽扯糾葛難解，怨偶討債或合作死結。',
          });
        }
      }
    }

    // 6. 破庫忌與庫忌
    const kuPalaces = [1, 4, 7, 10];
    const caibo = (ming - 4 + 12) % 12;
    const tianzhai = (ming - 9 + 12) % 12;
    for (const p of kuPalaces) {
      if (p === caibo || p === tianzhai) {
        const opp = oppIdx(p);
        const oppJi = allFlying[p].filter((m) => m.hua === '忌' && m.target === opp);
        const selfJi = allFlying[p].filter((m) => m.self && m.hua === '忌');
        const birthJi = hasBirth(p, '忌');
        if (oppJi.length || selfJi.length) {
          out.push({
            name: '破庫忌',
            isAuspicious: false,
            sourcePalace: p,
            targetPalace: oppJi.length ? opp : p,
            stars: oppJi.map((m) => m.star).concat(selfJi.map((m) => m.star)),
            summary: '【破庫忌】四庫地之' + pn(chart.palaces[p].name) + '（' + chart.palaces[p].zhi + '）化忌衝對宮或自化忌出，庫藏外洩，財留不住、家產多破耗。',
          });
        } else if (birthJi && !selfJi.length) {
          const marks = chart.palaces[p].sihuaMarks || chart.palaces[p].sihua || {};
          const stars = Object.entries(marks).filter((e) => e[1] === '忌').map((e) => e[0]);
          out.push({
            name: '庫忌',
            isAuspicious: true,
            sourcePalace: p,
            targetPalace: p,
            stars,
            summary: '【庫忌】生年忌坐四庫地之' + pn(chart.palaces[p].name) + '（' + chart.palaces[p].zhi + '）且無自化，忌入庫位守成，為人極度節儉惜金，財入庫而不輕出。',
          });
        }
      }
    }
    return out;
  }

  // ------------------------------------------------------------ 六內六外宮體用得失矩陣
  function evaluateInternalExternalMatrix(chart) {
    const allFlying = [];
    for (let i = 0; i < 12; i++) {
      allFlying.push(...flyingFrom(chart, i));
    }

    function filterGroup(srcIn, tgtIn) {
      const lst = allFlying.filter((m) => {
        const s = isInternalPalaceName(chart.palaces[m.source].name);
        const t = isInternalPalaceName(chart.palaces[m.target].name);
        return s === srcIn && t === tgtIn;
      });
      return {
        lu: lst.filter((m) => m.hua === '祿').length,
        quan: lst.filter((m) => m.hua === '權').length,
        ke: lst.filter((m) => m.hua === '科').length,
        ji: lst.filter((m) => m.hua === '忌').length,
        total: lst.length,
      };
    }

    const inToIn = filterGroup(true, true);
    const inToOut = filterGroup(true, false);
    const outToIn = filterGroup(false, true);
    const outToOut = filterGroup(false, false);

    const netBenefit = (outToIn.lu + outToIn.quan) - (inToOut.lu + inToOut.quan);
    const lossRisk = inToOut.ji + outToIn.ji;

    let archetype = '';
    let archetypeDesc = '';

    if (outToIn.lu + outToIn.quan >= 4 && outToIn.ji <= 2) {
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

    return {
      inToIn, inToOut, outToIn, outToOut,
      netBenefit, lossRisk, archetype, archetypeDesc,
    };
  }

  // ------------------------------------------------------------ 運限活盤多層立體碰撞雷達
  function scanCollisionRadar(chart, decade, annual, monthly) {
    if (decade && typeof decade === 'object' && ('decade' in decade || 'annual' in decade)) {
      const opts = decade;
      decade = opts.decade;
      annual = opts.annual;
      monthly = opts.monthly;
    }
    const items = [];
    const layers = [
      ['本命', null],
      ...(decade ? [['大限', decade]] : []),
      ...(annual ? [['流年', annual]] : []),
      ...(monthly ? [['流月', monthly]] : []),
    ];

    const palaceHuas = Array.from({ length: 12 }, () => []);
    for (let i = 0; i < 12; i++) {
      const marks = chart.palaces[i].sihuaMarks || chart.palaces[i].sihua || {};
      for (const [star, hua] of Object.entries(marks)) {
        palaceHuas[i].push(['本命', hua, star]);
      }
    }

    for (const [layer, p] of layers) {
      if (!p) continue;
      for (const [hua, star] of Object.entries(p.sihua || {})) {
        const targetIdx = chart.palaces.find((pl) => pl.stars.includes(star)).index;
        palaceHuas[targetIdx].push([layer, hua, star]);
      }
    }

    // 檢查忌重碰撞（三忌同宮、三忌會沖、雙忌同宮、雙忌對沖）
    for (let i = 0; i < 12; i++) {
      const jis = palaceHuas[i].filter((x) => x[1] === '忌');
      const pName = chart.palaces[i].name;
      const opp = Z.opposite(i);
      const oppName = chart.palaces[opp].name;
      const oppJis = palaceHuas[opp].filter((x) => x[1] === '忌');

      if (jis.length >= 3) {
        items.push({
          kind: '三忌同宮',
          isDanger: true,
          palaces: [i],
          palaceNames: [pName],
          stars: jis.map((x) => x[0] + x[2] + '化忌'),
          layers: [...new Set(jis.map((x) => x[0]))],
          summary: '【三忌同宮】' + jis.map((x) => x[0] + x[2] + '化忌').join('、') + '齊聚【' + pn(pName) + '】！忌重深陷，為極度凶險的重大破敗、傷病或變動應期，直沖對宮【' + pn(oppName) + '】！',
        });
      } else if (i < opp && (jis.length + oppJis.length >= 3)) {
        items.push({
          kind: '三忌會沖',
          isDanger: true,
          palaces: [i, opp],
          palaceNames: [pName, oppName],
          stars: jis.map((x) => x[0] + x[2] + '化忌').concat(oppJis.map((x) => x[0] + x[2] + '化忌')),
          layers: [...new Set(jis.map((x) => x[0]).concat(oppJis.map((x) => x[0])))],
          summary: '【三忌會沖】本宮【' + pn(pName) + '】與對宮【' + pn(oppName) + '】三代化忌互沖！雙線動盪，需格外防範突發災厄、官非或重大挫折。',
        });
      } else if (jis.length === 2) {
        items.push({
          kind: '雙忌同宮',
          isDanger: true,
          palaces: [i],
          palaceNames: [pName],
          stars: jis.map((x) => x[0] + x[2] + '化忌'),
          layers: [...new Set(jis.map((x) => x[0]))],
          summary: '【雙忌同宮】' + jis.map((x) => x[0] + x[2] + '化忌').join('、') + '匯聚於【' + pn(pName) + '】，事端加倍糾結、阻滯反覆，直沖對宮【' + pn(oppName) + '】。',
        });
      } else if (i < opp && jis.length === 1 && oppJis.length === 1) {
        items.push({
          kind: '雙忌對沖',
          isDanger: true,
          palaces: [i, opp],
          palaceNames: [pName, oppName],
          stars: [jis[0][0] + jis[0][2] + '化忌', oppJis[0][0] + oppJis[0][2] + '化忌'],
          layers: [...new Set([jis[0][0], oppJis[0][0]])],
          summary: '【雙忌對沖】【' + pn(pName) + '】（' + jis[0][0] + '忌）與【' + pn(oppName) + '】（' + oppJis[0][0] + '忌）相沖對射，形成對立撕扯與不安之象。',
        });
      }
    }

    // 檢查祿吉碰撞（三祿吉會、疊祿交馳、雙祿引動）
    for (let i = 0; i < 12; i++) {
      const lus = palaceHuas[i].filter((x) => x[1] === '祿');
      const pName = chart.palaces[i].name;
      const opp = Z.opposite(i);
      const oppName = chart.palaces[opp].name;
      const oppLus = palaceHuas[opp].filter((x) => x[1] === '祿');

      const extraLuStars = [];
      if (chart.palaces[i].stars.includes('祿存')) extraLuStars.push('本命祿存');
      if (decade && decade.stars && decade.stars['大祿'] === i) extraLuStars.push('大限祿存');
      if (annual && annual.stars && annual.stars['年祿'] === i) extraLuStars.push('流年祿存');
      const totalLuCount = lus.length + extraLuStars.length;

      if (totalLuCount >= 3) {
        items.push({
          kind: '三祿吉會',
          isDanger: false,
          palaces: [i],
          palaceNames: [pName],
          stars: lus.map((x) => x[0] + x[2] + '化祿').concat(extraLuStars),
          layers: [...new Set(lus.map((x) => x[0]).concat(extraLuStars.map((s) => s.slice(0, 2))))],
          summary: '【三祿吉會】三代祿星交馳匯聚於【' + pn(pName) + '】，財祿氣盛、貴人高照，為開創收益之大吉機遇！',
        });
      } else if (totalLuCount >= 2) {
        items.push({
          kind: '疊祿交馳',
          isDanger: false,
          palaces: [i],
          palaceNames: [pName],
          stars: lus.map((x) => x[0] + x[2] + '化祿').concat(extraLuStars),
          layers: [...new Set(lus.map((x) => x[0]).concat(extraLuStars.map((s) => s.slice(0, 2))))],
          summary: '【疊祿交馳】多層祿星在【' + pn(pName) + '】疊聚，財富與資源機遇疊加倍增。',
        });
      } else if (i < opp && (totalLuCount >= 1 && oppLus.length > 0)) {
        items.push({
          kind: '雙祿引動',
          isDanger: false,
          palaces: [i, opp],
          palaceNames: [pName, oppName],
          stars: lus.map((x) => x[0] + x[2] + '化祿').concat(oppLus.map((x) => x[0] + x[2] + '化祿')),
          layers: [...new Set(lus.map((x) => x[0]).concat(oppLus.map((x) => x[0])))],
          summary: '【雙祿引動】本宮【' + pn(pName) + '】與對宮【' + pn(oppName) + '】祿星相互照會，內外逢吉。',
        });
      }
    }

    // 檢查流煞重逢（雙羊、雙陀）
    const yangPalaces = {};
    for (const p of chart.palaces) {
      if (p.stars.includes('擎羊')) yangPalaces['本命擎羊'] = p.index;
    }
    if (decade && decade.stars && decade.stars['大羊'] != null) yangPalaces['大限擎羊'] = decade.stars['大羊'];
    if (annual && annual.stars && annual.stars['年羊'] != null) yangPalaces['流年擎羊'] = annual.stars['年羊'];

    const tuoPalaces = {};
    for (const p of chart.palaces) {
      if (p.stars.includes('陀羅')) tuoPalaces['本命陀羅'] = p.index;
    }
    if (decade && decade.stars && decade.stars['大陀'] != null) tuoPalaces['大限陀羅'] = decade.stars['大陀'];
    if (annual && annual.stars && annual.stars['年陀'] != null) tuoPalaces['流年陀羅'] = annual.stars['年陀'];

    for (let i = 0; i < 12; i++) {
      const matchedYangs = Object.entries(yangPalaces).filter((e) => e[1] === i).map((e) => e[0]);
      if (matchedYangs.length >= 2) {
        items.push({
          kind: '羊刃重逢',
          isDanger: true,
          palaces: [i],
          palaceNames: [chart.palaces[i].name],
          stars: matchedYangs,
          layers: matchedYangs.map((s) => s.slice(0, 2)),
          summary: '【羊刃重逢】' + matchedYangs.join('與') + '同宮於【' + pn(chart.palaces[i].name) + '】！羊刃重疊凶煞倍增，防金屬利器血光、車禍開刀及心浮氣躁致災。',
        });
      }
      const matchedTuos = Object.entries(tuoPalaces).filter((e) => e[1] === i).map((e) => e[0]);
      if (matchedTuos.length >= 2) {
        items.push({
          kind: '雙陀同宮',
          isDanger: true,
          palaces: [i],
          palaceNames: [chart.palaces[i].name],
          stars: matchedTuos,
          layers: matchedTuos.map((s) => s.slice(0, 2)),
          summary: '【雙陀同宮】' + matchedTuos.join('與') + '同宮於【' + pn(chart.palaces[i].name) + '】！拖延阻力倍增，凡事暗中生變，防暗疾纏綿或小人算計。',
        });
      }
    }

    // 凶煞夾忌（羊陀夾忌、火鈴夾忌）
    const yangValues = Object.values(yangPalaces);
    const tuoValues = Object.values(tuoPalaces);
    for (let i = 0; i < 12; i++) {
      const hasJi = palaceHuas[i].some((x) => x[1] === '忌');
      if (!hasJi) continue;
      const left = (i - 1 + 12) % 12;
      const right = (i + 1) % 12;
      const leftHasYang = yangValues.includes(left);
      const rightHasYang = yangValues.includes(right);
      const leftHasTuo = tuoValues.includes(left);
      const rightHasTuo = tuoValues.includes(right);

      if ((leftHasYang && rightHasTuo) || (leftHasTuo && rightHasYang)) {
        items.push({
          kind: '羊陀夾忌',
          isDanger: true,
          palaces: [i, left, right],
          palaceNames: [chart.palaces[i].name, chart.palaces[left].name, chart.palaces[right].name],
          stars: ['擎羊', '陀羅', '化忌'],
          layers: ['本宮忌', '左鄰煞', '右鄰煞'],
          summary: '【羊陀夾忌】【' + pn(chart.palaces[i].name) + '】坐化忌，左右鄰宮被擎羊與陀羅夾制，形成「羊陀夾忌」凶格，主孤立無援、進退維谷。',
        });
      }

      const hasHuoLeft = chart.palaces[left].stars.includes('火星');
      const hasHuoRight = chart.palaces[right].stars.includes('火星');
      const hasLingLeft = chart.palaces[left].stars.includes('鈴星');
      const hasLingRight = chart.palaces[right].stars.includes('鈴星');
      if ((hasHuoLeft && hasLingRight) || (hasLingLeft && hasHuoRight)) {
        items.push({
          kind: '火鈴夾忌',
          isDanger: true,
          palaces: [i, left, right],
          palaceNames: [chart.palaces[i].name, chart.palaces[left].name, chart.palaces[right].name],
          stars: ['火星', '鈴星', '化忌'],
          layers: ['本宮忌', '左火星', '右鈴星'],
          summary: '【火鈴夾忌】【' + pn(chart.palaces[i].name) + '】坐化忌，左右被火星與鈴星所夾，主突發意外、暴烈變故或火災驚擾。',
        });
      }
    }

    // 歲前凶煞動態引動
    if (annual && Shensha && typeof Shensha.suiqianOf === 'function') {
      const suiqian = Shensha.suiqianOf(annual.zhi);
      const baihuIdx = suiqian.indexOf('白虎');
      if (baihuIdx !== -1 && yangValues.includes(baihuIdx)) {
        items.push({
          kind: '白虎逢羊',
          isDanger: true,
          palaces: [baihuIdx],
          palaceNames: [chart.palaces[baihuIdx].name],
          stars: ['流年白虎', '擎羊'],
          layers: ['流年歲前', '羊刃'],
          summary: '【白虎逢羊】流年白虎逢擎羊同度於【' + pn(chart.palaces[baihuIdx].name) + '】，古訣「白虎逢羊，血光刑傷」，需格外防範車禍血光與開刀。',
        });
      }

      const sangmenIdx = suiqian.indexOf('喪門');
      const diaokeIdx = suiqian.indexOf('弔客');
      for (const pIdx of [sangmenIdx, diaokeIdx]) {
        if (pIdx === -1) continue;
        const pStars = chart.palaces[pIdx].stars;
        const hasKuXu = pStars.includes('天哭') || pStars.includes('天虛');
        const hasJi = palaceHuas[pIdx].some((x) => x[1] === '忌') || palaceHuas[Z.opposite(pIdx)].some((x) => x[1] === '忌');
        if (hasKuXu && hasJi) {
          items.push({
            kind: '喪弔哭虛',
            isDanger: true,
            palaces: [pIdx],
            palaceNames: [chart.palaces[pIdx].name],
            stars: ['喪門/弔客', '天哭/天虛', '化忌'],
            layers: ['流年', '本命神煞', '化忌引動'],
            summary: '【喪弔哭虛】流年喪門/弔客會合天哭天虛並見化忌引動於【' + pn(chart.palaces[pIdx].name) + '】，主家事多憂，宜多關照長輩安康。',
          });
          break;
        }
      }

      const guanfuIdx = suiqian.indexOf('官符');
      if (guanfuIdx !== -1) {
        const pStars = chart.palaces[guanfuIdx].stars;
        const hasXing = pStars.includes('天刑');
        const hasJi = palaceHuas[guanfuIdx].some((x) => x[1] === '忌') || palaceHuas[Z.opposite(guanfuIdx)].some((x) => x[1] === '忌');
        if (hasXing && hasJi) {
          items.push({
            kind: '官符天刑',
            isDanger: true,
            palaces: [guanfuIdx],
            palaceNames: [chart.palaces[guanfuIdx].name],
            stars: ['流年官符', '天刑', '化忌'],
            layers: ['流年歲前', '本命雜曜', '化忌'],
            summary: '【官符天刑】流年官符逢天刑且見化忌引動於【' + pn(chart.palaces[guanfuIdx].name) + '】，防合約是非、官司訴訟或司法審查。',
          });
        }
      }
    }

    const dangerCount = items.filter((x) => x.isDanger).length;
    const auspiciousCount = items.filter((x) => !x.isDanger).length;

    return {
      items,
      decadeLabel: decade ? decade.label : null,
      annualLabel: annual ? annual.label : null,
      monthlyLabel: monthly ? monthly.label : null,
      dangerCount,
      auspiciousCount,
    };
  }

  // ------------------------------------------------------------ 六親全盤借宮立極（太極翻轉）
  const TAIJI_ROLE_DEFINITIONS = [
    [0, '本我（命宮）', '自我視角：觀照自身一生格局與修持'],
    [1, '母親／手足（兄弟宮）', '以兄弟宮立極：觀照母親或手足之命運、其配偶為田宅、身體為遷移'],
    [2, '配偶／伴侶（夫妻宮）', '以夫妻宮立極：觀照伴侶之一生、其工作事業為福德、財務為遷移'],
    [3, '子女／合夥（子女宮）', '以子女宮立極：觀照子女晚輩或合夥人、其事業為父母、身心為奴僕'],
    [4, '現金／財務（財帛宮）', '以財帛宮立極：觀照資金流動與營利實體、其庫位為田宅、氣數為命宮'],
    [5, '身心／肉體（疾厄宮）', '以疾厄宮立極：觀照深層體質與脾氣潛意識、其事業為兄弟、心神為田宅'],
    [6, '外出／舞台（遷移宮）', '以遷移宮立極：觀照出外機遇與海外社會舞台、其事業為夫妻、財運為福德'],
    [7, '眾生／人脈（交友宮）', '以交友宮立極：觀照朋友同事與客戶大眾、其事業為子女、財力為田宅'],
    [8, '事業／功名（官祿宮）', '以官祿宮立極：觀照工作成就與事業興衰、其資金為命宮、團隊為田宅'],
    [9, '家宅／店產（田宅宮）', '以田宅宮立極：觀照不動產、祖業、店鋪或實體公司之興衰運作'],
    [10, '精神／福德（福德宮）', '以福德宮立極：觀照心靈福分、因果造化與精神享受之本源'],
    [11, '父親／文書（父母宮）', '以父母宮立極：觀照父親、長輩長官或考運文書、其身心為命宮'],
  ];

  const TAIJI_MEANINGS = {
    '命宮': '【立極核心】此對象之本質、性格與自我認同',
    '兄弟': '此對象之手足同儕、親密合作夥伴與現金庫位',
    '夫妻': '此對象之感情姻緣、配偶伴侶與異性相處',
    '子女': '此對象之子女晚輩、下屬學生與合夥投資',
    '財帛': '此對象之現金收入、財務運作與賺錢能力',
    '疾厄': '此對象之身體健康、體質病厄與脾氣深層',
    '遷移': '此對象之外出機遇、社會人脈與外在表現',
    '交友': '此對象之人際圈、同事朋友與眾生對待',
    '官祿': '此對象之工作事業、職位功名與行動氣數',
    '田宅': '此對象之家庭房產、家族不動產與資產總庫',
    '福德': '此對象之精神生活、興趣嗜好與因果福報',
    '父母': '此對象之長輩長官、父母文書與法律名分',
  };

  function rotateTaiji(chart, baseIndex) {
    const roleDef = TAIJI_ROLE_DEFINITIONS.find((r) => r[0] === (chart.mingIndex - baseIndex + 12) % 12)
      || [0, '自訂宮位', '以指定宮位立極'];

    const palaces = [];
    for (let i = 0; i < 12; i++) {
      const original = chart.palaces[i];
      const taijiNameIdx = (baseIndex - i + 12) % 12;
      const taijiName = Z.PALACE_NAMES[taijiNameIdx];
      const meaning = TAIJI_MEANINGS[taijiName] || '';

      palaces.push({
        index: i,
        originalName: original.name,
        taijiName,
        gan: original.gan,
        zhi: original.zhi,
        mainStars: original.stars.filter((s) => Z.MAIN_STARS.includes(s)),
        sihuaMarks: original.sihuaMarks || original.sihua || {},
        relativeMeaning: meaning,
      });
    }

    return {
      baseIndex,
      baseOriginalName: chart.palaces[baseIndex].name,
      roleLabel: roleDef[1],
      roleDescription: roleDef[2],
      palaces,
    };
  }

  const api = {
    HUAS, flyingFrom, trace, traceTopic, TRACE_TOPICS, compareLuJi, narrative, remedyTips, clashImpact, stepAction,
    SEARCH_STARS, SEARCH_TYPES, BUREAUS, criterionLabel, matchCriterion, matchAll, makeSearch, runSearch, hourText,
    suggestTags, STAT_DIMENSIONS, distribution, tagsOf, normalizeTags,
    laiyinIndex, LAIYIN_MEANING, selfHuaOf,
    STAR_YINYANG, starGenderLabel, birthSelfReactions, selfHuaChains,
    laiyinDetail, periodFlyingFrom, heluoAndAnheOf,
    isInternalPalaceName, faxiangOf, scanSpecialJiPatterns, evaluateInternalExternalMatrix,
    scanCollisionRadar, rotateTaiji,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiTools = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
