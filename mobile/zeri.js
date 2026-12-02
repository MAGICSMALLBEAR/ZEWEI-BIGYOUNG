// mobile/zeri.js - 擇日：依個人命盤替指定事項挑流日與流時
// 與 flutter_app/lib/zeri.dart 逐條對應（zeri_test.mjs 以 app/fixtures/zeri.json 對跑）。
// 評分：流日（流時）化祿入 +3、化權／化科入 +2、化忌入 −4、化忌沖 −3；日祿 +1、羊陀 −1；主宮加倍。
(function (root) {
  'use strict';
  /** 顯示用宮名（顯示設定的宮名切換；prefs.js 未載入時照原名） */
  const pn = (n) => { const P = globalThis.ZiweiPrefs; return P ? P.pn(n) : n; };
  const Z = (typeof module !== 'undefined' && module.exports) ? require('./ziwei.js') : root.Ziwei;

  const EVENTS = [
    { key: "contract", label: "簽約／投資", palaces: ["財帛", "官祿", "命宮"], note: "看流日財帛、官祿：錢與事業有祿權科、沒有忌沖為佳。" },
    { key: "job", label: "求職／面試", palaces: ["官祿", "命宮", "遷移"], note: "看流日官祿與命遷：表現受肯定、出外順利。" },
    { key: "exam", label: "考試／發表", palaces: ["官祿", "父母", "命宮"], note: "官祿為學業、父母為文書與考官，科權最利。" },
    { key: "money", label: "求財／收款", palaces: ["財帛", "田宅", "命宮"], note: "財帛進財、田宅為財庫，化祿入最佳。" },
    { key: "open", label: "開業／開工", palaces: ["官祿", "財帛", "田宅"], note: "事業、財源與店面（田宅）同看。" },
    { key: "move", label: "搬家／入宅", palaces: ["田宅", "命宮", "疾厄"], note: "田宅為家宅、疾厄為身體與住得舒不舒服。" },
    { key: "love", label: "約會／告白／求婚", palaces: ["夫妻", "命宮", "福德"], note: "夫妻為對象、福德為心情與享受。" },
    { key: "travel", label: "出行／旅遊", palaces: ["遷移", "命宮", "疾厄"], note: "遷移為外出、疾厄為身體平安。" },
    { key: "medical", label: "就醫／手術", palaces: ["疾厄", "命宮", "父母"], note: "疾厄為身體；忌入、忌沖疾厄的日子盡量避開。" }
  ];
  const EVENT_BY_KEY = Object.fromEntries(EVENTS.map((e) => [e.key, e]));
  const HUA_SCORE = { '祿': 3, '權': 2, '科': 2, '忌': -4 };
  const JI_CLASH = -3;

  const grade = (s) => (s >= 6 ? '大吉' : s >= 2 ? '吉' : s > -2 ? '平' : '凶');
  const two = (v) => String(v).padStart(2, '0');
  const hourText = (hz) => Z.ZHI[hz] + '時（' + two((hz * 2 + 23) % 24) + '–' + two((hz * 2 + 1) % 24) + '）';
  const starIndex = (c, star) => c.palaces.findIndex((p) => p.stars.includes(star));

  /** 某一層（流日或流時）對事項的 [分數, 理由] */
  function score(chart, p, ev) {
    let total = 0;
    const reasons = [];
    ev.palaces.forEach((name, k) => {
      const w = k === 0 ? 2 : 1;
      const i = Number(Object.keys(p.names).find((x) => p.names[x] === name));
      const where = p.kind + pn(name) + '（本命' + pn(chart.palaces[i].name) + '）';
      for (const hua of ['祿', '權', '科', '忌']) {
        const star = p.sihua[hua];
        const at = starIndex(chart, star);
        if (at === i) {
          const v = HUA_SCORE[hua] * w;
          total += v;
          reasons.push(where + '：' + star + '化' + hua + '入 ' + (v > 0 ? '+' : '') + v);
          const b = (chart.palaces[i].brightness && chart.palaces[i].brightness[star]) || '';
          if (hua !== '忌' && (b === '廟' || b === '旺')) {
            total += 1;
            reasons.push(where + '：' + star + b + '助旺 +1');
          } else if (hua !== '忌' && b === '陷') {
            total -= 1;
            reasons.push(where + '：' + star + '陷減力 -1');
          } else if (hua === '忌' && (b === '陷' || b === '不' || b === '閒')) {
            total -= 1;
            reasons.push(where + '：' + star + b + '化忌加重 -1');
          }
          const wxRel = Z.wuxingRelation(star, i).label;
          if (hua !== '忌' && wxRel === '宮生星') {
            total += 1;
            reasons.push(where + '：五行宮生' + star + ' +1');
          } else if (wxRel === '宮剋星') {
            total -= 1;
            reasons.push(where + '：五行宮剋' + star + ' -1');
          }
        } else if (hua === '忌' && at === (i + 6) % 12) {
          const v = JI_CLASH * w;
          total += v;
          reasons.push(where + '：' + star + '化忌沖 ' + v);
        }
      }
      for (const [key, at] of Object.entries(p.stars)) {
        if (at !== i) continue;
        const v = (key.endsWith('祿') ? 1 : -1) * w;
        total += v;
        reasons.push(where + '：' + key + '入 ' + (v > 0 ? '+' : '') + v);
      }
    });
    return [total, reasons];
  }

  function birthDayGz(chart) {
    const bs = chart.birthSolar;
    const bh = Number(String(chart.birthTime || '0:0').split(':')[0]);
    const lateDay = (chart.school && chart.school.lateZi === '隔日' && bh === 23) ? 1 : 0;
    const gz = Z.dayGanzhiIndex(Z.jdFromYmd(bs.y, bs.m, bs.d) + lateDay);
    return [gz % 10, gz % 12];
  }

  function applyAdvancedZeri(chart, lunar, dp, ev, baseScore, baseReasons) {
    let s = baseScore;
    const reasons = baseReasons.slice();
    const dayZhi = dp.zhi, dayGan = dp.gan, yz = chart.yearZhi;
    if (dayZhi === Z.opposite(yz)) {
      s -= 3;
      reasons.push('避沖：當日' + Z.ZHI[dayZhi] + '沖命主生年生肖' + Z.ZHI[yz] + '（歲破日忌大事） -3');
    } else if (Z.anhe(yz) === dayZhi) {
      s += 1;
      reasons.push('合太歲：當日' + Z.ZHI[dayZhi] + '與生年' + Z.ZHI[yz] + '六合 +1');
    } else if (Z.sanhe(yz).includes(dayZhi)) {
      s += 1;
      reasons.push('三合日：當日' + Z.ZHI[dayZhi] + '與生年' + Z.ZHI[yz] + '三合 +1');
    }

    if (chart.birthSolar) {
      const [bGan, bZhi] = birthDayGz(chart);
      if (dayZhi === Z.opposite(bZhi)) {
        if (Math.abs(bGan - dayGan) === 6) {
          s -= 4;
          reasons.push('避沖：當日天剋地沖出生日柱（' + Z.GAN[bGan] + Z.ZHI[bZhi] + '） -4');
        } else {
          s -= 2;
          reasons.push('避沖：當日' + Z.ZHI[dayZhi] + '沖出生日支' + Z.ZHI[bZhi] + ' -2');
        }
      } else if (Z.anhe(bZhi) === dayZhi) {
        s += 1;
        reasons.push('日柱六合：當日' + Z.ZHI[dayZhi] + '與出生日支' + Z.ZHI[bZhi] + '六合 +1');
      }
    }

    const mainIdx = Number(Object.keys(dp.names).find((x) => dp.names[x] === ev.palaces[0]));
    const mainLabel = pn(ev.palaces[0]);
    const age = lunar.year - chart.lunar.year + 1;
    const layers = [];
    if (chart.palaces.some((p) => p.decade && age >= p.decade[0] && age <= p.decade[1])) {
      layers.push(Z.decadeOf(chart, age));
    }
    layers.push(Z.yearPeriod(chart, lunar.year));
    layers.forEach((layer) => {
      for (const hua of ['祿', '權', '科', '忌']) {
        const star = layer.sihua[hua];
        const at = starIndex(chart, star);
        if (at === mainIdx) {
          if (hua === '祿') {
            s += 2;
            reasons.push(layer.kind + '連動：' + star + '化祿護持流日' + mainLabel + ' +2');
          } else if (hua === '權' || hua === '科') {
            s += 1;
            reasons.push(layer.kind + '連動：' + star + '化' + hua + '照應流日' + mainLabel + ' +1');
          } else {
            s -= 2;
            reasons.push(layer.kind + '警示：' + star + '化忌入流日' + mainLabel + ' -2');
          }
        } else if (hua === '忌' && at === Z.opposite(mainIdx)) {
          s -= 2;
          reasons.push(layer.kind + '警示：' + star + '化忌沖流日' + mainLabel + ' -2');
        }
      }
    });
    return [s, reasons];
  }

  /** 某國曆日的擇日結果 */
  function day(chart, eventKey, y, m, d, opts) {
    const ev = EVENT_BY_KEY[eventKey];
    const lunar = Z.toLunar({ y, m, d });
    const dp = Z.dayPeriod(chart, lunar.year, lunar.month, lunar.day, lunar.isLeap).period;
    let [s, reasons] = score(chart, dp, ev);
    if (opts && opts.advanced) {
      [s, reasons] = applyAdvancedZeri(chart, lunar, dp, ev, s, reasons);
    }
    const hours = [];
    for (let hz = 0; hz < 12; hz++) {
      const [hs, hr] = score(chart, Z.hourPeriod(chart, dp, hz), ev);
      hours.push({ hourZhi: hz, score: hs, reasons: hr, hourText: hourText(hz) });
    }
    hours.sort((a, b) => (a.score !== b.score ? b.score - a.score : a.hourZhi - b.hourZhi));
    return {
      y, m, d, lunar, period: dp, score: s, grade: grade(s), reasons, hours,
      dateText: y + '-' + two(m) + '-' + two(d),
      bestHours: hours.filter((h) => h.score > 0).slice(0, 3),
    };
  }

  /** 自 y-m-d 起連續 days 天（依日期排序） */
  function range(chart, eventKey, y, m, d, days, opts) {
    const out = [];
    const t0 = Date.UTC(y, m - 1, d);
    for (let k = 0; k < days; k++) {
      const t = new Date(t0 + k * 86400000);
      out.push(day(chart, eventKey, t.getUTCFullYear(), t.getUTCMonth() + 1, t.getUTCDate(), opts));
    }
    return out;
  }

  /** 依分數挑前 n 名（同分取較早） */
  const best = (days, n) => days.slice().sort((a, b) => (a.score !== b.score ? b.score - a.score :
    (a.dateText < b.dateText ? -1 : a.dateText > b.dateText ? 1 : 0))).slice(0, n || 10);
  /** 最該避開的 n 天（分數為負） */
  const worst = (days, n) => days.slice().sort((a, b) => (a.score !== b.score ? a.score - b.score :
    (a.dateText < b.dateText ? -1 : a.dateText > b.dateText ? 1 : 0))).slice(0, n || 5).filter((x) => x.score < 0);

  const api = { EVENTS, EVENT_BY_KEY, HUA_SCORE, JI_CLASH, grade, hourText, score, day, range, best, worst };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.Zeri = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
