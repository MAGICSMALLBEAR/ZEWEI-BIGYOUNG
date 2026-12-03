"""西曆 <-> 農曆 轉換（1600-2600 可用；現代 UTC+8 農曆回推，非歷代官曆），純標準庫實作。

採用天文演算法（Meeus《Astronomical Algorithms》）：
  - 朔（新月）時刻：第 49 章主要項
  - 太陽視黃經：第 25 章低精度式（誤差 < 0.01 度）
  - ΔT：Espenak & Meeus 多項式
  - 置閏：以「冬至所在月為十一月」+「無中氣之月為閏月」的定朔定氣法
時區固定為 UTC+8（台北時間），符合台灣命理軟體慣例。
"""
from __future__ import annotations

import math
from dataclasses import dataclass
from datetime import date, datetime, timedelta

TZ_OFFSET_DAYS = 8.0 / 24.0


# ---------------------------------------------------------------- JD helpers
def jd_from_datetime(dt: datetime) -> float:
    """天文 Julian Day（不含時區調整）。"""
    y, m = dt.year, dt.month
    d = (
        dt.day
        + (dt.hour + dt.minute / 60 + dt.second / 3600) / 24
    )
    if m <= 2:
        y -= 1
        m += 12
    a = y // 100
    b = 2 - a + a // 4
    return (
        math.floor(365.25 * (y + 4716))
        + math.floor(30.6001 * (m + 1))
        + d
        + b
        - 1524.5
    )


def datetime_from_jd(jd: float) -> datetime:
    z = math.floor(jd + 0.5)
    f = jd + 0.5 - z
    alpha = math.floor((z - 1867216.25) / 36524.25)
    a = z + 1 + alpha - alpha // 4
    b = a + 1524
    c = math.floor((b - 122.1) / 365.25)
    d = math.floor(365.25 * c)
    e = math.floor((b - d) / 30.6001)
    day = b - d - math.floor(30.6001 * e) + f
    month = e - 1 if e < 14 else e - 13
    year = c - 4716 if month > 2 else c - 4715
    day_int = int(math.floor(day))
    frac = day - day_int
    return datetime(year, month, day_int) + timedelta(days=frac)


def _sin(deg: float) -> float:
    return math.sin(math.radians(deg))


def delta_t_seconds(year: float) -> float:
    """ΔT = TT - UT，Espenak & Meeus 多項式（NASA deltatpoly；含曆法邊界緩衝）。"""
    if year < 1700:
        t = year - 1600
        return 120 - 0.9808*t - 0.01532*t**2 + t**3/7129
    if year < 1800:
        t = year - 1700
        return 8.83 + 0.1603*t - 0.0059285*t**2 + 0.00013336*t**3 - t**4/1174000
    if year < 1860:
        t = year - 1800
        return 13.72 - 0.332447*t + 0.0068612*t**2 + 0.0041116*t**3 - 0.00037436*t**4 + 0.0000121272*t**5 - 0.0000001699*t**6 + 0.000000000875*t**7
    if year < 1900:
        t = year - 1860
        return 7.62 + 0.5737*t - 0.251754*t**2 + 0.01680668*t**3 - 0.0004473624*t**4 + t**5/233174
    if year < 1920:
        t = year - 1900
        return (
            -2.79
            + 1.494119 * t
            - 0.0598939 * t**2
            + 0.0061966 * t**3
            - 0.000197 * t**4
        )
    if year < 1941:
        t = year - 1920
        return 21.20 + 0.84493 * t - 0.076100 * t**2 + 0.0020936 * t**3
    if year < 1961:
        t = year - 1950
        return 29.07 + 0.407 * t - t**2 / 233 + t**3 / 2547
    if year < 1986:
        t = year - 1975
        return 45.45 + 1.067 * t - t**2 / 260 - t**3 / 718
    if year < 2005:
        t = year - 2000
        return (
            63.86
            + 0.3345 * t
            - 0.060374 * t**2
            + 0.0017275 * t**3
            + 0.000651814 * t**4
            + 0.00002373599 * t**5
        )
    if year < 2050:
        t = year - 2000
        return 62.92 + 0.32217 * t + 0.005589 * t**2
    u = (year - 1820) / 100
    return -20 + 32 * u**2 - (0.5628 * (2150 - year) if year < 2150 else 0)


