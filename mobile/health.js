// mobile/health.js - 簡少年全息身心健康對照模組
// 對應 flutter_app/lib/health_map_ui.dart
// 依據簡少年《紫微木木》Ch9「人體全息宮位學說」
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(require('./ziwei.js'));
  } else {
    root.HealthMap = factory(root.Ziwei);
  }
})(typeof self !== 'undefined' ? self : this, function (Z) {
  'use strict';
  /** 顯示用宮名（顯示設定的宮名切換；prefs.js 未載入時照原名） */
  const pn = (n) => { const P = globalThis.ZiweiPrefs; return P ? P.pn(n) : n; };

  const BODY_MAPPING = {
    0: {
      part: '生殖泌尿・內分泌',
      organs: '腎臟、膀胱、生殖系統、骨髓、耳部聽力',
      element: '水（坎水）',
      advice: '作息切忌日夜顛倒，多補充水分，避免久坐憋尿；保養腰腎與內分泌平衡。',
    },
    1: {
      part: '右足・肝膽筋絡',
      organs: '肝臟排毒、右下肢腳踝、關節、神經傳導',
      element: '土木（艮土）',
      advice: '少熬夜與生冷飲食，適度拉筋舒展腿部經絡，保持肝膽代謝順暢。',
    },
    2: {
      part: '右膝大腿・關節筋骨',
      organs: '右側膝關節、大腿筋膜、膽經、毛髮指甲',
      element: '木（甲木）',
      advice: '避免劇烈運動造成膝關節扭傷磨損，多注意保暖，避免吹風受寒。',
    },
    3: {
      part: '右下腹・大腸盲腸',
      organs: '腹部右側、盲腸、迴腸、自律神經系統',
      element: '木（乙木）',
      advice: '三餐定時定量，少吃油炸辛辣，放鬆神經以防神經性腸胃不適。',
    },
    4: {
      part: '右胸・右肺呼吸系統',
      organs: '右肺葉、右側肋骨、支氣管、皮膚黏膜',
      element: '土（戊土）',
      advice: '注意空污防護與換季過敏，多做深呼吸擴胸運動，保持呼吸道濕潤。',
    },
    5: {
      part: '頭面咽喉・右上肢',
      organs: '牙齒、咽喉扁桃腺、心血管循環、右上臂肩頸',
      element: '火（丙火）',
      advice: '避免長時間低頭使用手機導致肩頸僵硬，定期口腔健康檢查，少吃燥熱上火食物。',
    },
    6: {
      part: '頭頂大腦・心臟中樞',
      organs: '大腦皮層、百會穴、心臟血液循環、眼睛視力',
      element: '火（丁火）',
      advice: '避免過度用眼與思慮過多，睡前遠離螢幕；血壓與心血管需定期監測。',
    },
    7: {
      part: '左肩頸・脾胃消化',
      organs: '左肩臂、頸椎、脊椎、脾胃中焦吸收',
      element: '土（己土）',
      advice: '注意坐姿與背包重量平衡，脾胃喜溫厭寒，冰品冷飲宜適度節制。',
    },
    8: {
      part: '左胸心肺・骨骼大腸',
      organs: '左肺葉、心臟、氣管、大腸下段、骨質密度',
      element: '金（庚金）',
      advice: '維持適度有氧運動增強心肺功能，適度曬太陽補充鈣質與維他命D。',
    },
    9: {
      part: '左下腹・胃腸骨盆',
      organs: '左側腹部、胃部消化、降結腸、骨盆腔',
      element: '金（辛金）',
      advice: '放慢進食速度細嚼慢嚥，避免胃酸逆流；定期注意下腹骨盆健康。',
    },
    10: {
      part: '腰椎下腹・泌尿排泄',
      organs: '腰部肌肉腰椎、下腹腔、輸尿管、生殖機能',
      element: '土（戊土）',
      advice: '避免搬提重物時姿勢不良扭傷腰部，保持良好作息保護泌尿系統。',
    },
    11: {
      part: '左足・肛門血液循環',
      organs: '左下肢、足部、肛門直腸、淋巴液循環',
      element: '水（壬水）',
      advice: '睡前溫水泡腳促進末梢血液循環，高纖飲食預防排泄不適。',
    },
  };

  const SHA_STARS = new Set(['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '天刑']);

  /** 分析命盤之全息身心健康狀態 */
  function analyzeHealth(chart) {
    if (!chart || !chart.palaces) return null;

    // 找出化忌落宮
    let jiStar = '';
    let jiPalaceIdx = -1;
    // 生年四化中的忌
    for (let i = 0; i < 12; i++) {
      const p = chart.palaces[i];
      for (const star in p.sihua) {
        if (p.sihua[star] === '忌') {
          jiStar = star;
          jiPalaceIdx = i;
          break;
        }
      }
      if (jiPalaceIdx >= 0) break;
    }

    // 找出疾厄宮（命宮逆數 8 或 (mingIndex + 4) % 12 等依排列，Flutter 為 (mingIndex + 7) % 12 或查找名稱為 '疾厄' 的宮位）
    let healthPalaceIdx = chart.palaces.findIndex((p) => p.name === '疾厄');
    if (healthPalaceIdx < 0) healthPalaceIdx = (chart.mingIndex + 7) % 12;
    const healthPalace = chart.palaces[healthPalaceIdx];

    const bodyList = [];
    for (let z = 0; z < 12; z++) {
      const p = chart.palaces[z];
      const mapping = BODY_MAPPING[z];
      const shaStars = p.stars.filter((s) => SHA_STARS.has(s));
      const isJi = (z === jiPalaceIdx);
      const isHealth = (z === healthPalaceIdx);

      bodyList.push({
        zhiIndex: z,
        zhiChar: Z.ZHI[z],
        palaceName: p.name,
        displayPalaceName: pn(p.name),
        part: mapping.part,
        organs: mapping.organs,
        element: mapping.element,
        advice: mapping.advice,
        shaStars,
        isJi,
        isHealth,
      });
    }

    return {
      jiStar,
      jiPalaceIdx,
      healthPalaceIdx,
      healthPalace,
      bodyList,
      disclaimer: '【健康提醒】本分析依據簡少年《紫微木木》Ch9「人體全息宮位學說」整理，作為命理養生與生活習慣之溫馨提醒，非醫療診斷。若有不適請諮詢專業醫師。',
    };
  }

  return {
    BODY_MAPPING,
    analyzeHealth,
  };
});
