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
  function dstStatus(c, region) {
    const d = [c.y, c.m, c.d];
    if (region === '台灣' && cmp(d, [1945, 9, 21]) < 0) return 'utc9';
    if ((DST[region] || []).some(([a, b]) => cmp(a, d) <= 0 && cmp(d, b) < 0)) return 'dst';
    if (region === '中國' && cmp([1988, 4, 10], d) <= 0 && cmp(d, [1988, 4, 17]) < 0) return 'cn_1988_edge';
    return '';
  }
  function dstRegionForZone(zone) {
    if (zone === 'Asia/Taipei') return '台灣';
    if (['Asia/Shanghai', 'Asia/Urumqi', 'Asia/Chongqing', 'Asia/Harbin', 'Asia/Kashgar'].includes(zone)) return '中國';
    return '';
  }
  function dstPrompt(clock, region, dstOverride) {
    const status = dstStatus(clock, region);
    if (status === 'dst') {
      if (dstOverride === false) {
        return { extraHint: '已略過夏令時（未扣 1 小時）', buttonLabel: '恢復自動夏令時', nextDst: null };
      }
      return { extraHint: '長輩／醫院口述若未撥鐘可改不扣除', buttonLabel: '當作未實施夏令時', nextDst: false };
    }
    if (status === 'cn_1988_edge') {
      if (dstOverride === true) {
        return { extraHint: '已按 1988/4/10 起算夏令時（−1 小時）', buttonLabel: '恢復 4/17 起算（自動）', nextDst: null };
      }
      return {
        extraHint: '⚠ 1988/4/10–16 中國部分軟體自 4/10 起算夏令時（本程式依 IANA 4/17 起算）',
        buttonLabel: '改按 4/10 夏令時（−1h）',
        nextDst: true,
      };
    }
    return null;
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

  /** 真太陽時校正步驟（N8；同 extra.dart trueSolarSteps）。c 鐘錶時間 {y,m,d,h,mi}，r 為 trueSolar 結果；
   *  經度校正以當地時區的標準經線為準（UTC+8＝東經 120°），與時區差＋經度差合計相同 */
  function trueSolarSteps(c, longitude, r, place) {
    const two = (n) => String(n).padStart(2, '0');
    const f = (v) => (v >= 0 ? '+' : '−') + Math.abs(v).toFixed(1);
    const hm = (t) => two(t.h) + ':' + two(t.mi);
    const deg = (d) => (d >= 0 ? '東' : '西') + '經 ' + Math.abs(d).toFixed(2) + '°';
    const off = 8 - r.dstMin / 60;
    const m = Math.round(off * 60), a = Math.abs(m);
    const zone = 'UTC' + (m >= 0 ? '+' : '−') + Math.floor(a / 60) + (a % 60 === 0 ? '' : ':' + two(a % 60));
    const meridian = off * 15;
    const lonFix = r.dstMin + r.lonMin;
    const diff = longitude - meridian;
    const ZHI = '子丑寅卯辰巳午未申酉戌亥';
    const hourZhi = (t) => ZHI[Math.floor((t.h + 1) / 2) % 12] + '時';
    const total = lonFix + r.eotMin;
    const t = r.true;
    const day = t.d !== c.d ? '（' + t.m + '/' + t.d + '）' : '';
    return [
      '出生地鐘錶時間：' + c.y + '-' + two(c.m) + '-' + two(c.d) + ' ' + hm(c) + (place ? '（' + place + '）' : '') + '，當地時區 ' + zone + '（已含當年日光節約或歷史時區）',
      '經度校正：' + zone + ' 的標準經線是' + deg(meridian) + '，出生地' + deg(longitude) + '，偏' + (diff >= 0 ? '東' : '西') + ' ' + Math.abs(diff).toFixed(2) + '°，每度 4 分 → ' + f(lonFix) + ' 分',
      '均時差：地球軌道與地軸傾斜讓當天太陽比平均時間' + (r.eotMin >= 0 ? '快' : '慢') + ' ' + Math.abs(r.eotMin).toFixed(1) + ' 分 → ' + f(r.eotMin) + ' 分',
      '合計 ' + f(total) + ' 分：真太陽時 ' + hm(t) + day + '，屬' + hourZhi(t) +
        (hourZhi(t) === hourZhi(c) ? '（與鐘錶時間同一時辰）' : '（鐘錶時間是' + hourZhi(c) + '，校正後換了時辰）'),
    ];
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

    const TYPE_PALACES = {
      partner: new Set(['命宮', '夫妻', '子女']),
      business: new Set(['命宮', '財帛', '官祿', '田宅', '福德']),
      boss: new Set(['官祿', '父母']),
      colleague: new Set(['交友', '官祿']),
      friend: new Set(['交友', '遷移']),
      sibling: new Set(['兄弟', '田宅']),
      child: new Set(['子女', '田宅']),
      parent: new Set(['父母', '命宮']),
    };

    function scoreDirectionalSynastry(s, type) {
      let score = 62;
      const highlights = [];
      const custom = TYPE_PALACES[type];
      const directSet = custom || CORE_SUIT;
      const goodSet = custom || KEY_GOOD;
      const jiSet = custom || SENSITIVE_JI;
      if (directSet.has(s.palace)) {
        score += 5;
        highlights.push('太歲直入' + s.palace);
      }
      if (s.palace_stars && s.palace_stars.length) score += 3;
      (s.sihua || []).forEach(([hua, star, palace]) => {
        if (!palace) return;
        if (hua === '祿') {
          score += goodSet.has(palace) ? 13 : 8;
          highlights.push('化祿(' + star + ')入' + palace);
        } else if (hua === '權') {
          const d = (custom ? custom.has(palace) : QUAN_SUIT.has(palace)) ? 7 : 4;
          score += d;
          if (d >= 7) highlights.push('化權(' + star + ')入' + palace);
        } else if (hua === '科') {
          score += goodSet.has(palace) ? 9 : 5;
          highlights.push('化科(' + star + ')入' + palace);
        } else if (hua === '忌') {
          score -= jiSet.has(palace) ? 13 : 7;
          highlights.push('化忌(' + star + ')入' + palace);
        }
      });
      const clamped = Math.max(20, Math.min(99, score));
      const tier = clamped >= 80 ? '相生契合' : (clamped >= 68 ? '互補協力' : (clamped >= 55 ? '平順相處' : '磨合留意'));
      return { score: clamped, tier, highlights };
    }

    /** members: [{ id, label, birth: {y,m,d,h,mi}, chart }] */
    function buildGroupMatrix(members, type) {
      const n = members.length;
      const cells = Array.from({ length: n }, () => Array(n).fill(null));
      for (let i = 0; i < n; i++) {
        for (let j = 0; j < n; j++) {
          if (i === j) continue;
          const s = synastry(members[i].chart, members[i].birth, members[j].chart, members[j].birth);
          const ev = scoreDirectionalSynastry(s, type);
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

    const CROSS_FLY_PALACES = ['命宮', '夫妻', '財帛', '官祿', '福德', '交友'];
    const CORE_CROSS_TARGETS = new Set(['命宮', '夫妻', '財帛', '官祿']);
    const WX_CYCLE = '木火土金水';
    // 命宮三方（命、財、官）星系格：17,280 張盤統計只有 7 種主星組合（規劃文件 1.2）；殺破狼、機月同梁見大耕入門班 p70
    const SPL = ['七殺', '破軍', '貪狼'], ZFLWX = ['紫微', '天府', '廉貞', '武曲', '天相'], JYTL = ['天機', '太陰', '天同', '天梁'];
    const SYSTEM_FAMILY = { 殺破狼: '開創型', 紫府廉武相: '經營型', 機月同梁: '穩定型', 巨日: '混合型', 機巨同: '混合型', 日月梁: '混合型' };
    function mingSystem(c) {
      const stars = [];
      [0, 4, 8].forEach((o) => c.palaces[(c.mingIndex + o) % 12].stars.forEach((s) => { if (Z.MAIN_STARS.includes(s) && !stars.includes(s)) stars.push(s); }));
      let name = '其他';
      if (SPL.every((s) => stars.includes(s))) name = '殺破狼';
      else if (stars.every((s) => ZFLWX.includes(s))) name = '紫府廉武相';
      else if (stars.every((s) => JYTL.includes(s))) name = '機月同梁';
      else if (stars.includes('巨門') && stars.includes('太陽')) name = '巨日';
      else if (stars.includes('巨門')) name = '機巨同';
      else if (stars.includes('太陽')) name = '日月梁';
      return { name, family: SYSTEM_FAMILY[name] || '混合型', stars };
    }
    /** 兩人星系格的對照說明 */
    function systemMatch(a, b) {
      if (a.name === b.name) return '同為' + a.name + '，步調與價值觀接近';
      if (a.family === b.family && a.family !== '混合型') return '同為' + a.family + '（' + a.name + '、' + b.name + '），步調與價值觀接近';
      const fs = [a.family, b.family].sort().join();
      if (fs === ['開創型', '穩定型'].sort().join()) return a.name + '配' + b.name + '：一動一靜，互補也容易互相看不慣';
      return a.name + '配' + b.name + '：氣質不同，可以分工';
    }
    const effectiveMingMains = (c) => {
      const own = c.palaces[c.mingIndex].stars.filter((s) => Z.MAIN_STARS.includes(s));
      if (own.length) return [own, false];
      const opp = c.palaces[Z.opposite(c.mingIndex)].stars.filter((s) => Z.MAIN_STARS.includes(s));
      return [opp, true];
    };
    const safeDecadeOf = (chart, age) => {
      const decs = chart.palaces.filter((p) => p.decade).slice().sort((a, b) => a.decade[0] - b.decade[0]);
      const hit = decs.find((p) => age >= p.decade[0] && age <= p.decade[1]);
      return Z.decadeOf(chart, hit ? age : (age < decs[0].decade[0] ? decs[0].decade[0] : decs[decs.length - 1].decade[0]));
    };

    function synastryDeep(me, other, targetYear) {
      const year = targetYear || new Date().getFullYear();
      const crossFly = (src, dst, dirLabel, highlights) => CROSS_FLY_PALACES.map((fromPalace) => {
        const p = src.palaces.find((x) => x.name === fromPalace);
        const ganIdx = Z.GAN.indexOf(p.gan);
        const quad = Z.sihuaQuad(ganIdx, src.school || src.geng);
        const items = HUA.map((hua, i) => {
          const star = quad[i];
          const ti = dst.palaces.findIndex((q) => q.stars.includes(star));
          const toPalace = ti >= 0 ? dst.palaces[ti].name : '';
          const clashPalace = (hua === '忌' && ti >= 0) ? dst.palaces[Z.opposite(ti)].name : '';
          const coreHit = CORE_CROSS_TARGETS.has(toPalace) || (clashPalace && CORE_CROSS_TARGETS.has(clashPalace));
          if (coreHit && (hua === '祿' || hua === '忌')) {
            highlights.push(dirLabel + ' ' + fromPalace + '(' + p.gan + ') 化' + hua + '(' + star + ')→' + toPalace + (clashPalace ? '（沖' + clashPalace + '）' : ''));
          }
          return { hua, star, toPalace, clashPalace };
        });
        return { fromPalace, gan: p.gan, items };
      });

      const aCrossHighlights = [], bCrossHighlights = [];
      const aToB = crossFly(me, other, '我方', aCrossHighlights);
      const bToA = crossFly(other, me, '對方', bCrossHighlights);

      const [meStars, meBorrowed] = effectiveMingMains(me);
      const [otherStars, otherBorrowed] = effectiveMingMains(other);
      const meSys = mingSystem(me), otherSys = mingSystem(other);
      const meGroup = meSys.name, otherGroup = otherSys.name;
      const e1 = meStars.length ? Z.starElement(meStars[0]) : '';
      const e2 = otherStars.length ? Z.starElement(otherStars[0]) : '';
      const i1 = e1 ? WX_CYCLE.indexOf(e1) : -1;
      const i2 = e2 ? WX_CYCLE.indexOf(e2) : -1;
      let wuxingRelation = '中性', bonus = 0;
      if (i1 >= 0 && i2 >= 0) {
        if (i1 === i2) { wuxingRelation = '同氣(' + e1 + ')'; bonus = 5; }
        else if ((i1 + 1) % 5 === i2 || (i2 + 1) % 5 === i1) { wuxingRelation = '五行相生(' + e1 + '・' + e2 + ')'; bonus = 8; }
        else { wuxingRelation = '五行相剋(' + e1 + '・' + e2 + ')'; bonus = -4; }
      }
      const groupDesc = systemMatch(meSys, otherSys);
      const starMatch = { meStars, otherStars, meBorrowed, otherBorrowed, meGroup, otherGroup, wuxingRelation, summary: wuxingRelation + '；' + groupDesc, bonus };

      const decadeSide = (src, dst, otherLabel) => {
        const age = year - src.lunar.year + 1;
        const dec = safeDecadeOf(src, age);
        const crossHits = [];
        HUA.forEach((hua) => {
          const star = dec.sihua[hua];
          const ti = dst.palaces.findIndex((q) => q.stars.includes(star));
          if (ti < 0) return;
          const toP = dst.palaces[ti].name;
          const clash = hua === '忌' ? dst.palaces[Z.opposite(ti)].name : '';
          if (CORE_CROSS_TARGETS.has(toP) || (clash && CORE_CROSS_TARGETS.has(clash)) || hua === '祿' || hua === '忌') {
            crossHits.push('化' + hua + '(' + star + ')→' + otherLabel + toP + (clash ? '沖' + clash : ''));
          }
        });
        return { age, decadeLabel: dec.label, palace: src.palaces[dec.zhi].name, ganZhi: Z.GAN[dec.gan] + Z.ZHI[dec.zhi], crossHits };
      };
      const meDec = decadeSide(me, other, '對方');
      const otherDec = decadeSide(other, me, '我方');
      const decadeNote = meDec.palace === otherDec.palace
        ? year + ' 年雙方同走「本命' + meDec.palace + '」大限，課題與步調高度重疊'
        : year + ' 年我方走' + meDec.palace + '（' + meDec.ganZhi + '）、對方走' + otherDec.palace + '（' + otherDec.ganZhi + '）';

      let netCross = 0;
      [...aToB, ...bToA].forEach((p) => p.items.forEach((it) => {
        if (CORE_CROSS_TARGETS.has(it.toPalace)) {
          if (it.hua === '祿') netCross += 2;
          if (it.hua === '科') netCross += 1;
          if (it.hua === '忌') netCross -= 3;
        }
        if (it.clashPalace && CORE_CROSS_TARGETS.has(it.clashPalace)) netCross -= 2;
      }));
      let composite = 64 + bonus + netCross;
      if (me.birthSolar && other.birthSolar) {
        const s1 = synastry(me, me.birthSolar, other, other.birthSolar);
        const s2 = synastry(other, other.birthSolar, me, me.birthSolar);
        [...s1.sihua, ...s2.sihua].forEach(([hua, , palace]) => {
          if (!CORE_CROSS_TARGETS.has(palace)) return;
          if (hua === '祿') composite += 3;
          if (hua === '科') composite += 2;
          if (hua === '忌') composite -= 4;
        });
      }
      return {
        aToB, bToA, aCrossHighlights, bCrossHighlights, starMatch,
        decadeSync: { year, me: meDec, other: otherDec, note: decadeNote },
        compositeScore: Math.max(20, Math.min(99, composite)),
      };
    }

    const STAR_APPEARANCE = {
      '紫微': ['中高勻稱、體格穩重厚實', '方圓飽滿、神態端重'],
      '天機': ['偏清瘦靈活、手腳修長', '瓜子或長圓清秀、眼神活絡'],
      '太陽': ['中等壯實（廟旺舒展、陷偏單薄）', '方圓紅潤、額頭寬廣有神'],
      '武曲': ['骨架結實精悍、偏實幹型', '方毅輪廓、下頜與眉骨明顯'],
      '天同': ['圓潤豐勻、線條柔和顯幼態', '圓臉和藹、眼神溫和親切'],
      '廉貞': ['修長帶骨感、姿態挺拔', '顴骨立體、眉眼深邃鮮明'],
      '天府': ['豐厚穩實、中高個頭有氣勢', '方圓豐潤、鼻相較挺實'],
      '太陰': ['偏清秀柔勻、膚質多偏白淨', '鵝蛋或瓜子臉、眼神柔和'],
      '貪狼': ['勻稱有曲線、動靜皆帶活力', '五官立體有神、眉眼富魅力'],
      '巨門': ['中等或偏清瘦、體格帶韌性', '下巴線條分明、眼神深沉敏銳'],
      '天相': ['中正修長、舉止儀態端整', '方圓比例均衡、五官端秀'],
      '天梁': ['修長高挑、骨架清朗明顯', '長方清癯、氣質沉著偏成熟'],
      '七殺': ['瘦長或精實、肌肉線條分明', '稜角剛毅、目光銳利直接'],
      '破軍': ['精壯帶衝勁（廟旺厚實、平陷較瘦小）', '骨相鮮明、神色帶果斷感'],
    };

    function inspectCandidateProfile(chart) {
      const byName = (n) => chart.palaces.find((p) => p.name === n);
      const mainsOf = (p) => {
        const own = p.stars.filter((s) => Z.MAIN_STARS.includes(s));
        return own.length ? own : Z.borrowedStars(chart, p.index);
      };
      const mingP = chart.palaces[chart.mingIndex];
      let mains = mingP.stars.filter((s) => Z.MAIN_STARS.includes(s));
      let borrowed = false;
      if (!mains.length) {
        borrowed = true;
        mains = chart.palaces[Z.opposite(chart.mingIndex)].stars.filter((s) => Z.MAIN_STARS.includes(s));
      }
      const lead = mains[0] || '紫微';
      const [build, face] = STAR_APPEARANCE[lead] || ['中等勻稱', '比例平穩'];
      const b = (mingP.brightness && mingP.brightness[lead]) ||
        (chart.palaces[Z.opposite(chart.mingIndex)].brightness && chart.palaces[Z.opposite(chart.mingIndex)].brightness[lead]) || '平';
      const traits = [];
      if (borrowed) traits.push('命宮空宮借遷移主星論外貌');
      if (b === '廟' || b === '旺') traits.push(lead + b + '氣勢足，身材與五官輪廓多偏向舒展鮮明');
      else if (b === '陷' || b === '不' || b === '閒') traits.push(lead + b + '氣韻較內斂，體型多偏精瘦或易顯勞累神情');
      const mSet = new Set(mingP.stars);
      if (['擎羊', '火星', '七殺'].some((s) => mSet.has(s))) traits.push('見剛星煞氣，眉眼銳利、筋骨感明顯');
      if (['紅鸞', '天喜', '天姚', '咸池'].some((s) => mSet.has(s))) traits.push('見桃花輔助，五官較柔和討喜');
      if (['文昌', '文曲', '太陰'].some((s) => mSet.has(s))) traits.push('帶書卷清秀氣質、眼神細膩');
      const starText = (mains.join('、') || '空宮') + (borrowed ? '(借)' : '');

      const bro = byName('兄弟');
      const broSha = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'].filter((s) => bro.stars.includes(s));
      const broJi = Object.values(bro.sihua || {}).includes('忌');
      const siblingsNote = (broSha.length || broJi)
        ? '手足：兄弟見' + [...broSha, ...(broJi ? ['化忌'] : [])].join('、') + '，常見手足較少／年距大或各奔東西少依賴'
        : ['天府', '太陰', '天同', '左輔', '右弼'].some((s) => bro.stars.includes(s))
          ? '手足：兄弟星情穩和（' + mainsOf(bro).join('、') + '），手足緣較厚或同輩互動多'
          : '手足：主星 ' + mainsOf(bro).join('、') + '，手足各具個性或立場易有討論';

      const mar = byName('夫妻');
      const marHard = ['七殺', '破軍', '武曲', '巨門', '天梁', '地空', '地劫'].some((s) => mar.stars.includes(s)) ||
        Object.values(mar.sihua || {}).includes('忌');
      const marSoft = ['貪狼', '天同', '太陰', '紅鸞', '天喜', '天姚'].some((s) => mar.stars.includes(s)) ||
        Object.values(mar.sihua || {}).some((h) => h === '祿' || h === '科');
      const marParts = ['婚姻：夫妻 ' + mainsOf(mar).join('、')];
      if (marHard) marParts.push('伴侶主見強或經歷磨合，常見晚婚較穩');
      if (marSoft && !marHard) marParts.push('感情重互動氛圍與情調，異性緣佳');
      if (chart.shenIndex === mar.index) marParts.push('身宮落夫妻（極重伴侶與婚姻關係）');

      const car = byName('官祿');
      const carMains = mainsOf(car);
      let track = '人文照護、教育設計、醫護美學或穩健幕僚';
      if (carMains.some((s) => ['紫微', '天府', '天相'].includes(s))) track = '管理統籌、行政公職或組織營運';
      else if (carMains.some((s) => ['武曲', '七殺', '破軍'].includes(s))) track = '金融財會、技術實業、軍警工程或開創型業務';
      else if (carMains.some((s) => ['天機', '巨門', '太陽'].includes(s))) track = '企劃顧問、文字溝通、貿易講師或法務研究';
      const moveHint = car.stars.includes('天馬') ? '（官祿天馬：工作易走動出差或異動）' : '';

      return {
        appearance: { mains, borrowed, build, face, traits, summary: '[' + starText + '] 體型：' + build + '；臉型：' + face },
        siblingsNote,
        marriageNote: marParts.join('；'),
        careerNote: '職業：官祿 ' + carMains.join('、') + ' → 傾向' + track + moveHint,
      };
    }

    const RECTIFY_TRAIT_OPTIONS = [
      { id: 'body_lean', category: '外貌與氣質', label: '體型偏清瘦／修長骨感', hint: '命宮主星偏機巨廉相梁殺破（或主星陷弱）' },
      { id: 'body_solid', category: '外貌與氣質', label: '體型偏厚實／圓潤或壯實', hint: '命宮主星偏紫府日（廟旺）武同貪' },
      { id: 'trait_sharp', category: '外貌與氣質', label: '五官立體剛毅／眼神銳利', hint: '命宮見擎羊、火星、七殺、破軍、武曲' },
      { id: 'trait_gentle', category: '外貌與氣質', label: '氣質溫和書卷／外貌柔和討喜', hint: '命宮見昌曲、太陰、天同、紅鸞、天喜、天姚、咸池' },
      { id: 'sib_less', category: '手足與六親', label: '手足較少、年齡差距大或各自獨立', hint: '兄弟宮見六煞或化忌' },
      { id: 'sib_close', category: '手足與六親', label: '手足／同輩緣厚或互動頻繁', hint: '兄弟宮無煞忌且見天府、太陰、天同、左輔、右弼' },
      { id: 'mar_late', category: '婚姻感情', label: '感情主見強、磨合較多或宜晚婚', hint: '夫妻宮見剛星／空劫或化忌' },
      { id: 'mar_warm', category: '婚姻感情', label: '異性緣佳、重互動氛圍與情調', hint: '夫妻宮見桃花／祿科且無剛煞化忌' },
      { id: 'car_manage', category: '職業傾向', label: '管理統籌、行政公職或組織營運', hint: '官祿宮主星見紫微、天府、天相' },
      { id: 'car_tech', category: '職業傾向', label: '金融財會、技術工程、實業或開創業務', hint: '官祿宮主星見武曲、七殺、破軍' },
      { id: 'car_comm', category: '職業傾向', label: '企劃顧問、文字溝通、教學或法務研究', hint: '官祿宮主星見天機、巨門、太陽' },
      { id: 'car_care', category: '職業傾向', label: '人文照護、醫護美學、設計或幕僚', hint: '官祿宮主星見太陰、天同、天梁' },
    ];

    function evaluateTraits(chart, selectedIds) {
      if (!Array.isArray(selectedIds) || !selectedIds.length) return [];
      const byName = (n) => chart.palaces.find((p) => p.name === n);
      const mainsOf = (p) => {
        const own = p.stars.filter((s) => Z.MAIN_STARS.includes(s));
        return own.length ? own : Z.borrowedStars(chart, p.index);
      };
      const mingP = chart.palaces[chart.mingIndex];
      const mingMains = mainsOf(mingP);
      const mingSet = new Set(mingP.stars);
      const lead = mingMains[0] || '';
      const oppP = chart.palaces[Z.opposite(chart.mingIndex)];
      const leadB = lead ? ((mingP.brightness && mingP.brightness[lead]) || (oppP.brightness && oppP.brightness[lead]) || '') : '';

      const bro = byName('兄弟');
      const broShaOrJi = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'].some((s) => bro.stars.includes(s)) ||
        Object.values(bro.sihua || {}).includes('忌');
      const mar = byName('夫妻');
      const marHard = ['七殺', '破軍', '武曲', '巨門', '天梁', '地空', '地劫'].some((s) => mar.stars.includes(s)) ||
        Object.values(mar.sihua || {}).includes('忌');
      const marSoft = ['貪狼', '天同', '太陰', '紅鸞', '天喜', '天姚'].some((s) => mar.stars.includes(s)) ||
        Object.values(mar.sihua || {}).some((h) => h === '祿' || h === '科');
      const carMains = mainsOf(byName('官祿'));

      const byId = Object.fromEntries(RECTIFY_TRAIT_OPTIONS.map((o) => [o.id, o]));
      return selectedIds.map((id) => {
        const opt = byId[id];
        if (!opt) return null;
        let ok = false, detail = '';
        if (id === 'body_lean') {
          ok = mingMains.some((s) => ['天機', '廉貞', '巨門', '天相', '天梁', '七殺', '破軍'].includes(s)) ||
            (lead === '太陽' && (leadB === '陷' || leadB === '不' || leadB === '閒'));
          detail = '命宮主星 ' + (mingMains.join('、') || '空宮') + (leadB ? '（' + leadB + '）' : '');
        } else if (id === 'body_solid') {
          ok = mingMains.some((s) => ['紫微', '天府', '武曲', '天同', '貪狼'].includes(s)) ||
            (lead === '太陽' && leadB !== '陷' && leadB !== '不' && leadB !== '閒');
          detail = '命宮主星 ' + (mingMains.join('、') || '空宮') + (leadB ? '（' + leadB + '）' : '');
        } else if (id === 'trait_sharp') {
          const hits = mingP.stars.filter((s) => ['擎羊', '火星', '七殺', '破軍', '武曲'].includes(s)); // 依命宮星曜順序，同 App
          ok = hits.length > 0;
          detail = ok ? '命宮見 ' + hits.join('、') : '命宮無剛煞剛星';
        } else if (id === 'trait_gentle') {
          const hits = mingP.stars.filter((s) => ['文昌', '文曲', '太陰', '天同', '紅鸞', '天喜', '天姚', '咸池'].includes(s));
          ok = hits.length > 0;
          detail = ok ? '命宮見 ' + hits.join('、') : '命宮未見文星／柔和桃花星';
        } else if (id === 'sib_less') {
          ok = broShaOrJi;
          detail = ok ? '兄弟宮見煞星或化忌' : '兄弟宮未見煞星與化忌';
        } else if (id === 'sib_close') {
          ok = !broShaOrJi && ['天府', '太陰', '天同', '左輔', '右弼'].some((s) => bro.stars.includes(s));
          detail = '兄弟宮 ' + mainsOf(bro).join('、');
        } else if (id === 'mar_late') {
          ok = marHard;
          detail = ok ? '夫妻宮見剛星／空劫或化忌' : '夫妻宮較柔和無剛煞忌';
        } else if (id === 'mar_warm') {
          ok = marSoft && !marHard;
          detail = '夫妻宮 ' + mainsOf(mar).join('、');
        } else if (id === 'car_manage') {
          ok = carMains.some((s) => ['紫微', '天府', '天相'].includes(s));
          detail = '官祿 ' + carMains.join('、');
        } else if (id === 'car_tech') {
          ok = carMains.some((s) => ['武曲', '七殺', '破軍'].includes(s));
          detail = '官祿 ' + carMains.join('、');
        } else if (id === 'car_comm') {
          ok = carMains.some((s) => ['天機', '巨門', '太陽'].includes(s));
          detail = '官祿 ' + carMains.join('、');
        } else if (id === 'car_care') {
          ok = carMains.some((s) => ['太陰', '天同', '天梁'].includes(s));
          detail = '官祿 ' + carMains.join('、');
        }
        return { rule: opt.label, ok, detail };
      }).filter(Boolean);
    }

    return { DST, PLACES, PLACE_ALIASES, placeMatches, equationOfTime, trueSolar, trueSolarSteps, nearHourBoundary, dstStatus, dstRegionForZone, dstPrompt, pillars, synastry, synastryDeep, mingSystem, systemMatch, rectify, inspectCandidateProfile, RECTIFY_TRAIT_OPTIONS, evaluateTraits, scoreDirectionalSynastry, buildGroupMatrix };
  }

  if (typeof module !== 'undefined' && module.exports) module.exports = make;
  else root.ZiweiExtra = make(root.Ziwei);
}(typeof globalThis !== 'undefined' ? globalThis : this));