# ---------------------------------------------------------------- 天文核心
def new_moon_jde(k: int) -> float:
    """第 k 個朔的 JDE（力學時）。k=0 約為 2000-01-06。"""
    t = k / 1236.85
    jde = (
        2451550.09766
        + 29.530588861 * k
        + 0.00015437 * t**2
        - 0.000000150 * t**3
        + 0.00000000073 * t**4
    )
    e = 1 - 0.002516 * t - 0.0000074 * t**2
    m = 2.5534 + 29.10535670 * k - 0.0000014 * t**2 - 0.00000011 * t**3
    mp = (
        201.5643
        + 385.81693528 * k
        + 0.0107582 * t**2
        + 0.00001238 * t**3
        - 0.000000058 * t**4
    )
    f = (
        160.7108
        + 390.67050284 * k
        - 0.0016118 * t**2
        - 0.00000227 * t**3
        + 0.000000011 * t**4
    )
    omega = 124.7746 - 1.56375588 * k + 0.0020672 * t**2 + 0.00000215 * t**3

    corr = (
        -0.40720 * _sin(mp)
        + 0.17241 * e * _sin(m)
        + 0.01608 * _sin(2 * mp)
        + 0.01039 * _sin(2 * f)
        + 0.00739 * e * _sin(mp - m)
        - 0.00514 * e * _sin(mp + m)
        + 0.00208 * e * e * _sin(2 * m)
        - 0.00111 * _sin(mp - 2 * f)
        - 0.00057 * _sin(mp + 2 * f)
        + 0.00056 * e * _sin(2 * mp + m)
        - 0.00042 * _sin(3 * mp)
        + 0.00042 * e * _sin(m + 2 * f)
        + 0.00038 * e * _sin(m - 2 * f)
        - 0.00024 * e * _sin(2 * mp - m)
        - 0.00017 * _sin(omega)
        - 0.00007 * _sin(mp + 2 * m)
        + 0.00004 * _sin(2 * mp - 2 * f)
        + 0.00004 * _sin(3 * m)
        + 0.00003 * _sin(mp + m - 2 * f)
        + 0.00003 * _sin(2 * mp + 2 * f)
        - 0.00003 * _sin(mp + m + 2 * f)
        + 0.00003 * _sin(mp - m + 2 * f)
        - 0.00002 * _sin(mp - m - 2 * f)
        - 0.00002 * _sin(3 * mp + m)
        + 0.00002 * _sin(4 * mp)
    )
    return jde + corr


# VSOP87D 地球日心黃經 L0–L5 主要週期項（Meeus Astronomical Algorithms 2nd ed., Appendix III）
_VSOP_L0 = (
    (175347046, 0.0, 0.0), (3341656, 4.6692568, 6283.0758500), (34894, 4.62610, 12566.15170),
    (3497, 2.7441, 5753.3849), (3418, 2.8289, 3.5231), (3136, 3.6277, 77713.7715),
    (2676, 4.4181, 7860.4194), (2343, 6.1352, 3930.2097), (1324, 0.7425, 11506.7698),
    (1273, 2.0371, 529.6910), (1199, 1.1096, 1577.3435), (990, 5.233, 5884.927),
    (902, 2.045, 26.298), (857, 3.508, 398.149), (780, 1.179, 5223.694),
    (753, 2.533, 5507.553), (505, 4.583, 18849.228), (492, 4.205, 775.523),
    (357, 2.920, 0.067), (317, 5.849, 11790.629), (284, 1.899, 796.298),
    (271, 0.315, 10977.079), (243, 0.345, 5486.778), (206, 4.806, 2544.314),
    (205, 1.869, 5573.143), (202, 2.458, 6069.777), (156, 0.833, 213.299),
    (132, 3.411, 2942.463), (126, 1.083, 20.775), (115, 0.645, 0.980),
    (103, 0.636, 4694.003), (102, 0.976, 15720.839), (102, 4.267, 7.114),
    (99, 6.21, 2146.17), (98, 0.68, 155.42), (86, 5.98, 161000.69),
    (85, 1.30, 6275.96), (85, 3.67, 71430.70), (80, 1.81, 17260.15),
    (79, 3.04, 12036.46),
)
_VSOP_L1 = (
    (628331966747, 0.0, 0.0), (206059, 2.678235, 6283.075850), (4303, 2.6351, 12566.1517),
    (425, 1.590, 3.523), (119, 5.796, 26.298), (109, 2.966, 1577.344),
    (93, 2.59, 18849.23), (72, 1.14, 529.69), (68, 1.87, 398.15),
    (67, 4.41, 5507.55), (59, 2.89, 5223.69), (56, 2.17, 155.42),
    (45, 0.40, 796.30), (36, 0.47, 775.52),
)
_VSOP_L2 = (
    (52919, 0.0, 0.0), (8720, 1.0721, 6283.0758), (309, 0.867, 12566.152),
    (27, 0.05, 3.52), (16, 5.19, 26.30), (16, 3.68, 155.42),
)
_VSOP_L3 = ((289, 5.844, 6283.076), (35, 0.0, 0.0), (17, 5.49, 12566.15))
_VSOP_L4 = ((114, 3.142, 0.0), (8, 4.13, 6283.08))
_VSOP_L5 = ((1, 3.14, 0.0),)


