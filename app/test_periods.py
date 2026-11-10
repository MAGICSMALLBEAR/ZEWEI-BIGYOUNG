"""運限與三盤疊宮的驗證。"""
from __future__ import annotations

from datetime import datetime

from periods import (age_at, decade_of, doujun, months_of, overlay, xiaoxian,
                     year_period)
from ziwei import GAN, ZHI, chart_from_solar

FAILS: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        FAILS.append(msg)


chart = chart_from_solar(datetime(1990, 7, 12, 4, 56), "男", leap="本月")   # 庚午年 金四局

# --- 流年 -------------------------------------------------------------
y2026 = year_period(chart, 2026)
check(y2026.gz == "丙午", f"2026 應為丙午，實得 {y2026.gz}")
check(y2026.ming_index == 6, "流年丙午 命宮應在午")
check(y2026.sihua == {"天同": "祿", "天機": "權", "文昌": "科", "廉貞": "忌"},
      f"丙年四化錯誤 {y2026.sihua}")
check(y2026.name_at(6) == "命宮", "流年命宮宮名")
check(y2026.name_at(5) == "兄弟" and y2026.name_at(7) == "父母", "流年宮位逆行")

# --- 大限 -------------------------------------------------------------
d37 = decade_of(chart, 37)
check(d37.label == "34-43歲", f"虛歲37 應在34-43，實得 {d37.label}")
check(d37.ming_index == 7, f"大限命宮應在未，實得 {ZHI[d37.ming_index]}")
check(d37.gz == "癸未", f"大限宮干支應為癸未，實得 {d37.gz}")
check(d37.sihua == {"破軍": "祿", "巨門": "權", "太陰": "科", "貪狼": "忌"},
      f"癸干四化錯誤 {d37.sihua}")
check(decade_of(chart, 4).ming_index == chart.ming_index, "起運第一限應在命宮")
check(decade_of(chart, 14).ming_index == (chart.ming_index + 1) % 12, "順行第二限")

# --- 小限 -------------------------------------------------------------
s1 = xiaoxian(chart, 1)
check(s1.ming_index == 4, f"庚午年男 虛歲1 小限應在辰，實得 {ZHI[s1.ming_index]}")
check(xiaoxian(chart, 37).ming_index == (4 + 36) % 12, "小限順行")
girl = chart_from_solar(datetime(1990, 7, 12, 4, 56), "女", leap="本月")
check(xiaoxian(girl, 2).ming_index == (4 - 1) % 12, "女命小限逆行")

# --- 斗君與流月 -------------------------------------------------------
dj = doujun(chart, 2026, "school")
yin_name = chart.palaces[2].name
check(y2026.name_at(dj) == yin_name, "斗君應為流年盤中與本命寅宮同名的宮位")
m = months_of(chart, 2026, "school")
check(m[1] == dj, "流年正月應在斗君")
check(m[12] == (dj + 11) % 12, "流月順行")
check(doujun(chart, 2026, "classic") == (
    (6 - (chart.lunar.month - 1) + chart.hour_zhi) % 12), "古法斗君")

# --- 疊宮 -------------------------------------------------------------
ov = overlay(chart, 2026)
check(age_at(chart, 2026) == 37, "2026 虛歲應為 37")
for layer in ("本命", "大限", "流年", "小限"):
    names = sorted(ov.cell(i)[layer] for i in range(12))
    check(names == sorted(["命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
                           "遷移", "交友", "官祿", "田宅", "福德", "父母"]),
          f"{layer} 層宮名不完整")
# 例：流年財帛 落在哪個本命宮
liunian_caibo = [i for i in range(12) if ov.annual.name_at(i) == "財帛"][0]
check(ov.natal.palaces[liunian_caibo].name in
      ["命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄", "遷移", "交友",
       "官祿", "田宅", "福德", "父母"], "疊宮對應")
check("流年" in ov.describe(), "describe() 可輸出")

print(f"{'PASS' if not FAILS else 'FAIL'}  {len(FAILS)} problems")
for f in FAILS:
    print(" -", f)
