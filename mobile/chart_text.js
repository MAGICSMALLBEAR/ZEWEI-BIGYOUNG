/**
 * 結構化命盤文字（PWA 版）：整張盤排成純文字，方便複製貼到外部 AI 提問。
 * 逐行對應 flutter_app/lib/chart_text.dart；以 flutter_app/tool/export_chart_text.dart 產生的
 * app/fixtures/chart_text.json 對跑（chart_text_test.mjs）。依賴 ziwei.js、bazi.js、tools.js、prefs.js。
 */
(function (root) {
  'use strict';
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;
  const T = isNode ? require('./tools.js') : root.ZiweiTools;
  const B = isNode ? require('./bazi.js')(Z) : root.Bazi;
  const P = () => globalThis.ZiweiPrefs || (isNode ? require('./prefs.js') : null);
  const pn = (n) => { const p = P(); return p ? p.pn(n) : n; };
  const palaceText = (s) => { const p = P(); return p ? p.palaceText(s) : s; };
  const HUAS = ['祿', '權', '科', '忌'];
  const pad2 = (n) => String(n).padStart(2, '0');
  const full = (n) => (n.endsWith('宮') ? n : n + '宮');
  const pnFull = (n) => full(pn(n));

  function star(p, s) {
    const raw = (p.brightness || {})[s];
    const b = raw && P() ? P().annotatedName('brightness', raw) : raw;
    const h = (p.sihua || {})[s];
    return s + (b ? '(' + b + ')' : '') + (h ? '化' + h : '');
  }

  function whereNatal(c, s) {
    const p = c.palaces.find((x) => x.stars.includes(s));
    return p ? pnFull(p.name) + '（' + p.zhi + '）' : '（盤上無此星）';
  }

  const schoolLine = (s) => '派別設定：庚干' + s.geng + '、戊干' + s.wu + '、壬干' + s.ren + '、癸干' + s.gui + '、' +
    '閏月' + s.leap + '、晚子時' + s.lateZi + '、換年' + s.yearSwitch + '、火鈴' + s.huoLing + '、天馬' + s.tianma + '、' +
    '小限' + s.xiaoxian + '、亮度' + s.brightnessSchool + '、' + s.chartMode;

  function periodLines(c, p) {
    const label = p.label.startsWith(p.kind + ' ') ? p.label.slice(p.kind.length + 1) : p.label;
    const head = p.kind + '：' + label + (p.kind === '小限' || !p.gz || p.label.includes(p.gz) ? '' : '（' + p.gz + '）') + '，' +
      p.kind + '命宮在' + Z.ZHI[p.mingIndex] + '（本命' + pnFull(c.palaces[p.mingIndex].name) + '）';
    const sh = p.sihua || {};
    if (!Object.keys(sh).length) return [head];
    const hua = HUAS.filter((h) => sh[h]).map((h) => sh[h] + '化' + h + '入' + whereNatal(c, sh[h]));
    return [head, '　' + p.kind + '四化：' + hua.join('、')];
  }

  /** opts: { periods: [Period...]（大限→流年→小限→流月→流日→流時）, year, age, footer（false＝不加給外部 AI 的提示行） } */
  function chartText(c, opts) {
    const o = opts || {};
    const periods = o.periods || [];
    const quad = Z.sihuaQuad(c.yearGan, c.school || c.geng);
    const sihua = HUAS.map((h, k) => quad[k] + '化' + h + '入' + whereNatal(c, quad[k]));
    const selfHua = T.selfHuaOf(c);
    const b = c.birthSolar;
    const lunar = c.lunar.year + '年' + (c.lunar.isLeap ? '閏' : '') + c.lunar.month + '月' + c.lunar.day + '日';
    const shen = c.palaces[c.shenIndex];
    const lines = [
      '【紫微斗數命盤】',
      '性別：' + c.gender,
      '公曆：' + b.y + '-' + pad2(b.m) + '-' + pad2(b.d) + ' ' + pad2(b.h) + ':' + pad2(b.mi),
      '農曆：' + lunar + '（' + Z.ZHI[c.hourZhi] + '時），' + Z.GAN[c.yearGan] + Z.ZHI[c.yearZhi] + '年',
      '八字：' + B.pillarsText(B.baziPillars(c)),
      '五行局：' + c.bureau,
      '命宮：' + c.palaces[c.mingIndex].zhi + '；身宮：' + shen.zhi + '（' + pnFull(shen.name) + '）',
      '生年四化：' + sihua.join('、'),
      schoolLine(c.school),
    ];
    if (c.school.childhood !== '全書童限') lines.push('起運前算法：' + c.school.childhood);
    if (c.twinOrder >= 3) lines.push('多胞胎：第 ' + c.twinOrder + ' 胎，原盤' + c.school.multipleBirthPalace + '立極（手動指定）');
    if (b.y < 1900 || b.y > 2100) lines.push('曆法：前推格里曆、UTC+8 現代農曆回推；可能與歷代官曆不同，遠期近午夜可能差一天。');
    if (c.twinOrder === 2) lines.push('雙胞胎：次胎（以遷移立極）');
    lines.push('', '【十二宮】（星曜後括號為亮度；化祿權科忌為生年四化）');
    for (const name of Z.PALACE_NAMES) {
      const i = c.palaces.findIndex((p) => p.name === name);
      const p = c.palaces[i];
      const mains = p.stars.filter((s) => Z.MAIN_STARS.includes(s)).map((s) => star(p, s));
      const others = p.stars.filter((s) => !Z.MAIN_STARS.includes(s)).map((s) => star(p, s));
      const dec = p.decade ? '｜大限' + p.decade[0] + '-' + p.decade[1] + '歲' : '';
      const sh = selfHua.filter((h) => h.palace === i).map((h) => h.kind + '自化' + h.hua + '（' + h.star + '）');
      lines.push(pnFull(p.name) + '（' + p.gan + p.zhi + '）' + dec +
        (i === c.shenIndex ? '｜身宮' : '') +
        '｜主星：' + (mains.length ? mains.join('、') : '無（空宮）') +
        '｜其他：' + (others.length ? others.join('、') : '無') +
        (sh.length ? '｜' + sh.join('、') : ''));
    }
    if (periods.length) {
      lines.push('', '【運限】' + (o.year == null ? '' : o.year + '年') + (o.age == null ? '' : '（虛歲' + o.age + '）'));
      for (const p of periods) lines.push(...periodLines(c, p));
    }
    if (o.footer !== false) lines.push('', '（以上由紫微斗數排盤 App 產生。請依此命盤，以紫微斗數的宮位、星曜與四化分析，並說明依據哪一宮、哪些星。）');
    return palaceText(lines.join('\n'));
  }

  /** 高解析長圖下半的文字：整盤文字逐行；隱私遮罩時去掉公曆、農曆、八字三行（同 chart_text.dart longImageLines） */
  function longImageLines(text, privacy) {
    const ls = String(text || '').split('\n');
    return privacy ? ls.filter((l) => !/^(公曆|農曆|八字)：/.test(l)) : ls;
  }

  // AI 回答裡的宮名（點了回盤面標出該宮；同 chart_text.dart palaceMentions）
  const MENTION_RE = /(大限|流年|小限)?(命|兄弟|夫妻|子女|財帛|疾厄|遷移|交友|僕役|奴僕|官祿|事業|田宅|福德|父母)宮/g;
  /** 文字裡提到的宮名：[起點, 終點, 地支索引]。「大限／流年／小限」開頭的取該運限的宮（沒疊運限時不連結），其餘取本命 */
  function palaceMentions(text, c, ov) {
    const out = [], s = String(text || '');
    MENTION_RE.lastIndex = 0;
    let m;
    while ((m = MENTION_RE.exec(s))) {
      const name = Z.palaceName(m[2] + '宮');
      let idx = -1;
      if (!m[1]) idx = c.palaces.findIndex((p) => p.name === name);
      else if (ov) {
        const per = m[1] === '大限' ? ov.decade : m[1] === '流年' ? ov.annual : ov.small;
        Object.keys(per.names).forEach((k) => { if (Z.palaceName(per.names[k]) === name) idx = Number(k); });
      }
      if (idx >= 0) out.push([m.index, m.index + m[0].length, idx]);
    }
    return out;
  }

  const api = { chartText, periodLines, longImageLines, palaceMentions };
  if (isNode) module.exports = api;
  else root.ZiweiChartText = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
