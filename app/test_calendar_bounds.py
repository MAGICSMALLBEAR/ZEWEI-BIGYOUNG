"""ΔT 參考值與年代邊界：不只比較三份相同的實作。"""
from datetime import date, datetime
from lunar import delta_t_seconds, to_lunar, from_lunar
from ziwei import chart_from_solar

# NASA Espenak/Meeus 各分段的起點（秒）。
for y, expected in [(1600, 120), (1700, 8.83), (1800, 13.72), (1860, 7.62),
                    (1900, -2.79), (2000, 63.86), (2200, 442.08)]:
    assert abs(delta_t_seconds(y) - expected) < 1e-8, (y, delta_t_seconds(y))

# 每十年檢查月首／月末，含非閏年的 1700、1800、1900、2100、2200、2600。
import calendar
count = 0
for y in range(1600, 2601, 10):
    for m in (1, 2, 6, 12):
        for day in (1, calendar.monthrange(y, m)[1]):
            d = date(y, m, day)
            l = to_lunar(d)
            assert 1 <= l.month <= 12 and 1 <= l.day <= 30, (d, l)
            assert from_lunar(l.year, l.month, l.day, l.is_leap) == d, (d, l)
            count += 1

for y, m, d in [(1600, 1, 1), (2600, 12, 31)]:
    c = chart_from_solar(datetime(y, m, d, 23, 59), '女')
    assert len(c.palaces) == 12
try:
    from_lunar(1700, 1, 31)
    raise AssertionError('農曆三十一日應拒絕')
except ValueError:
    pass
print(f'PASS ΔT 7 個參考值、{count} 個年代月界來回、邊界晚子時與錯誤農曆日期')