def _vsop_sum(terms, tau: float) -> float:
    return sum(a * math.cos(b + c * tau) for a, b, c in terms)


def sun_apparent_longitude(jde: float) -> float:
    """太陽視黃經（度，0-360；VSOP87D + 章動 + 精確光行差，現代年代交節誤差 < 1 分鐘）。"""
    tau = (jde - 2451545.0) / 365250.0
    l_rad = (
        _vsop_sum(_VSOP_L0, tau)
        + _vsop_sum(_VSOP_L1, tau) * tau
        + _vsop_sum(_VSOP_L2, tau) * tau**2
        + _vsop_sum(_VSOP_L3, tau) * tau**3
        + _vsop_sum(_VSOP_L4, tau) * tau**4
        + _vsop_sum(_VSOP_L5, tau) * tau**5
    ) / 1e8
    sun_lon = (math.degrees(l_rad) + 180.0 - 0.09033 / 3600.0) % 360.0
    t = tau * 10.0
    om = 125.04452 - 1934.136261 * t + 0.0020708 * t * t
    l_mean = 280.4665 + 36000.7698 * t
    lp_mean = 218.3165 + 481267.8813 * t
    d_psi = (
        -17.20 * _sin(om)
        - 1.32 * _sin(2 * l_mean)
        - 0.23 * _sin(2 * lp_mean)
        + 0.21 * _sin(2 * om)
    ) / 3600.0
    m = 357.52911 + 35999.05029 * t
    e = 0.016708634 - 0.000042037 * t
    r = 1.000001018 * (1 - e * e) / (1 + e * math.cos(math.radians(m)))
    ab = -20.4898 / (3600.0 * r)
    return (sun_lon + d_psi + ab) % 360.0


def _jd_to_local(jde: float) -> float:
    """JDE(TT) -> 當地 JD(UTC+8)。"""
    dt = datetime_from_jd(jde)
    dt_t = delta_t_seconds(dt.year + (dt.month - 0.5) / 12)
    return jde - dt_t / 86400.0 + TZ_OFFSET_DAYS


def new_moon_local(k: int) -> float:
    return _jd_to_local(new_moon_jde(k))


def solar_term_local(jde_guess: float, longitude: float) -> float:
    """求太陽視黃經等於 longitude 的當地 JD，牛頓迭代。"""
    jde = jde_guess
    for _ in range(12):
        lon = sun_apparent_longitude(jde)
        diff = (longitude - lon + 180) % 360 - 180
        jde += diff / 0.98564736  # 每日約 0.9856 度
        if abs(diff) < 1e-6:
            break
    return _jd_to_local(jde)


def _midnight(jd: float) -> float:
    """取當地該日 00:00 的 JD。"""
    return math.floor(jd - 0.5) + 0.5


# ---------------------------------------------------------------- 農曆結構
@dataclass
class LunarDate:
    year: int          # 農曆年（正月起算）
    month: int         # 1-12
    day: int           # 1-30
    is_leap: bool      # 是否閏月

    def __str__(self) -> str:
        return f"{self.year}年{'閏' if self.is_leap else ''}{self.month}月{self.day}日"


def _winter_solstice(year: int) -> float:
    """該年冬至（當地 JD，取日）。"""
    guess = jd_from_datetime(datetime(year, 12, 21, 12))
    return _midnight(solar_term_local(guess, 270.0))


