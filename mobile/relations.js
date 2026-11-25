// mobile/relations.js - 看一個宮位的四面：三方四正（含三合拱）、夾宮、暗合宮
// 簡少年 ch11-1 p14–19、ch10-1 p123–131；大耕入門班 p034–036「坐照沖夾拱會」。
// 與 app/relations.py、flutter_app/lib/relations.dart 逐條對應，由 app/fixtures/expected.json 三語言對跑。

(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(require('./ziwei.js'));
  } else {
    root.ZiweiRelations = factory(root.Ziwei);
  }
})(typeof self !== 'undefined' ? self : this, function (Z) {
  'use strict';

  const GOOD_STARS = ['左輔', '右弼', '文昌', '文曲', '天魁', '天鉞', '祿存', '天馬'];
  const BAD_STARS = ['擎羊', '陀羅', '火星', '鈴星', '地空', '地劫'];
  const FLOW_KIND = { '祿': '祿存', '羊': '擎羊', '陀': '陀羅', '魁': '天魁', '鉞': '天鉞',
    '昌': '文昌', '曲': '文曲', '馬': '天馬' };
  const LU_STARS = ['祿存'];
  const STAR_PAIRS = [
    ['紫府夾', '吉', '紫微', '天府'],
    ['日月夾', '吉', '太陽', '太陰'],
    ['昌曲夾', '吉', '文昌', '文曲'],
    ['左右夾', '吉', '左輔', '右弼'],
    ['魁鉞夾', '吉', '天魁', '天鉞'],
    ['火鈴夾', '凶', '火星', '鈴星'],
    ['空劫夾', '凶', '地空', '地劫'],
    ['羊陀夾', '凶', '擎羊', '陀羅'],
  ];
  const HUA_PAIRS = { '祿祿': '雙祿夾', '權權': '雙權夾', '科科': '雙科夾',
    '祿權': '祿權夾', '權科': '科權夾', '祿科': '祿科夾' };
  const HUA_RANK = { '祿': 0, '權': 1, '科': 2, '忌': 3 };
  const GONG_PAIRS = [['左右拱', '左輔', '右弼'], ['昌曲拱', '文昌', '文曲'], ['魁鉞拱', '天魁', '天鉞']];
  const ANHE_MEANING = { '祿': '不為人知的錢', '權': '實際上權力很大但沒人知道',
    '科': '專業圈、小圈子出名', '忌': '不為人知的痛苦' };
  const ANHE_NOTES = [
    [['疾厄', '遷移'], '疾厄暗合遷移：身體狀況受外出影響，遷移宮好則外出身體也爽快', 126],
    [['福德', '兄弟'], '福德暗合兄弟：精神狀況與手足、母親的相處有關，兄弟宮有祿則手足、母親帶來快樂', 129],
  ];
  const ROLE_WEIGHT = { '本宮': 1, '對宮': 1, '三方': 0.5 };
  const MARKS = ['祿', '權', '科', '忌'];

  /** 要疊的層：[名稱, 星→祿權科忌, 流曜→宮位]。本命一定有；給 overlay 時加大限、流年 */
  function relationLayers(chart, ov) {
    const natal = {};
    chart.palaces.forEach((p) => Object.assign(natal, p.sihua));
    const flip = (per) => {
      const out = {};
      MARKS.forEach((mk) => { if (per.sihua && per.sihua[mk]) out[per.sihua[mk]] = mk; });
      return out;
    };
    const out = [['本命', natal, {}]];
    if (ov) {
      out.push(['大限', flip(ov.decade), Object.assign({}, ov.decade.stars || {})]);
      out.push(['流年', flip(ov.annual), Object.assign({}, ov.annual.stars || {})]);
    }
    return out;
  }

  function kindOf(name) {
    if (GOOD_STARS.includes(name) || BAD_STARS.includes(name) || Z.MAIN_STARS.includes(name)) return name;
    if (name.length === 2 && '大年'.includes(name[0])) return FLOW_KIND[name[1]] || null;
    return null;
  }

  function starsAt(chart, layers, j) {
    const out = chart.palaces[j].stars.slice().sort();
    layers.forEach(([, , flow]) => {
      out.push(...Object.keys(flow).filter((n) => flow[n] === j && kindOf(n)).sort());
    });
    return out;
  }

  function huaAt(chart, layers, j) {
    const stars = chart.palaces[j].stars.slice().sort();
    const out = [];
    layers.forEach(([label, sh]) => stars.forEach((s) => { if (sh[s]) out.push([label, s, sh[s]]); }));
    return out;
  }

  const hasLu = (stars, hua) => stars.some((s) => LU_STARS.includes(kindOf(s))) || hua.some((h) => h[2] === '祿');

  function palaceRelations(chart, i, layers) {
    layers = layers && layers.length ? layers : relationLayers(chart);
    const opp = Z.opposite(i);
    const [s1, s2] = Z.sanhe(i);
    const [left, right] = Z.flanking(i);
    const k = Z.anhe(i);
    const tally = { '祿': 0, '權': 0, '科': 0, '忌': 0, '吉': 0, '煞': 0 };

    const szz = [['本宮', i], ['對宮', opp], ['三方', s1], ['三方', s2]].map(([role, j]) => {
      const stars = starsAt(chart, layers, j);
      const hua = huaAt(chart, layers, j);
      const w = ROLE_WEIGHT[role];
      const good = stars.filter((s) => GOOD_STARS.includes(kindOf(s)));
      const bad = stars.filter((s) => BAD_STARS.includes(kindOf(s)));
      tally['吉'] += w * good.length;
      tally['煞'] += w * bad.length;
      hua.forEach((h) => { tally[h[2]] += w; });
      return { role, index: j, weight: w, main: stars.filter((s) => Z.MAIN_STARS.includes(s)), good, bad, hua };
    });

    const gong = [];
    const where = [];
    szz.forEach((x) => x.main.concat(x.good, x.bad).forEach((s) => where.push([s, x.index])));
    const notAllSelf = (ms) => !ms.every(([, j]) => j === i);
    GONG_PAIRS.forEach(([name, a, b]) => {
      const ma = where.filter(([s]) => kindOf(s) === a).map((m) => m.slice());
      const mb = where.filter(([s]) => kindOf(s) === b).map((m) => m.slice());
      if (ma.length && mb.length && notAllSelf(ma.concat(mb))) gong.push([name, '吉', ma.concat(mb)]);
    });
    const lu = where.filter(([s]) => LU_STARS.includes(kindOf(s))).map((m) => m.slice());
    szz.forEach((x) => x.hua.forEach((h) => { if (h[2] === '祿') lu.push([h[0] + h[1] + '化祿', x.index]); }));
    const ma = where.filter(([s]) => kindOf(s) === '天馬').map((m) => m.slice());
    if (lu.length && ma.length && notAllSelf(lu.concat(ma))) gong.push(['祿馬拱', '吉', lu.concat(ma)]);
    layers.forEach(([label]) => {
      const hits = [];
      szz.forEach((x) => x.hua.forEach((h) => {
        if (h[0] === label && '祿權科'.includes(h[2])) hits.push([label + h[1] + '化' + h[2], x.index]);
      }));
      const got = new Set(hits.map((m) => m[0].slice(-1)));
      if (got.size === 3 && ['祿', '權', '科'].every((m) => got.has(m))) gong.push(['三奇拱（' + label + '）', '吉', hits]);
    });
    const chong = [];
    szz.forEach((x) => { if (x.role !== '本宮') x.bad.forEach((s) => chong.push([s, x.index])); });
    szz.forEach((x) => {
      if (x.role !== '本宮') x.hua.forEach((h) => { if (h[2] === '忌') chong.push([h[0] + h[1] + '化忌', x.index]); });
    });
    if (chong.length) gong.push(['煞忌沖', '凶', chong]);

    // 夾宮
    const self = szz[0];
    const selfStars = self.main.concat(self.good, self.bad);
    const selfJi = self.hua.some((h) => h[2] === '忌');
    const selfBad = selfJi || self.bad.length > 0;
    const ls = starsAt(chart, layers, left), rs = starsAt(chart, layers, right);
    const flank = [];
    STAR_PAIRS.forEach(([name0, kind, a, b]) => {
      let name = name0;
      const la = ls.filter((s) => kindOf(s) === a), lb = ls.filter((s) => kindOf(s) === b);
      const ra = rs.filter((s) => kindOf(s) === a), rb = rs.filter((s) => kindOf(s) === b);
      let pair;
      if (la.length && rb.length) pair = [la[0], rb[0]];
      else if (lb.length && ra.length) pair = [ra[0], lb[0]];
      else return;
      let ok = true;
      if ((name === '羊陀夾' || name === '火鈴夾') && selfJi) name += '忌';
      else if (name === '羊陀夾') ok = selfBad;
      flank.push([name, ok ? kind : '中', pair, ok]);
      if (ok) tally[kind === '吉' ? '吉' : '煞'] += 1;
    });
    const byRank = (arr) => arr.map((h, n) => [h, n])
      .sort((x, y) => HUA_RANK[x[0][2]] - HUA_RANK[y[0][2]] || x[1] - y[1]).map((e) => e[0]);
    const lh = byRank(huaAt(chart, layers, left)), rh = byRank(huaAt(chart, layers, right));
    const used = new Set();
    const seen = new Set();
    lh.forEach((x) => rh.forEach((y) => {
      let name, kind;
      if (x[2] === '忌' && y[2] === '忌') { name = selfJi ? '雙忌夾忌' : '雙忌夾'; kind = '凶'; } else {
        const key = [x[2], y[2]].sort((p, q) => HUA_RANK[p] - HUA_RANK[q]).join('');
        name = HUA_PAIRS[key]; kind = '吉';
        if (!name) return;
      }
      if (seen.has(name)) return;
      seen.add(name);
      flank.push([name, kind, [x[0] + x[1] + '化' + x[2], y[0] + y[1] + '化' + y[2]], true]);
      [[left, x], [right, y]].forEach(([side, h]) => {
        const key = h[0] + h[1] + h[2] + '|' + side;
        if (!used.has(key)) { used.add(key); tally[h[2]] += 1; }
      });
    }));

    // 暗合宮
    const ks = starsAt(chart, layers, k);
    const an = huaAt(chart, layers, k).map((h) => h.slice());
    const labelOf = { '大': '大限', '年': '流年' };
    ks.forEach((s) => {
      if (LU_STARS.includes(kindOf(s))) an.push([LU_STARS.includes(s) ? '本命' : labelOf[s[0]], s, '祿']);
    });
    an.forEach((h) => { tally[h[2]] += 1; });
    const anMarks = new Set(an.map((h) => h[2]));
    const combos = [];
    if (anMarks.has('祿') && szz.some((x) => hasLu(x.main.concat(x.good), x.hua))) combos.push(['明祿暗祿', '吉']);
    if (anMarks.has('忌') && hasLu(selfStars, self.hua)) combos.push(['明祿暗忌', '凶']);
    if (anMarks.has('祿') && self.hua.some((h) => h[2] === '科')) combos.push(['明科暗祿', '吉']);
    const names = new Set([chart.palaces[i].name, chart.palaces[k].name]);
    const notes = ANHE_NOTES.filter(([pair]) => names.size === 2 && pair.every((n) => names.has(n)))
      .map(([, text, page]) => [text, page]);

    return {
      index: i,
      layers: layers.map((l) => l[0]),
      szz,
      gong,
      flank: { index: [left, right], pairs: flank },
      anhe: { index: k, hua: an, combos, notes },
      tally,
    };
  }

  return { relationLayers, palaceRelations, ANHE_MEANING, GOOD_STARS, BAD_STARS };
});
