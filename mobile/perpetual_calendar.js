/* 1600–2600 年離線萬年曆引擎（對應 flutter_app/lib/perpetual_calendar.dart）。
 * 瀏覽器：window.PerpetualCalendar；node：module.exports。 */
(function (root) {
  'use strict';
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;
  const B = isNode ? require('./bazi.js')(Z) : root.Bazi;
  const A = isNode ? require('./almanac.js') : root.ZiweiAlmanac;

  const ZODIACS = ['鼠', '牛', '虎', '兔', '龍', '蛇', '馬', '羊', '猴', '雞', '狗', '豬'];
  const WEEKDAYS = ['日', '一', '二', '三', '四', '五', '六'];
  const LUNAR_MONTHS = ['正', '二', '三', '四', '五', '六', '七', '八', '九', '十', '冬', '臘'];
  const LUNAR_DAYS = [
    '初一', '初二', '初三', '初四', '初五', '初六', '初七', '初八', '初九', '初十',
    '十一', '十二', '十三', '十四', '十五', '十六', '十七', '十八', '十九', '二十',
    '廿一', '廿二', '廿三', '廿四', '廿五', '廿六', '廿七', '廿八', '廿九', '三十',
  ];
  const WUHU = [2, 4, 6, 8, 0, 2, 4, 6, 8, 0];
  const ZHI_DIRS = ['正北', '東北', '東北', '正東', '東南', '東南', '正南', '西南', '西南', '正西', '西北', '西北'];
  const CAI_DIRS = ['東北', '東北', '西南', '西南', '正北', '正北', '正東', '正東', '正南', '正南'];
  const XI_DIRS = ['東北', '西北', '西南', '正南', '東南', '東北', '西北', '西南', '正南', '東南'];
  const FU_DIRS = ['正北', '西南', '西北', '東南', '東北', '正北', '西南', '西北', '東南', '東北'];
  const YANG_GUI = ['東北（丑）', '正北（子）', '西北（亥）', '正西（酉）', '東北（丑）', '西南（申）', '東北（丑）', '正南（午）', '正東（卯）', '東南（巳）'];
  const YIN_GUI = ['西南（未）', '西南（申）', '正西（酉）', '西北（亥）', '西南（未）', '正北（子）', '西南（未）', '東北（寅）', '東南（巳）', '正東（卯）'];
  const PENGZU_GAN = [
    '甲不開倉財物耗散', '乙不栽植千株不長', '丙不修灶必見災殃', '丁不剃頭頭必生瘡', '戊不受田田主不祥',
    '己不破券二比並亡', '庚不經絡織機虛張', '辛不合醬主人不嘗', '壬不泱水更難提防', '癸不詞訟理弱敵強',
  ];
  const PENGZU_ZHI = [
    '子不問卜自惹禍殃', '丑不冠帶主不還鄉', '寅不祭祀神鬼不嘗', '卯不穿井水泉不香', '辰不哭泣必主重喪', '巳不遠行財物伏藏',
    '午不苫蓋屋主更張', '未不服藥毒氣入腸', '申不安床鬼祟入房', '酉不會客醉坐顛狂', '戌不吃犬作怪上床', '亥不嫁娶不利新郎',
  ];
  const TAISHEN = [
    '占門碓 外東南', '碓磨廁 外東南', '廚灶爐 外正南', '倉庫門 外正南', '房床棲 外正南', '占門床 外正南',
    '占碓磨 外正南', '廚灶廁 外西南', '倉庫爐 外西南', '房床門 外西南', '占門棲 外西南', '碓磨床 外西南',
    '廚灶碓 外西南', '倉庫廁 外正西', '房床爐 外正西', '占大門 外正西', '碓磨棲 外正西', '廚灶床 外正西',
    '倉庫碓 外西北', '房床廁 外西北', '占門爐 外西北', '碓磨門 外西北', '廚灶棲 外西北', '倉庫床 外西北',
    '房床碓 外正北', '占門廁 外正北', '碓磨爐 外正北', '廚灶門 外正北', '倉庫棲 外正北', '房床床 房內北',
    '占門碓 房內北', '碓磨廁 房內北', '廚灶爐 房內北', '倉庫門 房內北', '房床棲 房內南', '占門床 房內南',
    '占碓磨 房內南', '廚灶廁 房內南', '倉庫爐 房內南', '房床門 房內西', '占門棲 房內西', '碓磨床 房內西',
    '廚灶碓 房內西', '倉庫廁 房內西', '房床爐 房內東', '占大門 房內東', '碓磨棲 房內東', '廚灶床 房內東',
    '倉庫碓 房內東', '房床廁 房內中', '占門爐 房內中', '碓磨門 房內中', '廚灶棲 房內中', '倉庫床 房內中',
    '房床碓 房內中', '占門廁 外正東', '碓磨爐 外正東', '廚灶門 外正東', '倉庫棲 外正東', '房床床 外正東',
  ];
  const MANSIONS = [
    ['角木蛟', '青龍', true], ['亢金龍', '青龍', false], ['氐土貉', '青龍', false], ['房日兔', '青龍', true],
    ['心月狐', '青龍', false], ['尾火虎', '青龍', true], ['箕水豹', '青龍', true],
    ['斗木獬', '玄武', true], ['牛金牛', '玄武', false], ['女土蝠', '玄武', false], ['虛日鼠', '玄武', false],
    ['危月燕', '玄武', false], ['室火豬', '玄武', true], ['壁水貐', '玄武', true],
    ['奎木狼', '白虎', false], ['婁金狗', '白虎', true], ['胃土雉', '白虎', true], ['昴日雞', '白虎', false],
    ['畢月烏', '白虎', true], ['觜火猴', '白虎', false], ['參水猿', '白虎', true],
    ['井木犴', '朱雀', true], ['鬼金羊', '朱雀', false], ['柳土獐', '朱雀', false], ['星日馬', '朱雀', false],
    ['張月鹿', '朱雀', true], ['翼火蛇', '朱雀', false], ['軫水蚓', '朱雀', true],
  ];
  const HOUR_SHEN_OFFSET = [4, 2, 0, 10, 8, 6, 4, 2, 0, 10, 8, 6];
  const HOUR_RANGES = [
    '23:00–01:00', '01:00–03:00', '03:00–05:00', '05:00–07:00',
    '07:00–09:00', '09:00–11:00', '11:00–13:00', '13:00–15:00',
    '15:00–17:00', '17:00–19:00', '19:00–21:00', '21:00–23:00',
  ];
  const HUANG_DAO = new Set(['青龍', '明堂', '金匱', '天德', '玉堂', '司命']);
  const SHI_E = new Set(['甲辰', '乙巳', '丙申', '丁亥', '戊戌', '己丑', '庚辰', '辛巳', '壬申', '癸亥']);
  const YANG_GONG = new Set([113, 211, 309, 407, 505, 603, 701, 729, 827, 925, 1023, 1121, 1219]);
  const SAN_NIANG = new Set([3, 7, 13, 18, 22, 27]);
  const YUE_JI = new Set([5, 14, 23]);

  const two = (n) => String(n).padStart(2, '0');
  const ymd = (y, m, d) => y * 10000 + m * 100 + d;
  const msYmd = (ms) => {
    const t = new Date(ms);
    return ymd(t.getUTCFullYear(), t.getUTCMonth() + 1, t.getUTCDate());
  };
  const gz = (g, z) => Z.GAN[g] + Z.ZHI[z];
  const isJie = (t) => (t.index * 15 - 315) % 30 === 0;
  const minguoYearLabel = (y) => (y >= 1912 ? '民國 ' + (y - 1911) + ' 年' : '民前 ' + (1912 - y) + ' 年');
  const lunarDayText = (d) => (d >= 1 && d <= 30 ? LUNAR_DAYS[d - 1] : String(d));
  const lunarMonthText = (m, leap) => (leap ? '閏' : '') + LUNAR_MONTHS[m - 1] + '月';

  function zodiacSign(m, d) {
    const cut = [20, 19, 21, 20, 21, 21, 23, 23, 23, 23, 22, 22];
    const names = ['摩羯座', '水瓶座', '雙魚座', '牡羊座', '金牛座', '雙子座', '巨蟹座', '獅子座', '處女座', '天秤座', '天蠍座', '射手座'];
    return names[d < cut[m - 1] ? m - 1 : m % 12];
  }

  function moonPhase(l) {
    if (l.day === 1) return '🌑 朔';
    if (l.day === 7 || l.day === 8) return '🌓 上弦';
    if (l.day === 15 || l.day === 16) return '🌕 望';
    if (l.day === 22 || l.day === 23) return '🌗 下弦';
    return '';
  }

  function daysInLunarMonth(lunarYear, month, isLeap) {
    const mo = Z.lunarMonthOf(lunarYear, month, !!isLeap);
    return mo ? Math.round(mo.end - mo.start) : 30;
  }

  function festivalsFor(y, m, d, l, monthDays) {
    const out = [];
    const smd = m * 100 + d;
    if (smd === 101) out.push('元旦');
    if (smd === 228) out.push('和平紀念日');
    if (smd === 404) out.push('兒童節');
    if (smd === 501) out.push('勞動節');
    if (smd === 1010) out.push('國慶日');
    if (!l.isLeap) {
      const lmd = l.month * 100 + l.day;
      if (lmd === 101) out.push('春節');
      if (lmd === 109) out.push('天公生');
      if (lmd === 115) out.push('元宵節');
      if (lmd === 202) out.push('頭牙');
      if (lmd === 323) out.push('媽祖生');
      if (lmd === 505) out.push('端午節');
      if (lmd === 707) out.push('七夕');
      if (lmd === 715) out.push('中元節');
      if (lmd === 815) out.push('中秋節');
      if (lmd === 909) out.push('重陽節');
      if (lmd === 1216) out.push('尾牙');
      if (lmd === 1224) out.push('送神');
      if (l.month === 12 && l.day === monthDays) out.push('除夕');
    }
    return out;
  }

  function isTianShe(bmZhi, dayGz) {
    if (bmZhi === 2 || bmZhi === 3 || bmZhi === 4) return dayGz === '戊寅';
    if (bmZhi === 5 || bmZhi === 6 || bmZhi === 7) return dayGz === '甲午';
    if (bmZhi === 8 || bmZhi === 9 || bmZhi === 10) return dayGz === '戊申';
    return dayGz === '甲子';
  }

  function seasonTagFor(y, m, d, terms) {
    const todayMs = Date.UTC(y, m - 1, d);
    const dayMs = 86400000;
    for (const t of terms) {
      if (t.index !== 18) continue;
      const td = new Date(t.at);
      const start = Date.UTC(td.getUTCFullYear(), td.getUTCMonth(), td.getUTCDate());
      const diff = Math.round((todayMs - start) / dayMs);
      if (diff >= 0 && diff < 81) {
        const nums = ['一', '二', '三', '四', '五', '六', '七', '八', '九'];
        return nums[Math.floor(diff / 9)] + '九第 ' + ((diff % 9) + 1) + ' 天';
      }
    }
    const xiazhi = terms.find((t) => t.index === 6 && new Date(t.at).getUTCFullYear() === y);
    const liqiu = terms.find((t) => t.index === 9 && new Date(t.at).getUTCFullYear() === y);
    const firstMatch = (startMs, pred, nth) => {
      let cur = startMs;
      let cnt = 0;
      for (let i = 0; i < 60; i++) {
        const dt = new Date(cur);
        const dj = A.dayJiazi(dt.getUTCFullYear(), dt.getUTCMonth() + 1, dt.getUTCDate());
        if (pred(dj)) { cnt++; if (cnt === nth) return cur; }
        cur += dayMs;
      }
      return cur;
    };
    if (xiazhi && liqiu) {
      const x = new Date(xiazhi.at), lq = new Date(liqiu.at);
      const fu1 = firstMatch(Date.UTC(x.getUTCFullYear(), x.getUTCMonth(), x.getUTCDate()), (dj) => dj % 10 === 6, 3);
      const fu2 = fu1 + 10 * dayMs;
      const fu3 = firstMatch(Date.UTC(lq.getUTCFullYear(), lq.getUTCMonth(), lq.getUTCDate()), (dj) => dj % 10 === 6, 1);
      const d1 = Math.round((todayMs - fu1) / dayMs);
      if (d1 >= 0 && d1 < 10) return '初伏第 ' + (d1 + 1) + ' 天';
      const d2 = Math.round((todayMs - fu2) / dayMs);
      const d3 = Math.round((todayMs - fu3) / dayMs);
      if (d2 >= 0 && d3 < 0) return '中伏第 ' + (d2 + 1) + ' 天';
      if (d3 >= 0 && d3 < 10) return '末伏第 ' + (d3 + 1) + ' 天';
    }
    const mangzhong = terms.find((t) => t.index === 5 && new Date(t.at).getUTCFullYear() === y);
    const xiaoshu = terms.find((t) => t.index === 7 && new Date(t.at).getUTCFullYear() === y);
    if (mangzhong) {
      const mz = new Date(mangzhong.at);
      if (firstMatch(Date.UTC(mz.getUTCFullYear(), mz.getUTCMonth(), mz.getUTCDate()), (dj) => dj % 10 === 2, 1) === todayMs) return '入梅';
    }
    if (xiaoshu) {
      const xs = new Date(xiaoshu.at);
      if (firstMatch(Date.UTC(xs.getUTCFullYear(), xs.getUTCMonth(), xs.getUTCDate()), (dj) => dj % 12 === 7, 1) === todayMs) return '出梅';
    }
    return '';
  }

  function formatHm(ms) {
    const t = new Date(ms);
    return two(t.getUTCHours()) + ':' + two(t.getUTCMinutes());
  }

  function formatMdHm(ms) {
    const t = new Date(ms);
    return (t.getUTCMonth() + 1) + '/' + t.getUTCDate() + ' ' + two(t.getUTCHours()) + ':' + two(t.getUTCMinutes());
  }

  function dayInfo(y, m, d) {
    const dtMs = Date.UTC(y, m - 1, d);
    const dt = new Date(dtMs);
    const lunar = Z.toLunar({ y, m, d });
    const monthDays = daysInLunarMonth(lunar.year, lunar.month, lunar.isLeap);
    const terms = B.solarTermsAround(y);
    const key = ymd(y, m, d);
    const termToday = terms.find((t) => msYmd(t.at) === key) || null;
    const nextDay = new Date(dtMs + 86400000);
    const tomorrowKey = ymd(nextDay.getUTCFullYear(), nextDay.getUTCMonth() + 1, nextDay.getUTCDate());
    const termTomorrow = terms.find((t) => msYmd(t.at) === tomorrowKey) || null;

    const endOfDay = Date.UTC(y, m - 1, d, 23, 59, 59);
    let prevIdx = 0;
    for (let i = terms.length - 1; i >= 0; i--) {
      if (terms[i].at <= endOfDay) { prevIdx = i; break; }
    }
    const prevTerm = terms[prevIdx], nextTerm = terms[prevIdx + 1];
    const pt = new Date(prevTerm.at), nt = new Date(nextTerm.at);
    const daysSincePrevTerm = Math.round((dtMs - Date.UTC(pt.getUTCFullYear(), pt.getUTCMonth(), pt.getUTCDate())) / 86400000);
    const daysToNextTerm = Math.round((Date.UTC(nt.getUTCFullYear(), nt.getUTCMonth(), nt.getUTCDate()) - dtMs) / 86400000);

    const lyGan = ((lunar.year - 4) % 10 + 10) % 10;
    const lyZhi = ((lunar.year - 4) % 12 + 12) % 12;
    const lmGan = (WUHU[lyGan] + lunar.month - 1) % 10;
    const lmZhi = (2 + lunar.month - 1) % 12;

    const lichun = terms.filter((t) => t.index === 21 && new Date(t.at).getUTCFullYear() === y).pop();
    const bzYear = key < msYmd(lichun.at) ? y - 1 : y;
    const byGan = ((bzYear - 4) % 10 + 10) % 10;
    const byZhi = ((bzYear - 4) % 12 + 12) % 12;
    const [bmGan, bmZhi] = A.monthPillarOfDay(y, m, d);

    const dj = A.dayJiazi(y, m, d);
    const dg = dj % 10, dz = dj % 12;
    const dayGz = gz(dg, dz);
    const xunStart = (dz - dg + 12) % 12;
    const xunKong = Z.ZHI[(xunStart + 10) % 12] + Z.ZHI[(xunStart + 11) % 12];

    const almanac = A.ready() ? A.day(y, m, d) : null;
    const auspiciousTags = [];
    if (isTianShe(bmZhi, dayGz)) auspiciousTags.push('天赦日');
    if (almanac && almanac.huangDao) auspiciousTags.push(almanac.tianShen + '黃道');

    const tabooTags = [];
    if (termTomorrow && [0, 6, 12, 18].includes(termTomorrow.index)) tabooTags.push('四離日');
    if (termTomorrow && [3, 9, 15, 21].includes(termTomorrow.index)) tabooTags.push('四絕日');
    if (!lunar.isLeap && YANG_GONG.has(lunar.month * 100 + lunar.day)) tabooTags.push('楊公忌');
    if (SAN_NIANG.has(lunar.day)) tabooTags.push('三娘煞');
    if (YUE_JI.has(lunar.day)) tabooTags.push('月忌日');
    if (SHI_E.has(dayGz)) tabooTags.push('十惡大敗');

    const mansionIdx = ((18 + Math.round((dtMs - Date.UTC(2024, 0, 1)) / 86400000)) % 28 + 28) % 28;
    const mansion = MANSIONS[mansionIdx];

    const termHourIdx = termToday ? Z.hourZhi(new Date(termToday.at).getUTCHours()) : -1;
    const hours = Array.from({ length: 12 }, (_, hz) => {
      const hg = ((dg % 5) * 2 + hz) % 10;
      const shen = A.TIAN_SHEN[(hz + HOUR_SHEN_OFFSET[dz]) % 12];
      const hasTerm = !!termToday && termHourIdx === hz;
      return {
        zhiIndex: hz,
        ganZhi: Z.GAN[hg] + Z.ZHI[hz],
        range: HOUR_RANGES[hz],
        tianShen: shen,
        isHuangDao: HUANG_DAO.has(shen),
        hasSolarTerm: hasTerm,
        solarTermText: hasTerm ? termToday.name + ' ' + formatHm(termToday.at) : '',
      };
    });

    const dayOfYear = Math.round((dtMs - Date.UTC(y, 0, 1)) / 86400000) + 1;
    const isoWd = dt.getUTCDay() === 0 ? 7 : dt.getUTCDay();
    const weekOfYear = Math.max(1, Math.min(53, Math.floor((dayOfYear - isoWd + 10) / 7)));
    const festivals = festivalsFor(y, m, d, lunar, monthDays);
    const baiBaiTags = [];
    if (lunar.day === 1) baiBaiTags.push('初一');
    if (lunar.day === 15) baiBaiTags.push('十五');
    if (lunar.day === 2 || lunar.day === 16) baiBaiTags.push('做牙');

    const lunarShort = lunar.day === 1 ? lunarMonthText(lunar.month, lunar.isLeap) : lunarDayText(lunar.day);
    const termProgressText = termToday
      ? '今日 ' + formatHm(termToday.at) + ' 交【' + termToday.name + '】' + (isJie(termToday) ? '（換月節）' : '')
      : '已過' + prevTerm.name + ' ' + daysSincePrevTerm + ' 天 · 距' + nextTerm.name + ' ' + daysToNextTerm + ' 天（' + formatMdHm(nextTerm.at) + '）';

    return {
      y, m, d,
      dateText: y + '-' + two(m) + '-' + two(d),
      minguoText: minguoYearLabel(y),
      weekdayName: WEEKDAYS[dt.getUTCDay()],
      isWeekend: dt.getUTCDay() === 0 || dt.getUTCDay() === 6,
      dayOfYear, weekOfYear,
      constellation: zodiacSign(m, d),
      lunar, lunarMonthDays: monthDays,
      lunarShort,
      lunarFull: lunar.year + '年' + lunarMonthText(lunar.month, lunar.isLeap) + lunarDayText(lunar.day),
      zodiac: ZODIACS[lyZhi],
      moonPhase: moonPhase(lunar),
      lunarYearGz: gz(lyGan, lyZhi),
      lunarMonthGz: gz(lmGan, lmZhi),
      baziYearGz: gz(byGan, byZhi),
      baziYearZhi: byZhi,
      baziMonthGz: gz(bmGan, bmZhi),
      baziMonthZhi: bmZhi,
      dayGz, dayGan: dg, dayZhi: dz,
      dayNayin: B.nayinName([dg, dz]),
      xunKong,
      termToday: termToday ? { ...termToday, isJie: isJie(termToday), timeText: formatHm(termToday.at) } : null,
      prevTerm: { ...prevTerm, isJie: isJie(prevTerm), mdHm: formatMdHm(prevTerm.at) },
      nextTerm: { ...nextTerm, isJie: isJie(nextTerm), mdHm: formatMdHm(nextTerm.at) },
      daysSincePrevTerm, daysToNextTerm, termProgressText,
      festivals, baiBaiTags, auspiciousTags, tabooTags,
      isTianShe: auspiciousTags.includes('天赦日'),
      isHuangDao: !!(almanac && almanac.huangDao),
      gridBadgeGeneral: termToday ? termToday.name : (festivals[0] || lunarShort),
      seasonTag: seasonTagFor(y, m, d, terms),
      caiDir: CAI_DIRS[dg], xiDir: XI_DIRS[dg], fuDir: FU_DIRS[dg],
      yangGui: YANG_GUI[dg], yinGui: YIN_GUI[dg],
      taisuiDir: ZHI_DIRS[byZhi], suipoDir: ZHI_DIRS[(byZhi + 6) % 12],
      pengzu: PENGZU_GAN[dg] + ' · ' + PENGZU_ZHI[dz],
      taishen: TAISHEN[dj],
      mansionName: mansion[0], mansionGroup: mansion[1], mansionLucky: mansion[2],
      almanac, hours,
    };
  }

  function monthGrid(y, m) {
    const daysInMonth = new Date(Date.UTC(y, m, 0)).getUTCDate();
    const firstWd = new Date(Date.UTC(y, m - 1, 1)).getUTCDay();
    const out = Array(firstWd).fill(null);
    for (let d = 1; d <= daysInMonth; d++) out.push(dayInfo(y, m, d));
    return out;
  }

  function yearSolarTerms(year) {
    return B.solarTermsAround(year)
      .filter((t) => new Date(t.at).getUTCFullYear() === year)
      .sort((a, b) => a.at - b.at)
      .map((t) => {
        const dt = new Date(t.at);
        const y = dt.getUTCFullYear(), m = dt.getUTCMonth() + 1, d = dt.getUTCDate();
        const lunar = Z.toLunar({ y, m, d });
        return {
          index: t.index,
          name: t.name,
          isJie: isJie(t),
          at: t.at,
          dateText: y + '-' + two(m) + '-' + two(d),
          timeText: two(dt.getUTCHours()) + ':' + two(dt.getUTCMinutes()),
          lunar,
          lunarText: lunarMonthText(lunar.month, lunar.isLeap) + lunarDayText(lunar.day),
        };
      });
  }

  function zodiacAgeTable(baseYear, maxAge) {
    const n = maxAge || 100;
    return Array.from({ length: n }, (_, idx) => {
      const xuAge = idx + 1;
      const year = baseYear - xuAge + 1;
      const g = ((year - 4) % 10 + 10) % 10;
      const z = ((year - 4) % 12 + 12) % 12;
      return { xuAge, realAge: xuAge - 1, year, minguo: minguoYearLabel(year), ganZhi: gz(g, z), zodiac: ZODIACS[z] };
    });
  }

  function daysBetween(y1, m1, d1, y2, m2, d2) {
    return Math.round((Date.UTC(y2, m2 - 1, d2) - Date.UTC(y1, m1 - 1, d1)) / 86400000);
  }

  function offsetDate(y, m, d, deltaDays) {
    const dt = new Date(Date.UTC(y, m - 1, d) + deltaDays * 86400000);
    return { y: dt.getUTCFullYear(), m: dt.getUTCMonth() + 1, d: dt.getUTCDate() };
  }

  function searchAuspiciousDays(opts) {
    if (!A.ready()) return [];
    const span = opts.spanDays || 90;
    const kw = String(opts.yiKeyword || '').trim();
    const chongTarget = opts.avoidZodiac ? '沖' + opts.avoidZodiac : '';
    const avoidTaboo = opts.avoidTaboo !== false;
    const limit = opts.limit || 60;
    const out = [];
    const startMs = Date.UTC(opts.startY, opts.startM - 1, opts.startD);
    for (let i = 0; i < span; i++) {
      const cur = new Date(startMs + i * 86400000);
      const y = cur.getUTCFullYear(), m = cur.getUTCMonth() + 1, d = cur.getUTCDate();
      if (y < 1600 || y > 2600) continue;
      const info = dayInfo(y, m, d);
      const a = info.almanac;
      if (!a) continue;
      if (opts.weekendOnly && !info.isWeekend) continue;
      if (opts.huangDaoOnly && !a.huangDao) continue;
      if (avoidTaboo && info.tabooTags.length) continue;
      if (chongTarget && a.chong === chongTarget) continue;
      if (a.yi.includes('諸事不宜')) continue;
      if (kw && !a.yi.some((it) => it.includes(kw)) && !(kw === '天赦日' && info.isTianShe)) continue;
      out.push(info);
      if (out.length >= limit) break;
    }
    return out;
  }

  function searchByGanzhi(opts) {
    const lo = Math.max(1600, Math.min(2600, opts.startYear || 1900));
    const hi = Math.max(lo, Math.min(2600, opts.endYear || 2100));
    const dg = String(opts.dayGz || '').trim();
    const mg = String(opts.monthGz || '').trim();
    const yg = String(opts.yearGz || '').trim();
    if (!dg && !mg && !yg) return [];
    const limit = opts.limit || 50;
    const out = [];
    let ms = Date.UTC(lo, 0, 1);
    const endMs = Date.UTC(hi, 11, 31);
    while (ms <= endMs) {
      const cur = new Date(ms);
      const y = cur.getUTCFullYear(), m = cur.getUTCMonth() + 1, d = cur.getUTCDate();
      const dj = A.dayJiazi(y, m, d);
      const dText = gz(dj % 10, dj % 12);
      if (!dg || dText === dg) {
        const info = dayInfo(y, m, d);
        const mOk = !mg || info.baziMonthGz === mg || info.lunarMonthGz === mg;
        const yOk = !yg || info.baziYearGz === yg || info.lunarYearGz === yg;
        if (mOk && yOk) {
          out.push(info);
          if (out.length >= limit) break;
        }
      }
      ms += 86400000;
    }
    return out;
  }

  function monthPersonalMarkers(y, m, records, events) {
    const out = {};
    const daysInMonth = new Date(Date.UTC(y, m, 0)).getUTCDate();
    for (let d = 1; d <= daysInMonth; d++) {
      const l = Z.toLunar({ y, m, d });
      const marks = [];
      (records || []).forEach((r) => {
        const name = String((r && r.name) || '').trim();
        const ds = String((r && r.date) || '');
        const mt = /^(\d{4})-(\d{2})-(\d{2})/.exec(ds);
        if (!name || !mt) return;
        const ry = +mt[1], rm = +mt[2], rd = +mt[3];
        if (rm === m && rd === d) marks.push({ isBirthday: true, label: name + ' 國曆生日' });
        try {
          const bl = Z.toLunar({ y: ry, m: rm, d: rd });
          if (bl.month === l.month && bl.day === l.day && bl.isLeap === l.isLeap) {
            marks.push({ isBirthday: true, label: name + ' 農曆生日（' + lunarMonthText(bl.month, bl.isLeap) + lunarDayText(bl.day) + '）' });
          }
        } catch (_) {}
      });
      const key = y + '-' + two(m) + '-' + two(d);
      (events || []).forEach((ev) => {
        const ed = String((ev && ev.date) || '');
        if (ed === key || (ev && ev.year === y && !ed && m === 1 && d === 1)) {
          const title = String(ev.title || ev.summary || '事件').trim();
          const owner = String(ev.profile || '').trim();
          marks.push({ isBirthday: false, label: owner ? owner + '：' + title : title });
        }
      });
      if (marks.length) out[d] = marks;
    }
    return out;
  }

  function buildTermsIcs(year) {
    const terms = yearSolarTerms(year);
    const lines = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Ziwei Doushu//Perpetual Calendar//ZH',
      'CALSCALE:GREGORIAN',
    ];
    terms.forEach((row) => {
      const t = new Date(row.at);
      const stamp = t.getUTCFullYear() + two(t.getUTCMonth() + 1) + two(t.getUTCDate()) + 'T' + two(t.getUTCHours()) + two(t.getUTCMinutes()) + '00';
      lines.push('BEGIN:VEVENT', 'UID:ziwei-term-' + t.getUTCFullYear() + '-' + row.index + '@ziwei',
        'DTSTART;TZID=Asia/Taipei:' + stamp,
        'SUMMARY:' + row.name + '（' + (row.isJie ? '換月節' : '中氣') + '）',
        'DESCRIPTION:農曆 ' + row.lunarText + '｜' + row.timeText + ' 交節', 'END:VEVENT');
    });
    let ms = Date.UTC(year, 0, 1);
    const endMs = Date.UTC(year, 11, 31);
    while (ms <= endMs) {
      const dt = new Date(ms);
      const y = dt.getUTCFullYear(), m = dt.getUTCMonth() + 1, d = dt.getUTCDate();
      const info = dayInfo(y, m, d);
      if (info.isTianShe) {
        const stamp = y + two(m) + two(d);
        lines.push('BEGIN:VEVENT', 'UID:ziwei-tianshe-' + stamp + '@ziwei',
          'DTSTART;VALUE=DATE:' + stamp, 'SUMMARY:天赦日（' + info.dayGz + '日）',
          'DESCRIPTION:農曆 ' + info.lunarFull, 'END:VEVENT');
      }
      ms += 86400000;
    }
    lines.push('END:VCALENDAR');
    return lines.join('\r\n') + '\r\n';
  }

  const HOU_ICONS_BY_SEASON = {
    '春': ['🌱', '🌿', '🌸'],
    '夏': ['🌿', '🪷', '☀️'],
    '秋': ['🍃', '🌾', '🍁'],
    '冬': ['🧊', '❄️', '🏮'],
  };

  const SOLAR_TERM_META = [
    { order: 1, file: '01_lichun.webp', name: '立春', season: '春', accent: '#3E7B5A', milestone: '立', icon: '🌸', hous: ['東風解凍', '蟄蟲始振', '魚陟負冰'] },
    { order: 2, file: '02_yushui.webp', name: '雨水', season: '春', accent: '#3E7B5A', milestone: '', icon: '🌧', hous: ['獺祭魚', '候雁北', '草木萌動'] },
    { order: 3, file: '03_jingzhe.webp', name: '驚蟄', season: '春', accent: '#3E7B5A', milestone: '', icon: '🌱', hous: ['桃始華', '倉庚鳴', '鷹化為鳩'] },
    { order: 4, file: '04_chunfen.webp', name: '春分', season: '春', accent: '#3E7B5A', milestone: '分', icon: '🌗', hous: ['玄鳥至', '雷乃發聲', '始電'] },
    { order: 5, file: '05_qingming.webp', name: '清明', season: '春', accent: '#3E7B5A', milestone: '', icon: '🌈', hous: ['桐始華', '田鼠化為鴽', '虹始見'] },
    { order: 6, file: '06_guyu.webp', name: '穀雨', season: '春', accent: '#3E7B5A', milestone: '', icon: '🍃', hous: ['萍始生', '鳴鳩拂其羽', '戴勝降於桑'] },
    { order: 7, file: '07_lixia.webp', name: '立夏', season: '夏', accent: '#B85266', milestone: '立', icon: '🌿', hous: ['螻蟈鳴', '蚯蚓出', '王瓜生'] },
    { order: 8, file: '08_xiaoman.webp', name: '小滿', season: '夏', accent: '#B85266', milestone: '', icon: '🌾', hous: ['苦菜秀', '靡草死', '麥秋至'] },
    { order: 9, file: '09_mangzhong.webp', name: '芒種', season: '夏', accent: '#B85266', milestone: '', icon: '🌱', hous: ['螳螂生', '鵙始鳴', '反舌無聲'] },
    { order: 10, file: '10_xiazhi.webp', name: '夏至', season: '夏', accent: '#B85266', milestone: '至', icon: '☀️', hous: ['鹿角解', '蜩始鳴', '半夏生'] },
    { order: 11, file: '11_xiaoshu.webp', name: '小暑', season: '夏', accent: '#B85266', milestone: '', icon: '🎋', hous: ['溫風至', '蟋蟀居壁', '鷹始摯'] },
    { order: 12, file: '12_dashu.webp', name: '大暑', season: '夏', accent: '#B85266', milestone: '', icon: '✨', hous: ['腐草為螢', '土潤溽暑', '大雨時行'] },
    { order: 13, file: '13_liqiu.webp', name: '立秋', season: '秋', accent: '#B5762B', milestone: '立', icon: '🍂', hous: ['涼風至', '白露降', '寒蟬鳴'] },
    { order: 14, file: '14_chushu.webp', name: '處暑', season: '秋', accent: '#B5762B', milestone: '', icon: '🌾', hous: ['鷹乃祭鳥', '天地始肅', '禾乃登'] },
    { order: 15, file: '15_bailu.webp', name: '白露', season: '秋', accent: '#B5762B', milestone: '', icon: '💧', hous: ['鴻雁來', '玄鳥歸', '群鳥養羞'] },
    { order: 16, file: '16_qiufen.webp', name: '秋分', season: '秋', accent: '#B5762B', milestone: '分', icon: '🌗', hous: ['雷始收聲', '蟄蟲坯戶', '水始涸'] },
    { order: 17, file: '17_hanlu.webp', name: '寒露', season: '秋', accent: '#B5762B', milestone: '', icon: '🌼', hous: ['鴻雁來賓', '雀入大水為蛤', '菊有黃華'] },
    { order: 18, file: '18_shuangjiang.webp', name: '霜降', season: '秋', accent: '#B5762B', milestone: '', icon: '🍁', hous: ['豺乃祭獸', '草木黃落', '蟄蟲咸俯'] },
    { order: 19, file: '19_lidong.webp', name: '立冬', season: '冬', accent: '#3A6087', milestone: '立', icon: '🧊', hous: ['水始冰', '地始凍', '雉入大水為蜃'] },
    { order: 20, file: '20_xiaoxue.webp', name: '小雪', season: '冬', accent: '#3A6087', milestone: '', icon: '🌨', hous: ['虹藏不見', '天氣上升地氣下降', '閉塞而成冬'] },
    { order: 21, file: '21_daxue.webp', name: '大雪', season: '冬', accent: '#3A6087', milestone: '', icon: '❄️', hous: ['鶡鴠不鳴', '虎始交', '荔挺出'] },
    { order: 22, file: '22_dongzhi.webp', name: '冬至', season: '冬', accent: '#3A6087', milestone: '至', icon: '🌙', hous: ['蚯蚓結', '麋角解', '水泉動'] },
    { order: 23, file: '23_xiaohan.webp', name: '小寒', season: '冬', accent: '#3A6087', milestone: '', icon: '🐦', hous: ['雁北鄉', '鵲始巢', '雉始雊'] },
    { order: 24, file: '24_dahan.webp', name: '大寒', season: '冬', accent: '#3A6087', milestone: '', icon: '❄️', hous: ['雞始乳', '征鳥厲疾', '水澤腹堅'] },
  ];

  function solarTermMeta(termIndex) {
    const idx = ((termIndex + 3) % 24 + 24) % 24;
    const item = SOLAR_TERM_META[idx];
    return {
      ...item,
      assetPath: './solar_terms/' + item.file,
      houIcons: HOU_ICONS_BY_SEASON[item.season] || HOU_ICONS_BY_SEASON['冬'],
    };
  }

  function houIndexOf(daysSincePrevTerm) {
    return daysSincePrevTerm < 5 ? 0 : (daysSincePrevTerm < 10 ? 1 : 2);
  }

  function houStageLabel(houIdx) {
    return ['初候', '二候', '三候'][Math.max(0, Math.min(2, houIdx))];
  }

  function termProgressRatio(daysSincePrevTerm, daysToNextTerm) {
    const total = daysSincePrevTerm + daysToNextTerm;
    if (total <= 0) return 0;
    return Math.max(0, Math.min(1, daysSincePrevTerm / total));
  }

  function normalizeSolarBannerMode(v) {
    return v === 'minimal' || v === 'off' ? v : 'full';
  }

  const api = {
    ZODIACS, WEEKDAYS, LUNAR_MONTHS, LUNAR_DAYS, SOLAR_TERM_META,
    minguoYearLabel, zodiacSign, lunarDayText, lunarMonthText, moonPhase, daysInLunarMonth,
    dayInfo, monthGrid, yearSolarTerms, zodiacAgeTable, daysBetween, offsetDate,
    searchAuspiciousDays, searchByGanzhi, monthPersonalMarkers, buildTermsIcs,
    solarTermMeta, houIndexOf, houStageLabel, termProgressRatio, normalizeSolarBannerMode, formatHm,
  };
  if (isNode) module.exports = api;
  else root.PerpetualCalendar = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
