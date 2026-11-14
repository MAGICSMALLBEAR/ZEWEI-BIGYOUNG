/* 階段 8：真太陽時、四柱、合盤（太歲入卦）、定盤候選。對應 app/solar_time.py、app/synastry.py。
   瀏覽器：window.ZiweiExtra；node：module.exports（需傳入 Ziwei 引擎）。 */
(function (root) {
  'use strict';

  const DST = {
    '台灣': [[[1946, 5, 15], [1946, 10, 1]], [[1947, 4, 15], [1947, 11, 1]],
      ...[1948, 1949, 1950, 1951].map((y) => [[y, 5, 1], [y, 10, 1]]),
      [[1952, 3, 1], [1952, 11, 1]],
      ...[1953, 1954].map((y) => [[y, 4, 1], [y, 11, 1]]),
      ...[1955, 1956, 1957, 1958, 1959].map((y) => [[y, 4, 1], [y, 10, 1]]),
      ...[1960, 1961].map((y) => [[y, 6, 1], [y, 10, 1]]),
      ...[1974, 1975].map((y) => [[y, 4, 1], [y, 10, 1]]),
      [[1979, 7, 1], [1979, 10, 1]]],
    '中國': [[[1986, 5, 4], [1986, 9, 14]], [[1987, 4, 12], [1987, 9, 13]], [[1988, 4, 17], [1988, 9, 11]],
      [[1989, 4, 16], [1989, 9, 17]], [[1990, 4, 15], [1990, 9, 16]], [[1991, 4, 14], [1991, 9, 15]]],
  };
  const PLACES = {
    '不校正經度（東經120°）': [120.0, ''],
    '基隆': [121.74, '台灣'], '台北': [121.56, '台灣'], '新北': [121.47, '台灣'], '桃園': [121.30, '台灣'],
    '新竹': [120.97, '台灣'], '苗栗': [120.82, '台灣'], '台中': [120.68, '台灣'], '彰化': [120.54, '台灣'],
    '南投': [120.69, '台灣'], '雲林': [120.53, '台灣'], '嘉義': [120.45, '台灣'], '台南': [120.21, '台灣'],
    '高雄': [120.31, '台灣'], '屏東': [120.49, '台灣'], '宜蘭': [121.75, '台灣'], '花蓮': [121.60, '台灣'],
    '台東': [121.15, '台灣'], '澎湖': [119.57, '台灣'], '金門': [118.32, '台灣'], '馬祖': [119.95, '台灣'],
    '香港': [114.17, ''], '澳門': [113.54, ''], '北京': [116.40, '中國'], '上海': [121.47, '中國'],
    '廣州': [113.26, '中國'], '深圳': [114.06, '中國'], '廈門': [118.09, '中國'], '福州': [119.30, '中國'],
    '成都': [104.07, '中國'], '重慶': [106.55, '中國'], '武漢': [114.31, '中國'], '西安': [108.94, '中國'],
    '烏魯木齊': [87.62, '中國'], '新加坡': [103.82, ''], '吉隆坡': [101.69, ''],
  };

  /** 出生地英文（含威妥瑪、舊式拼法）別名，供搜尋英文地名（與 App extra.dart 相同） */
  const PLACE_ALIASES = {
    '基隆': ['Keelung', 'Jilong'],
    '台北': ['Taipei'],
    '新北': ['New Taipei'],
    '桃園': ['Taoyuan'],
    '新竹': ['Hsinchu', 'Xinzhu'],
    '苗栗': ['Miaoli'],
    '台中': ['Taichung', 'Taizhong'],
    '彰化': ['Changhua', 'Zhanghua'],
    '南投': ['Nantou'],
    '雲林': ['Yunlin'],
    '嘉義': ['Chiayi', 'Jiayi'],
    '台南': ['Tainan'],
    '高雄': ['Kaohsiung', 'Gaoxiong'],
    '屏東': ['Pingtung', 'Pingdong'],
    '宜蘭': ['Yilan', 'Ilan'],
    '花蓮': ['Hualien', 'Hualian'],
    '台東': ['Taitung', 'Taidong'],
    '澎湖': ['Penghu', 'Pescadores'],
    '金門': ['Kinmen', 'Quemoy', 'Jinmen'],
    '馬祖': ['Matsu', 'Mazu'],
    '香港': ['Hong Kong', 'HK'],
    '澳門': ['Macau', 'Macao'],
    '北京': ['Beijing', 'Peking'],
    '上海': ['Shanghai'],
    '廣州': ['Guangzhou', 'Canton'],
    '深圳': ['Shenzhen'],
    '廈門': ['Xiamen', 'Amoy'],
    '福州': ['Fuzhou', 'Foochow'],
    '成都': ['Chengdu'],
    '重慶': ['Chongqing', 'Chungking'],
    '武漢': ['Wuhan'],
    '西安': ["Xi'an", 'Xian'],
    '烏魯木齊': ['Urumqi', 'Wulumuqi'],
    '新加坡': ['Singapore'],
    '吉隆坡': ['Kuala Lumpur', 'KL'],
  };
  const REGION_ALIASES = { '台灣': ['Taiwan', 'ROC'], '中國': ['China', 'PRC'] };
  const placeKey = (s) => String(s).toLowerCase().replace(/[\s\-'’·.]/g, '');
  /** 出生地是否符合搜尋字：中文名、英文別名、地區英文名皆可；「Taipei, Taiwan」任一段符合即可 */
  function placeMatches(name, query) {
    const parts = String(query || '').split(/[,，、/]/).map(placeKey).filter(Boolean);
    if (!parts.length) return true;
    const p = PLACES[name];
    const keys = [name, ...(PLACE_ALIASES[name] || []), ...((p && REGION_ALIASES[p[1]]) || [])].map(placeKey);
    return parts.some((q) => keys.some((k) => k.includes(q)));
  }
  const rad = (d) => d * Math.PI / 180;
  const cmp = (a, b) => (a[0] - b[0]) || (a[1] - b[1]) || (a[2] - b[2]);

  /** 均時差（分）；utcMs 為 UTC 毫秒 */
  function equationOfTime(utcMs) {
    const jd = utcMs / 86400000 + 2440587.5;
    const t = (jd - 2451545.0) / 36525.0;
    const l0 = rad(((280.46646 + 36000.76983 * t + 0.0003032 * t * t) % 360 + 360) % 360);
    const m = rad(357.52911 + 35999.05029 * t - 0.0001537 * t * t);
    const e = 0.016708634 - 0.000042037 * t - 0.0000001267 * t * t;
    const y = Math.tan(rad(23.439291 - 0.0130042 * t) / 2) ** 2;
    const eot = y * Math.sin(2 * l0) - 2 * e * Math.sin(m) + 4 * e * y * Math.sin(m) * Math.cos(2 * l0)
      - 0.5 * y * y * Math.sin(4 * l0) - 1.25 * e * e * Math.sin(2 * m);
    return eot * 180 / Math.PI * 4;
  }

  function clockOffsetHours(c, region) {
    const d = [c.y, c.m, c.d];
    if (region === '台灣' && cmp(d, [1945, 9, 21]) < 0) return 9;
    return (DST[region] || []).some(([a, b]) => cmp(a, d) <= 0 && cmp(d, b) < 0) ? 9 : 8;
  }

  /** 鐘錶時間 {y,m,d,h,mi} -> {true:{y,m,d,h,mi}, dstMin, lonMin, eotMin, totalMin}；dst: null 自動 */
  /** offsetHours：已知出生地 UTC 時差（小時）時直接用（離線城市表依 IANA 時區算出），與 App 的 offsetHours 相同 */
  function trueSolar(c, longitude = 120, region = '', dst = null, offsetHours = null) {
    const off = offsetHours != null ? offsetHours : (dst == null ? clockOffsetHours(c, region) : 8 + (dst ? 1 : 0));
    const clockMs = Date.UTC(c.y, c.m - 1, c.d, c.h, c.mi);   // 把鐘錶時間當作 UTC 欄位運算
    const dstMin = -(off - 8) * 60;
    const lonMin = (longitude - 120) * 4;
    const eotMin = equationOfTime(clockMs - off * 3600000);
    const totalMin = dstMin + lonMin + eotMin;
    const t = new Date(Math.floor((clockMs + totalMin * 60000) / 60000) * 60000);   // 取到分，捨去
    return { true: { y: t.getUTCFullYear(), m: t.getUTCMonth() + 1, d: t.getUTCDate(), h: t.getUTCHours(), mi: t.getUTCMinutes() },
             dstMin, lonMin, eotMin, totalMin };
  }

  /** 時辰邊界（01:00、03:00…23:00）前後 margin 分鐘內 */
  function nearHourBoundary(h, mi, margin = 10) {
    const x = h * 60 + mi;
    for (let b = 60; b <= 1380; b += 120) {
      if (Math.abs(x - b) < margin || Math.abs(x + 1440 - b) < margin || Math.abs(x - 1440 - b) < margin) return true;
    }
    return false;
  }

  // ------------------------------------------------------------ 四柱、合盤、定盤
  const WUHU = [2, 4, 6, 8, 0, 2, 4, 6, 8, 0];
  const HUA = ['祿', '權', '科', '忌'];
  const LEVELS = ['年', '月', '日', '時'];
  const DAY0 = Date.UTC(1949, 9, 1);   // 甲子日

  function pillars(chart, birth) {
    const mNo = chart.lunar.month;
    // 晚子時依門派：隔日才把日柱往後一天（與 App、bazi.js 相同）
    const late = birth.h === 23 && (!chart.school || chart.school.lateZi === '隔日') ? 1 : 0;
    const dz = (((Math.round((Date.UTC(birth.y, birth.m - 1, birth.d) - DAY0) / 86400000) + late) % 60) + 60) % 60;
    const day = [dz % 10, dz % 12];
    return [[chart.yearGan, chart.yearZhi],
      [(WUHU[chart.yearGan] + mNo - 1) % 10, (2 + mNo - 1) % 12],
      day,
      [((day[0] % 5) * 2 + chart.hourZhi) % 10, chart.hourZhi]];
  }

  function make(Z) {
    function synastry(me, meBirth, other, otherBirth) {
      const a = pillars(me, meBirth);
      const b = pillars(other, otherBirth);
      let k = [0, 1, 2, 3].find((i) => a[i][0] !== b[i][0] || a[i][1] !== b[i][1]);
      if (k === undefined) k = 3;
      const [gan, zhi] = b[k];
      const palace = me.palaces[zhi];
      const quad = Z.sihuaQuad(gan, me.school || me.geng);
      return {
        level: LEVELS[k], gan: Z.GAN[gan], zhi: Z.ZHI[zhi], palace: palace.name,
        palace_stars: palace.stars.filter((s) => Z.MAIN_STARS.includes(s)),
        sihua: HUA.map((h, i) => {
          const p = me.palaces.find((q) => q.stars.includes(quad[i]));
          return [h, quad[i], p ? p.name : ''];
        }),
      };
    }

    /** opts：庚干字串（舊用法）或門派設定物件 { geng, lateZi, leap, twinOrder } */
    function rectify(y, m, d, gender, opts) {
      const school = typeof opts === 'string' ? { geng: opts } : opts;
      const out = [];
      for (let z = 0; z < 12; z++) {
        const c = Z.chartFromSolar({ y, m, d, h: z * 2, mi: 0 }, gender, school || undefined);
        const by = {};
        c.palaces.forEach((p) => { by[p.name] = p; });
        const mains = (n) => by[n].stars.filter((s) => Z.MAIN_STARS.includes(s));
        out.push({ zhi: Z.ZHI[z], ming: Z.ZHI[c.mingIndex], ming_stars: mains('命宮'),
          shen: c.palaces[c.shenIndex].name, bureau: c.bureau, parents: mains('父母'), siblings: mains('兄弟') });
      }
      return out;
    }

    const KEY_GOOD = new Set(['命宮', '財帛', '官祿', '夫妻', '交友', '遷移', '福德', '田宅']);
    const SENSITIVE_JI = new Set(['命宮', '夫妻', '財帛', '官祿', '交友', '疾厄', '田宅']);
    const CORE_SUIT = new Set(['命宮', '夫妻', '交友', '官祿', '財帛']);
    const QUAN_SUIT = new Set(['官祿', '財帛', '命宮']);

    function scoreDirectionalSynastry(s) {
      let score = 62;
      const highlights = [];
      if (CORE_SUIT.has(s.palace)) {
        score += 5;
        highlights.push('太歲直入' + s.palace);
      }
      if (s.palace_stars && s.palace_stars.length) score += 3;
      (s.sihua || []).forEach(([hua, star, palace]) => {
        if (!palace) return;
        if (hua === '祿') {
          score += KEY_GOOD.has(palace) ? 13 : 8;
          highlights.push('化祿(' + star + ')入' + palace);
        } else if (hua === '權') {
          const d = QUAN_SUIT.has(palace) ? 7 : 4;
          score += d;
          if (d >= 7) highlights.push('化權(' + star + ')入' + palace);
        } else if (hua === '科') {
          score += KEY_GOOD.has(palace) ? 9 : 5;
          highlights.push('化科(' + star + ')入' + palace);
        } else if (hua === '忌') {
          score -= SENSITIVE_JI.has(palace) ? 13 : 7;
          highlights.push('化忌(' + star + ')入' + palace);
        }
      });
      const clamped = Math.max(20, Math.min(99, score));
      const tier = clamped >= 80 ? '相生契合' : (clamped >= 68 ? '互補協力' : (clamped >= 55 ? '平順相處' : '磨合留意'));
      return { score: clamped, tier, highlights };
    }

    /** members: [{ id, label, birth: {y,m,d,h,mi}, chart }] */
    function buildGroupMatrix(members) {
      const n = members.length;
      const cells = Array.from({ length: n }, () => Array(n).fill(null));
      for (let i = 0; i < n; i++) {
        for (let j = 0; j < n; j++) {
          if (i === j) continue;
          const s = synastry(members[i].chart, members[i].birth, members[j].chart, members[j].birth);
          const ev = scoreDirectionalSynastry(s);
          cells[i][j] = {
            from: members[i], to: members[j], synastry: s,
            score: ev.score, tier: ev.tier, highlights: ev.highlights,
          };
        }
      }
      let sum = 0, count = 0, bestPair = null, cautionPair = null;
      for (let i = 0; i < n; i++) {
        for (let j = i + 1; j < n; j++) {
          const mutual = Math.round((cells[i][j].score + cells[j][i].score) / 2);
          sum += mutual;
          count++;
          const pair = { i, j, aToB: cells[i][j], bToA: cells[j][i], mutualScore: mutual };
          if (!bestPair || mutual > bestPair.mutualScore) bestPair = pair;
          if (!cautionPair || mutual < cautionPair.mutualScore) cautionPair = pair;
        }
      }
      return {
        members,
        cells,
        averageScore: count ? Math.round(sum / count) : 0,
        bestPair,
        cautionPair,
      };
    }

    return { DST, PLACES, PLACE_ALIASES, placeMatches, equationOfTime, trueSolar, nearHourBoundary, pillars, synastry, rectify, scoreDirectionalSynastry, buildGroupMatrix };
  }

  if (typeof module !== 'undefined' && module.exports) module.exports = make;
  else root.ZiweiExtra = make(root.Ziwei);
}(typeof globalThis !== 'undefined' ? globalThis : this));
