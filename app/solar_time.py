"""真太陽時：鐘錶時間 -> 出生地的真太陽時（簡少年 ch1-6 2-2「真太陽時」、ch11-26 p115「出生地經度調整」）。

真太陽時 = 鐘錶時間 − 日光節約(1h) + (經度 − 時區中央經線) × 4 分 + 均時差
  * 均時差（Equation of Time）：Smart (1956) 級數，誤差 < 1 秒，三份引擎（Python／JS／Dart）同一公式。
  * 未指定出生地時以東經 120° 計（只加均時差）——與文墨天機未輸入經度時的結果一致
    （講義截圖：1983-01-09 12:15→12:08、1983-11-24 15:37→15:50、1995-12-07 23:53→12-08 00:01）。
  * 台灣：1945-09-21 以前為 UTC+9；1946–1979 有十六年實施日光節約（資料取自 IANA tz Asia/Taipei）。
  * 中國大陸：1986–1991 日光節約（Asia/Shanghai）。
結果取到分（無條件捨去），與文墨天機一致。
"""
from __future__ import annotations

import math
from datetime import datetime, timedelta

# (起, 迄)：當地標準時間，[起, 迄)
DST = {
    "台灣": [((1946, 5, 15), (1946, 10, 1)), ((1947, 4, 15), (1947, 11, 1)),
           *[((y, 5, 1), (y, 10, 1)) for y in range(1948, 1952)],
           ((1952, 3, 1), (1952, 11, 1)),
           *[((y, 4, 1), (y, 11, 1)) for y in (1953, 1954)],
           *[((y, 4, 1), (y, 10, 1)) for y in range(1955, 1960)],
           *[((y, 6, 1), (y, 10, 1)) for y in (1960, 1961)],
           *[((y, 4, 1), (y, 10, 1)) for y in (1974, 1975)],
           ((1979, 7, 1), (1979, 10, 1))],
    "中國": [((1986, 5, 4), (1986, 9, 14)), ((1987, 4, 12), (1987, 9, 13)), ((1988, 4, 17), (1988, 9, 11)),
           ((1989, 4, 16), (1989, 9, 17)), ((1990, 4, 15), (1990, 9, 16)), ((1991, 4, 14), (1991, 9, 15))],
}
# 出生地：名稱 -> (經度, 地區)。地區決定時區與日光節約表
PLACES = {
    "不校正經度（東經120°）": (120.0, ""),
    "基隆": (121.74, "台灣"), "台北": (121.56, "台灣"), "新北": (121.47, "台灣"), "桃園": (121.30, "台灣"),
    "新竹": (120.97, "台灣"), "苗栗": (120.82, "台灣"), "台中": (120.68, "台灣"), "彰化": (120.54, "台灣"),
    "南投": (120.69, "台灣"), "雲林": (120.53, "台灣"), "嘉義": (120.45, "台灣"), "台南": (120.21, "台灣"),
    "高雄": (120.31, "台灣"), "屏東": (120.49, "台灣"), "宜蘭": (121.75, "台灣"), "花蓮": (121.60, "台灣"),
    "台東": (121.15, "台灣"), "澎湖": (119.57, "台灣"), "金門": (118.32, "台灣"), "馬祖": (119.95, "台灣"),
    "香港": (114.17, ""), "澳門": (113.54, ""), "北京": (116.40, "中國"), "上海": (121.47, "中國"),
    "廣州": (113.26, "中國"), "深圳": (114.06, "中國"), "廈門": (118.09, "中國"), "福州": (119.30, "中國"),
    "成都": (104.07, "中國"), "重慶": (106.55, "中國"), "武漢": (114.31, "中國"), "西安": (108.94, "中國"),
    "烏魯木齊": (87.62, "中國"), "新加坡": (103.82, ""), "吉隆坡": (101.69, ""),
}


def equation_of_time(dt_utc: datetime) -> float:
    """均時差（分鐘）＝真太陽時 − 平太陽時。"""
    jd = (dt_utc - datetime(2000, 1, 1, 12)).total_seconds() / 86400.0 + 2451545.0
    t = (jd - 2451545.0) / 36525.0
    l0 = math.radians((280.46646 + 36000.76983 * t + 0.0003032 * t * t) % 360)
    m = math.radians(357.52911 + 35999.05029 * t - 0.0001537 * t * t)
    e = 0.016708634 - 0.000042037 * t - 0.0000001267 * t * t
    eps = math.radians(23.439291 - 0.0130042 * t)
    y = math.tan(eps / 2) ** 2
    eot = (y * math.sin(2 * l0) - 2 * e * math.sin(m) + 4 * e * y * math.sin(m) * math.cos(2 * l0)
           - 0.5 * y * y * math.sin(4 * l0) - 1.25 * e * e * math.sin(2 * m))
    return math.degrees(eot) * 4


def clock_offset_hours(clock: datetime, region: str) -> float:
    """該地區、該時刻的鐘錶時區（含日光節約）。"""
    if region == "台灣" and clock < datetime(1945, 9, 21):
        return 9.0
    d = (clock.year, clock.month, clock.day)
    for a, b in DST.get(region, []):
        if a <= d < b:
            return 9.0
    return 8.0


def dst_status(clock: datetime, region: str) -> str:
    """回傳該地區該日夏令時狀態：'dst'／'cn_1988_edge'／'utc9'／''。"""
    if region == "台灣" and clock < datetime(1945, 9, 21):
        return "utc9"
    d = (clock.year, clock.month, clock.day)
    for a, b in DST.get(region, []):
        if a <= d < b:
            return "dst"
    if region == "中國" and (1988, 4, 10) <= d < (1988, 4, 17):
        return "cn_1988_edge"
    return ""


def true_solar(clock: datetime, longitude: float = 120.0, region: str = "", *,
               dst: bool | None = None) -> tuple[datetime, dict]:
    """鐘錶時間 -> (真太陽時, 明細)。dst=None 依地區自動判斷；True/False 強制（UTC+8 地區）。"""
    off = clock_offset_hours(clock, region) if dst is None else 8.0 + (1 if dst else 0)
    dst_min = -(off - 8) * 60                 # 日光節約／UTC+9 時期先減回 UTC+8
    lon_min = (longitude - 120.0) * 4         # 經度差：每度 4 分
    eot = equation_of_time(clock - timedelta(hours=off))
    total = dst_min + lon_min + eot
    true = (clock + timedelta(minutes=total)).replace(second=0, microsecond=0)   # 取到分，無條件捨去
    return true, {"dst_min": dst_min, "lon_min": lon_min, "eot_min": eot, "total_min": total}


# 時辰邊界：子 23:00、丑 01:00…；落在邊界 ±margin 分鐘內就提醒
def near_hour_boundary(t: datetime, margin: int = 10) -> bool:
    mins = t.hour * 60 + t.minute
    for b in range(60, 24 * 60 + 1, 120):     # 01:00, 03:00, … 23:00
        if abs(mins - b) < margin or abs(mins + 24 * 60 - b) < margin or abs(mins - 24 * 60 - b) < margin:
            return True
    return False


def place(name: str) -> tuple[float, str]:
    return PLACES[name]


__all__ = ["equation_of_time", "true_solar", "near_hour_boundary", "dst_status", "PLACES", "DST", "place"]
