// mobile/calendar.js - 紫微流日運勢日曆模組
// 對應 flutter_app/lib/calendar_ui.dart
(function (root, factory) {
  if (typeof module === 'object' && module.exports) {
    module.exports = factory(require('./ziwei.js'));
  } else {
    root.FortuneCalendar = factory(root.Ziwei);
  }
})(typeof self !== 'undefined' ? self : this, function (Z) {
  'use strict';
  /** 顯示用宮名（顯示設定的宮名切換；prefs.js 未載入時照原名） */
  const pn = (n) => { const P = globalThis.ZiweiPrefs; return P ? P.pn(n) : n; };

  const HOUR_RANGES = [
    '23:00-01:00', '01:00-03:00', '03:00-05:00', '05:00-07:00',
    '07:00-09:00', '09:00-11:00', '11:00-13:00', '13:00-15:00',
    '15:00-17:00', '17:00-19:00', '19:00-21:00', '21:00-23:00',
  ];

  /** 計算某西曆年月的流日運勢日曆列表（前置 null 供日曆對齊） */
  function buildMonthDays(chart, year, month) {
    if (!chart || !chart.palaces) return [];

    const daysInMonth = new Date(year, month, 0).getDate();
    const firstWeekday = new Date(year, month - 1, 1).getDay(); // 0=週日

    const list = new Array(firstWeekday).fill(null);

    for (let day = 1; day <= daysInMonth; day++) {
      try {
        const lunar = Z.toLunar({ y: year, m: month, d: day });
        const { period: dayP } = Z.dayPeriod(chart, lunar.year, lunar.month, lunar.day, lunar.isLeap);

        const mingIdx = dayP.mingIndex;
        const natalName = chart.palaces[mingIdx].name;

        const sihua = dayP.sihua || {};
        const lu = sihua['祿'] || '';
        const quan = sihua['權'] || '';
        const ke = sihua['科'] || '';
        const ji = sihua['忌'] || '';

        const starsInMing = chart.palaces[mingIdx].stars;
        const hasLu = starsInMing.includes(lu);
        const hasJi = starsInMing.includes(ji);
        const hasQuan = starsInMing.includes(quan);
        const hasKe = starsInMing.includes(ke);

        // 12 時辰走勢
        const hours = [];
        for (let hz = 0; hz < 12; hz++) {
          const hp = Z.hourPeriod(chart, dayP, hz);
          const hMingIdx = hp.mingIndex;
          const hNatalName = chart.palaces[hMingIdx].name;
          hours.push({
            hz,
            zhiChar: Z.ZHI[hz],
            range: HOUR_RANGES[hz],
            mingIndex: hMingIdx,
            natalPalaceName: hNatalName,
            displayPalaceName: pn(hNatalName),
            lu: hp.sihua['祿'] || '',
            ji: hp.sihua['忌'] || '',
            period: hp,
          });
        }

        const advice = [
          '・流日命宮疊【' + pn(natalName) + '】：今日注意力與焦點易受本命' + pn(natalName) + '之事牽動。',
          '・化祿在【' + lu + '】：今日有利於透過' + lu + '之特質展開人脈與追求資源。',
          '・化忌在【' + ji + '】：今日需留意' + ji + '帶來的焦慮或溝通盲點，忌衝動下定論，穩健為上。',
        ].join('\n');

        list.push({
          solarYear: year,
          solarMonth: month,
          solarDay: day,
          lunar,
          dayPeriod: dayP,
          mingIndex: mingIdx,
          natalPalaceName: natalName,
          displayPalaceName: pn(natalName),
          hasLu,
          hasJi,
          hasQuan,
          hasKe,
          luStar: lu,
          quanStar: quan,
          keStar: ke,
          jiStar: ji,
          hours,
          advice,
        });
      } catch (err) {
        list.push(null);
      }
    }

    return list;
  }

  return {
    HOUR_RANGES,
    buildMonthDays,
  };
});
