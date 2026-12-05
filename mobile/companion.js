// mobile/companion.js - 紫微斗數導覽伴侶與守護寵物控制器 (Web PWA & Node)
// 支援 6 位核心伴侶 + 1 位彩蛋、SVG 向量立繪、5 種表情狀態、點擊宮位智能錦囊與角色切換
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory();
  } else {
    root.ZiweiCompanion = factory();
  }
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  // ---------------------------------------------------------------- 角色基本檔案
  const CHARACTERS = {
    xiaogeng: {
      id: 'xiaogeng',
      name: '小耕童子',
      title: '命理小書僮',
      star: '天機星',
      themeColor: '#2e7d32',
      badgeBg: '#e8f5e9',
      avatarBg: '#c8e6c9',
      intro: '主人你好！我是小耕，有任何看不懂的星曜或宮位，小耕隨時為你翻書找答案！',
      persona: '認真、勤奮、熱心指路，善於解釋基礎術語與三方四正架構。',
      idleQuote: '勤能補拙，紫微斗數是人生的氣候地圖，讓我們看清風向再出發！',
      voicePitch: 1.25,
      voiceRate: 1.05
    },
    wenqu_cat: {
      id: 'wenqu_cat',
      name: '文曲喵',
      title: '墨韻筆記貓',
      star: '文曲星',
      themeColor: '#303f9f',
      badgeBg: '#e8eaf6',
      avatarBg: '#c5cae9',
      intro: '喵嗚～我是文曲喵，戴著單邊眼鏡看盤最仔細，專門幫你管理筆記與抽考口訣！',
      persona: '優雅、毒舌心軟、注重邏輯與條理，喜歡隨手做精華筆記。',
      idleQuote: '光看盤不動腦可不行，好記性不如本喵爪下的爛筆頭，記得隨手寫筆記喵～',
      voicePitch: 1.2,
      voiceRate: 1.0
    },
    xuanjia_turtle: {
      id: 'xuanjia_turtle',
      name: '玄甲阿龜',
      title: '避坑防禦龜',
      star: '玄武 / 陀羅',
      themeColor: '#37474f',
      badgeBg: '#eceff1',
      avatarBg: '#cfd8dc',
      intro: '走路慢慢走，看盤看因果。只要遇到化忌或煞星疊衝，龜龜替你頂著！',
      persona: '沉著、穩健、居安思危，專門在遇到風險時給出最務實的防守策略。',
      idleQuote: '大耕老師常說：忌是執念。不要怕踩坑，把步調放慢，龜殼能擋萬重浪。',
      voicePitch: 0.85,
      voiceRate: 0.9
    },
    golden_crow: {
      id: 'golden_crow',
      name: '太陽金烏',
      title: '晨曦打氣鳥',
      star: '太陽星',
      themeColor: '#e65100',
      badgeBg: '#fff3e0',
      avatarBg: '#ffe0b2',
      intro: '啾啾！我是金烏！今天也是充滿光明能量的一天，有目標就大步向前衝！',
      persona: '朝氣蓬勃、樂觀熱情、行動派，負責每日運勢提醒與動力激勵。',
      idleQuote: '烏雲遮不住太陽的光芒，就算運限有波折，只要心態正向，貴人自來！',
      voicePitch: 1.05,
      voiceRate: 1.1
    },
    moon_rabbit: {
      id: 'moon_rabbit',
      name: '太陰月兔',
      title: '心靈解語兔',
      star: '太陰星',
      themeColor: '#6a1b9a',
      badgeBg: '#f3e5f5',
      avatarBg: '#e1bee7',
      intro: '心裡有困惑或疲累的時候，月兔抱著月光石在這裡聽你說說話。',
      persona: '溫柔、同理、注重情感與人際關係，以心理學角度撫慰心靈。',
      idleQuote: '命盤的起伏不是給人算命恐慌的，而是在教我們如何溫柔地接納自己。',
      voicePitch: 1.15,
      voiceRate: 0.95
    },
    master_gengyun: {
      id: 'master_gengyun',
      name: '耕雲先生',
      title: '核心 AI 導師',
      star: '天梁 / 破局',
      themeColor: '#212121',
      badgeBg: '#f5f5f5',
      avatarBg: '#e0e0e0',
      intro: '知命者不怨天，知己者不怨人。讓我們以科學實證的態度，拆解這張命盤。',
      persona: '理性嚴謹、幽默睿智、講究邏輯因果鏈與人生破局策略。',
      idleQuote: '算命不是為了等著好事發生，而是知道明天要下雨，今天就備好傘。',
      voicePitch: 0.8,
      voiceRate: 0.9
    },
    fortune_fox: {
      id: 'fortune_fox',
      name: '貪狼聚寶狐',
      title: '商機嗅覺狐',
      star: '貪狼星',
      themeColor: '#bf360c',
      badgeBg: '#fbe9e7',
      avatarBg: '#ffccbc',
      intro: '嗅到了財氣與機遇的味道！哪裡有人脈與資源，狐狐第一時間拉你出發！',
      persona: '機智淘氣、對商機極度敏銳、擅長交際與出外拓展。',
      idleQuote: '財富藏在流動的機會裡，多往外走動拓展視野，狐狐看好你的眼光！',
      voicePitch: 1.2,
      voiceRate: 1.1
    }
  };

  // ---------------------------------------------------------------- 新手村互動導覽步數
  const ONBOARDING_STEPS = [
    {
      id: 'step_summary',
      target: '#summary',
      title: '第一步：生辰與命主設定',
      content: '歡迎來到紫微斗數！上方顯示命主的生辰八字與五行局。點選這行摘要，即可隨時叫出生辰輸入面板，切換不同命盤或重新排盤！',
      charState: 'happy',
      buttonText: '下一步'
    },
    {
      id: 'step_board',
      target: '#grid',
      title: '第二步：命宮與三方四正',
      content: '命宮是整張盤的核心！點擊任意宮位，右下角伴侶會即時為你提供「宮位錦囊」，還能查看三方四正、暗合與筆記！',
      charState: 'speaking',
      buttonText: '下一步'
    },
    {
      id: 'step_period',
      target: '#periodBar',
      title: '第三步：大限流年與疊盤體驗',
      content: '點選「十年大限」或「流年」，命盤會自動疊上該層運限與四化，讓你洞悉不同年歲的吉凶起伏與引動契機！',
      charState: 'thinking',
      buttonText: '下一步'
    },
    {
      id: 'step_dock',
      target: '#dock',
      title: '第四步：五大功能與伴侶工坊',
      content: '底部功能列提供「運勢」、「分析」、「占卜」、「學習」與「我的」。右下角就是我的伴侶工坊，點擊頭像隨時可以換人或抽錦囊喔！',
      charState: 'happy',
      buttonText: '完成探索'
    }
  ];

  // ---------------------------------------------------------------- 向量 SVG 頭像產生器
  function renderAvatarSvg(charId, state, size) {
    size = size || 44;
    state = state || 'idle';
    const c = CHARACTERS[charId] || CHARACTERS.xiaogeng;
    const s = size;

    // 表情符號裝飾
    let badge = '';
    if (state === 'alert') {
      badge = '<circle cx="36" cy="10" r="7" fill="#d32f2f"/><text x="36" y="14" font-size="10" font-weight="bold" fill="#fff" text-anchor="middle">!</text>';
    } else if (state === 'thinking') {
      badge = '<circle cx="36" cy="10" r="7" fill="#fbc02d"/><text x="36" y="13" font-size="9" fill="#000" text-anchor="middle">💡</text>';
    } else if (state === 'happy') {
      badge = '<circle cx="36" cy="10" r="7" fill="#ff4081"/><text x="36" y="13" font-size="8" fill="#fff" text-anchor="middle">★</text>';
    } else if (state === 'speaking') {
      badge = '<circle cx="36" cy="10" r="7" fill="#0288d1"/><text x="36" y="13" font-size="9" fill="#fff" text-anchor="middle">💬</text>';
    }

    let innerGraphic = '';

    if (charId === 'xiaogeng') {
      // 小耕童子：雙丸子頭、清秀書僮臉、竹青色衣領
      const mouth = state === 'speaking' ? '<ellipse cx="24" cy="30" rx="3" ry="2" fill="#d32f2f"/>' : (state === 'alert' ? '<ellipse cx="24" cy="30" rx="2" ry="2" fill="#333"/>' : '<path d="M 21 28 Q 24 31 27 28" stroke="#333" stroke-width="1.5" fill="none"/>');
      const eyes = (state === 'happy') ? '<path d="M 17 22 Q 20 19 23 22 M 25 22 Q 28 19 31 22" stroke="#333" stroke-width="1.6" fill="none"/>'
        : '<circle cx="19" cy="22" r="2.2" fill="#2e7d32"/><circle cx="29" cy="22" r="2.2" fill="#2e7d32"/>';
      innerGraphic = `
        <circle cx="12" cy="12" r="6" fill="#1b5e20"/>
        <circle cx="36" cy="12" r="6" fill="#1b5e20"/>
        <ellipse cx="24" cy="25" rx="14" ry="13" fill="#ffe0b2"/>
        <path d="M 12 18 C 12 12, 36 12, 36 18 C 30 15, 18 15, 12 18 Z" fill="#2e7d32"/>
        ${eyes}
        ${mouth}
        <path d="M 15 36 Q 24 33 33 36 L 36 44 L 12 44 Z" fill="#4caf50"/>
      `;
    } else if (charId === 'wenqu_cat') {
      // 文曲喵：白貓、單邊金框眼鏡、紅領巾、粉耳
      const eyes = (state === 'happy') ? '<path d="M 16 23 Q 19 20 22 23 M 26 23 Q 29 20 32 23" stroke="#3949ab" stroke-width="1.8" fill="none"/>'
        : '<circle cx="19" cy="23" r="2.2" fill="#3949ab"/><circle cx="29" cy="23" r="2.2" fill="#3949ab"/>';
      innerGraphic = `
        <polygon points="12,18 17,6 23,16" fill="#fff" stroke="#9fa8da" stroke-width="1"/>
        <polygon points="14,16 17,9 21,15" fill="#f48fb1"/>
        <polygon points="25,16 31,6 36,18" fill="#fff" stroke="#9fa8da" stroke-width="1"/>
        <polygon points="27,15 31,9 34,16" fill="#f48fb1"/>
        <circle cx="24" cy="26" r="13" fill="#ffffff" stroke="#c5cae9" stroke-width="1"/>
        ${eyes}
        <circle cx="19" cy="23" r="4.5" fill="none" stroke="#fbc02d" stroke-width="1.4"/>
        <path d="M 23.5 23 L 26 24" stroke="#fbc02d" stroke-width="1"/>
        <polygon points="24,26 22.5,28 25.5,28" fill="#f06292"/>
        <path d="M 21 29 Q 24 31 27 29" stroke="#555" stroke-width="1.2" fill="none"/>
        <path d="M 18 37 L 30 37 L 27 43 L 21 43 Z" fill="#e53935"/>
      `;
    } else if (charId === 'xuanjia_turtle') {
      // 玄甲阿龜：青墨龜殼、荷葉帽、呆萌雙眼
      const eyes = (state === 'alert') ? '<circle cx="18" cy="21" r="3" fill="#fff" stroke="#333"/><circle cx="18" cy="21" r="1.5" fill="#d32f2f"/><circle cx="30" cy="21" r="3" fill="#fff" stroke="#333"/><circle cx="30" cy="21" r="1.5" fill="#d32f2f"/>'
        : '<ellipse cx="19" cy="21" rx="2" ry="2.5" fill="#263238"/><ellipse cx="29" cy="21" rx="2" ry="2.5" fill="#263238"/>';
      innerGraphic = `
        <ellipse cx="24" cy="28" rx="15" ry="12" fill="#546e7a" stroke="#263238" stroke-width="1.5"/>
        <polygon points="24,19 29,22 29,27 24,30 19,27 19,22" fill="#37474f"/>
        <circle cx="24" cy="22" r="9" fill="#a5d6a7"/>
        <ellipse cx="24" cy="14" rx="11" ry="4" fill="#2e7d32"/>
        <circle cx="24" cy="12" r="2" fill="#fbc02d"/>
        ${eyes}
        <path d="M 22 26 Q 24 28 26 26" stroke="#263238" stroke-width="1.2" fill="none"/>
      `;
    } else if (charId === 'golden_crow') {
      // 太陽金烏：暖橙金圓鳥、頭頂火焰呆毛、金光燦爛
      innerGraphic = `
        <circle cx="24" cy="24" r="18" fill="#ffb74d" opacity="0.3"/>
        <circle cx="24" cy="25" r="13" fill="#ff9800"/>
        <path d="M 24 12 C 21 8, 26 4, 25 2 C 27 6, 29 9, 24 12 Z" fill="#d84315"/>
        <circle cx="19" cy="23" r="2.2" fill="#3e2723"/>
        <circle cx="29" cy="23" r="2.2" fill="#3e2723"/>
        <polygon points="24,25 20,29 28,29" fill="#e65100"/>
        <ellipse cx="14" cy="27" rx="3" ry="5" fill="#f57c00"/>
        <ellipse cx="34" cy="27" rx="3" ry="5" fill="#f57c00"/>
      `;
    } else if (charId === 'moon_rabbit') {
      // 太陰月兔：垂耳白兔、紫色飄帶、懷抱月晶球
      innerGraphic = `
        <ellipse cx="12" cy="28" rx="4" ry="11" fill="#ede7f6" stroke="#b39ddb" stroke-width="0.8"/>
        <ellipse cx="36" cy="28" rx="4" ry="11" fill="#ede7f6" stroke="#b39ddb" stroke-width="0.8"/>
        <circle cx="24" cy="24" r="12" fill="#ffffff" stroke="#d1c4e9" stroke-width="1"/>
        <ellipse cx="19" cy="23" rx="1.8" ry="2.2" fill="#4a148c"/>
        <ellipse cx="29" cy="23" rx="1.8" ry="2.2" fill="#4a148c"/>
        <circle cx="24" cy="27" r="1.5" fill="#ba68c8"/>
        <circle cx="24" cy="36" r="6" fill="#ce93d8" opacity="0.85"/>
        <circle cx="22" cy="34" r="2" fill="#fff" opacity="0.7"/>
      `;
    } else if (charId === 'master_gengyun') {
      // 耕雲先生：儒雅學者、金絲眼鏡、現代米色茶服
      innerGraphic = `
        <ellipse cx="24" cy="24" rx="13" ry="13" fill="#ffe0b2"/>
        <path d="M 12 19 C 14 10, 34 10, 36 19 C 30 14, 18 14, 12 19 Z" fill="#212121"/>
        <circle cx="19" cy="22" r="1.8" fill="#212121"/>
        <circle cx="29" cy="22" r="1.8" fill="#212121"/>
        <rect x="15" y="19" width="8" height="6" rx="2" fill="none" stroke="#fbc02d" stroke-width="1"/>
        <rect x="25" y="19" width="8" height="6" rx="2" fill="none" stroke="#fbc02d" stroke-width="1"/>
        <line x1="23" y1="22" x2="25" y2="22" stroke="#fbc02d" stroke-width="1"/>
        <path d="M 21 28 Q 24 30 27 28" stroke="#333" stroke-width="1.2" fill="none"/>
        <path d="M 13 36 L 24 33 L 35 36 L 36 44 L 12 44 Z" fill="#e0e0e0" stroke="#bdbdbd" stroke-width="0.8"/>
      `;
    } else {
      // 貪狼聚寶狐：赤色小狐、長耳尖尖、金幣
      innerGraphic = `
        <polygon points="12,18 16,6 23,16" fill="#e64a19"/>
        <polygon points="25,16 32,6 36,18" fill="#e64a19"/>
        <circle cx="24" cy="25" r="12" fill="#ff7043"/>
        <ellipse cx="24" cy="28" rx="8" ry="6" fill="#fff"/>
        <circle cx="19" cy="22" r="2" fill="#3e2723"/>
        <circle cx="29" cy="22" r="2" fill="#3e2723"/>
        <circle cx="24" cy="26" r="1.5" fill="#212121"/>
        <circle cx="24" cy="36" r="5" fill="#ffd54f" stroke="#ff8f00" stroke-width="1"/>
        <rect x="22.5" y="34.5" width="3" height="3" fill="#ff8f00"/>
      `;
    }

    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48" width="${s}" height="${s}" style="display:block;">
      <circle cx="24" cy="24" r="22" fill="${c.avatarBg}" stroke="${c.themeColor}" stroke-width="1.5"/>
      ${innerGraphic}
      ${badge}
    </svg>`;
  }

  // 圖片載入失敗改顯示下一個元素（向量版）。CSP 不允許 onerror 屬性，改在 document 以捕獲階段統一處理。
  if (typeof document !== 'undefined' && typeof document.addEventListener === 'function' && !document.__ziweiImgFallback) {
    document.__ziweiImgFallback = true;
    document.addEventListener('error', (e) => {
      const t = e.target;
      if (!t || t.tagName !== 'IMG' || !t.dataset || t.dataset.fallback !== 'next') return;
      t.style.display = 'none';
      if (t.nextElementSibling) t.nextElementSibling.style.display = 'block';
    }, true);
  }

  // ---------------------------------------------------------------- 圖示產生器 (優先使用高畫質 2.5D 生成圖，失敗自動降級至向量 SVG)
  function renderAvatarHtml(charId, state, size) {
    size = size || 44;
    state = state || 'idle';
    const c = CHARACTERS[charId] || CHARACTERS.xiaogeng;
    return `<div class="companion-avatar-wrap" style="width:${size}px; height:${size}px; border-radius:50%; overflow:hidden; display:flex; align-items:center; justify-content:center; background:${c.avatarBg};">
      <img src="images/companions/${charId}_${state}.webp" width="${size}" height="${size}" alt="${c.name}" style="width:100%; height:100%; object-fit:contain; display:block;" data-fallback="next">
      <div class="avatar-svg-fallback" style="display:none; width:100%; height:100%;">${renderAvatarSvg(charId, state, size)}</div>
    </div>`;
  }

  // ---------------------------------------------------------------- 智能錦囊知識庫
  const PALACE_BASE_ADVICE = {
    '命宮': {
      summary: '代表一個人的天生個性底色、思維邏輯與核心價值觀。',
      focus: '先看主星廟旺與五行局，掌握自己的特長，不盲目與他人比較。'
    },
    '兄弟': {
      summary: '代表手足關係、私密好友、資金周轉與現金庫位。',
      focus: '兄弟宮逢吉利於資金流通與同儕互助；逢忌則需注意借貸與財務邊界。'
    },
    '夫妻': {
      summary: '代表感情觀、配偶特徵、親密互動模式與婚姻憧憬。',
      focus: '大耕老師提醒：夫妻宮也是自己對伴侶的投射，看清彼此盲點才能長久相伴。'
    },
    '子女': {
      summary: '代表晚輩、子女緣分、合夥事業初期與個人才華展現。',
      focus: '子女宮亦為桃花與投資合夥之位，逢祿權利於帶團隊與合夥。'
    },
    '財帛': {
      summary: '代表求財管道、用錢態度、現金支配方式與理財模式。',
      focus: '主星決定進財風格，煞星往往是衝動消費與投機風險的提示訊號。'
    },
    '疾厄': {
      summary: '代表先天體質、情緒潛意識累積與身心健康狀態。',
      focus: '此宮與命宮互為表裡，身心壓力往往先在疾厄宮顯現，重在提早保養。'
    },
    '遷移': {
      summary: '代表出外運勢、社交人脈、他人眼中的形象與外在際遇。',
      focus: '遷移沖命宮時，出外變動較大；遷移逢祿馬交馳則利於遠行與拓展。'
    },
    '交友': {
      summary: '代表部屬、客戶、廣大人脈圈與社會群體互動。',
      focus: '又稱僕役宮，逢化忌宜防小人是非；逢吉星則利於經營社群粉絲。'
    },
    '官祿': {
      summary: '代表事業格局、工作專注力、追求成就的方式與學業運。',
      focus: '又稱事業宮，看重主星的執行力與化權化科的專業認可度。'
    },
    '田宅': {
      summary: '代表家庭氛圍、不動產、祖產與個人長期的實質總資產庫。',
      focus: '財帛看現金流，田宅看蓄水庫！此宮逢吉有助於置產守財。'
    },
    '福德': {
      summary: '代表精神世界、內心享受、嗜好偏好與祖德福報。',
      focus: '福德宮影響人生幸福感，化忌常有過度焦慮傾向，宜培養定心嗜好。'
    },
    '父母': {
      summary: '代表父母長輩、長官提攜、公家機關與文書合約事宜。',
      focus: '父母宮逢化權化科利於公職或考運；逢忌宜慎防合約官非與溝通誤解。'
    }
  };

  /** 依據當前角色與宮位狀態生成專屬語氣錦囊 */
  function getPalaceTip(charId, palace, chart, overlay) {
    const c = CHARACTERS[charId] || CHARACTERS.xiaogeng;
    const pName = (palace && palace.name) ? palace.name.replace(/宮$/, '') : '命宮';
    const base = PALACE_BASE_ADVICE[pName] || { summary: '此宮位掌管人生特定面向。', focus: '對照三方四正星曜，綜合判斷。' };

    // 檢查是否有化忌、化祿（優先看本命 sihua 與大限／流年疊盤 sihua，再相容測試直接傳入的「化忌」「化祿」）
    const stars = (palace && palace.stars) || [];
    const natalSihuaVals = palace && palace.sihua ? Object.values(palace.sihua) : [];
    const hasLayerHua = (hua) => {
      if (natalSihuaVals.includes(hua)) return true;
      if (overlay) {
        const decStar = overlay.decade && overlay.decade.sihua && overlay.decade.sihua[hua];
        if (decStar && stars.includes(decStar)) return true;
        const annStar = overlay.annual && overlay.annual.sihua && overlay.annual.sihua[hua];
        if (annStar && stars.includes(annStar)) return true;
      }
      return stars.some((s) => s === '化' + hua || (typeof s === 'string' && s.endsWith('化' + hua)));
    };
    const hasJi = hasLayerHua('忌');
    const hasLu = hasLayerHua('祿');
    const mainStars = stars.filter((s) => ['紫微','天機','太陽','武曲','天同','廉貞','天府','太陰','貪狼','巨門','天相','天梁','七殺','破軍'].includes(s));

    let starSummary = mainStars.length > 0 ? `有「${mainStars.join('、')}」坐守` : '無主星（借對宮看）';

    // 依角色風格量身打造回答
    if (charId === 'xuanjia_turtle') {
      if (hasJi) {
        return `⚠️【阿龜避坑預警】主人注意！${pName}宮逢化忌，代表這方面的執念與考驗增加。大耕老師說：慢下腳步、守住底線、不衝動簽約或動怒，龜龜幫你頂著！`;
      }
      if (hasLu) {
        return `★【阿龜點頭】不錯喔！${pName}宮逢化祿，吉慶有餘！把基礎穩穩扎好，成果自然會留在身邊！`;
      }
      return `🐢【阿龜穩健看盤】點選了【${pName}宮】（${starSummary}）。${base.summary}龜龜建議：${base.focus}先穩扎穩打，好運自然累積。`;
    }

    if (charId === 'golden_crow') {
      if (hasJi) {
        return `⚠️【金烏提醒】注意囉！${pName}宮逢化忌，可能有一陣小逆風。但烏雲遮不住太陽，打起精神仔細應對，金烏替你照亮前路！`;
      }
      if (hasLu) {
        return `★【金烏報喜】太棒了！${pName}宮逢化祿，吉星高照！機遇就在眼前，拿出熱情大膽出擊，收穫會超乎預期喔！`;
      }
      return `🐦【金烏活力播報】這裡是【${pName}宮】！${starSummary}。${base.focus}今天也要充滿元氣，把好運磁場吸引過來！`;
    }

    if (charId === 'wenqu_cat') {
      if (hasJi) {
        return `⚠️【文曲喵警報】喵！${pName}宮有化忌！大耕老師講義翻開：忌隨生年或自化而變，這個宮位的盲點快拿紅筆圈起來，考前重點複習喵～`;
      }
      if (hasLu) {
        return `★【文曲喵點讚】喵嗚！${pName}宮逢化祿！祿代表緣分與輕鬆，這個好格局值得寫進精華筆記裡，給自己蓋個貓爪印章！`;
      }
      return `🐾【文曲喵筆記】本喵翻開講義：【${pName}宮】${starSummary}。${base.summary}考考你，三方四正照會的星曜都記熟了嗎？快把重點記在筆記裡喵～`;
    }

    if (charId === 'moon_rabbit') {
      if (hasJi) {
        return `⚠️【月兔撫慰】輕輕摸摸【${pName}宮】的小波折（化忌）。有時候感到焦慮，只是因為太想把事情做好。別苛責自己，深呼吸，月兔陪伴著你。`;
      }
      if (hasLu) {
        return `★【月兔喜悅】哇！【${pName}宮】逢化祿，心靈暖暖的！好緣分與福氣正在萌芽，帶著溫柔的心情享受這份美好吧！`;
      }
      return `🌙【月兔傾聽】輕輕摸摸【${pName}宮】。${base.summary}有時候感到壓力，只是因為太想把事情做好。別苛責自己，深呼吸，月兔陪伴著你。`;
    }

    if (charId === 'master_gengyun') {
      if (hasJi) {
        return `⚠️【耕雲先生警策】此宮逢化忌，乃因果鏈上的阻力與考驗。算命不是認命，知難而進需有策略，把注意力放在核心基本面，忌也能成鍛鍊之石。`;
      }
      if (hasLu) {
        return `★【耕雲先生賞析】此宮逢化祿，天降甘霖。但切記「祿隨忌走、物極必反」，在順境中廣結善緣、未雨綢繆，方顯智慧。`;
      }
      return `🍵【耕雲先生拆解】我們看【${pName}宮】（${starSummary}）。${base.summary}在因果鏈上：${base.focus}知命是為了改命，策略永遠比焦慮更管用。`;
    }

    if (charId === 'fortune_fox') {
      if (hasJi) {
        return `⚠️【聚寶狐護財】嗅到了風險的氣味！${pName}宮逢化忌，先把錢包抓緊，小心別被甜言蜜語或衝動消費騙走金幣喔！`;
      }
      if (hasLu) {
        return `★【聚寶狐尋寶】哇哈哈！金光閃閃的化祿出現在【${pName}宮】！財氣與貴人正在敲門，敏銳一點，狐狐看好你的眼光！`;
      }
      return `🦊【聚寶狐嗅商機】看過來！【${pName}宮】藏著資源線索！${starSummary}。${base.focus}多往外串聯走動，機會是留給嗅覺敏銳的人的！`;
    }

    // 預設：小耕童子
    if (hasJi) {
      return `⚠️【小耕童子錦囊】主人注意！${pName}宮有化忌星！別擔心，化忌代表功課與盲點，小耕提醒你凡事多看兩遍、沉著以對喔！`;
    }
    if (hasLu) {
      return `★【小耕童子報喜】太棒了！${pName}宮有化祿星吉照！好機會來臨，好好把握今天的順遂喔！`;
    }
    return `📖【小耕童子錦囊】主人點選了【${pName}宮】！${starSummary}。${base.summary}`;
  }

  // ---------------------------------------------------------------- 控制器單例 (Companion Controller)
  class CompanionManager {
    constructor() {
      this.activeId = 'xiaogeng';
      this.enabled = true;
      this.status = 'idle'; // idle, thinking, speaking, alert, happy
      this.tip = '';
      this.mounted = false;
      this.chart = null;
      this.overlay = null;
      this._timer = null;
      this._loadPrefs();
    }

    _loadPrefs() {
      try {
        if (typeof localStorage !== 'undefined') {
          const raw = localStorage.getItem('ziwei.companion');
          if (raw) {
            const data = JSON.parse(raw);
            if (data.activeId && CHARACTERS[data.activeId]) this.activeId = data.activeId;
            if (typeof data.enabled === 'boolean') this.enabled = data.enabled;
          }
        }
      } catch (e) {}
    }

    _savePrefs() {
      try {
        if (typeof localStorage !== 'undefined') {
          localStorage.setItem('ziwei.companion', JSON.stringify({
            activeId: this.activeId,
            enabled: this.enabled
          }));
        }
      } catch (e) {}
    }

    get active() {
      return CHARACTERS[this.activeId] || CHARACTERS.xiaogeng;
    }

    setCompanion(id) {
      if (CHARACTERS[id]) {
        this.stopSpeaking();
        this.activeId = id;
        this.status = 'happy';
        this.tip = `已切換為【${this.active.name}】（${this.active.title}）！\n${this.active.intro}`;
        this._savePrefs();
        this.render();
      }
    }

    toggleEnabled() {
      this.enabled = !this.enabled;
      this._savePrefs();
      this.render();
      return this.enabled;
    }

    /** 依據使用者命盤主星智能推薦最契合的伴侶 */
    recommendCompanion(chart) {
      if (!chart || !chart.palaces || !chart.palaces.length) return 'xiaogeng';
      const idx = (typeof chart.mingIndex === 'number' && chart.palaces[chart.mingIndex]) ? chart.mingIndex : 0;
      const ming = chart.palaces[idx] || {};
      const stars = (ming.stars || []).join('');
      if (stars.includes('文曲') || stars.includes('文昌')) return 'wenqu_cat';
      if (stars.includes('紫微') || stars.includes('廉貞')) return 'master_gengyun';
      if (stars.includes('太陽') || stars.includes('七殺')) return 'golden_crow';
      if (stars.includes('武曲') || stars.includes('天府') || stars.includes('陀羅')) return 'xuanjia_turtle';
      if (stars.includes('太陰') || stars.includes('天同')) return 'moon_rabbit';
      if (stars.includes('貪狼') || stars.includes('破軍')) return 'fortune_fox';
      if (stars.includes('天機') || stars.includes('巨門')) return 'xiaogeng';
      return 'xiaogeng';
    }

    /** 當使用者點擊盤面任一宮位時呼叫 */
    onPalaceTap(palaceIndexOrObj, chart, overlay) {
      if (!this.enabled) return;
      this.chart = chart || this.chart;
      this.overlay = overlay || this.overlay;

      let palace = palaceIndexOrObj;
      if (typeof palaceIndexOrObj === 'number' && this.chart && this.chart.palaces) {
        palace = this.chart.palaces[palaceIndexOrObj];
      }
      this.lastPalaceName = (palace && palace.name) ? palace.name : null;

      const advice = getPalaceTip(this.activeId, palace, this.chart, this.overlay);
      const isAlert = advice.includes('⚠️') || advice.includes('忌') || advice.includes('警');
      const isHappy = advice.includes('★') || advice.includes('祿') || advice.includes('報喜') || advice.includes('喜悅') || advice.includes('點讚');

      this.status = isAlert ? 'alert' : (isHappy ? 'happy' : 'speaking');
      this.tip = advice;
      this.render(true); // 強制展開氣泡
    }

    /** 產生隨機問候或錦囊 */
    randomQuote() {
      const quotes = [
        this.active.idleQuote,
        `大耕老師心法：命盤是人生地圖，知命是為了讓你在岔路口做更好的選擇。`,
        `點選盤面上的十二宮位，${this.active.name}會為你帶來第一時間的宮位錦囊喔！`,
        `四化星（祿、權、科、忌）是命盤的動力引擎，先看哪裡有生年四化！`
      ];
      this.status = 'speaking';
      this.tip = quotes[Math.floor(Math.random() * quotes.length)];
      this.render(true);
    }

    /** 裝載至 DOM (Web PWA) */
    mount() {
      if (typeof document === 'undefined') return;
      if (this.mounted && document.getElementById('companionWidget')) return;

      let container = document.getElementById('companionWidget');
      if (!container) {
        container = document.createElement('div');
        container.id = 'companionWidget';
        document.body.appendChild(container);
      }

      this.mounted = true;
      this.tip = this.tip || this.active.intro;
      this.render();
      this._bindGhostMode();
      this._bindDragAndSnap();
      if (typeof window !== 'undefined' && !this._resizeBound) {
        this._resizeBound = true;
        window.addEventListener('resize', () => {
          const w = document.getElementById('companionWidget');
          if (w) {
            this._clampPosition(w);
            this._updateBubbleDirection(w);
          }
        });
      }
    }

    /** 限制浮動伴侶座標在視窗安全區域內 */
    _clampPosition(widget) {
      if (typeof window === 'undefined' || !widget) return;
      const vw = window.innerWidth || 390;
      const vh = window.innerHeight || 700;
      if (widget.style.bottom) {
        const b = parseFloat(widget.style.bottom);
        if (!Number.isNaN(b)) {
          const clampedB = Math.max(10, Math.min(vh - 72, b));
          widget.style.bottom = clampedB + 'px';
        }
      }
      if (widget.classList.contains('snap-left')) {
        widget.style.right = 'auto';
        widget.style.left = '14px';
      } else if (widget.style.left && widget.style.left !== 'auto') {
        const l = parseFloat(widget.style.left);
        if (!Number.isNaN(l)) {
          widget.style.left = Math.max(10, Math.min(vw - 66, l)) + 'px';
        }
      }
    }

    /** 依目前頭像上方可用空間決定氣泡向上或向下展開 */
    _updateBubbleDirection(widget) {
      if (typeof window === 'undefined' || !widget) return;
      const bubble = widget.querySelector('#companionBubble');
      if (!bubble || !bubble.classList.contains('open')) {
        widget.classList.remove('bubble-below');
        return;
      }
      const btn = widget.querySelector('#companionAvatarBtn') || widget;
      const rect = btn.getBoundingClientRect();
      const vh = window.innerHeight || 700;
      const spaceAbove = rect.top;
      const spaceBelow = vh - rect.bottom;
      if (spaceAbove < 240 && spaceBelow > spaceAbove) {
        widget.classList.add('bubble-below');
      } else {
        widget.classList.remove('bubble-below');
      }
    }

    /** 支援圓形伴侶拖曳與放手自動靠邊磁吸 (Snap to Edge) */
    _bindDragAndSnap() {
      if (typeof document === 'undefined' || this._dragBound) return;
      this._dragBound = true;
      const widget = document.getElementById('companionWidget');
      if (!widget) return;

      let isDragging = false;
      let startX = 0, startY = 0;
      let initRight = 14, initBottom = 76;
      let moved = false;

      const onStart = (e) => {
        const btn = widget.querySelector('#companionAvatarBtn');
        if (!btn || !btn.contains(e.target)) return;

        const touch = e.touches ? e.touches[0] : e;
        startX = touch.clientX;
        startY = touch.clientY;
        moved = false;
        isDragging = true;
        this._hasDragged = false;
        widget.style.transition = 'none';

        const rect = widget.getBoundingClientRect();
        initRight = window.innerWidth - rect.right;
        initBottom = window.innerHeight - rect.bottom;
      };

      const onMove = (e) => {
        if (!isDragging) return;
        const touch = e.touches ? e.touches[0] : e;
        const dx = touch.clientX - startX;
        const dy = touch.clientY - startY;
        if (Math.abs(dx) > 5 || Math.abs(dy) > 5) {
          moved = true;
          this._hasDragged = true;
        }

        const curRight = Math.max(10, Math.min(window.innerWidth - 66, initRight - dx));
        const curBottom = Math.max(10, Math.min(window.innerHeight - 72, initBottom - dy));

        widget.style.left = 'auto';
        widget.style.right = curRight + 'px';
        widget.style.bottom = curBottom + 'px';
      };

      const onEnd = () => {
        if (!isDragging) return;
        isDragging = false;
        if (!moved) return;

        setTimeout(() => { this._hasDragged = false; }, 150);

        const rect = widget.getBoundingClientRect();
        const centerX = rect.left + rect.width / 2;
        const isNearLeft = centerX < window.innerWidth / 2;

        widget.style.transition = 'all 0.28s cubic-bezier(0.18, 0.89, 0.32, 1.28)';
        if (isNearLeft) {
          widget.classList.add('snap-left');
          widget.style.right = 'auto';
          widget.style.left = '14px';
        } else {
          widget.classList.remove('snap-left');
          widget.style.left = 'auto';
          widget.style.right = '14px';
        }
        this._clampPosition(widget);
        this._updateBubbleDirection(widget);
      };

      if (typeof window !== 'undefined' && 'PointerEvent' in window) {
        widget.addEventListener('pointerdown', onStart);
        window.addEventListener('pointermove', onMove);
        window.addEventListener('pointerup', onEnd);
        window.addEventListener('pointercancel', onEnd);
      } else {
        widget.addEventListener('touchstart', onStart, { passive: true });
        window.addEventListener('touchmove', onMove, { passive: true });
        window.addEventListener('touchend', onEnd, { passive: true });
      }
    }

    /** 盤面觸控時自動半透明避讓（幽靈模式） */
    _bindGhostMode() {
      if (typeof document === 'undefined' || this._ghostBound) return;
      this._ghostBound = true;
      const grid = document.getElementById('gridWrap') || document.getElementById('grid');
      if (grid) {
        const handleBoardTouch = () => {
          const widget = document.getElementById('companionWidget');
          if (!widget || widget.style.display === 'none') return;
          const bubble = widget.querySelector('#companionBubble');
          if (bubble && bubble.classList.contains('open')) return;
          widget.style.transition = 'opacity 0.2s ease, transform 0.2s ease';
          widget.style.opacity = '0.22';
          widget.style.transform = 'scale(0.88)';
          if (this._ghostTimer) clearTimeout(this._ghostTimer);
          this._ghostTimer = setTimeout(() => {
            widget.style.opacity = '1';
            widget.style.transform = 'scale(1)';
          }, 1600);
        };
        if (typeof window !== 'undefined' && 'PointerEvent' in window) {
          grid.addEventListener('pointerdown', handleBoardTouch, { passive: true });
        } else {
          grid.addEventListener('touchstart', handleBoardTouch, { passive: true });
        }
        grid.addEventListener('scroll', handleBoardTouch, { passive: true });
      }
    }

    /** 朗讀錦囊文字（Web Speech API，依角色音調調整 pitch 與 rate） */
    speakTip(customText) {
      if (typeof window === 'undefined' || !window.speechSynthesis) return;
      if (window.speechSynthesis.speaking) {
        window.speechSynthesis.cancel();
        return;
      }
      const rawText = (customText || this.tip || '').replace(/<[^>]*>/g, '').trim();
      if (!rawText) return;
      const char = this.active;
      const u = new SpeechSynthesisUtterance(rawText);
      u.lang = 'zh-TW';
      u.rate = char.voiceRate || 1.0;
      u.pitch = char.voicePitch || 1.0;
      window.speechSynthesis.speak(u);
    }

    /** 停止朗讀 */
    stopSpeaking() {
      if (typeof window !== 'undefined' && window.speechSynthesis) {
        window.speechSynthesis.cancel();
      }
    }

    /** 渲染浮動組件 */
    render(forceOpenBubble) {
      if (typeof document === 'undefined') return;
      const widget = document.getElementById('companionWidget');
      if (!widget) return;

      if (!this.enabled) {
        this.stopSpeaking();
        widget.style.display = 'none';
        return;
      }
      widget.style.display = 'block';
      if (forceOpenBubble) {
        if (this._ghostTimer) {
          clearTimeout(this._ghostTimer);
          this._ghostTimer = null;
        }
        widget.style.opacity = '1';
        widget.style.transform = 'scale(1)';
      }

      const char = this.active;
      const avatarHtml = renderAvatarHtml(this.activeId, this.status, 48);

      const bubbleVisibleClass = forceOpenBubble ? 'open' : '';

      widget.innerHTML = `
        <div id="companionBubble" class="companion-bubble ${bubbleVisibleClass}" role="dialog" aria-label="導覽伴侶錦囊">
          <div class="bubble-header" style="border-bottom: 1px solid ${char.themeColor}22;">
            <span class="bubble-title" style="color: ${char.themeColor}; display:flex; align-items:center; gap:6px;">
              <span style="display:inline-block; vertical-align:middle;">${renderAvatarHtml(this.activeId, this.status, 24)}</span>
              <span><strong>${char.name}</strong> · <small>${char.title}</small></span>
            </span>
            <div class="bubble-actions">
              <button type="button" class="bubble-btn-speak" title="語音朗讀錦囊" data-act="speak">🔊</button>
              <button type="button" class="bubble-btn-switch" title="切換伴侶" data-act="switch">換人</button>
              <button type="button" class="bubble-btn-hide" title="隱藏伴侶（可隨時從選單重新開啟）" data-act="hide">隱藏</button>
              <button type="button" class="bubble-btn-close" title="關閉氣泡" data-act="close">✕</button>
            </div>
          </div>
          <div class="bubble-body" id="companionBubbleText">${this.tip.replace(/\n/g, '<br>')}</div>
          <div class="bubble-footer" style="display:flex;justify-content:flex-end;margin-top:8px;padding-top:6px;border-top:1px dashed ${char.themeColor}33;">
            <button type="button" class="bubble-btn-ai" data-act="askAi" title="將當前宮位與星曜格局帶入 AI 助教深入推演">
              <span>✨</span><span>深入請教 AI 助教</span>
            </button>
          </div>
        </div>
        <button type="button" id="companionAvatarBtn" class="companion-avatar-btn" title="${char.name}（點擊查看錦囊・長按切換）" aria-label="${char.name}">
          ${avatarHtml}
        </button>
      `;

      this._clampPosition(widget);
      this._updateBubbleDirection(widget);

      // 綁定事件
      const btn = widget.querySelector('#companionAvatarBtn');
      const bubble = widget.querySelector('#companionBubble');
      const speakBtn = widget.querySelector('[data-act="speak"]');
      const closeBtn = widget.querySelector('[data-act="close"]');
      const switchBtn = widget.querySelector('[data-act="switch"]');
      const hideBtn = widget.querySelector('[data-act="hide"]');
      const askAiBtn = widget.querySelector('[data-act="askAi"]');

      if (btn) {
        btn.onclick = () => {
          if (this._hasDragged) return;
          if (bubble.classList.contains('open')) {
            bubble.classList.remove('open');
            this.status = 'idle';
            this.stopSpeaking();
            this.render();
          } else {
            this.randomQuote();
          }
        };
      }

      if (askAiBtn) {
        askAiBtn.onclick = (e) => {
          e.stopPropagation();
          bubble.classList.remove('open');
          this.status = 'idle';
          this.stopSpeaking();
          const pName = this.lastPalaceName || '命宮';
          const prompt = `請${char.name}結合三師講義，為我深入推演【${pName}】的格局因果、星曜吉凶與破局策略。`;
          if (typeof this.openAi === 'function') {
            this.openAi('gemini', { initialPrompt: prompt });
          }
        };
      }

      if (speakBtn) {
        speakBtn.onclick = (e) => {
          e.stopPropagation();
          this.speakTip();
        };
      }

      if (hideBtn) {
        hideBtn.onclick = (e) => {
          e.stopPropagation();
          this.stopSpeaking();
          this.enabled = false;
          this._savePrefs();
          this.render();
          const hint = document.getElementById('hint');
          if (hint) hint.textContent = '已隱藏導覽伴侶，可由底部選單「我的」或「學習」➔「導覽伴侶工坊」隨時重新開啟。';
        };
      }

      if (closeBtn) {
        closeBtn.onclick = (e) => {
          e.stopPropagation();
          bubble.classList.remove('open');
          this.status = 'idle';
          this.stopSpeaking();
          this.render();
        };
      }

      if (switchBtn) {
        switchBtn.onclick = (e) => {
          e.stopPropagation();
          this.stopSpeaking();
          this.openSwitchModal();
        };
      }
    }

    /** 開啟切換角色對話框 */
    openSwitchModal() {
      if (typeof document === 'undefined') return;
      let modal = document.getElementById('companionModal');
      if (!modal) {
        modal = document.createElement('div');
        modal.id = 'companionModal';
        modal.className = 'companion-modal';
        document.body.appendChild(modal);
      }

      let cardsHtml = '';
      Object.keys(CHARACTERS).forEach((k) => {
        const c = CHARACTERS[k];
        const isCur = c.id === this.activeId;
        const miniAvatar = renderAvatarHtml(c.id, 'idle', 38);
        cardsHtml += `
          <div class="companion-card ${isCur ? 'active' : ''}" data-char="${c.id}" style="border-left: 4px solid ${c.themeColor};">
            <div class="card-avatar">${miniAvatar}</div>
            <div class="card-info">
              <div class="card-head"><strong>${c.name}</strong> <span class="card-tag" style="background:${c.badgeBg}; color:${c.themeColor};">${c.star}</span></div>
              <small class="card-title">${c.title}</small>
              <p class="card-desc">${c.intro}</p>
            </div>
            ${isCur ? '<span class="cur-badge">陪伴中</span>' : '<button type="button" class="select-btn" data-pick="${c.id}">選擇</button>'}
          </div>
        `;
      });

      modal.innerHTML = `
        <div class="modal-backdrop"></div>
        <div class="modal-content">
          <div class="modal-head">
            <h3>🌟 選擇你的命理導覽伴侶</h3>
            <button type="button" class="modal-close" data-act="modal-close">✕</button>
          </div>
          <div class="modal-toggle-bar" style="display:flex;justify-content:space-between;align-items:center;padding:10px 14px;margin:8px 0 10px;background:var(--card-bg,#fff);border:1px solid var(--line);border-radius:10px;">
            <div>
              <div style="font-size:13px;font-weight:600;color:var(--ink);">啟用盤面導覽伴侶懸浮小助手</div>
              <div style="font-size:11px;color:var(--muted);margin-top:2px;">關閉後懸浮球將隱藏，可隨時在此重新開啟</div>
            </div>
            <label style="cursor:pointer;display:inline-flex;align-items:center;">
              <input type="checkbox" id="companionToggleSwitch" ${this.enabled ? 'checked' : ''} style="width:20px;height:20px;cursor:pointer;">
            </label>
          </div>
          <div class="modal-recommend">
            <button type="button" id="btnRecommend" class="recommend-btn">✨ 依目前命盤主星智能推薦</button>
            <button type="button" id="btnRestartTour" class="recommend-btn" style="margin-top:6px;background:#e8f5e9;color:#2e7d32;border:1px solid #a5d6a7;">🎓 體驗小耕童子新手村導覽</button>
          </div>
          <div class="companion-list">${cardsHtml}</div>
        </div>
      `;

      modal.style.display = 'flex';

      const toggleSwitch = modal.querySelector('#companionToggleSwitch');
      if (toggleSwitch) {
        toggleSwitch.onchange = () => {
          this.enabled = toggleSwitch.checked;
          this._savePrefs();
          this.render();
        };
      }

      modal.querySelector('[data-act="modal-close"]').onclick = () => { modal.style.display = 'none'; };
      modal.querySelector('.modal-backdrop').onclick = () => { modal.style.display = 'none'; };

      const recBtn = modal.querySelector('#btnRecommend');
      if (recBtn) {
        recBtn.onclick = () => {
          const recId = this.recommendCompanion(this.chart);
          this.setCompanion(recId);
          modal.style.display = 'none';
        };
      }

      const tourBtn = modal.querySelector('#btnRestartTour');
      if (tourBtn) {
        tourBtn.onclick = () => {
          modal.style.display = 'none';
          this.startOnboardingTour({ force: true });
        };
      }

      modal.querySelectorAll('[data-char]').forEach((el) => {
        el.onclick = () => {
          const cid = el.getAttribute('data-char');
          this.setCompanion(cid);
          modal.style.display = 'none';
        };
      });
    }

    /** 啟動新手村導覽 */
    startOnboardingTour(options = {}) {
      if (typeof window === 'undefined' || typeof document === 'undefined') return;
      const force = !!options.force;
      if (!force && window.localStorage && window.localStorage.getItem('ziwei.onboarded') === '1') {
        return;
      }
      this.currentTourStep = 0;
      this.renderTourStep();
    }

    /** 繪製導覽當前步數 */
    renderTourStep() {
      if (typeof document === 'undefined') return;
      let overlay = document.getElementById('companionTourOverlay');
      if (!overlay) {
        overlay = document.createElement('div');
        overlay.id = 'companionTourOverlay';
        overlay.className = 'companion-tour-overlay';
        document.body.appendChild(overlay);
      }

      const stepIdx = this.currentTourStep;
      if (stepIdx < 0 || stepIdx >= ONBOARDING_STEPS.length) {
        this.closeTour(true);
        return;
      }

      const step = ONBOARDING_STEPS[stepIdx];
      const targetEl = document.querySelector(step.target);
      const rect = targetEl ? targetEl.getBoundingClientRect() : { top: 120, left: 16, width: (typeof window !== 'undefined' ? window.innerWidth : 360) - 32, height: 160 };

      // Spotlight style
      const pad = 6;
      const spotTop = Math.max(0, rect.top - pad);
      const spotLeft = Math.max(0, rect.left - pad);
      const spotWidth = Math.min(typeof window !== 'undefined' ? window.innerWidth : 360, rect.width + pad * 2);
      const spotHeight = Math.min(typeof window !== 'undefined' ? window.innerHeight : 640, rect.height + pad * 2);

      const char = CHARACTERS.xiaogeng;
      const avatarHtml = renderAvatarHtml('xiaogeng', step.charState || 'speaking', 48);

      overlay.innerHTML = `
        <div class="companion-tour-spotlight" style="top:${spotTop}px;left:${spotLeft}px;width:${spotWidth}px;height:${spotHeight}px;"></div>
        <div class="companion-tour-dialog" style="--comp-theme:${char.themeColor};">
          <div class="tour-dialog-header">
            <div class="tour-avatar">${avatarHtml}</div>
            <div class="tour-header-meta">
              <span class="tour-badge">🎓 小耕導覽 · 第 ${stepIdx + 1} / ${ONBOARDING_STEPS.length} 步</span>
              <h4 class="tour-title">${step.title}</h4>
            </div>
          </div>
          <div class="tour-body">${step.content}</div>
          <div class="tour-actions">
            <button type="button" class="tour-btn-skip" data-act="tour-skip">跳過導覽</button>
            <div class="tour-action-group">
              ${stepIdx > 0 ? '<button type="button" class="tour-btn-prev" data-act="tour-prev">上一步</button>' : ''}
              <button type="button" class="tour-btn-next" data-act="tour-next">${step.buttonText || (stepIdx === ONBOARDING_STEPS.length - 1 ? '完成探索' : '下一步')}</button>
            </div>
          </div>
        </div>
      `;

      overlay.style.display = 'block';

      if (targetEl && targetEl.scrollIntoView) {
        targetEl.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
      }

      overlay.querySelector('[data-act="tour-skip"]').onclick = () => this.closeTour(true);
      const prevBtn = overlay.querySelector('[data-act="tour-prev"]');
      if (prevBtn) {
        prevBtn.onclick = () => {
          this.currentTourStep--;
          this.renderTourStep();
        };
      }
      const nextBtn = overlay.querySelector('[data-act="tour-next"]');
      if (nextBtn) {
        nextBtn.onclick = () => {
          if (this.currentTourStep < ONBOARDING_STEPS.length - 1) {
            this.currentTourStep++;
            this.renderTourStep();
          } else {
            this.closeTour(true);
          }
        };
      }
    }

    /** 關閉導覽 */
    closeTour(markDone = true) {
      if (typeof document === 'undefined') return;
      const overlay = document.getElementById('companionTourOverlay');
      if (overlay) {
        overlay.style.display = 'none';
      }
      if (markDone && typeof window !== 'undefined' && window.localStorage) {
        try { window.localStorage.setItem('ziwei.onboarded', '1'); } catch (e) {}
      }
    }

    /** 重設並啟動導覽 */
    resetOnboardingTour() {
      if (typeof window !== 'undefined' && window.localStorage) {
        try { window.localStorage.removeItem('ziwei.onboarded'); } catch (e) {}
      }
      this.startOnboardingTour({ force: true });
    }
  }

  const instance = new CompanionManager();
  instance.CHARACTERS = CHARACTERS;
  instance.ONBOARDING_STEPS = ONBOARDING_STEPS;
  instance.renderAvatarSvg = renderAvatarSvg;
  instance.renderAvatarHtml = renderAvatarHtml;
  instance.getPalaceTip = getPalaceTip;

  return instance;
});
