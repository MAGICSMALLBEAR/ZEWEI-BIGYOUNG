/* 農民曆（黃曆）：當日宜忌、建除、黃道黑道、沖煞。與 Flutter 版 lib/almanac.dart 逐條對應（app/fixtures/almanac.json 對跑）。
 * 宜忌表 almanac.json 取自 lunar-javascript（6tail，MIT）的 DAY_YI_JI，tools/build_almanac.py 轉繁體。 */
(function (root) {
  'use strict';
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;
  const Bz = () => (isNode ? (Bz.cached || (Bz.cached = require('./bazi.js')(Z))) : root.Bazi);

  const ZHI_XING = ['建', '除', '滿', '平', '定', '執', '破', '危', '成', '收', '開', '閉'];
  const TIAN_SHEN = ['青龍', '明堂', '天刑', '朱雀', '金匱', '天德', '白虎', '玉堂', '天牢', '玄武', '司命', '勾陳'];
  const HUANG_DAO = new Set(['青龍', '明堂', '金匱', '天德', '玉堂', '司命']);
  const TIAN_SHEN_OFFSET = [4, 2, 0, 10, 8, 6, 4, 2, 0, 10, 8, 6];
  const SHENG_XIAO = ['鼠', '牛', '虎', '兔', '龍', '蛇', '馬', '羊', '猴', '雞', '狗', '豬'];
  const SHA_DIR = ['南', '東', '北', '西'];
  const WUHU = [2, 4, 6, 8, 0, 2, 4, 6, 8, 0];

  /** 擇日九種事項 → 農民曆對應的宜忌項目（同 almanac.dart 的 almanacTerms） */
  const TERMS = {
    contract: ['立券', '交易', '立券交易', '納財'],
    job: ['赴任', '出行', '見貴'],
    exam: ['入學', '習藝', '見貴'],
    money: ['納財', '求財', '開市', '交易'],
    open: ['開市', '開倉', '掛匾', '立券', '交易'],
    move: ['移徙', '入宅', '安床', '安香'],
    love: ['嫁娶', '訂盟', '納采', '會親友', '會友'],
    travel: ['出行', '移徙'],
    medical: ['求醫', '治病', '求醫療病', '針灸'],
  };
  /** 某事項在這天的黃曆：'宜'、'忌' 或 ''；同時出現、或當天「諸事不宜」時以忌為準 */
  function fit(a, eventKey) {
    const terms = TERMS[eventKey] || [];
    if (terms.some((t) => a.ji.includes(t)) || a.yi.includes('諸事不宜')) return '忌';
    if (terms.some((t) => a.yi.includes(t))) return '宜';
    return '';
  }

  let data = null;
  const load = (d) => { data = d; return d; };
  const ready = () => !!data;
  function fetchTable() {
    if (data) return Promise.resolve(data);
    if (typeof fetch !== 'function') return Promise.reject(new Error('no fetch'));
    return fetch('almanac.json').then((r) => r.json()).then(load);
  }

  const hex = (n) => n.toString(16).padStart(2, '0').toUpperCase();
  const jiazi = (gan, zhi) => { for (let i = 0; i < 60; i++) if (i % 10 === gan && i % 12 === zhi) return i; return -1; };

  /** 查表（逐字移植 lunar-javascript 的 getDayYi／getDayJi） */
  function lookup(monthJz, dayJz, yi) {
    const day = hex(dayJz), month = hex(monthJz);
    const out = [];
    let right = data.table;
    let index = right.indexOf(day + '=');
    while (index > -1) {
      right = right.substring(index + 3);
      let left = right;
      if (left.indexOf('=') > -1) left = left.substring(0, left.indexOf('=') - 2);
      const months = left.substring(0, left.indexOf(':'));
      let matched = false;
      for (let i = 0; i < months.length; i += 2) {
        if (months.substring(i, i + 2) === month) { matched = true; break; }
      }
      if (matched) {
        let codes = left.substring(left.indexOf(':') + 1);
        codes = yi ? codes.substring(0, codes.indexOf(',')) : codes.substring(codes.indexOf(',') + 1);
        for (let i = 0; i < codes.length; i += 2) out.push(data.names[parseInt(codes.substring(i, i + 2), 16)]);
        break;
      }
      index = right.indexOf(day + '=');
    }
    if (!out.length) out.push(data.none);
    return out;
  }

  const ymdOf = (ms) => { const t = new Date(ms); return t.getUTCFullYear() * 10000 + (t.getUTCMonth() + 1) * 100 + t.getUTCDate(); };
  const dayJiazi = (y, m, d) => ((Math.round((Date.UTC(y, m - 1, d) - Date.UTC(1949, 9, 1)) / 86400000) % 60) + 60) % 60;

  /** 某日的月柱（以節交接、交節當天算新月）：[干, 支] */
  function monthPillarOfDay(y, m, d) {
    const key = y * 10000 + m * 100 + d;
    const terms = Bz().solarTermsAround(y);
    const isJie = (t) => (t.index * 15 - 315) % 30 === 0;
    const jie = terms.filter((t) => isJie(t) && ymdOf(t.at) <= key).pop();
    const lichun = terms.filter((t) => t.index === 21 && new Date(t.at).getUTCFullYear() === y).pop();
    const year = key < ymdOf(lichun.at) ? y - 1 : y;
    const yearGan = ((year - 4) % 10 + 10) % 10;
    const k = Math.floor(((((jie.index * 15) - 315) % 360) + 360) % 360 / 30);
    return [(WUHU[yearGan] + k) % 10, (2 + k) % 12];
  }

  function day(y, m, d) {
    const [mg, mz] = monthPillarOfDay(y, m, d);
    const dj = dayJiazi(y, m, d);
    const mj = jiazi(mg, mz);
    const dg = dj % 10, dz = dj % 12;
    const zhiXing = ZHI_XING[(dz - mz + 12) % 12];
    const tianShen = TIAN_SHEN[(dz + TIAN_SHEN_OFFSET[mz]) % 12];
    const isHuangDao = HUANG_DAO.has(tianShen);
    const chong = '沖' + SHENG_XIAO[(dz + 6) % 12];
    const sha = '煞' + SHA_DIR[dz % 4];
    const dayGz = Z.GAN[dg] + Z.ZHI[dz];
    const a = {
      month: Z.GAN[mg] + Z.ZHI[mz], day: dayGz, zhiXing, tianShen, huangDao: isHuangDao, chong, sha,
      yi: lookup(mj, dj, true), ji: lookup(mj, dj, false),
      summary: dayGz + '日 ' + zhiXing + '日 ' + tianShen + (isHuangDao ? '黃道' : '黑道') + ' ' + chong + ' ' + sha,
    };
    a.fit = {};
    Object.keys(TERMS).forEach((k) => { a.fit[k] = fit(a, k); });
    return a;
  }

  const api = { load, ready, fetchTable, day, fit, TERMS, monthPillarOfDay, dayJiazi, ZHI_XING, TIAN_SHEN };
  if (isNode) module.exports = api;
  else root.ZiweiAlmanac = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
