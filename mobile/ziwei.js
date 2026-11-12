/**
 * 紫微斗數引擎（JavaScript 版）
 * 與 app/ziwei.py、app/lunar.py、app/periods.py 逐條對應，可用 parity test 對跑。
 * 純計算、無外部依賴，瀏覽器與 Node 都可執行。
 */
(function (root) {
  'use strict';
  /** 顯示用宮名（顯示設定的宮名切換；prefs.js 未載入時照原名） */
  const pn = (n) => { const P = globalThis.ZiweiPrefs; return P ? P.pn(n) : n; };

  const GAN = '甲乙丙丁戊己庚辛壬癸';
  const ZHI = '子丑寅卯辰巳午未申酉戌亥';
  const ZI = 0, CHOU = 1, YIN = 2, MAO = 3, CHEN = 4, SI = 5, WU = 6,
        WEI = 7, SHEN = 8, YOU = 9, XU = 10, HAI = 11;

  const PALACE_NAMES = ['命宮', '兄弟', '夫妻', '子女', '財帛', '疾厄',
                        '遷移', '交友', '官祿', '田宅', '福德', '父母'];
  const MAIN_ZIWEI = ['紫微', '天機', '太陽', '武曲', '天同', '廉貞'];
  const MAIN_TIANFU = ['天府', '太陰', '貪狼', '巨門', '天相', '天梁', '七殺', '破軍'];
  const MAIN_STARS = MAIN_ZIWEI.concat(MAIN_TIANFU);

  const NAYIN = ['金', '火', '木', '土', '金', '火', '水', '土', '金', '木',
                 '水', '土', '火', '木', '水', '金', '火', '木', '土', '金',
                 '火', '水', '土', '金', '木', '水', '土', '火', '木', '水'];
  const BUREAU = { '水二局': 2, '木三局': 3, '金四局': 4, '土五局': 5, '火六局': 6 };
  const WUHU = { 0: 2, 5: 2, 1: 4, 6: 4, 2: 6, 7: 6, 3: 8, 8: 8, 4: 0, 9: 0 };
  const SIHUA = {
    0: ['廉貞', '破軍', '武曲', '太陽'], 1: ['天機', '天梁', '紫微', '太陰'],
    2: ['天同', '天機', '文昌', '廉貞'], 3: ['太陰', '天同', '天機', '巨門'],
    4: ['貪狼', '太陰', '右弼', '天機'], 5: ['武曲', '貪狼', '天梁', '文曲'],
    6: ['太陽', '武曲', '天同', '天相'], 7: ['巨門', '太陽', '文曲', '文昌'],
    8: ['天梁', '紫微', '左輔', '武曲'], 9: ['破軍', '巨門', '太陰', '貪狼'],
  };
  const KUIYUE = { 0: [CHOU, WEI], 4: [CHOU, WEI], 6: [CHOU, WEI], 1: [ZI, SHEN],
                   5: [ZI, SHEN], 2: [HAI, YOU], 3: [HAI, YOU], 7: [WU, YIN],
                   8: [MAO, SI], 9: [MAO, SI] };
  const LUCUN = { 0: YIN, 1: MAO, 2: SI, 4: SI, 3: WU, 5: WU, 6: SHEN, 7: YOU, 8: HAI, 9: ZI };
  const TIANMA = { 2: SHEN, 6: SHEN, 10: SHEN, 8: YIN, 0: YIN, 4: YIN,
                   5: HAI, 9: HAI, 1: HAI, 11: SI, 3: SI, 7: SI };
  const HUOXING = { 2: CHOU, 6: CHOU, 10: CHOU, 8: YIN, 0: YIN, 4: YIN,
                    5: MAO, 9: MAO, 1: MAO, 11: YOU, 3: YOU, 7: YOU };
  const LINGXING = { 2: MAO, 6: MAO, 10: MAO, 8: XU, 0: XU, 4: XU,
                     5: XU, 9: XU, 1: XU, 11: XU, 3: XU, 7: XU };
  const XIAOXIAN_START = { 2: CHEN, 6: CHEN, 10: CHEN, 8: XU, 0: XU, 4: XU,
                           5: WEI, 9: WEI, 1: WEI, 11: CHOU, 3: CHOU, 7: CHOU };
  // 庚干四化兩派（見 app/ziwei.py GENG_VARIANTS）；預設依大耕講義用陽武同相
  const GENG_VARIANTS = {
    '陽武同相': ['太陽', '武曲', '天同', '天相'],
    '陽武陰同': ['太陽', '武曲', '太陰', '天同'],
  };
  const DEFAULT_GENG = '陽武同相';
  const sihuaQuad = (gan, geng) => (gan === 6 ? GENG_VARIANTS[geng || DEFAULT_GENG] : SIHUA[gan]);

  // 門派設定（與 Flutter 版 School 相同；預設值＝大耕講義，排出的盤與舊版完全相同）
  const LATE_ZI_OPTIONS = {
    '隔日': '晚子時（23:00 後）日期算隔天（大耕講義）',
    '當日': '晚子時仍用當天日期，時辰同為子時',
  };
  const LEAP_OPTIONS = {
    '本月': '閏月視同本月（例：閏四月＝四月）',
    '下月': '閏月整個月視為下個月',
    '月中': '閏月 1–15 日算本月，16 日起算下個月',
  };
  // 閏月預設「月中」（0.23.0 起，與 iztro 等多數排盤程式相同；教材未規定）
  const DEFAULT_SCHOOL = { geng: DEFAULT_GENG, lateZi: '隔日', leap: '月中' };

  /** 讀設定；不認得的值退回預設 */
  function schoolFrom(opts) {
    const o = opts || {};
    return {
      geng: GENG_VARIANTS[o.geng] ? o.geng : DEFAULT_GENG,
      lateZi: LATE_ZI_OPTIONS[o.lateZi] ? o.lateZi : '隔日',
      leap: LEAP_OPTIONS[o.leap] ? o.leap : '月中',
    };
  }

  /** 依閏月設定取「排盤用的月份」 */
  function effectiveMonth(month, isLeap, day, rule) {
    if (!isLeap) return month;
    const next = month % 12 + 1;
    if (rule === '下月') return next;
    if (rule === '月中') return day >= 16 ? next : month;
    return month;
  }

  // 流曜：流昌流曲依天干；祿羊陀魁鉞依天干；馬鸞喜依地支
  const LIU_CHANG = { 0: SI, 1: WU, 2: SHEN, 3: YOU, 4: SHEN, 5: YOU, 6: HAI, 7: ZI, 8: YIN, 9: MAO };
  const LIU_QU = { 0: YOU, 1: SHEN, 2: WU, 3: SI, 4: WU, 5: SI, 6: MAO, 7: YIN, 8: ZI, 9: HAI };
  const FLOW_STARS = ['祿', '羊', '陀', '魁', '鉞', '昌', '曲', '馬', '鸞', '喜'];

  function flowStars(gan, zhi, prefix) {
    const lu = LUCUN[gan];
    const luan = (MAO - zhi + 12) % 12;
    const pos = { '祿': lu, '羊': (lu + 1) % 12, '陀': (lu + 11) % 12,
                  '魁': KUIYUE[gan][0], '鉞': KUIYUE[gan][1],
                  '昌': LIU_CHANG[gan], '曲': LIU_QU[gan],
                  '馬': TIANMA[zhi], '鸞': luan, '喜': (luan + 6) % 12 };
    const out = {};
    FLOW_STARS.forEach((k) => { out[prefix + k] = pos[k]; });
    return out;
  }

  const LIUHE = { 0: 1, 1: 0, 2: 11, 11: 2, 3: 10, 10: 3, 4: 9, 9: 4, 5: 8, 8: 5, 6: 7, 7: 6 };

  // 雜曜與星曜屬性：與 app/ziwei.py 的 MINOR_STARS / XIANCHI / BRIGHTNESS / STAR_WUXING 相同
  const MINOR_STARS = ['地空', '地劫', '天刑', '天姚', '咸池'];
  const XIANCHI = { 2: MAO, 6: MAO, 10: MAO, 8: YOU, 0: YOU, 4: YOU,
                    5: WU, 9: WU, 1: WU, 11: ZI, 3: ZI, 7: ZI };
  // 第 i 個字＝該星在地支 i（子起）的亮度；'-' 表示不會落在該宮
  const BRIGHTNESS = {
    '紫微': '平廟旺旺得旺廟廟旺旺得旺', '天機': '廟陷得旺利平廟陷得旺利平',
    '太陽': '陷不旺廟旺旺旺得得平不陷', '武曲': '旺廟得利廟平旺廟得利廟平',
    '天同': '旺不利平平廟陷不旺平平廟', '廉貞': '平利廟平利陷平利廟平利陷',
    '天府': '廟廟廟得廟得旺廟得旺廟得', '太陰': '廟廟旺陷陷陷不不利旺旺廟',
    '貪狼': '旺廟平利廟陷旺廟平利廟陷', '巨門': '旺不廟廟陷旺旺不廟廟陷旺',
    '天相': '廟廟廟陷得得廟得廟陷得得', '天梁': '廟旺廟廟廟陷廟旺陷得廟陷',
    '七殺': '旺廟廟旺廟平旺廟廟旺廟平', '破軍': '廟旺得陷旺平廟旺得陷旺平',
    '文昌': '得廟陷利得廟陷利得廟陷利', '文曲': '得廟平旺得廟陷旺得廟陷旺',
    '火星': '陷得廟利陷得廟利陷得廟利', '鈴星': '陷得廟利陷得廟利陷得廟利',
    '擎羊': '陷廟-陷廟-陷廟-陷廟-', '陀羅': '-廟陷-廟陷-廟陷-廟陷',
  };
  const STAR_WUXING = {
    '紫微': '陰土', '天機': '陰木', '太陽': '陽火', '武曲': '陰金',
    '天同': '陽水', '廉貞': '陰火', '天府': '陽土', '太陰': '陰水',
    '貪狼': '陽木', '巨門': '陰水', '天相': '陽水', '天梁': '陽土',
    '七殺': '陽金', '破軍': '陰水',
    '文昌': '陰金', '文曲': '陰水', '左輔': '陽土', '右弼': '陰水',
    '天魁': '陽火', '天鉞': '陰火', '祿存': '陰土', '天馬': '陽火',
    '擎羊': '陽金', '陀羅': '陰金', '火星': '陽火', '鈴星': '陰火',
    '地空': '陰火', '地劫': '陽火',
    '紅鸞': '陰水', '天喜': '陽水', '天姚': '陰水', '天刑': '陽火', '咸池': '陰水',
  };
  const ZHI_WUXING = '水土木木土火火土金金土水';

  // ------------------------------------------------------------ JD / 曆法
  const TZ = 8 / 24;

  function jdFromYmd(y, m, d, hours) {
    let yy = y, mm = m;
    if (mm <= 2) { yy -= 1; mm += 12; }
    const a = Math.floor(yy / 100);
    const b = 2 - a + Math.floor(a / 4);
    return Math.floor(365.25 * (yy + 4716)) + Math.floor(30.6001 * (mm + 1))
      + d + (hours || 0) / 24 + b - 1524.5;
  }

  function dateFromJd(jd) {
    const z = Math.floor(jd + 0.5);
    const f = jd + 0.5 - z;
    const alpha = Math.floor((z - 1867216.25) / 36524.25);
    const a = z + 1 + alpha - Math.floor(alpha / 4);
    const b = a + 1524;
    const c = Math.floor((b - 122.1) / 365.25);
    const d = Math.floor(365.25 * c);
    const e = Math.floor((b - d) / 30.6001);
    const day = b - d - Math.floor(30.6001 * e) + f;
    const month = e < 14 ? e - 1 : e - 13;
    const year = month > 2 ? c - 4716 : c - 4715;
    const di = Math.floor(day);
    const frac = day - di;
    return { y: year, m: month, d: di, hours: frac * 24 };
  }

  const rad = (x) => x * Math.PI / 180;
  const sin = (x) => Math.sin(rad(x));

  function deltaT(year) {
    let t;
    if (year < 1920) { t = year - 1900; return -2.79 + 1.494119 * t - 0.0598939 * t * t + 0.0061966 * t ** 3 - 0.000197 * t ** 4; }
    if (year < 1941) { t = year - 1920; return 21.20 + 0.84493 * t - 0.076100 * t * t + 0.0020936 * t ** 3; }
    if (year < 1961) { t = year - 1950; return 29.07 + 0.407 * t - t * t / 233 + t ** 3 / 2547; }
    if (year < 1986) { t = year - 1975; return 45.45 + 1.067 * t - t * t / 260 - t ** 3 / 718; }
    if (year < 2005) {
      t = year - 2000;
      return 63.86 + 0.3345 * t - 0.060374 * t * t + 0.0017275 * t ** 3
        + 0.000651814 * t ** 4 + 0.00002373599 * t ** 5;
    }
    if (year < 2050) { t = year - 2000; return 62.92 + 0.32217 * t + 0.005589 * t * t; }
    const u = (year - 1820) / 100;
    return -20 + 32 * u * u - 0.5628 * (2150 - year);
  }

  function newMoonJde(k) {
    const t = k / 1236.85;
    let jde = 2451550.09766 + 29.530588861 * k + 0.00015437 * t * t
      - 0.000000150 * t ** 3 + 0.00000000073 * t ** 4;
    const e = 1 - 0.002516 * t - 0.0000074 * t * t;
    const m = 2.5534 + 29.10535670 * k - 0.0000014 * t * t - 0.00000011 * t ** 3;
    const mp = 201.5643 + 385.81693528 * k + 0.0107582 * t * t
      + 0.00001238 * t ** 3 - 0.000000058 * t ** 4;
    const f = 160.7108 + 390.67050284 * k - 0.0016118 * t * t
      - 0.00000227 * t ** 3 + 0.000000011 * t ** 4;
    const om = 124.7746 - 1.56375588 * k + 0.0020672 * t * t + 0.00000215 * t ** 3;

    const corr = -0.40720 * sin(mp) + 0.17241 * e * sin(m)
      + 0.01608 * sin(2 * mp) + 0.01039 * sin(2 * f)
      + 0.00739 * e * sin(mp - m) - 0.00514 * e * sin(mp + m)
      + 0.00208 * e * e * sin(2 * m) - 0.00111 * sin(mp - 2 * f)
      - 0.00057 * sin(mp + 2 * f) + 0.00056 * e * sin(2 * mp + m)
      - 0.00042 * sin(3 * mp) + 0.00042 * e * sin(m + 2 * f)
      + 0.00038 * e * sin(m - 2 * f) - 0.00024 * e * sin(2 * mp - m)
      - 0.00017 * sin(om) - 0.00007 * sin(mp + 2 * m)
      + 0.00004 * sin(2 * mp - 2 * f) + 0.00004 * sin(3 * m)
      + 0.00003 * sin(mp + m - 2 * f) + 0.00003 * sin(2 * mp + 2 * f)
      - 0.00003 * sin(mp + m + 2 * f) + 0.00003 * sin(mp - m + 2 * f)
      - 0.00002 * sin(mp - m - 2 * f) - 0.00002 * sin(3 * mp + m)
      + 0.00002 * sin(4 * mp);
    return jde + corr;
  }

  function sunLongitude(jde) {
    const t = (jde - 2451545.0) / 36525;
    const l0 = 280.46646 + 36000.76983 * t + 0.0003032 * t * t;
    const m = 357.52911 + 35999.05029 * t - 0.0001537 * t * t;
    const c = (1.914602 - 0.004817 * t - 0.000014 * t * t) * sin(m)
      + (0.019993 - 0.000101 * t) * sin(2 * m) + 0.000289 * sin(3 * m);
    const om = 125.04 - 1934.136 * t;
    return ((l0 + c - 0.00569 - 0.00478 * sin(om)) % 360 + 360) % 360;
  }

  function toLocal(jde) {
    const dt = dateFromJd(jde);
    const dtSec = deltaT(dt.y + (dt.m - 0.5) / 12);
    return jde - dtSec / 86400 + TZ;
  }

  const newMoonLocal = (k) => toLocal(newMoonJde(k));

  function solarTermLocal(guess, lon) {
    let jde = guess;
    for (let i = 0; i < 12; i++) {
      const diff = ((lon - sunLongitude(jde) + 180) % 360 + 360) % 360 - 180;
      jde += diff / 0.98564736;
      if (Math.abs(diff) < 1e-6) break;
    }
    return toLocal(jde);
  }

  const midnight = (jd) => Math.floor(jd - 0.5) + 0.5;

  function winterSolstice(year) {
    const guess = jdFromYmd(year, 12, 21, 12);
    return midnight(solarTermLocal(guess, 270));
  }

  const newMoonNear = (jd) => Math.floor((jd - 2451550.09766) / 29.530588861);

  function suiMonths(year) {
    const wsPrev = winterSolstice(year - 1);
    const wsNext = winterSolstice(year);
    const k = newMoonNear(wsPrev);
    const starts = [];
    let i = k - 2;
    for (;;) {
      const nm = midnight(newMoonLocal(i));
      if (nm > wsNext + 40) break;
      if (nm > wsPrev - 40) starts.push(nm);
      i += 1;
    }
    let idx = -1;
    for (let j = 0; j < starts.length - 1; j++) {
      if (starts[j] <= wsPrev && wsPrev < starts[j + 1]) { idx = j; break; }
    }
    const months = [];
    if (idx >= 0) {
      for (let j = idx; j < starts.length - 1 && starts[j + 1] <= wsNext; j++) {
        months.push([starts[j], starts[j + 1]]);
      }
    }
    return months;
  }

  function zhongqiDates(year) {
    const start = winterSolstice(year - 1);
    const end = winterSolstice(year);
    const out = [];
    let jd = start, lon = 270;
    while (jd < end) {
      const z = midnight(solarTermLocal(jd + 15, ((lon % 360) + 360) % 360));
      out.push(z);
      lon += 30;
      jd = z;
    }
    return out;
  }

  function labeledMonths(year) {
    const months = suiMonths(year);
    if (!months.length) return [];
    const zq = zhongqiDates(year);
    const hasQi = months.map(([s, e]) => zq.some((z) => s <= z && z < e));
    let leapIdx = null;
    if (months.length === 13) {
      for (let i = 1; i < months.length; i++) {
        if (!hasQi[i]) { leapIdx = i; break; }
      }
    }
    const out = [];
    let n = 11, lunarYear = year - 1;
    months.forEach(([s, e], i) => {
      if (i > 0 && i !== leapIdx) {
        n += 1;
        if (n === 13) { n = 1; lunarYear = year; }
      }
      out.push({ s, e, month: n, leap: i === leapIdx, year: lunarYear });
    });
    return out;
  }

  function toLunar(d) {
    const jd = jdFromYmd(d.y, d.m, d.d, 12) - 0.5;
    for (const year of [d.y, d.y + 1, d.y - 1]) {
      for (const mo of labeledMonths(year)) {
        if (mo.s <= jd && jd < mo.e) {
          return { year: mo.year, month: mo.month, day: Math.round(jd - mo.s) + 1, isLeap: mo.leap };
        }
      }
    }
    throw new Error('無法轉換日期 ' + JSON.stringify(d));
  }

  // ------------------------------------------------------------ 安星
  const sexagenary = (gan, zhi) => {
    for (let i = 0; i < 60; i++) if (i % 10 === gan && i % 12 === zhi) return i;
    throw new Error('干支不匹配');
  };
  const nayin = (gan, zhi) => NAYIN[Math.floor(sexagenary(gan, zhi) / 2)];

  function hourZhi(hour) {
    if (hour === 23 || hour === 0) return ZI;
    return Math.floor((hour + 1) / 2) % 12;
  }

  function ziweiPosition(bureauNum, day) {
    const q = Math.ceil(day / bureauNum);
    const r = q * bureauNum - day;
    return r % 2 === 0 ? (YIN + (q - 1) + r) % 12 : (YIN + (q - 1) - r + 24) % 12;
  }

  function starPositions(ziwei) {
    const tf = (2 * YIN - ziwei + 24) % 12;
    const pos = {
      '紫微': ziwei, '天機': (ziwei - 1 + 12) % 12, '太陽': (ziwei - 3 + 12) % 12,
      '武曲': (ziwei - 4 + 12) % 12, '天同': (ziwei - 5 + 12) % 12,
      '廉貞': (ziwei - 8 + 12) % 12,
      '天府': tf, '太陰': (tf + 1) % 12, '貪狼': (tf + 2) % 12,
      '巨門': (tf + 3) % 12, '天相': (tf + 4) % 12, '天梁': (tf + 5) % 12,
      '七殺': (tf + 6) % 12, '破軍': (tf + 10) % 12,
    };
    return pos;
  }

  /**
   * opts：{ geng, lateZi: '隔日'|'當日', leap: '月中'（預設）|'本月'|'下月', twinOrder: 1|2 }
   * twinOrder 2＝同性別雙胞胎次胎，以遷移宮立極當命宮，身宮與紫微位置不變（簡少年 Ch19）。
   */
  function chartFromSolar(dt, gender, opts) {
    const school = schoolFrom(opts);
    let d = { y: dt.y, m: dt.m, d: dt.d };
    if (dt.h === 23 && school.lateZi === '隔日') {   // 晚子時視為隔日
      const next = new Date(Date.UTC(d.y, d.m - 1, d.d));
      next.setUTCDate(next.getUTCDate() + 1);
      d = { y: next.getUTCFullYear(), m: next.getUTCMonth() + 1, d: next.getUTCDate() };
    }
    return chartFromLunar(dt, gender, toLunar(d), opts);
  }

  /**
   * 已知農曆日期時直接排盤（反查尋盤逐日掃描用，避免重複換算農曆）。
   * lun 必須是「排盤日」的農曆：晚子時依門派已換成隔日者，傳隔日的農曆。
   */
  function chartFromLunar(dt, gender, lun, opts) {
    const school = schoolFrom(opts);
    const geng = school.geng;
    const twinOrder = opts && opts.twinOrder === 2 ? 2 : 1;
    const hour = dt.h, minute = dt.mi || 0;
    const hz = hourZhi(hour);
    const yearGan = (lun.year - 4 + 10) % 10;
    const yearZhi = (lun.year - 4 + 12) % 12;
    const month = effectiveMonth(lun.month, lun.isLeap, lun.day, school.leap);

    const origMing = (YIN + (month - 1) - hz + 24) % 12;
    const shen = (YIN + (month - 1) + hz) % 12;

    const yinGan = WUHU[yearGan];
    const gans = [];
    for (let i = 0; i < 12; i++) gans.push((yinGan + ((i - YIN + 12) % 12)) % 10);  // 子丑接在亥之後
    const toBureau = { '水': '水二局', '木': '木三局', '金': '金四局', '土': '土五局', '火': '火六局' };

    // 紫微依原命宮的五行局起；雙胞胎次胎改以遷移宮立極，五行局與大限依新命宮
    const zw = ziweiPosition(BUREAU[toBureau[nayin(gans[origMing], origMing)]], lun.day);
    const pos = starPositions(zw);
    const ming = twinOrder === 2 ? (origMing + 6) % 12 : origMing;
    const bureau = toBureau[nayin(gans[ming], ming)];
    const bureauNum = BUREAU[bureau];

    pos['左輔'] = (CHEN + (month - 1)) % 12;
    pos['右弼'] = (XU - (month - 1) + 24) % 12;
    pos['文昌'] = (XU - hz + 24) % 12;
    pos['文曲'] = (CHEN + hz) % 12;
    pos['天魁'] = KUIYUE[yearGan][0];
    pos['天鉞'] = KUIYUE[yearGan][1];
    pos['祿存'] = LUCUN[yearGan];
    pos['擎羊'] = (LUCUN[yearGan] + 1) % 12;
    pos['陀羅'] = (LUCUN[yearGan] - 1 + 12) % 12;
    pos['火星'] = (HUOXING[yearZhi] + hz) % 12;
    pos['鈴星'] = (LINGXING[yearZhi] + hz) % 12;
    pos['天馬'] = TIANMA[yearZhi];
    pos['紅鸞'] = (MAO - yearZhi + 12) % 12;  // 卯宮起子年，逆數至生年支
    pos['天喜'] = (pos['紅鸞'] + 6) % 12;
    pos['地空'] = (HAI - hz + 12) % 12;   // 亥宮起子時，逆數為地空、順數為地劫
    pos['地劫'] = (HAI + hz) % 12;
    pos['天刑'] = (YOU + (month - 1)) % 12;
    pos['天姚'] = (CHOU + (month - 1)) % 12;
    pos['咸池'] = XIANCHI[yearZhi];

    const quad = sihuaQuad(yearGan, geng);
    const sihuaMap = { '祿': quad[0], '權': quad[1], '科': quad[2], '忌': quad[3] };

    const palaces = [];
    for (let i = 0; i < 12; i++) {
      const p = {
        index: i, zhi: ZHI[i], gan: GAN[gans[i]],
        name: PALACE_NAMES[(ming - i + 12) % 12], stars: [], sihua: {}, brightness: {},
      };
      Object.keys(pos).forEach((s) => { if (pos[s] === i) p.stars.push(s); });
      p.stars.forEach((s) => {
        const b = (BRIGHTNESS[s] || '').charAt(i);
        if (b && b !== '-') p.brightness[s] = b;
      });
      Object.keys(sihuaMap).forEach((mark) => {
        if (pos[sihuaMap[mark]] === i) p.sihua[sihuaMap[mark]] = mark;
      });
      palaces.push(p);
    }

    const yang = [0, 2, 4, 6, 8].includes(yearGan);
    const male = gender === '男';
    const dir = (yang === male) ? 1 : -1;
    for (let k = 0; k < 12; k++) {
      const idx = (ming + dir * k + 24) % 12;
      const start = bureauNum + 10 * k;
      palaces[idx].decade = [start, start + 9];
    }

    return {
      birthSolar: dt, birthTime: hour + ':' + minute,
      gender, lunar: lun, yearGan, yearZhi, hourZhi: hz,
      mingIndex: ming, shenIndex: shen, bureau, ziweiIndex: zw,
      palaces, dayunDirection: dir, geng, school, twinOrder, month,
    };
  }

  // ------------------------------------------------------------ 運限
  function rotate(ming) {
    const out = {};
    for (let i = 0; i < 12; i++) out[i] = PALACE_NAMES[(ming - i + 12) % 12];
    return out;
  }

  function periodOf(gan, geng) {
    const q = sihuaQuad(gan, geng);
    return { '祿': q[0], '權': q[1], '科': q[2], '忌': q[3] };
  }

  function decadeOf(chart, age) {
    const p = chart.palaces.find((x) => x.decade && age >= x.decade[0] && age <= x.decade[1]);
    if (!p) throw new Error('虛歲超出大限範圍');
    const gan = GAN.indexOf(p.gan);
    return { kind: '大限', label: p.decade[0] + '-' + p.decade[1] + '歲',
             gan, zhi: p.index, mingIndex: p.index, names: rotate(p.index),
             sihua: periodOf(gan, chart.geng), gz: GAN[gan] + ZHI[p.index],
             stars: flowStars(gan, p.index, '大') };
  }

  function yearPeriod(chart, year) {
    const gan = (year - 4 + 10) % 10;
    const zhi = (year - 4 + 12) % 12;
    return { kind: '流年', label: year + ' ' + GAN[gan] + ZHI[zhi] + '年',
             gan, zhi, mingIndex: zhi, names: rotate(zhi),
             sihua: periodOf(gan, chart.geng), gz: GAN[gan] + ZHI[zhi],
             stars: flowStars(gan, zhi, '年') };
  }

  function xiaoxian(chart, age) {
    const start = XIAOXIAN_START[chart.yearZhi];
    let step = age - 1;
    if (chart.gender !== '男') step = -step;
    const idx = ((start + step) % 12 + 12) % 12;
    return { kind: '小限', label: '虛歲 ' + age, gan: chart.yearGan, zhi: idx,
             mingIndex: idx, names: rotate(idx), sihua: {}, gz: '' };
  }

  function doujun(chart, year) {
    const yinName = chart.palaces[YIN].name;
    const target = PALACE_NAMES.indexOf(yinName);
    const annual = yearPeriod(chart, year);
    return ((annual.mingIndex - target) % 12 + 12) % 12;
  }

  function overlay(chart, year) {
    const age = year - chart.lunar.year + 1;
    const dj = doujun(chart, year);
    const months = {};
    for (let m = 1; m <= 12; m++) months[m] = (dj + m - 1) % 12;
    return {
      year, age, natal: chart,
      decade: decadeOf(chart, age),
      annual: yearPeriod(chart, year),
      small: xiaoxian(chart, age),
      doujunIndex: dj, months,
      anhe: Object.keys(LIUHE).map(Number).filter((i) => i < LIUHE[i]).map((i) => [i, LIUHE[i]]),
    };
  }

  // ------------------------------------------------------------ 流月／流日／流時
  // 大耕入門班 p021–022：流年斗君起正月順行；流日自該流月宮位起初一、流時自該流日宮位起子時，皆順行。
  // 四化查農民曆天干（月干五虎遁、日干支、時干五鼠遁），並落祿羊陀。與 Flutter 版逐條對應。
  const mod12 = (x) => ((x % 12) + 12) % 12;

  /** 流月、流日、流時只落祿存、擎羊、陀羅 */
  function luYangTuo(gan, prefix) {
    const lu = LUCUN[gan];
    const out = {};
    out[prefix + '祿'] = lu; out[prefix + '羊'] = (lu + 1) % 12; out[prefix + '陀'] = (lu + 11) % 12;
    return out;
  }

  /** 農曆某年某月（含閏月）；十二月在下一個歲實表裡，所以兩年都找 */
  function lunarMonthOf(lunarYear, month, leap) {
    for (const y of [lunarYear, lunarYear + 1]) {
      for (const mo of labeledMonths(y)) {
        if (mo.year === lunarYear && mo.month === month && mo.leap === !!leap) return mo;
      }
    }
    return null;
  }

  /** 該農曆年的閏月月份（沒有回傳 null） */
  function leapMonthOf(lunarYear) {
    for (const y of [lunarYear, lunarYear + 1]) {
      for (const mo of labeledMonths(y)) if (mo.year === lunarYear && mo.leap) return mo.month;
    }
    return null;
  }

  function daysInLunarMonth(lunarYear, month, leap) {
    const mo = lunarMonthOf(lunarYear, month, leap);
    return mo ? Math.round(mo.e - mo.s) : 30;
  }

  /** 農曆生日轉國曆 {y,m,d}；不存在的閏月與初三十會丟出錯誤，不自動滾到下個月 */
  function solarFromLunar(year, month, day, leap) {
    const mo = lunarMonthOf(year, month, leap);
    if (!mo || day < 1 || day > Math.round(mo.e - mo.s)) throw new RangeError('不存在的農曆日期');
    const s = dateFromJd(mo.s + day - 1 + 0.5);
    return { y: s.y, m: s.m, d: s.d };
  }

  /** 日干支（0＝甲子）：JDN + 49 對 60 取餘 */
  const dayGanzhiIndex = (civilMidnightJd) => (Math.round(civilMidnightJd + 0.5) + 49) % 60;

  function flowPeriod(kind, label, chart, g, z, idx, prefix) {
    return { kind, label, gan: g, zhi: z, mingIndex: idx, names: rotate(idx),
             sihua: periodOf(g, chart.geng), gz: GAN[g] + ZHI[z], stars: luYangTuo(g, prefix) };
  }

  function monthPeriod(chart, year, month, leap) {
    const rule = (chart.school && chart.school.leap) || '月中';
    const m = leap ? effectiveMonth(month, true, 1, rule) : month;
    const idx = (doujun(chart, year) + m - 1) % 12;
    const g = (WUHU[((year - 4) % 10 + 10) % 10] + m - 1) % 10;
    const z = (YIN + m - 1) % 12;
    return flowPeriod('流月', (leap ? '閏' : '') + month + '月 ' + GAN[g] + ZHI[z], chart, g, z, idx, '月');
  }

  /** 流日：回傳 { period, solar: {y,m,d} } */
  function dayPeriod(chart, year, month, day, leap) {
    const mp = monthPeriod(chart, year, month, leap);
    const idx = (mp.mingIndex + day - 1) % 12;
    const mo = lunarMonthOf(year, month, leap);
    if (!mo) throw new RangeError('找不到農曆 ' + year + ' 年 ' + (leap ? '閏' : '') + month + ' 月');
    const jd = mo.s + day - 1;
    const gz = dayGanzhiIndex(jd);
    const g = gz % 10, z = gz % 12;
    const s = dateFromJd(jd + 0.5);
    return {
      period: flowPeriod('流日', (leap ? '閏' : '') + month + '月' + day + '日 ' + GAN[g] + ZHI[z], chart, g, z, idx, '日'),
      solar: { y: s.y, m: s.m, d: s.d },
    };
  }

  /** 流時：自流日宮位起子時順行；時干五鼠遁（甲己日起甲子時） */
  function hourPeriod(chart, dayP, hz) {
    const idx = mod12(dayP.mingIndex + hz);
    const g = (dayP.gan * 2 + hz) % 10;
    return flowPeriod('流時', ZHI[hz] + '時 ' + GAN[g] + ZHI[hz], chart, g, hz, idx, '時');
  }

  // ------------------------------------------------------------ 宮位關係
  const opposite = (i) => (i + 6) % 12;
  const sanhe = (i) => [(i + 4) % 12, (i + 8) % 12];
  const sanfangSizheng = (i) => [i, opposite(i)].concat(sanhe(i));
  const flanking = (i) => [(i + 11) % 12, (i + 1) % 12];
  const anhe = (i) => LIUHE[i];
  const INFLUENCE_WEIGHTS = { '本宮': 1, '對宮': 1, '三方': 0.5, '夾宮': 1, '暗合': 1 };

  function influence(i) {
    const w = INFLUENCE_WEIGHTS;
    const out = [[i, '本宮', w['本宮']], [opposite(i), '對宮', w['對宮']]];
    sanhe(i).forEach((j) => out.push([j, '三方', w['三方']]));
    flanking(i).forEach((j) => out.push([j, '夾宮', w['夾宮']]));
    out.push([anhe(i), '暗合', w['暗合']]);
    return out;
  }

  function borrowedStars(chart, i) {
    if (chart.palaces[i].stars.some((s) => MAIN_STARS.includes(s))) return [];
    return chart.palaces[opposite(i)].stars.slice();
  }

  const SHORT = {};
  '命兄夫子財疾遷友官田福父'.split('').forEach((c, k) => { SHORT[c] = PALACE_NAMES[k]; });
  const ALIAS = { '僕役': '交友', '奴僕': '交友', '事業': '官祿', '身體': '疾厄', '相貌': '父母' };

  function palaceName(name) {
    let n = name.trim();
    if (PALACE_NAMES.includes(n)) return n;
    if (n.endsWith('宮') && n !== '命宮') n = n.slice(0, -1);
    n = ALIAS[n] || n;
    if (PALACE_NAMES.includes(n)) return n;
    if (n === '命') return '命宮';
    if (n.length === 1 && SHORT[n]) return SHORT[n];
    throw new Error('未知宮名: ' + name);
  }

  /** 宮位轉換：relativePalace(c, '父母', '疾厄') 或 relativePalace(c, '父之疾') */
  function relativePalace(chart, base, target) {
    if (target === undefined) {
      const k = base.indexOf('之');
      if (k < 0) throw new Error('需要「父之疾」格式: ' + base);
      target = base.slice(k + 1); base = base.slice(0, k);
    }
    const b = chart.palaces.find((p) => p.name === palaceName(base)).index;
    const k = PALACE_NAMES.indexOf(palaceName(target));
    return chart.palaces[((b - k) % 12 + 12) % 12];
  }

  // ------------------------------------------------------------ 格局判斷式（對應 app/patterns.py）
  /** 本命盤面：每宮一串記號（星名、化X、星化X） */
  function boardOf(chart) {
    return chart.palaces.map((p) => {
      const tokens = p.stars.slice();
      Object.keys(p.sihua).forEach((star) => {
        tokens.push('化' + p.sihua[star], star + '化' + p.sihua[star]);
      });
      return tokens;
    });
  }

  function palacesOf(where, i) {
    switch (where) {
      case 'self': return [i];
      case 'opp': return [opposite(i)];
      case 'self_opp': return [i, opposite(i)];
      case 'sanfang': return sanhe(i);
      case 'szz': return sanfangSizheng(i);
      case 'anhe': return [anhe(i)];
      case 'flank': return flanking(i);
      default: throw new Error('未知的位置: ' + where);
    }
  }

  function makeMatcher(data) {
    const groups = data.groups || {};
    const expand = (item) => (item.charAt(0) === '@' ? groups[item.slice(1)] : [item]);
    const has = (tokens, item) => expand(item).some((t) => tokens.includes(t));

    function cond(c, board, i) {
      if (c.not) return !cond(c.not, board, i);
      if (c.pair) {
        const [x, y] = c.pair === 'flank' ? flanking(i) : [i, opposite(i)];
        const hx = (items, k) => items.some((it) => has(board[k], it));
        return (hx(c.a, x) && hx(c.b, y)) || (hx(c.b, x) && hx(c.a, y));
      }
      const tokens = [].concat(...palacesOf(c.in, i).map((k) => board[k]));
      if (c.any) return c.any.some((it) => has(tokens, it));
      if (c.all) return c.all.every((it) => has(tokens, it));
      if (c.count) {
        const wanted = new Set([].concat(...c.count.map(expand)));
        return tokens.filter((t) => wanted.has(t)).length >= (c.min || 1);
      }
      throw new Error('未知的條件: ' + JSON.stringify(c));
    }

    function match(pat, board, names) {
      const out = [];
      for (let i = 0; i < 12; i++) {
        if (pat.anchor !== '*' && !has(board[i], pat.anchor)) continue;
        if (pat.anchor_zhi && !pat.anchor_zhi.includes(ZHI[i])) continue;
        if (pat.anchor_palace && !pat.anchor_palace.includes(names[i])) continue;
        if (pat.cond.every((c) => cond(c, board, i))) out.push(i);
      }
      return out;
    }
    return { match, cond };
  }

  /** 命中的格局：[{id, name, kind, index, palace, reading, source}]，依宮位、定義順序 */
  function findPatterns(chart, data, board) {
    const m = makeMatcher(data);
    const b = board || boardOf(chart);
    const names = chart.palaces.map((p) => p.name);
    const hits = [];
    data.patterns.forEach((pat, order) => {
      m.match(pat, b, names).forEach((i) => hits.push({
        id: pat.id, name: pat.name, kind: pat.kind, index: i, palace: names[i],
        reading: pat.reading, source: pat.source, order,
      }));
    });
    hits.sort((p, q) => p.index - q.index || p.order - q.order);
    hits.forEach((h) => { delete h.order; });
    return hits;
  }

  // ------------------------------------------------------------ 三代論與引動（對應 app/yindong.py）
  const LAYERS = ['本命', '大限', '流年'];
  const SHA_SET = new Set(['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫', '大羊', '大陀', '年羊', '年陀']);
  const LU_SET = new Set(['祿存', '大祿', '年祿']);
  const palaceOf = (chart, star) => chart.palaces.find((p) => p.stars.includes(star));

  /** 疊盤：每宮 [層, 記號, 說明]；upto 決定疊到哪一層 */
  function layerItems(ov, upto) {
    const n = LAYERS.indexOf(upto || '流年') + 1;
    const out = Array.from({ length: 12 }, () => []);
    ov.natal.palaces.forEach((p) => {
      p.stars.forEach((s) => out[p.index].push(['本命', s, s]));
      Object.keys(p.sihua).forEach((s) => {
        const mk = p.sihua[s];
        out[p.index].push(['本命', '化' + mk, s + '化' + mk], ['本命', s + '化' + mk, s + '化' + mk]);
      });
    });
    [['大限', ov.decade], ['流年', ov.annual]].slice(0, n - 1).forEach(([layer, per]) => {
      ['祿', '權', '科', '忌'].forEach((mk) => {      // per.sihua 為 標記->星
        const s = per.sihua[mk];
        const p = palaceOf(ov.natal, s);
        if (p) {
          const d = layer + s + '化' + mk;
          out[p.index].push([layer, '化' + mk, d], [layer, s + '化' + mk, d]);
        }
      });
      Object.keys(per.stars).forEach((name) => out[per.stars[name]].push([layer, name, name]));
    });
    return out;
  }

  const boardTokens = (items) => items.map((cell) => cell.map((x) => x[1]));

  function signs(items, i) {
    const here = items[i], both = here.concat(items[opposite(i)]);
    const bad = both.filter((x) => x[1] === '化忌').map((x) => x[2])
      .concat(here.filter((x) => SHA_SET.has(x[1])).map((x) => x[2]));
    const good = both.filter((x) => ['化祿', '化權', '化科'].includes(x[1]) || LU_SET.has(x[1])).map((x) => x[2]);
    return { '凶': bad, '吉': good };
  }

  function stacks(items) {
    const kinds = [
      ['疊忌', (t) => t === '化忌'],
      ['疊祿', (t) => t === '化祿' || LU_SET.has(t)],
      ['煞疊煞', (t) => SHA_SET.has(t)],
    ];
    const out = [];
    items.forEach((cell, i) => {
      kinds.forEach(([kind, f]) => {
        const hit = cell.filter((x) => f(x[1]));
        if (new Set(hit.map((x) => x[0])).size >= 2) out.push({ index: i, kind, items: hit.map((x) => x[2]) });
      });
      const hua = cell.filter((x) => x[1].charAt(0) === '化');
      if (new Set(hua.map((x) => x[0])).size >= 2) {
        out.push({ index: i, kind: '四化疊四化', items: hua.map((x) => x[2]) });
      }
    });
    return out;
  }

  function disasterPalaces(items, kind) {
    const want = (kind || '凶') === '凶' ? (t) => t === '化忌' : (t) => t === '化祿' || LU_SET.has(t);
    const out = [];
    items.forEach((cell, i) => { if (cell.filter((x) => want(x[1])).length >= 2) out.push(i); });
    return out;
  }

  function yuji(items) {
    const ji = [];
    items.forEach((cell, i) => cell.forEach((x) => { if (x[1] === '化忌') ji.push([i, x[2]]); }));
    const zs = [...new Set(ji.map((x) => x[0]))].filter((i) => ji.filter((x) => x[0] === i).length >= 2);
    return zs.sort((a, b) => a - b)
      .map((z) => ({ index: z, rest: ji.filter((x) => x[0] !== z) }))
      .filter((y) => y.rest.length);
  }

  /** 一年的引動總覽 */
  function yearOverview(chart, year, patData) {
    const ov = overlay(chart, year);
    const items = layerItems(ov);
    const natalNames = chart.palaces.map((p) => p.name);
    let newPatterns = [];
    if (patData) {
      const natal = new Set(findPatterns(chart, patData).map((h) => h.id + '@' + h.index));
      newPatterns = findPatterns(chart, patData, boardTokens(items))
        .filter((h) => !natal.has(h.id + '@' + h.index));
    }
    return {
      year, age: ov.age,
      mingMing: ov.decade.mingIndex === ov.annual.mingIndex,
      annualMingOn: { '本命': natalNames[ov.annual.mingIndex], '大限': ov.decade.names[ov.annual.mingIndex] },
      decadeMingOn: natalNames[ov.decade.mingIndex],
      stacks: stacks(items), yuji: yuji(items), newPatterns,
    };
  }

  const indexOfName = (names, name) => Number(Object.keys(names).find((k) => names[k] === name));

  /** 主題判斷式：topic 宮名、direction 凶／吉 */
  function topicCheck(chart, year, topic, direction) {
    direction = direction || '凶';
    topic = palaceName(topic);
    const ov = overlay(chart, year);
    const natalNames = {};
    chart.palaces.forEach((p) => { natalNames[p.index] = p.name; });
    const layerNames = { '本命': natalNames, '大限': ov.decade.names, '流年': ov.annual.names };
    const full = layerItems(ov);
    const layers = LAYERS.map((layer) => {
      const i = indexOfName(layerNames[layer], topic);
      const sg = signs(layerItems(ov, layer), i);
      return { layer, index: i, signs: sg, ok: sg[direction].length > 0 };
    });
    const dIdx = indexOfName(ov.decade.names, topic);
    const aIdx = indexOfName(ov.annual.names, topic);
    const nIdx = indexOfName(natalNames, topic);
    const line = new Set([dIdx, opposite(dIdx), nIdx, opposite(nIdx)]);
    const annualHua = [];
    ['祿', '權', '科', '忌'].forEach((mk) => {
      const s = ov.annual.sihua[mk];
      const p = palaceOf(chart, s);
      if (p) annualHua.push([p.index, '流年' + s + '化' + mk]);
    });
    const huaIn = annualHua.filter((x) => line.has(x[0])).map((x) => x[1]);
    const zaiHit = [];
    disasterPalaces(full, direction).forEach((z) => {
      const zl = [z, opposite(z)];
      const why = [];
      if (zl.includes(ov.annual.mingIndex)) why.push('流年命宮');
      annualHua.filter((x) => x[0] === z).forEach((x) => why.push(x[1]));
      if (zl.includes(aIdx) || zl.includes(opposite(aIdx))) why.push('流年' + pn(topic) + '線');
      if (why.length) zaiHit.push({ index: z, by: why });
    });
    const rules = [
      { rule: '三代論', ok: layers.every((x) => x.ok),
        detail: layers.map((x) => x.layer + pn(topic) + (x.ok ? '✓' : '✗')).join('、') },
      { rule: '命踩關鍵宮位', ok: ov.annual.mingIndex === dIdx,
        detail: '流年命宮在' + ZHI[ov.annual.mingIndex] + '，大限' + pn(topic) + '在' + ZHI[dIdx] },
      { rule: '流年四化引動', ok: huaIn.length > 0,
        detail: huaIn.join('、') || '流年四化未入大限或本命' + pn(topic) + '線' },
      { rule: direction === '凶' ? '引動災宮' : '引動祿宮', ok: zaiHit.length > 0,
        detail: zaiHit.map((z) => ZHI[z.index] + '宮由' + z.by.join('、') + '引動').join('；') ||
          ('無' + (direction === '凶' ? '災宮' : '祿宮') + '或未被引動') },
    ];
    return { year, topic, direction, layers, rules, score: rules.filter((r) => r.ok).length };
  }

  // ------------------------------------------------------------ 主題報告（對應 app/topics.py）
  const STEPS = ['流年', '大限', '本命'];
  const SHAPOLANG = ['七殺', '破軍', '貪狼'];

  function verdict(good, bad, data) {
    const v = {};
    data.verdicts.forEach((x) => { v[x.when] = x.text; });
    if (bad >= 3 && bad > good) return v['凶≥3且凶>吉'];
    if (good >= 3 && good > bad) return v['吉≥3且吉>凶'];
    if (good >= 3 && bad >= 3) return v['吉≥3且凶≥3'];
    return v['其他'];
  }

  function foundIn(items, indices, wanted) {
    const out = [];
    indices.forEach((i) => items[i].forEach((x) => {
      if (wanted.has(x[1]) && !out.includes(x[2])) out.push(x[2]);
    }));
    return out;
  }

  /** 主題報告核心：data 為 topics.json，patData 為 patterns.json */
  function topicReport(chart, year, topicId, data, patData) {
    const t = data.topics.find((x) => x.id === topicId);
    const ov = overlay(chart, year);
    const full = layerItems(ov);
    const upto = { '本命': layerItems(ov, '本命'), '大限': layerItems(ov, '大限'), '流年': full };
    const hits = {};
    STEPS.forEach((layer) => { hits[layer] = findPatterns(chart, patData, boardTokens(upto[layer])); });
    const rulesOf = (tc) => tc.rules.map((r) => [r.rule, r.ok, r.detail]);

    const palaces = t.palaces.map((name) => {
      const bad = topicCheck(chart, year, name, '凶');
      const good = topicCheck(chart, year, name, '吉');
      const signOf = {}, goodOf = {};
      bad.layers.forEach((x) => { signOf[x.layer] = x; });
      good.layers.forEach((x) => { goodOf[x.layer] = x; });
      const steps = STEPS.map((layer) => {
        const i = signOf[layer].index;
        const mains = chart.palaces[i].stars.filter((s) => MAIN_STARS.includes(s));
        const borrowed = mains.length ? [] :
          chart.palaces[opposite(i)].stars.filter((s) => MAIN_STARS.includes(s));
        const brightness = {};
        mains.forEach((s) => { brightness[s] = chart.palaces[i].brightness[s] || ''; });
        return {
          layer, index: i, zhi: ZHI[i], main_stars: mains, borrowed, brightness,
          hua: upto[layer][i].filter((x) => x[1].charAt(0) === '化').map((x) => x[2]),
          bad: signOf[layer].signs['凶'], good: goodOf[layer].signs['吉'],
          patterns: hits[layer].filter((h) => h.index === i).map((h) => [h.name, h.kind]),
        };
      });
      const szz = sanfangSizheng(signOf['流年'].index);
      const factors = t.factors.map((f) => ({ label: f.label, kind: f.kind,
        found: foundIn(full, szz, new Set(f.items)) }));
      const remedies = [];
      const natal = {};
      chart.palaces.forEach((p) => Object.keys(p.sihua).forEach((s) => { natal[s] = p.sihua[s]; }));
      const inv = (m) => { const o = {}; ['祿', '權', '科', '忌'].forEach((mk) => { o[m[mk]] = mk; }); return o; };
      [['本命', natal], ['大限', inv(ov.decade.sihua)], ['流年', inv(ov.annual.sihua)]].forEach(([layer, sh]) => {
        Object.keys(sh).forEach((s) => {
          const p = palaceOf(chart, s);
          if (sh[s] === '忌' && p && szz.includes(p.index) && data.remedies[s]) {
            remedies.push({ layer, star: s, index: p.index, entries: data.remedies[s] });
          }
        });
      });
      return { name, steps, bad: { score: bad.score, rules: rulesOf(bad) },
               good: { score: good.score, rules: rulesOf(good) }, factors, remedies };
    });

    const main = palaces[0];
    const directions = t.directions || ['凶', '吉'];
    const goodScore = directions.includes('吉') ? main.good.score : 0;
    const rf = t.factors.find((f) => f.label === t.related_factor);
    const related = (t.related || []).map((rname) => {
      const i = indexOfName(ov.annual.names, rname);
      const e = { name: rname, index: i, bad: topicCheck(chart, year, rname, '凶').score,
                  good: topicCheck(chart, year, rname, '吉').score };
      if (rf) e.found = foundIn(full, [i], new Set(rf.items));
      return e;
    });
    const notes = [];
    if (t.decade_ming_shapolang) {
      const dm = chart.palaces[ov.decade.mingIndex].stars.filter((s) => SHAPOLANG.includes(s));
      if (dm.length) notes.push('大限命宮有' + dm.join('、') + '（殺破狼），這十年工作波動加劇。');
    }
    return { id: t.id, title: t.title, question: t.question, year, age: ov.age, directions,
             verdict: verdict(goodScore, main.bad.score, data), palaces, related, notes,
             teaching: t.note, source: t.source };
  }

  // ------------------------------------------------------------ 盤面顯示用
  /** 某星在三層的四化：[['本命','祿'], ['大限','忌'], ...]；ov 為 null 時只看本命 */
  function huaOf(chart, ov, star) {
    const out = [];
    const p = chart.palaces.find((q) => q.stars.includes(star));
    if (p && p.sihua[star]) out.push(['本命', p.sihua[star]]);
    if (ov) {
      [['大限', ov.decade], ['流年', ov.annual]].forEach(([layer, per]) => {
        ['祿', '權', '科', '忌'].forEach((mk) => { if (per.sihua[mk] === star) out.push([layer, mk]); });
      });
    }
    return out;
  }

  const api = {
    huaOf, LAYER_COLOR: { '本命': '#c0392b', '大限': '#1e8449', '流年': '#1f5fa8' },
    topicReport, verdict,
    layerItems, boardTokens, yearOverview, topicCheck, disasterPalaces, yuji,
    boardOf, makeMatcher, findPatterns,
    GAN, ZHI, PALACE_NAMES, MAIN_STARS, BUREAU, SIHUA,
    GENG_VARIANTS, DEFAULT_GENG, sihuaQuad, flowStars, FLOW_STARS,
    LATE_ZI_OPTIONS, LEAP_OPTIONS, DEFAULT_SCHOOL, schoolFrom, effectiveMonth,
    luYangTuo, lunarMonthOf, leapMonthOf, daysInLunarMonth, solarFromLunar, dayGanzhiIndex,
    monthPeriod, dayPeriod, hourPeriod,
    MINOR_STARS, BRIGHTNESS, STAR_WUXING, ZHI_WUXING, INFLUENCE_WEIGHTS,
    opposite, sanhe, sanfangSizheng, flanking, anhe, influence,
    borrowedStars, palaceName, relativePalace,
    toLunar, chartFromSolar, chartFromLunar, labeledMonths, jdFromYmd, dateFromJd, solarTermLocal, starPositions, ziweiPosition, hourZhi,
    decadeOf, yearPeriod, xiaoxian, doujun, overlay,
  };

  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.Ziwei = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
