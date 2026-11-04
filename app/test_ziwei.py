"""排盤引擎驗證。

三層驗證：
  1. 曆法錨點：春節、閏月初一（16+9 組）
  2. 規則層：起紫微、納音五行局、紫微／天府星系組合（對照講義表格）
  3. 端到端：真實命盤的結構不變量（十四主星、大限、四化、命身宮）
"""
from __future__ import annotations

from datetime import date, datetime

from lunar import from_lunar, to_lunar
from ziwei import (BUREAU, MAIN_STARS, ZHI, chart_from_solar, nayin, sihua_quad,
                   star_positions, ziwei_position)

FAILS: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        FAILS.append(msg)


# ---------------------------------------------------------------- 1. 曆法錨點
CNY = [
    (date(1950, 2, 17), (1950, 1, 1)), (date(1955, 1, 24), (1955, 1, 1)),
    (date(1960, 1, 28), (1960, 1, 1)), (date(1966, 1, 21), (1966, 1, 1)),
    (date(1970, 2, 6), (1970, 1, 1)), (date(1980, 2, 16), (1980, 1, 1)),
    (date(1985, 2, 20), (1985, 1, 1)), (date(1990, 1, 27), (1990, 1, 1)),
    (date(1997, 2, 7), (1997, 1, 1)), (date(2000, 2, 5), (2000, 1, 1)),
    (date(2008, 2, 7), (2008, 1, 1)), (date(2010, 2, 14), (2010, 1, 1)),
    (date(2016, 2, 8), (2016, 1, 1)), (date(2020, 1, 25), (2020, 1, 1)),
    (date(2022, 2, 1), (2022, 1, 1)), (date(2023, 1, 22), (2023, 1, 1)),
    (date(2024, 2, 10), (2024, 1, 1)), (date(2025, 1, 29), (2025, 1, 1)),
    (date(2044, 1, 30), (2044, 1, 1)),
]
for d, (y, m, dd) in CNY:
    got = to_lunar(d)
    check((got.year, got.month, got.day, got.is_leap) == (y, m, dd, False),
          f"春節錯誤 {d} -> {got}")

LEAPS = [
    (date(2001, 5, 23), (2001, 4)), (date(2006, 8, 24), (2006, 7)),
    (date(2009, 6, 23), (2009, 5)), (date(2012, 5, 21), (2012, 4)),
    (date(2014, 10, 24), (2014, 9)), (date(2017, 7, 23), (2017, 6)),
    (date(2020, 5, 23), (2020, 4)), (date(2023, 3, 22), (2023, 2)),
    (date(2025, 7, 25), (2025, 6)),
]
for d, (y, m) in LEAPS:
    got = to_lunar(d)
    check((got.year, got.month, got.day, got.is_leap) == (y, m, 1, True),
          f"閏月錯誤 {d} -> {got}")
    check(from_lunar(y, m, 1, True) == d, f"農曆還原錯誤 {y}閏{m}月1日")

# ---------------------------------------------------------------- 2. 規則層
check(nayin(0, 0) == "金", "納音 甲子 應為金")
check(nayin(2, 0) == "水", "納音 丙子 應為水")
check(nayin(4, 6) == "火", "納音 戊午 應為火")
check(nayin(9, 11) == "水", "納音 癸亥 應為水")

check(ziwei_position(2, 1) == 1, "水二局初一 紫微應在丑")
check(ziwei_position(2, 2) == 2, "水二局初二 紫微應在寅")
check(ziwei_position(2, 3) == 2, "水二局初三 紫微應在寅")
check(ziwei_position(2, 4) == 3, "水二局初四 紫微應在卯")
check(ziwei_position(6, 1) == 9, "火六局初一 紫微應在酉")

# 講義入門班「紫微星入十二宮」：紫微與天府系同宮的固定組合
ZIWEI_PAIRS = {0: None, 6: None, 1: "破軍", 7: "破軍", 2: "天府", 8: "天府",
               3: "貪狼", 9: "貪狼", 4: "天相", 10: "天相", 5: "七殺", 11: "七殺"}
for zw, partner in ZIWEI_PAIRS.items():
    pos = star_positions(zw)
    here = sorted(s for s, p in pos.items() if p == zw and s != "紫微")
    expected = [] if partner is None else [partner]
    check(here == sorted(expected), f"紫微在{ZHI[zw]} 同宮應為{expected}，實得{here}")
    cells: dict[int, list[str]] = {}
    for s, p in pos.items():
        cells.setdefault(p, []).append(s)
    check(len(pos) == 14, "主星數")
    check(max(len(v) for v in cells.values()) <= 2, f"紫微在{ZHI[zw]} 同宮超過兩星")


def _fs(*combos):
    return {frozenset(c) for c in combos}


