"""ΔT 參考值、無效國曆日期嚴格攔截與子時跨日邊界矩陣。"""
import calendar
from datetime import date, datetime

from lunar import delta_t_seconds, from_lunar, is_valid_solar_date, to_lunar
from ziwei import chart_from_solar, hour_zhi_index

# 1. NASA Espenak/Meeus 各分段的起點（秒）。
for y, expected in [(1600, 120), (1700, 8.83), (1800, 13.72), (1860, 7.62),
                    (1900, -2.79), (2000, 63.86), (2200, 442.08)]:
    assert abs(delta_t_seconds(y) - expected) < 1e-8, (y, delta_t_seconds(y))

# 2. 每十年檢查月首／月末，含非閏年的 1700、1800、1900、2100、2200、2600。
count = 0
for y in range(1600, 2601, 10):
    for m in (1, 2, 6, 12):
        for day in (1, calendar.monthrange(y, m)[1]):
            d = date(y, m, day)
            l = to_lunar(d)
            assert 1 <= l.month <= 12 and 1 <= l.day <= 30, (d, l)
            assert from_lunar(l.year, l.month, l.day, l.is_leap) == d, (d, l)
            count += 1

# 3. 無效國曆日期與越界年份嚴格攔截
invalid_dates = [
    (2000, 2, 30), (2023, 2, 29), (1900, 2, 29), (2100, 2, 29),
    (2024, 4, 31), (2024, 0, 10), (2024, 13, 1), (2024, 1, 0),
    (1599, 12, 31), (2601, 1, 1),
]
for yy, mm, dd in invalid_dates:
    assert not is_valid_solar_date(yy, mm, dd), (yy, mm, dd)

for bad_lunar in (date(1598, 12, 31), date(2602, 1, 1)):
    try:
        to_lunar(bad_lunar)
        raise AssertionError(f"應拒絕超出範圍的 to_lunar: {bad_lunar}")
    except ValueError:
        pass

for bad_h, bad_m in ((-1, 0), (24, 0), (25, 30), (12, -1), (12, 60)):
    try:
        hour_zhi_index(bad_h, bad_m)
        raise AssertionError(f"應拒絕越界時分: {bad_h}:{bad_m}")
    except ValueError:
        pass

# 4. 合法閏年 2/29
for ly in (1600, 2000, 2024, 2400):
    assert is_valid_solar_date(ly, 2, 29), ly
    c = chart_from_solar(datetime(ly, 2, 29, 23, 30), "男")
    assert len(c.palaces) == 12

# 5. 早子時 (00:00/00:59) vs 晚子時 (23:00/23:59) 跨日／跨月／跨年／除夕／立春矩陣
c_0000 = chart_from_solar(datetime(2024, 2, 29, 0, 0), "男", late_zi=True)
c_2359_next = chart_from_solar(datetime(2024, 2, 28, 23, 59), "男", late_zi=True)
c_2359_same = chart_from_solar(datetime(2024, 2, 28, 23, 59), "男", late_zi=False)
assert c_0000.lunar == c_2359_next.lunar
assert c_0000.hour_zhi == 0 and c_2359_next.hour_zhi == 0
assert c_2359_same.lunar.day != c_0000.lunar.day or c_2359_same.lunar.month != c_0000.lunar.month

# 平年 2/28 晚子時隔日 -> 3/1
c_2023_next = chart_from_solar(datetime(2023, 2, 28, 23, 30), "女", late_zi=True)
c_2023_0301 = chart_from_solar(datetime(2023, 3, 1, 0, 30), "女", late_zi=True)
assert c_2023_next.lunar == c_2023_0301.lunar

# 農曆除夕（2024-02-09 23:30 隔日為甲辰年正月初一）
c_eve_next = chart_from_solar(datetime(2024, 2, 9, 23, 30), "男", late_zi=True)
c_eve_same = chart_from_solar(datetime(2024, 2, 9, 23, 30), "男", late_zi=False)
assert c_eve_next.lunar.year == 2024 and c_eve_next.lunar.month == 1 and c_eve_next.lunar.day == 1
assert c_eve_same.lunar.year == 2023 and c_eve_same.lunar.month == 12

# 公曆跨年與立春切換邊界
c_ny = chart_from_solar(datetime(2023, 12, 31, 23, 59), "男", late_zi=True, year_switch="立春")
assert c_ny.year_gan == (2023 - 4) % 10 and c_ny.year_zhi == (2023 - 4) % 12
c_before_lc = chart_from_solar(datetime(2024, 2, 4, 15, 0), "男", year_switch="立春")
c_after_lc = chart_from_solar(datetime(2024, 2, 4, 18, 0), "男", year_switch="立春")
assert c_before_lc.year_gan == (2023 - 4) % 10 and c_after_lc.year_gan == (2024 - 4) % 10

for y, m, d in [(1600, 1, 1), (2600, 12, 31)]:
    c = chart_from_solar(datetime(y, m, d, 23, 59), "女")
    assert len(c.palaces) == 12
try:
    from_lunar(1700, 1, 31)
    raise AssertionError("農曆三十一日應拒絕")
except ValueError:
    pass
print(f"PASS ΔT 7 個參考值、{count} 個年代月界來回、無效日期攔截、早晚子時跨日矩陣與錯誤農曆日期")
