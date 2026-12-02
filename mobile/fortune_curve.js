// mobile/fortune_curve.js - 一生大運起伏走勢評估與曲線圖表
// 對應 flutter_app/lib/fortune_curve_engine.dart 與 fortune_curve_ui.dart

(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(require('./ziwei.js'));
  } else {
    root.FortuneCurve = factory(root.Ziwei);
  }
})(typeof self !== 'undefined' ? self : this, function (Z) {
  'use strict';
  /** 顯示用宮名（顯示設定的宮名切換；prefs.js 未載入時照原名） */
  const pn = (n) => { const P = globalThis.ZiweiPrefs; return P ? P.pn(n) : n; };

  function clamp(val, min, max) {
    return Math.max(min, Math.min(max, val));
  }

  function getDecadeKeywordAndAdvice(score, palaceName) {
    if (score >= 78) {
      return {
        keyword: '黃金鼎盛 · 大展鴻圖',
        advice: '大耕老師曰：此十年為一生黃金大運！資源、貴人與魄力俱足，應克服保守心態大膽開拓，建立不可替代之事業版圖！'
      };
    } else if (score >= 65) {
      return {
        keyword: '穩健向上 · 豐衣足食',
        advice: '大耕老師曰：運勢平穩上升，順風順水。重視現金流與家庭積累，多結善緣，穩紮穩打便能收穫碩果。'
      };
    } else if (score >= 50) {
      return {
        keyword: '磨礪積累 · 厚積薄發',
        advice: '大耕老師曰：運勢持平多勞，一分耕耘一分收穫。此階段專注於本業技能深造，不眼高手低，為下一波大運鋪路。'
      };
    } else {
      return {
        keyword: '沉潛防守 · 避坑修身',
        advice: '大耕老師曰：風浪考驗較多之大限！切忌高槓桿借貸或盲目創業，守住老本，以主動進修、運動養生化解煞氣。'
      };
    }
  }

  /**
   * 評估整張命盤的一生大運走勢（大限 + 近10年流年）
   */
  function evaluate(chart) {
    const birthYear = chart.birthY;
    const GAN = Z.ganChars || ['甲', '乙', '丙', '丁', '戊', '己', '庚', '辛', '壬', '癸'];
    const ZHI = Z.zhiChars || ['子', '丑', '寅', '卯', '辰', '巳', '午', '未', '申', '酉', '戌', '亥'];
    const MAIN_STARS = new Set([
      '紫微', '天機', '太陽', '武曲', '天同', '廉貞', '天府', '太陰', '貪狼', '巨門', '天相', '天梁', '七殺', '破軍'
    ]);

    // 1. 取得並排序 12 宮中帶有大限年齡的宮位
    const decadePalaces = chart.palaces
      .filter(p => p.decade != null && p.decade.length === 2)
      .sort((a, b) => a.decade[0] - b.decade[0]);

    const decadePoints = [];

    // 2. 逐一計算各大限評分
    for (let i = 0; i < decadePalaces.length; i++) {
      const p = decadePalaces[i];
      const startAge = p.decade[0];
      const endAge = p.decade[1];
      const midAge = Math.floor((startAge + endAge) / 2);
      const midYear = birthYear + midAge - 1;

      // 大限天干起四化
      const ganIdx = GAN.indexOf(p.gan);
      const sihuaStars = Z.sihuaQuad ? Z.sihuaQuad(ganIdx, chart.school || chart.geng) : ['廉貞', '破軍', '武曲', '太陽'];
      const dLu = sihuaStars[0];
      const dQuan = sihuaStars[1];
      const dKe = sihuaStars[2];
      const dJi = sihuaStars[3];

      // 分析大限三方四正 (命、遷、財、官)
      const mingIdx = p.index;
      const qianIdx = (mingIdx + 6) % 12;
      const caiIdx = (mingIdx + 4) % 12;
      const guanIdx = (mingIdx + 8) % 12;
      const sanfangIndices = [mingIdx, qianIdx, caiIdx, guanIdx];

      let rawScore = 60.0; // 基準分
      const highlights = [];

      sanfangIndices.forEach(idx => {
        const curP = chart.palaces[idx];
        const isMing = idx === mingIdx;
        const isQian = idx === qianIdx;
        const posW = isMing ? 1.0 : 0.6;

        // 主星廟旺利陷與五行生剋（本宮空宮時借對宮主星，權重 0.7）
        let curMains = curP.stars.filter(s => MAIN_STARS.has(s));
        let mainAtten = 1.0;
        if (isMing && curMains.length === 0) {
          curMains = chart.palaces[(idx + 6) % 12].stars.filter(s => MAIN_STARS.has(s));
          mainAtten = 0.7;
        }
        curMains.forEach(s => {
          let b = (curP.brightness && curP.brightness[s]) || '';
          if (!b) {
            const bTable = Z.brightnessTableFor ? Z.brightnessTableFor(chart.school && chart.school.brightnessSchool) : Z.BRIGHTNESS;
            const t = (bTable && bTable[s]) || '';
            const ch = t.charAt(idx);
            if (ch && ch !== '-') b = ch;
          }
          const bw = Z.brightnessScore(b);
          const rel = Z.wuxingRelation(s, idx);
          rawScore += (bw * 0.8 + rel.weight * 0.8) * posW * mainAtten;
          if (isMing) {
            if (bw >= 1.5 && !highlights.includes('主星廟旺')) highlights.push('主星廟旺');
            if (bw <= -1.0 && !highlights.includes('主星落陷')) highlights.push('主星落陷');
            if (rel.label === '宮生星' && !highlights.includes('宮生主星')) highlights.push('宮生主星');
            if (rel.label === '宮剋星' && !highlights.includes('宮剋主星')) highlights.push('宮剋主星');
          }
        });

        // 本命四化
        const smEntries = Object.entries(curP.sihuaMarks || curP.sihua || {});
        const smValues = smEntries.map(e => e[1]);
        if (smValues.includes('祿')) {
          rawScore += isMing ? 6 : 4;
          highlights.push(`${pn(curP.name)}生年祿`);
          smEntries.forEach(([st, mk]) => {
            if (mk === '祿') {
              const b = (curP.brightness && curP.brightness[st]) || '';
              if (b === '廟' || b === '旺') rawScore += 1.2;
              if (b === '陷') rawScore -= 1.0;
            }
          });
        }
        if (smValues.includes('權')) {
          rawScore += isMing ? 4 : 3;
          highlights.push(`${pn(curP.name)}生年權`);
        }
        if (smValues.includes('科')) {
          rawScore += isMing ? 4 : 2;
        }
        if (smValues.includes('忌')) {
          rawScore -= isMing ? 8 : (isQian ? 7 : 4);
          highlights.push(`${pn(curP.name)}生年忌`);
          smEntries.forEach(([st, mk]) => {
            if (mk === '忌') {
              const b = (curP.brightness && curP.brightness[st]) || '';
              if (b === '陷' || b === '不' || b === '閒') rawScore -= 1.5;
            }
          });
        }

        // 大限四化落宮（兼顧星曜廟旺）
        if (curP.stars.includes(dLu)) {
          rawScore += isMing ? 8 : 5;
          highlights.push(`大限化祿(${dLu})`);
          const b = (curP.brightness && curP.brightness[dLu]) || '';
          if (b === '廟' || b === '旺') rawScore += 1.2;
          else if (b === '陷') rawScore -= 1.0;
        }
        if (curP.stars.includes(dQuan)) {
          rawScore += isMing ? 5 : 3;
        }
        if (curP.stars.includes(dKe)) {
          rawScore += isMing ? 4 : 2;
        }
        if (curP.stars.includes(dJi)) {
          rawScore -= isMing ? 10 : (isQian ? 9 : 5);
          highlights.push(`大限化忌(${dJi})`);
          const b = (curP.brightness && curP.brightness[dJi]) || '';
          if (b === '陷' || b === '不' || b === '閒') rawScore -= 1.5;
        }

        // 吉星／煞星加減（含廟旺調幅）
        curP.stars.forEach(s => {
          const sbw = Z.brightnessScore(curP.brightness && curP.brightness[s]);
          if (['左輔', '右弼', '天魁', '天鉞', '祿存'].includes(s)) {
            rawScore += 2.0;
          } else if (['文昌', '文曲'].includes(s)) {
            rawScore += 1.0 + sbw * 0.4;
          } else if (['擎羊', '陀羅'].includes(s)) {
            rawScore -= 3.0 - sbw * 0.35;
          } else if (['火星', '鈴星'].includes(s)) {
            rawScore -= 2.5 - sbw * 0.35;
          } else if (['地空', '地劫'].includes(s)) {
            rawScore -= 2.0;
          }
        });
      });

      const clampedScore = clamp(rawScore, 30.0, 95.0);
      const mainNames = p.stars.filter(s => MAIN_STARS.has(s));
      const stageName = `大限【${pn(p.name)}】${mainNames.length === 0 ? '借星' : mainNames.join('・')}`;
      const ka = getDecadeKeywordAndAdvice(clampedScore, p.name);

      decadePoints.push({
        age: midAge,
        year: midYear,
        label: `${startAge}-${endAge}歲 (${p.gan}${p.zhi})`,
        score: Math.round(clampedScore * 10) / 10,
        stageName: stageName,
        keyword: ka.keyword,
        highlights: highlights.slice(0, 4),
        isPeak: false,
        isTrough: false,
        advice: ka.advice,
        palaceIndex: p.index,
      });
    }

    // 標記波峰（Peak）與波谷（Trough）
    const sortedByScore = [...decadePoints].sort((a, b) => b.score - a.score);
    const best = sortedByScore[0];
    const challenging = sortedByScore[sortedByScore.length - 1];

    decadePoints.forEach(pt => {
      if (pt.label === best.label) pt.isPeak = true;
      if (pt.label === challenging.label) pt.isTrough = true;
    });

    // 3. 計算近 10 年逐年流年微觀走勢（以當前年份前後各 5 年）
    const currentYear = new Date().getFullYear();
    const annualPoints = [];

    for (let yr = currentYear - 3; yr <= currentYear + 6; yr++) {
      const age = yr - birthYear + 1;
      const gzIdx = ((yr - 4) % 10 + 10) % 10;
      const zhiIdx = ((yr - 4) % 12 + 12) % 12;
      const gzStr = `${GAN[gzIdx]}${ZHI[zhiIdx]}`;

      // 流年天干四化
      const aSihua = Z.sihuaQuad ? Z.sihuaQuad(gzIdx, chart.school || chart.geng) : ['廉貞', '破軍', '武曲', '太陽'];
      const aLu = aSihua[0];
      const aJi = aSihua[3];

      // 太歲入卦落宮
      const taiSuiPalace = chart.palaces[zhiIdx];
      let aScore = 58.0;
      const aHighlights = [];

      const tsSummary = Z.palaceStrengthSummary(chart, zhiIdx);
      aScore += tsSummary.score * 0.9;
      if (tsSummary.score >= 2.0) aHighlights.push('得地助旺');
      if (tsSummary.score <= -1.5) aHighlights.push('落陷受剋');

      if (taiSuiPalace.stars.includes(aLu)) {
        aScore += 12;
        aHighlights.push('流年化祿');
        const b = (taiSuiPalace.brightness && taiSuiPalace.brightness[aLu]) || '';
        if (b === '廟' || b === '旺') {
          aScore += 2;
          aHighlights.push('廟旺化祿');
        }
      }
      if (taiSuiPalace.stars.includes(aJi)) {
        aScore -= 14;
        aHighlights.push('流年化忌');
        const b = (taiSuiPalace.brightness && taiSuiPalace.brightness[aJi]) || '';
        if (b === '陷' || b === '不' || b === '閒') {
          aScore -= 2;
          aHighlights.push('落陷化忌');
        }
      }
      const tmValues = Object.values(taiSuiPalace.sihuaMarks || taiSuiPalace.sihua || {});
      if (tmValues.includes('祿')) {
        aScore += 8;
        aHighlights.push('疊本命祿');
      }
      if (tmValues.includes('忌')) {
        aScore -= 10;
        aHighlights.push('疊本命忌');
      }

      const clampedAScore = clamp(aScore, 35.0, 92.0);
      annualPoints.push({
        age: age,
        year: yr,
        label: `${yr}年 (${gzStr})`,
        score: Math.round(clampedAScore * 10) / 10,
        stageName: `流年太歲落【${pn(taiSuiPalace.name)}】`,
        keyword: clampedAScore >= 65 ? '乘風破浪' : (clampedAScore <= 48 ? '沉潛蓄力' : '穩步前行'),
        highlights: aHighlights,
        advice: clampedAScore >= 65
          ? '主動把握新機遇，擴大合作版圖。'
          : (clampedAScore <= 48 ? '保守防守，重視健康與合約細節。' : '平穩發展，厚積薄發。'),
        palaceIndex: zhiIdx,
      });
    }

    const summary = `你的一生運勢大盤在【${best.label}】達到人生能量最頂峰（${best.stageName}，評分 ${best.score} 分），` +
      `利於建立一生事業基業與財富積累；而在【${challenging.label}】處於低谷沉潛期（${challenging.stageName}，評分 ${challenging.score} 分），` +
      `此階段宜守不宜攻，以退為進、修身養性，方能平安度過風浪！`;

    return {
      decadePoints: decadePoints,
      annualPoints: annualPoints,
      bestDecade: best,
      challengingDecade: challenging,
      lifeStrategySummary: summary,
    };
  }

  /**
   * 在 HTML Canvas 上繪製平滑貝茲走勢曲線
   * @param {HTMLCanvasElement} canvas
   * @param {Array} points - decadePoints 或 annualPoints
   * @param {number} activeIndex
   * @param {Function} onSelect
   */
  function renderChart(canvas, points, activeIndex, onSelect) {
    if (!canvas || !points || points.length === 0) return;
    const ctx = canvas.getContext('2d');
    const dpr = window.devicePixelRatio || 1;
    const rect = canvas.getBoundingClientRect();
    const w = rect.width;
    const h = rect.height;

    canvas.width = w * dpr;
    canvas.height = h * dpr;
    ctx.scale(dpr, dpr);

    const padLeft = 45;
    const padRight = 35;
    const padTop = 35;
    const padBottom = 40;
    const chartW = w - padLeft - padRight;
    const chartH = h - padTop - padBottom;

    // 清空背景
    ctx.clearRect(0, 0, w, h);

    // 尋找最高與最低分數做比例縮放
    const minScore = 25;
    const maxScore = 100;

    const coords = points.map((pt, i) => {
      const x = padLeft + (chartW / (points.length - 1)) * i;
      const y = padTop + chartH * (1 - (pt.score - minScore) / (maxScore - minScore));
      return { x, y, pt, i };
    });

    // 繪製背景水平刻度線與數值
    ctx.strokeStyle = 'rgba(128, 128, 128, 0.15)';
    ctx.lineWidth = 1;
    ctx.fillStyle = 'rgba(128, 128, 128, 0.7)';
    ctx.font = '10px -apple-system, sans-serif';
    ctx.textAlign = 'right';
    ctx.textBaseline = 'middle';

    [40, 60, 80].forEach(score => {
      const y = padTop + chartH * (1 - (score - minScore) / (maxScore - minScore));
      ctx.beginPath();
      ctx.moveTo(padLeft, y);
      ctx.lineTo(w - padRight, y);
      ctx.stroke();
      ctx.fillText(score + '分', padLeft - 6, y);
    });

    // 漸層填充面積（Area Gradient）
    const grad = ctx.createLinearGradient(0, padTop, 0, padTop + chartH);
    grad.addColorStop(0, 'rgba(196, 154, 108, 0.35)');
    grad.addColorStop(1, 'rgba(196, 154, 108, 0.02)');

    ctx.beginPath();
    ctx.moveTo(coords[0].x, padTop + chartH);
    ctx.lineTo(coords[0].x, coords[0].y);
    for (let i = 0; i < coords.length - 1; i++) {
      const curr = coords[i];
      const next = coords[i + 1];
      const mx = (curr.x + next.x) / 2;
      ctx.bezierCurveTo(mx, curr.y, mx, next.y, next.x, next.y);
    }
    ctx.lineTo(coords[coords.length - 1].x, padTop + chartH);
    ctx.closePath();
    ctx.fillStyle = grad;
    ctx.fill();

    // 繪製貝茲主曲線
    ctx.beginPath();
    ctx.moveTo(coords[0].x, coords[0].y);
    for (let i = 0; i < coords.length - 1; i++) {
      const curr = coords[i];
      const next = coords[i + 1];
      const mx = (curr.x + next.x) / 2;
      ctx.bezierCurveTo(mx, curr.y, mx, next.y, next.x, next.y);
    }
    ctx.strokeStyle = '#c49a6c';
    ctx.lineWidth = 3;
    ctx.lineCap = 'round';
    ctx.stroke();

    // 繪製資料點與標註
    coords.forEach(({ x, y, pt, i }) => {
      const isActive = i === activeIndex;

      // X 軸標籤
      ctx.fillStyle = isActive ? '#c49a6c' : 'rgba(128, 128, 128, 0.8)';
      ctx.font = isActive ? 'bold 11px -apple-system, sans-serif' : '10px -apple-system, sans-serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'top';

      let shortLabel = pt.label.split(' ')[0];
      ctx.fillText(shortLabel, x, padTop + chartH + 8);

      // 點外圈高亮或特殊圖章
      if (pt.isPeak) {
        ctx.fillStyle = '#ffb300';
        ctx.font = '14px sans-serif';
        ctx.fillText('🏆', x, y - 22);
      } else if (pt.isTrough) {
        ctx.fillStyle = '#d32f2f';
        ctx.font = '14px sans-serif';
        ctx.fillText('🛡️', x, y - 22);
      }

      // 節點圓圈
      ctx.beginPath();
      ctx.arc(x, y, isActive ? 6 : (pt.isPeak || pt.isTrough ? 5 : 3.5), 0, Math.PI * 2);
      ctx.fillStyle = pt.isPeak ? '#ffb300' : (pt.isTrough ? '#e53935' : (isActive ? '#c49a6c' : '#ffffff'));
      ctx.fill();
      ctx.strokeStyle = isActive ? '#8d6e63' : '#c49a6c';
      ctx.lineWidth = 2;
      ctx.stroke();

      // 分數標註（若選中或波峰/波谷）
      if (isActive || pt.isPeak || pt.isTrough) {
        ctx.fillStyle = pt.isPeak ? '#ff9800' : (pt.isTrough ? '#e53935' : '#c49a6c');
        ctx.font = 'bold 11px -apple-system, sans-serif';
        ctx.fillText(`${pt.score}`, x, y - 10);
      }
    });

    // 綁定點擊事件
    canvas.onclick = function (e) {
      const clickRect = canvas.getBoundingClientRect();
      const clickX = e.clientX - clickRect.left;
      let closestIdx = 0;
      let minDis = Infinity;
      coords.forEach(({ x }, i) => {
        const dis = Math.abs(x - clickX);
        if (dis < minDis) {
          minDis = dis;
          closestIdx = i;
        }
      });
      if (typeof onSelect === 'function') {
        onSelect(closestIdx);
      }
    };
  }

  return {
    evaluate: evaluate,
    renderChart: renderChart,
  };
});
