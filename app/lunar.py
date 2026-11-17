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


def sun_apparent_longitude(jde: float) -> float:
    """太陽視黃經（度，0-360）。"""
    t = (jde - 2451545.0) / 36525.0
    l0 = 280.46646 + 36000.76983 * t + 0.0003032 * t**2
    m = 357.52911 + 35999.05029 * t - 0.0001537 * t**2
    c = (
        (1.914602 - 0.004817 * t - 0.000014 * t**2) * _sin(m)
        + (0.019993 - 0.000101 * t) * _sin(2 * m)
        + 0.000289 * _sin(3 * m)
    )
    true_long = l0 + c
    omega = 125.04 - 1934.136 * t
    return (true_long - 0.00569 - 0.00478 * _sin(omega)) % 360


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


def to_lunar(d: date, late_zi: bool = True) -> LunarDate:
    """西曆 -> 農曆（預設晚上 23 點後算隔日，即晚子時）。"""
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
