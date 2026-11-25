// mobile/time_stack.js - 時間尺度疊併：大限、流年、流月、流日、流時各取三張盤一組（大耕進階班 p7–9 疊宮）
// 與 app/time_stack.py、flutter_app/lib/time_stack.dart 逐條對應，由 app/fixtures/expected.json 三語言對跑。
// 規則說明見 app/time_stack.py 檔頭（徵兆沿用三代論、逆反、影響較小、視窗外的層不算徵兆）。

(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(require('./ziwei.js'));
  } else {
    root.ZiweiTimeStack = factory(root.Ziwei);
  }
})(typeof self !== 'undefined' ? self : this, function (Z) {
  'use strict';

  const WINDOWS = {
    '大限': ['本命', '大限'],
    '流年': ['本命', '大限', '流年'],
    '流月': ['大限', '流年', '流月'],
    '流日': ['流年', '流月', '流日'],
    '流時': ['流月', '流日', '流時'],
  };
  const SCALES = Object.keys(WINDOWS);
  const NATAL_SHA = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];
  const FLOW_PREFIX = '大年月日時';
  const MARKS = ['祿', '權', '科', '忌'];

  const flowKind = (name) => (name.length === 2 && FLOW_PREFIX.includes(name[0]) ? name[1] : null);
  const sorted = (a) => a.slice().sort();

  function view(chart, label, per) {
    if (!per) {
      const hua = {}, names = {};
      chart.palaces.forEach((p) => { Object.assign(hua, p.sihua); names[p.index] = p.name; });
      return { label, names, hua, flow: {} };
    }
    const hua = {};
    MARKS.forEach((mk) => { if (per.sihua && per.sihua[mk]) hua[per.sihua[mk]] = mk; });   // JS 運限四化為 標記→星
    return { label, names: per.names, hua, flow: per.stars || {} };
  }

  function cellLayer(chart, v, i) {
    const here = sorted(chart.palaces[i].stars);
    const there = sorted(chart.palaces[Z.opposite(i)].stars);
    const hua = here.filter((s) => v.hua[s]).map((s) => [s, v.hua[s]]);
    const chong = there.filter((s) => v.hua[s] === '忌').map((s) => [s, '忌']);
    const zhao = there.filter((s) => ['祿', '權', '科'].includes(v.hua[s])).map((s) => [s, v.hua[s]]);
    const flow = sorted(Object.keys(v.flow).filter((n) => v.flow[n] === i && flowKind(n)));
    const sha = (v.label === '本命' ? here.filter((s) => NATAL_SHA.includes(s)) : [])
      .concat(flow.filter((n) => ['羊', '陀'].includes(flowKind(n))));
    const lu = (v.label === '本命' && here.includes('祿存') ? ['祿存'] : []).concat(flow.filter((n) => flowKind(n) === '祿'));
    const bad = hua.filter(([, m]) => m === '忌').map(([s]) => s + '化忌')
      .concat(chong.map(([s]) => s + '化忌（沖）'), sha);
    const good = hua.filter(([, m]) => m !== '忌').map(([s, m]) => s + '化' + m)
      .concat(zhao.map(([s, m]) => s + '化' + m + '（照）'), lu);
    return { layer: v.label, name: v.names[i], hua, chong, flow, bad, good };
  }

  /** periods：層名 → 盤（大限、流年、小限、流月、流日、流時）；本命不用給 */
  function timeStack(chart, scale, periods) {
    const window = WINDOWS[scale];
    const missing = window.filter((w) => w !== '本命' && !periods[w]);
    const views = window.filter((w) => !missing.includes(w)).map((w) => view(chart, w, w === '本命' ? null : periods[w]));
    const small = scale === '流年' ? periods['小限'] : null;
    const cells = [];
    for (let i = 0; i < 12; i++) {
      const layers = views.map((v) => cellLayer(chart, v, i));
      const mains = sorted(chart.palaces[i].stars.filter((s) => Z.MAIN_STARS.includes(s)));
      const borrowed = mains.length ? [] : sorted(chart.palaces[Z.opposite(i)].stars.filter((s) => Z.MAIN_STARS.includes(s)));
      const top = layers[layers.length - 1];
      const reverse = !!(top.hua.length || top.chong.length || top.flow.some((n) => ['羊', '陀'].includes(flowKind(n))));
      const weak = [['凶', 'bad'], ['吉', 'good']]
        .filter(([, key]) => top[key].length && layers.length > 1 && !layers.slice(0, -1).some((x) => x[key].length))
        .map(([k]) => k);
      const stack = [];
      [['疊忌', (x) => x.hua.some(([, m]) => m === '忌')],
        ['疊祿', (x) => x.hua.some(([, m]) => m === '祿') || x.good.some((s) => s === '祿存' || flowKind(s) === '祿')],
        ['煞疊煞', (x) => x.bad.some((s) => !s.endsWith('）') && !s.includes('化'))]].forEach(([kind, test]) => {
        const hit = layers.filter(test).map((x) => x.layer);
        if (hit.length >= 2) stack.push([kind, hit]);
      });
      const same = [];
      layers.forEach((a, n) => layers.slice(n + 1).forEach((b) => { if (a.name === b.name) same.push([a.layer, b.layer]); }));
      cells.push({
        index: i,
        names: layers.map((x) => x.name),
        small: small ? small.names[i] : null,
        stars: mains,
        borrowed,
        layers,
        reverse,
        weak,
        stack,
        same,
        bad_layers: layers.filter((x) => x.bad.length).length,
        good_layers: layers.filter((x) => x.good.length).length,
      });
    }
    const highlights = cells
      .filter((c) => c.layers.length && (c.layers[c.layers.length - 1].bad.length || c.layers[c.layers.length - 1].good.length))
      .sort((a, b) => b.bad_layers - a.bad_layers || b.good_layers - a.good_layers || a.index - b.index)
      .map((c) => c.index);
    return { scale, window: views.map((v) => v.label), missing, cells, highlights };
  }

  /** 依年（與選填的農曆月、日、時支）取各層盤；介面直接用運限列選好的盤 */
  function stackPeriods(chart, year, month, day, hourZhi, leap) {
    const ov = Z.overlay(chart, year);
    const out = { '大限': ov.decade, '流年': ov.annual, '小限': ov.small };
    if (month != null) {
      out['流月'] = Z.monthPeriod(chart, year, month, !!leap);
      if (day != null) {
        const dp = Z.dayPeriod(chart, year, month, day, !!leap).period;
        out['流日'] = dp;
        if (hourZhi != null) out['流時'] = Z.hourPeriod(chart, dp, hourZhi);
      }
    }
    return out;
  }

  // 輔星（六吉、祿存、六煞）：解析裡看最上層宮名的老師說法（同 time_stack.dart stackAuxStars）
  const AUX_STARS = ['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];

  /** 老師的星曜在宮條目（star_palace）→ 一行：簡少年、吳明光各取前兩點 */
  function stackAuxText(entries) {
    const parts = [];
    ['簡少年', '吳明光'].forEach((t) => {
      const e = (entries || []).find((x) => x.teacher === t);
      if (!e) return;
      const text = Array.isArray(e.text) ? e.text.slice(0, 2).join('、') : String(e.text || '');
      if (text) parts.push(t + '：' + text);
    });
    return parts.length ? parts.join('；') : null;
  }

  /** 一格的參考解析：[[種類, 文字]]（同 time_stack.dart stackReading）。
   *  extra：{ natalStars 這一格的本命星曜, auxPalace(星, 宮) 輔星老師說法, rules overlay_rules.json } */
  function stackReading(ts, index, meaning, starPalace, pn, extra) {
    pn = pn || ((x) => x);
    const ex = extra || {};
    const c = ts.cells[index];
    if (!c.layers.length) return [];
    const lab = (x) => x.layer + pn(x.name);
    // 宮義去掉「講義以…為主」這類編注，只留宮位本身的意思
    const mean = (name) => meaning(name).replace(/[。．]+$/, '').split('；').filter((x) => !x.includes('講義')).join('；');
    const down = c.layers.slice().reverse();
    const top = down[0];
    const out = [['head', lab(top) + '（' + Z.ZHI[index] + '）' + (down.length > 1 ? '疊 ' + down.slice(1).map(lab).join('、') : '')]];
    for (let k = 0; k < down.length - 1; k++) {
      const u = down[k], d = down[k + 1];
      out.push(['pair', u.name === d.name
        ? lab(u) + '與' + lab(d) + '同名相疊：這個主題在兩層時間都被凸顯。'
        : lab(u) + '疊' + lab(d) + '：在乎的是「' + mean(u.name) + '」，以「' + mean(d.name) + '」的狀況為基礎（下面影響上面）。']);
    }
    if (c.small != null) out.push(['small', '小限' + pn(c.small) + '：自己今年的想法、做法落在這一格（小限與流年同層，流年是外界給的影響）。']);
    const stars = c.stars.length ? c.stars : c.borrowed;
    if (!stars.length) out.push(['star', '空宮，對宮也沒有主星，看輔星與四化。']);
    else if (!c.stars.length) out.push(['star', '空宮，借對宮 ' + stars.join('、') + ' 來看。']);
    const seen = new Set();
    down.forEach((x) => {
      if (seen.has(x.name)) return;
      seen.add(x.name);
      stars.forEach((s) => {
        const t = starPalace(s, x.name);
        if (t) out.push(['star', s + '在' + pn(x.name) + '（' + x.layer + '）：' + t]);
      });
    });
    if (ex.auxPalace) {
      AUX_STARS.forEach((s) => {
        if (!(ex.natalStars || []).includes(s)) return;
        const t = ex.auxPalace(s, top.name);
        if (t) out.push(['aux', s + '在' + pn(top.name) + '（' + top.layer + '）：' + t]);
      });
    }
    // 進階班疊宮原句：各層宮名都對上（視窗外的層不算），有指定主星時本宮要有其中一顆
    const keyOf = { '本命': 'natal', '大限': 'decade', '流年': 'annual' };
    const named = {};
    c.layers.forEach((x) => { if (keyOf[x.layer]) named[keyOf[x.layer]] = x.name; });
    if (c.small != null) named.small = c.small;
    ((ex.rules && ex.rules.stack) || []).forEach((r) => {
      if (Object.keys(r.when).some((k) => named[k] !== r.when[k])) return;
      if (r.stars && r.stars.length && !r.stars.some((s) => c.stars.includes(s))) return;
      const lt = [['annual', '流年'], ['small', '小限'], ['decade', '大限'], ['natal', '本命']]
        .filter(([k]) => r.when[k] != null).map(([k, label]) => label + pn(r.when[k])).join('疊');
      const src = r.source || {};
      const pages = (src.pages || [src.page]).filter((p) => p != null).map((p) => 'p' + p).join('、');
      out.push(['rule', '進階班疊宮（' + lt + '）：' + r.reading + '（' + (src.book || '進階班') + ' ' + pages + '）']);
    });
    down.forEach((x) => {
      const parts = [];
      if (x.bad.length) parts.push('凶 ' + x.bad.join('、'));
      if (x.good.length) parts.push('吉 ' + x.good.join('、'));
      out.push(['sign', lab(x) + '：' + (parts.length ? parts.join('；') : '沒有四化、煞忌')]);
    });
    if (c.reverse) out.push(['note', '最上層（' + top.layer + '）在本宮有四化或煞忌：也要考量上方逆反影響下方。']);
    c.weak.forEach((k) => out.push(['note', top.layer + '的' + k + '徵兆在較大的時間層都沒有出現：大的時間單位沒有跡象，小的時間區段影響也小。']));
    if (c.layers.length >= 3 && c.bad_layers === c.layers.length) out.push(['note', '三層都有凶徵兆：三代都有徵兆，事件才會發生（三代論）。']);
    if (c.layers.length >= 3 && c.good_layers === c.layers.length) out.push(['note', '三層都有吉徵兆：好事三代都有好徵兆（三代論）。']);
    c.stack.forEach(([kind, ls]) => out.push(['note', kind + '：' + ls.join('、') + '同在這一格。']));
    out.push(['src', '依據：大耕進階班 p7–9 疊宮（宮位疊併、逆反、大小時間單位）；徵兆判定沿用三代論的簡化規則。以上是參考整理，不是斷語。']);
    return out;
  }

  return { WINDOWS, SCALES, AUX_STARS, timeStack, stackPeriods, stackReading, stackAuxText, flowKind };
});
