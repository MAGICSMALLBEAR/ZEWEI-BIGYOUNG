/* 每日流日提醒：某一天的流日盤濃縮成一則（標題＋內文）與 .ics 行事曆。
 * 與 Flutter 版 lib/daily_brief.dart 逐條對應（app/fixtures/daily.json 對跑）。 */
(function (root) {
  'use strict';
  const pn = (n) => { const P = globalThis.ZiweiPrefs; return P ? P.pn(n) : n; };
  const isNode = typeof module !== 'undefined' && module.exports;
  const Z = isNode ? require('./ziwei.js') : root.Ziwei;
  const R = isNode ? require('./zeri.js') : root.Zeri;

  const WEEKDAYS = ['一', '二', '三', '四', '五', '六', '日'];
  const two = (v) => String(v).padStart(2, '0');
  /** 顯示用宮名，一律帶「宮」字 */
  const palaceWord = (name) => { const n = pn(name); return n.endsWith('宮') ? n : n + '宮'; };

  function brief(chart, y, m, d) {
    const lunar = Z.toLunar({ y, m, d });
    const dp = Z.dayPeriod(chart, lunar.year, lunar.month, lunar.day, lunar.isLeap).period;
    const hua = ['祿', '權', '科', '忌'].map((h) => {
      const star = dp.sihua[h];
      const at = chart.palaces.findIndex((p) => p.stars.includes(star));
      return { hua: h, star, palace: at < 0 ? '' : palaceWord(chart.palaces[at].name) };
    });
    let total = 0;
    const scored = R.EVENTS.map((ev, k) => { const s = R.score(chart, dp, ev)[0]; total += s; return [s, k, ev.label]; });
    const yi = scored.filter((e) => e[0] >= 2).sort((a, b) => (a[0] !== b[0] ? b[0] - a[0] : a[1] - b[1])).slice(0, 3).map((e) => e[2]);
    const ji = scored.filter((e) => e[0] <= -2).sort((a, b) => (a[0] !== b[0] ? a[0] - b[0] : a[1] - b[1])).slice(0, 3).map((e) => e[2]);
    const x = total / 3;
    const score = Math.sign(x) * Math.round(Math.abs(x)) || 0;
    const grade = R.grade(score);
    const weekday = WEEKDAYS[(new Date(Date.UTC(y, m - 1, d)).getUTCDay() + 6) % 7];
    const dayGz = dp.label.split(' ').pop();
    const mingPalace = palaceWord(chart.palaces[dp.mingIndex].name);
    const lunarText = '農曆' + (lunar.isLeap ? '閏' : '') + lunar.month + '月' + lunar.day + '日';
    const huaText = hua.map((h) => h.star + '化' + h.hua + (h.palace ? '→' + h.palace : '')).join('、');
    const title = m + '/' + d + '（' + weekday + '）' + grade + '｜流日命宮疊' + mingPalace;
    const body = [lunarText + ' ' + dayGz + '日', '四化：' + huaText,
      '宜：' + (yi.length ? yi.join('、') : '一般事務，按部就班')].concat(ji.length ? ['忌：' + ji.join('、')] : []).join('\n');
    return {
      y, m, d, lunar, dayGz, mingPalace, hua, score, grade, yi, ji, weekday, lunarText, title, body,
      dateKey: y + '-' + two(m) + '-' + two(d),
    };
  }

  function briefs(chart, y, m, d, days) {
    const out = [];
    const t0 = Date.UTC(y, m - 1, d);
    for (let k = 0; k < days; k++) {
      const t = new Date(t0 + k * 86400000);
      out.push(brief(chart, t.getUTCFullYear(), t.getUTCMonth() + 1, t.getUTCDate()));
    }
    return out;
  }

  const icsText = (s) => String(s).replace(/\\/g, '\\\\').replace(/;/g, '\\;').replace(/,/g, '\\,').replace(/\n/g, '\\n');
  /** RFC 5545：每行不超過 75 位元組（UTF-8），超過折行 */
  function fold(line) {
    let out = '';
    let bytes = 0;
    for (const ch of line) {
      const c = ch.codePointAt(0);
      const n = c < 0x80 ? 1 : c < 0x800 ? 2 : c < 0x10000 ? 3 : 4;
      if (bytes + n > 75) { out += '\r\n '; bytes = 1; }
      out += ch;
      bytes += n;
    }
    return out;
  }

  function ics(list, opts) {
    const o = opts || {};
    return calendarIcs(list.map(b => ({ ...b, uid: o.uidPrefix + '-' + b.y + two(b.m) + two(b.d) })), {
      kind: 'daily', name: o.name ? '紫微流日運勢（' + o.name + '）' : '紫微流日運勢', hour: o.hour, minute: o.minute,
    });
  }

  function calendarIcs(list, { kind, name, hour, minute }) {
    const lines = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//tw.dageng.ziwei//' + kind + '//ZH', 'CALSCALE:GREGORIAN',
      'X-WR-CALNAME:' + icsText(name)];
    for (const b of list) {
      const next = new Date(Date.UTC(b.y, b.m - 1, b.d) + 86400000);
      const ymd = b.y + two(b.m) + two(b.d);
      lines.push('BEGIN:VEVENT', 'UID:' + b.uid + '@ziwei', 'DTSTAMP:' + ymd + 'T000000Z',
        'DTSTART;VALUE=DATE:' + ymd,
        'DTEND;VALUE=DATE:' + next.getUTCFullYear() + two(next.getUTCMonth() + 1) + two(next.getUTCDate()),
        'SUMMARY:' + icsText(b.title), 'DESCRIPTION:' + icsText(b.body), 'TRANSP:TRANSPARENT',
        'BEGIN:VALARM', 'ACTION:DISPLAY', 'DESCRIPTION:' + icsText(b.title),
        'TRIGGER;RELATED=START:PT' + hour + 'H' + minute + 'M', 'END:VALARM', 'END:VEVENT');
    }
    lines.push('END:VCALENDAR');
    return lines.map(fold).join('\r\n') + '\r\n';
  }

  const api = { brief, briefs, ics, calendarIcs, palaceWord, WEEKDAYS };
  if (isNode) module.exports = api;
  else root.ZiweiDaily = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
