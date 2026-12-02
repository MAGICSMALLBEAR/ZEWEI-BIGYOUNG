(function (root) {
  'use strict';
  function boundaryClocks(clock, effective) {
    const start = Date.UTC(effective.getUTCFullYear(), effective.getUTCMonth(), effective.getUTCDate());
    const hour = effective.getUTCHours(), lower = start + (hour % 2 ? hour : hour - 1) * 3600000;
    return [new Date(+clock + lower - 60000 - +effective), clock, new Date(+clock + lower + 2 * 3600000 + 60000 - +effective)];
  }
  function solarTermBoundaryClocks(clock, effective, termAtMs, offsetMinutes = 5) {
    const shift = +clock - +effective;
    const off = offsetMinutes * 60000;
    return [new Date(termAtMs - off + shift), clock, new Date(termAtMs + off + shift)];
  }
  function view(Z, chart, flow = {}) {
    let year = flow.year;
    if (year && (year - chart.lunar.year + 1 < 1 || year - chart.lunar.year + 1 > Math.max(...chart.palaces.filter(p => p.decade).map(p => p.decade[1])))) year = chart.lunar.year;
    const overlay = year ? Z.overlay(chart, +year) : null;
    let month, day, hour;
    if (overlay && flow.month) {
      const leap = !!flow.leap && Z.leapMonthOf(+year) === flow.month;
      month = Z.monthPeriod(chart, +year, flow.month, leap);
      if (flow.day) { const d = Math.min(flow.day, Z.daysInLunarMonth(+year, flow.month, leap)); day = Z.dayPeriod(chart, +year, flow.month, d, leap).period; if (flow.hour != null) hour = Z.hourPeriod(chart, day, flow.hour); }
    }
    return { chart, overlay, month, day, hour };
  }
  function compare(Z, S, a, b) {
    const rows = [];
    const add = (palace, field, before, after, index) => { if (before !== after) rows.push({ palace, field, before: before || '無', after: after || '無', index }); };
    const marks = (m) => Object.entries(m || {}).map(([k, v]) => k + ':' + v).sort().join('、');
    add('全盤', '命宮', Z.ZHI[a.chart.mingIndex], Z.ZHI[b.chart.mingIndex]);
    add('全盤', '身宮', Z.ZHI[a.chart.shenIndex], Z.ZHI[b.chart.shenIndex]);
    add('全盤', '五行局', a.chart.bureau, b.chart.bureau);
    add('全盤', '生年干支', Z.GAN[a.chart.yearGan] + Z.ZHI[a.chart.yearZhi], Z.GAN[b.chart.yearGan] + Z.ZHI[b.chart.yearZhi]);
    add('全盤', '排盤生月', String(a.chart.month), String(b.chart.month));
    const sa = S.shenshaByPalace(a.chart), sb = S.shenshaByPalace(b.chart);
    for (let i = 0; i < 12; i++) {
      const p = a.chart.palaces[i], q = b.chart.palaces[i], where = p.zhi + '宮';
      for (const [key, label] of [['name', '宮名'], ['gan', '宮干']]) add(where, label, p[key], q[key], i);
      add(where, '星曜', [...p.stars].sort().join('、'), [...q.stars].sort().join('、'), i);
      add(where, '亮度', marks(p.brightness), marks(q.brightness), i);
      add(where, '生年四化', marks(p.sihua), marks(q.sihua), i);
      const flying = (chart, palace) => Z.sihuaQuad(Z.GAN.indexOf(palace.gan), chart.school).map((star, k) => star + '化' + ['祿', '權', '科', '忌'][k] + '→' + chart.palaces.find(p => p.stars.includes(star)).name).join('、');
      add(where, '宮干飛化', flying(a.chart, p), flying(b.chart, q), i);
      add(where, '神煞', [...sa[i]].sort().join('、'), [...sb[i]].sort().join('、'), i);
      add(where, '大限歲數', (p.decade || []).join('–'), (q.decade || []).join('–'), i);
    }
    for (const [label, p, q] of [['大限／童限', a.overlay?.decade, b.overlay?.decade], ['流年', a.overlay?.annual, b.overlay?.annual], ['小限', a.overlay?.small, b.overlay?.small], ['流月', a.month, b.month], ['流日', a.day, b.day], ['流時', a.hour, b.hour]]) {
      if (!p && !q) continue;
      add(label, '運限', p?.label || '', q?.label || '');
      for (let i = 0; i < 12; i++) {
        add(Z.ZHI[i] + '宮', label + '宮名', p?.names[i] || '', q?.names[i] || '', i);
        const stars = (v) => Object.entries(v?.stars || {}).filter(([, pos]) => pos === i).map(([s]) => s).sort().join('、');
        add(Z.ZHI[i] + '宮', label + '流曜', stars(p), stars(q), i);
      }
      add(label, '四化', marks(p?.sihua), marks(q?.sihua));
    }
    return rows;
  }
  function options(Z) {
    return { geng: ['庚干四化', Object.keys(Z.GENG_VARIANTS)], wu: ['戊干四化', Object.keys(Z.WU_VARIANTS)], ren: ['壬干四化', Object.keys(Z.REN_VARIANTS)], gui: ['癸干四化', Object.keys(Z.GUI_VARIANTS)],
      ...Object.fromEntries([['yearSwitch', '換年分界', 'YEAR_SWITCH'], ['lateZi', '晚子時', 'LATE_ZI'], ['leap', '閏月', 'LEAP'], ['huoLing', '火鈴', 'HUOLING'], ['kuiyue', '魁鉞', 'KUIYUE'], ['tianma', '天馬', 'TIANMA'], ['childhood', '童限', 'CHILDHOOD'], ['multipleBirthPalace', '多胞胎立極', 'MULTIPLE_BIRTH_PALACE'], ['xiaoxian', '小限順逆', 'XIAOXIAN'], ['shenshaRule', '雜曜安星', 'SHENSHA_RULE'], ['flowStarLevel', '運限流曜', 'FLOW_STAR_LEVEL'], ['brightnessSchool', '亮度', 'BRIGHTNESS_SCHOOL'], ['chartMode', '天地人盤', 'CHART_MODE']].map(([key, label, prop]) => [key, [label, Array.isArray(Z[prop + '_OPTIONS']) ? Z[prop + '_OPTIONS'] : Object.keys(Z[prop + '_OPTIONS'])]])) };
  }
  function snapshotChart(Z, snapshot, fallback) {
    const input = snapshot.input;
    if (!snapshot.effectiveBirth && fallback) return fallback;
    const date = new Date(snapshot.effectiveBirth || input.date + 'T' + input.time + ':00Z');
    return Z.chartFromSolar({ y: date.getUTCFullYear(), m: date.getUTCMonth() + 1, d: date.getUTCDate(), h: date.getUTCHours(), mi: date.getUTCMinutes() }, input.gender, { ...snapshot.school, twinOrder: input.twinOrder || 1 });
  }
  const api = { boundaryClocks, solarTermBoundaryClocks, view, compare, options, snapshotChart };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiCompare = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
