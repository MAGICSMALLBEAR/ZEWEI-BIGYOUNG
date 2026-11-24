/* 四柱與節氣（對應 flutter_app/lib/bazi.dart，與 app/fixtures/bazi.json 對跑）
   - 紫微四柱：年月依農曆（與排盤及教材截圖一致）
   - 八字四柱：年以立春、月以「節」交接；日柱、時柱相同
   節氣時刻以東八區（VSOP87D 太陽視黃經＋章動＋光行差）計算，1900–2100 與官方交節誤差約 ±1 分鐘；1600–1900／2100–2600 受 ΔT 推算影響可能達數分鐘。
   瀏覽器：window.Bazi；node：module.exports（需傳入 Ziwei 引擎）。 */
(function (root) {
  'use strict';

  const JIEQI = ['春分', '清明', '穀雨', '立夏', '小滿', '芒種', '夏至', '小暑', '大暑', '立秋', '處暑', '白露',
    '秋分', '寒露', '霜降', '立冬', '小雪', '大雪', '冬至', '小寒', '大寒', '立春', '雨水', '驚蟄'];
  const NAYIN = ['海中金', '爐中火', '大林木', '路旁土', '劍鋒金', '山頭火', '澗下水', '城頭土', '白蠟金', '楊柳木',
    '泉中水', '屋上土', '霹靂火', '松柏木', '長流水', '沙中金', '山下火', '平地木', '壁上土', '金箔金',
    '覆燈火', '天河水', '大驛土', '釵釧金', '桑柘木', '大溪水', '沙中土', '天上火', '石榴木', '大海水'];
  const WUHU = [2, 4, 6, 8, 0, 2, 4, 6, 8, 0];
  const DAY0 = Date.UTC(1949, 9, 1); // 甲子日
  const NEAR_TERM_HOURS = 1;
  const MIN = 60000;

  function make(Z) {
    const cache = {};
    const isJie = (t) => (t.index * 15 - 315) % 30 === 0;

    function fromJd(jd) {
      const d = Z.dateFromJd(jd);
      return Date.UTC(d.y, d.m - 1, d.d) + Math.round(d.hours * 60) * MIN;
    }

    /** 某年 3 月春分起的 24 個節氣；at 為東八區牆上時間（以 UTC 毫秒存） */
    function termsFrom(year) {
      if (!cache[year]) {
        const base = Z.jdFromYmd(year, 3, 20, 12);
        cache[year] = Array.from({ length: 24 }, (_, i) =>
          ({ index: i, name: JIEQI[i], at: fromJd(Z.solarTermLocal(base + i * 365.2422 / 24, i * 15)) }));
      }
      return cache[year];
    }

    const around = (y) => [...termsFrom(y - 1), ...termsFrom(y), ...termsFrom(y + 1)].sort((a, b) => a.at - b.at);
    const birthOf = (c) => Date.UTC(c.birthSolar.y, c.birthSolar.m - 1, c.birthSolar.d, c.birthSolar.h, c.birthSolar.mi || 0);
    const yearOf = (ms) => new Date(ms).getUTCFullYear();

    function birthTerm(c) {
      const birth = birthOf(c);
      const ts = around(c.birthSolar.y);
      for (let i = ts.length - 1; i >= 0; i--) {
        if (ts[i].at <= birth) {
          const prev = ts[i], next = ts[i + 1];
          const since = Math.trunc((birth - prev.at) / MIN), until = Math.trunc((next.at - birth) / MIN);
          return {
            previous: prev, next, birth, sinceMinutes: since, untilMinutes: until,
            nearJie: (isJie(prev) && since < NEAR_TERM_HOURS * 60) || (isJie(next) && until < NEAR_TERM_HOURS * 60),
          };
        }
      }
      throw new Error('找不到 ' + c.birthSolar.y + ' 年的節氣');
    }

    /** 紫微四柱 [[干,支]]：年月依農曆；日柱依西曆日（晚子時依門派算隔日）；時柱五鼠遁 */
    function ziweiPillars(c) {
      const late = c.birthSolar.h === 23 && (c.school || Z.DEFAULT_SCHOOL).lateZi === '隔日' ? 1 : 0;
      const days = Math.round((Date.UTC(c.birthSolar.y, c.birthSolar.m - 1, c.birthSolar.d) - DAY0) / 86400000) + late;
      const dz = ((days % 60) + 60) % 60;
      const day = [dz % 10, dz % 12];
      const mNo = c.lunar.month;
      return [[c.yearGan, c.yearZhi],
        [(WUHU[c.yearGan] + mNo - 1) % 10, (2 + mNo - 1) % 12],
        day,
        [((day[0] % 5) * 2 + c.hourZhi) % 10, c.hourZhi]];
    }

    /** 八字四柱：年以立春、月以節交接；日、時柱沿用紫微四柱 */
    function baziPillars(c) {
      const birth = birthOf(c);
      const ts = around(c.birthSolar.y);
      const lichun = ts.filter((t) => t.index === 21 && yearOf(t.at) === c.birthSolar.y).pop();
      const y = birth < lichun.at ? c.birthSolar.y - 1 : c.birthSolar.y;
      const yg = ((y - 4) % 10 + 10) % 10, yz = ((y - 4) % 12 + 12) % 12;
      const jie = ts.filter((t) => isJie(t) && t.at <= birth).pop();
      const k = Math.floor((((jie.index * 15 - 315) % 360) + 360) % 360 / 30); // 0 = 寅月
      const zp = ziweiPillars(c);
      return [[yg, yz], [(WUHU[yg] + k) % 10, (2 + k) % 12], zp[2], zp[3]];
    }

    const gz = (p) => Z.GAN[p[0]] + Z.ZHI[p[1]];
    const sexagenary = (g, z) => { for (let i = 0; i < 60; i++) if (i % 10 === g && i % 12 === z) return i; return -1; };
    const nayinName = (p) => NAYIN[Math.floor(sexagenary(p[0], p[1]) / 2)];
    const pillarsText = (ps) => ps.map(gz).join(' ');
    const nayinText = (ps) => ps.map(nayinName).join(' ');
    const two = (n) => String(n).padStart(2, '0');
    const md = (ms) => { const t = new Date(ms); return (t.getUTCMonth() + 1) + '/' + t.getUTCDate() + ' ' + two(t.getUTCHours()) + ':' + two(t.getUTCMinutes()); };
    const iso = (ms) => { const t = new Date(ms); return t.getUTCFullYear() + '-' + two(t.getUTCMonth() + 1) + '-' + two(t.getUTCDate()) + 'T' + two(t.getUTCHours()) + ':' + two(t.getUTCMinutes()); };

    function span(minutes) {
      const hours = Math.trunc(minutes / 60), days = Math.trunc(hours / 24), h = hours % 24;
      if (days === 0) return (h === 0 ? '不到 1' : h) + ' 小時';
      return h === 0 ? days + ' 天' : days + ' 天 ' + h + ' 小時';
    }

    const birthTermText = (b) => '生於' + b.previous.name + '後 ' + span(b.sinceMinutes) +
      '（約 ' + md(b.previous.at) + ' 交節）；距' + b.next.name + ' ' + span(b.untilMinutes);

    const precisionNote = (year) => (year >= 1900 && year <= 2100)
      ? '時區：東八區 UTC+8（VSOP87D 太陽視黃經＋章動與光行差）；1900–2100 與天文台官方交節誤差約 ±1 分鐘。'
      : '時區：東八區 UTC+8（VSOP87D 太陽視黃經＋ΔT 分段推算）；此年代（' + year + ' 年）受地球自轉 ΔT 估算不確定性影響，交節誤差可能達數分鐘至十餘分鐘。';

    function nearestJie(birthMs) {
      const y = yearOf(birthMs);
      const jies = around(y).filter(isJie);
      let best = jies[0], bestAbs = Math.abs(birthMs - best.at);
      for (let i = 1; i < jies.length; i++) {
        const d = Math.abs(birthMs - jies[i].at);
        if (d < bestAbs) { best = jies[i]; bestAbs = d; }
      }
      const signedMinutes = Math.round((birthMs - best.at) / MIN);
      return { term: best, signedMinutes, isLichun: best.index === 21 };
    }

    function formatTermOffset(termName, signedMinutes) {
      if (signedMinutes === 0) return '正好落在' + termName + '交節時刻';
      const absMin = Math.abs(signedMinutes);
      const days = Math.trunc(absMin / 1440), hours = Math.trunc((absMin % 1440) / 60), mins = absMin % 60;
      const parts = [];
      if (days > 0) parts.push(days + ' 天');
      if (hours > 0) parts.push(hours + ' 小時');
      if (days === 0 && (mins > 0 || hours === 0)) parts.push(mins + ' 分鐘');
      return '生於' + termName + '交節' + (signedMinutes < 0 ? '前' : '後') + ' ' + parts.join(' ');
    }

    function changedPillarLabels(a, b) {
      const labels = ['年柱', '月柱', '日柱', '時柱'];
      return labels.filter((_, i) => a[i][0] !== b[i][0] || a[i][1] !== b[i][1]);
    }

    // ---------------------------------------------------------------- 十神、藏干、大運、日主強弱（同 bazi.dart）
    const WUXING = ['木', '火', '土', '金', '水'];
    const ganElement = (g) => Math.floor(g / 2);
    const HIDDEN = [[9], [5, 9, 7], [0, 2, 4], [1], [4, 1, 9], [2, 4, 6], [3, 5], [5, 3, 1], [6, 8, 4], [7], [4, 7, 3], [8, 0]];
    const TEN_GOD_NAMES = ['比肩', '劫財', '食神', '傷官', '偏財', '正財', '七殺', '正官', '偏印', '正印'];
    const TEN_GOD_SHORT = ['比', '劫', '食', '傷', '才', '財', '殺', '官', '梟', '印'];
    const tenGodIndex = (day, g) => ((ganElement(g) - ganElement(day) + 5) % 5) * 2 + (day % 2 === g % 2 ? 0 : 1);
    const tenGodOf = (day, g) => TEN_GOD_SHORT[tenGodIndex(day, g)];
    const stemTenGods = (p) => p.map((x, i) => (i === 2 ? '主' : tenGodOf(p[2][0], x[0])));
    const hiddenTenGods = (p) => p.map((x) => HIDDEN[x[1]].map((g) => tenGodOf(p[2][0], g)));

    /** 八字大運：陽年男、陰年女順行；起運＝出生到下一個（順）或上一個（逆）節，分鐘 × 120 折算（年 360 天、月 30 天） */
    function baziLuck(c) {
      const p = baziPillars(c);
      const forward = (p[0][0] % 2 === 0) === (c.gender === '男');
      const birth = birthOf(c);
      const jies = around(c.birthSolar.y).filter(isJie);
      const term = forward ? jies.find((t) => t.at > birth) : jies.filter((t) => t.at <= birth).pop();
      const minutes = Math.round((forward ? term.at - birth : birth - term.at) / MIN);
      const d = forward ? 1 : -1;
      const pillars = Array.from({ length: 10 }, (_, i) => [((p[1][0] + d * (i + 1)) % 10 + 10) % 10, ((p[1][1] + d * (i + 1)) % 12 + 12) % 12]);
      const years = Math.floor(minutes / 4320), months = Math.floor((minutes % 4320) / 360), days = Math.floor((minutes % 360) / 12);
      const startAge = years + 1, lunarYear = c.lunar.year;
      return {
        forward, term, minutes, pillars, years, months, days, startAge, lunarYear,
        ageAt: (i) => startAge + i * 10,
        yearAt: (i) => lunarYear + startAge + i * 10 - 1,
        stepAtAge: (age) => { if (age < startAge) return null; const i = Math.floor((age - startAge) / 10); return i < pillars.length ? i : null; },
        startText: '出生後 ' + years + ' 年 ' + months + ' 月 ' + days + ' 天起運',
      };
    }

    /** 日主強弱：天干每字 10 分；地支年 10、月令 30、日 15、時 15 依藏干 1／7:3／6:3:1 分配；同我與生我合計（滿分 100） */
    const BRANCH_W = [10, 30, 15, 15], PILLAR = ['年', '月', '日', '時'];
    const ratio = (n) => (n === 1 ? [10] : n === 2 ? [7, 3] : [6, 3, 1]);
    function dayStrength(c) {
      const p = baziPillars(c), day = p[2][0];
      const ally = (g) => { const r = (ganElement(g) - ganElement(day) + 5) % 5; return r === 0 || r === 4; };
      const parts = [];
      let tenths = 0;
      for (let i = 0; i < 4; i++) {
        if (i !== 2) {
          const g = p[i][0], pts = ally(g) ? 100 : 0;
          tenths += pts;
          parts.push([PILLAR[i] + '干', Z.GAN[g], tenGodOf(day, g), pts]);
        }
        const hs = HIDDEN[p[i][1]], r = ratio(hs.length);
        hs.forEach((g, k) => {
          const pts = ally(g) ? BRANCH_W[i] * r[k] : 0;
          tenths += pts;
          parts.push([PILLAR[i] + '支' + Z.ZHI[p[i][1]], Z.GAN[g], tenGodOf(day, g), pts]);
        });
      }
      const score = Math.floor((tenths + 5) / 10);
      const label = score >= 60 ? '身強' : score >= 50 ? '偏強' : score >= 40 ? '偏弱' : '身弱';
      return { score, label, parts, deLing: ally(HIDDEN[p[1][1]][0]) };
    }
    const dayStrengthText = (c) => { const p = baziPillars(c), s = dayStrength(c); return Z.GAN[p[2][0]] + WUXING[ganElement(p[2][0])] + '　' + s.label + ' ' + s.score + ' 分'; };
    const baziLuckText = (c) => { const l = baziLuck(c); return l.years + '年' + l.months + '月' + l.days + '天起運・虛歲' + l.startAge + '・' + (l.forward ? '順' : '逆') + '行'; };

    return { JIEQI, NAYIN, NEAR_TERM_HOURS, solarTermsAround: around, birthTerm, ziweiPillars, baziPillars,
      gz, nayinName, pillarsText, nayinText, birthTermText, iso, precisionNote, nearestJie, formatTermOffset, changedPillarLabels,
      WUXING, ganElement, HIDDEN, TEN_GOD_NAMES, TEN_GOD_SHORT, tenGodIndex, tenGodOf, stemTenGods, hiddenTenGods,
      baziLuck, dayStrength, dayStrengthText, baziLuckText };
  }

  if (typeof module !== 'undefined' && module.exports) module.exports = make;
  else root.Bazi = make(root.Ziwei);
}(typeof globalThis !== 'undefined' ? globalThis : this));