# 講義初階班目錄：十四主星獨坐時，對宮可能出現的組合
COMBO_RULES = {
    "天機": _fs(("太陰",), ("巨門",), ("天梁",)),
    "太陽": _fs(("太陰",), ("天梁",), ("巨門",)),
    "武曲": _fs(("貪狼",)),
    "天梁": _fs(("天機",), ("太陽",), ("天同",)),
    "七殺": _fs(("紫微", "天府"), ("廉貞", "天府"), ("武曲", "天府")),
    "破軍": _fs(("紫微", "天相"), ("廉貞", "天相"), ("武曲", "天相")),
    "天相": _fs(("武曲", "破軍"), ("廉貞", "破軍"), ("紫微", "破軍")),
}


def combo_report(pos: dict[str, int], tag: str = "") -> dict[str, frozenset[str]]:
    out = {}
    for star, allowed in COMBO_RULES.items():
        idx = pos[star]
        mates = [s for s, p in pos.items() if p == idx and s != star]
        if mates:
            continue
        opp = (idx + 6) % 12
        combo = frozenset(s for s, p in pos.items() if p == opp)
        out[star] = combo
        check(combo in allowed,
              f"{tag}{star}在{ZHI[idx]} 對宮{sorted(combo)} 不合講義")
    return out


seen = {k: set() for k in COMBO_RULES}
for zw in range(12):
    for star, combo in combo_report(star_positions(zw)).items():
        seen[star].add(combo)
for star, allowed in COMBO_RULES.items():
    check(seen[star] == allowed,
          f"{star} 對宮只出現 {[sorted(x) for x in seen[star]]}，"
          f"講義列出 {[sorted(x) for x in allowed]}")

# ---------------------------------------------------------------- 3. 端到端
MING_NAMES = ["命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
              "遷移", "交友", "官祿", "田宅", "福德", "父母"]

cases = []
for y in (1962, 1975, 1988, 1990, 2001, 2014, 2023):
    for m in (2, 6, 11):
        for h, mi in ((0, 30), (4, 56), (11, 10), (18, 40), (23, 20)):
            cases.append((datetime(y, m, 13, h, mi), "男" if y % 2 else "女"))

for dt, gender in cases:
    c = chart_from_solar(dt, gender)
    tag = f"{dt} {gender} "
    check(len(c.palaces) == 12, f"{tag}宮數")
    check(sorted(p.name for p in c.palaces) == sorted(MING_NAMES), f"{tag}宮名")
    check(c.palaces[c.ming_index].name == "命宮", f"{tag}命宮位置")
    check(sum(1 for p in c.palaces for s in p.stars if s in MAIN_STARS) == 14,
          f"{tag}主星數")
    pos = {s: p.index for p in c.palaces for s in p.stars if s in MAIN_STARS}
    check(pos["紫微"] == ziwei_position(BUREAU[c.bureau], c.lunar.day),
          f"{tag}紫微位置與起紫微法不符")
    check(pos["天府"] == (4 - pos["紫微"]) % 12, f"{tag}天府鏡射")
    combo_report(pos, tag)      # 真實盤也要符合講義組合規則
    marks = {s for p in c.palaces for s in p.sihua}
    check(marks == set(sihua_quad(c.year_gan, c.geng)), f"{tag}四化星不符")
    decades = {p.index: p.decade for p in c.palaces}
    check(all(decades[i] for i in range(12)), f"{tag}大限缺漏")
    check(decades[c.ming_index][0] == BUREAU[c.bureau], f"{tag}起運歲數")
    order = [(c.ming_index + c.dayun_direction * k) % 12 for k in range(12)]
    check([decades[i][0] for i in order]
          == [BUREAU[c.bureau] + 10 * k for k in range(12)], f"{tag}大限順序")
    yang = c.year_gan in {0, 2, 4, 6, 8}
    expect_dir = 1 if (yang == (gender == "男")) else -1
    check(c.dayun_direction == expect_dir, f"{tag}大限方向")

# 命宮起例
c = chart_from_solar(datetime(2024, 2, 10, 0, 30), "男")
check(c.lunar.month == 1 and c.lunar.day == 1, "2024-02-10 應為正月初一")
check(c.ming_index == 2, "正月初一子時 命宮應在寅")
check(c.shen_index == 2, "正月初一子時 身宮應在寅")
c = chart_from_solar(datetime(2024, 2, 10, 11, 10), "男")
check(c.ming_index == 8, "正月午時 命宮應在申")
# 晚子時：23:00 之後算隔日
c = chart_from_solar(datetime(2024, 2, 10, 23, 30), "男")
check(c.lunar.day == 2, "晚子時應視為隔日（初二）")
check(c.hour_zhi == 0, "晚子時時辰應為子")

print(f"{'PASS' if not FAILS else 'FAIL'}  {len(FAILS)} problems / {len(cases)} charts")
for f in FAILS:
    print(" -", f)