def _new_moon_near(jd: float) -> int:
    return int(math.floor((jd - 2451550.09766) / 29.530588861))


def _sui_months(year: int) -> list[tuple[float, float]]:
    """回傳某「歲」的月朔列表：由冬至所在月起到下個冬至前。"""
    ws_prev = _winter_solstice(year - 1)
    ws_next = _winter_solstice(year)
    k = _new_moon_near(ws_prev)
    starts: list[float] = []
    i = k - 2
    while True:
        nm = _midnight(new_moon_local(i))
        if nm > ws_next + 40:
            break
        if nm > ws_prev - 40:
            starts.append(nm)
        i += 1
    # 只保留覆蓋 [ws_prev, ws_next) 的月
    months = []
    for idx in range(len(starts) - 1):
        s, e = starts[idx], starts[idx + 1]
        if s <= ws_prev < e:
            j = idx
            while j < len(starts) - 1 and starts[j + 1] <= ws_next:
                months.append((starts[j], starts[j + 1]))
                j += 1
            break
    return months


def _zhongqi_dates(year: int) -> list[float]:
    """該歲範圍內的中氣（黃經 270,300,330,0,30,...,240）。"""
    out = []
    start = _winter_solstice(year - 1)
    end = _winter_solstice(year)
    # 冬至為 270 度，往後每 30 度一個中氣
    jd = start
    lon = 270.0
    while jd < end:
        out.append(_midnight(solar_term_local(jd + 15, lon % 360)))
        lon += 30
        jd = out[-1]
    return out


def _labeled_months(year: int) -> list[tuple[float, float, int, bool, int]]:
    """某「歲」的月列表：(起始JD, 結束JD, 月序, 是否閏月, 農曆年)。"""
    months = _sui_months(year)
    if not months:
        return []
    zhongqi = _zhongqi_dates(year)
    has_qi = [any(s <= z < e for z in zhongqi) for s, e in months]
    leap_idx = None
    # 只有當這個「歲」有 13 個月時才可能有閏月；
    # 12 個月的歲偶爾會出現某月無中氣（中氣落在次月初一當天），並非閏月。
    if len(months) == 13:
        for i in range(1, len(months)):
            if not has_qi[i]:
                leap_idx = i
                break
    out = []
    n = 11
    lunar_year = year - 1
    for i, (s, e) in enumerate(months):
        if i > 0 and i != leap_idx:
            n += 1
            if n == 13:
                n = 1
                lunar_year = year
        out.append((s, e, n, i == leap_idx, lunar_year))
    return out


def is_valid_solar_date(y: int, m: int, d: int, min_year: int = 1600, max_year: int = 2600) -> bool:
    """檢查西曆年月日是否真實存在且落在允許年份區間。"""
    if not all(isinstance(v, int) and not isinstance(v, bool) for v in (y, m, d)):
        return False
    if y < min_year or y > max_year:
        return False
    try:
        date(y, m, d)
        return True
    except ValueError:
        return False


def to_lunar(d: date, late_zi: bool = True) -> LunarDate:
    """西曆 -> 農曆（預設晚上 23 點後算隔日，即晚子時）。"""
    if not isinstance(d, date) or not is_valid_solar_date(d.year, d.month, d.day, 1599, 2601):
        raise ValueError(f"無效日期 {d}")
    jd = jd_from_datetime(datetime(d.year, d.month, d.day, 12)) - 0.5  # 當日 00:00
    for year in (d.year, d.year + 1, d.year - 1):
        for s, e, month, is_leap, lunar_year in _labeled_months(year):
            if s <= jd < e:
                return LunarDate(lunar_year, month, int(round(jd - s)) + 1, is_leap)
    raise ValueError(f"無法轉換日期 {d}")


def from_lunar(year: int, month: int, day: int, is_leap: bool = False) -> date:
    """農曆 -> 西曆（用於驗證與測試）。"""
    for sui in (year, year + 1):
        for s, _e, m, lp, ly in _labeled_months(sui):
            if (m, lp, ly) == (month, is_leap, year):
                if not 1 <= day <= round(_e - s):
                    raise ValueError("農曆日期不存在")
                return datetime_from_jd(s + day - 1 + 0.5).date()
    raise ValueError(f"無法轉換農曆 {year}-{month}-{day} leap={is_leap}")
