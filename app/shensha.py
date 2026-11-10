"""神煞雜曜：不進主星／輔星清單（避免影響 105 張盤對照），另行計算。

與 Flutter 版 lib/shensha.dart 逐條對應。安星法依《紫微斗數全書》中州派通行表；
簡少年講義 ch1-6 範例盤（丙申年七月十五午時）辰宮之華蓋、蜚廉、旬空、截空與本表一致。

用法：python shensha.py 1990-07-12 04:56 男
"""
from __future__ import annotations

import sys
from datetime import datetime

try:
    from .ziwei import CHEN, SI, WU, XU, YIN, YOU, ZHI, Chart, chart_from_solar
except ImportError:
    from ziwei import CHEN, SI, WU, XU, YIN, YOU, ZHI, Chart, chart_from_solar

# (名稱, 依據, 吉凶, 意涵)，依顯示順序
SHENSHA_LIST: list[tuple[str, str, str, str]] = [
    # 年支系
    ("孤辰", "年支", "凶", "孤獨感、人緣疏離，男命較忌；落夫妻宮感情易聚少離多。"),
    ("寡宿", "年支", "凶", "寡言內向、易感孤單，女命較忌；落夫妻宮宜晚婚。"),
    ("破碎", "年支", "凶", "耗損、事情易破局或物品損壞，防虎頭蛇尾。"),
    ("華蓋", "年支", "中", "玄學、天上掉東西（簡少年）；宗教藝術天分，清高孤傲。"),
    ("天哭", "年支", "凶", "憂愁、悲傷、多淚；與天虛同見更重。"),
    ("天虛", "年支", "凶", "虛耗、空想、外強中乾。"),
    ("龍池", "年支", "吉", "才藝、文雅、工藝巧思；利考試。"),
    ("鳳閣", "年支", "吉", "才華、儀表、喜裝扮；與龍池同主科名。"),
    ("蜚廉", "年支", "凶", "蟲、八卦（簡少年）；口舌是非、小人。"),
    ("天空", "年支", "凶", "理想化、空想，易財物落空。"),
    ("大耗", "年支", "凶", "破耗、花費大；財帛宮見之宜控制開支。"),
    ("天德", "年支", "吉", "逢凶化吉，得貴人庇蔭。"),
    ("月德", "年支", "吉", "逢凶化吉，性情溫和。"),
    ("年解", "年支", "吉", "解除災厄，化解官非糾紛。"),
    # 年干系
    ("天官", "年干", "吉", "貴顯、名聲地位，易得長官提拔。"),
    ("天福", "年干", "吉", "福氣、享受、福壽。"),
    ("天廚", "年干", "吉", "口福、美食、烹飪天分。"),
    ("截空", "年干", "凶", "某段時間忽然停止再繼續（簡少年）；該宮事項易中斷。"),
    ("旬空", "年干支", "凶", "消失一段時間（簡少年）；吉星減力，凶星也減凶。"),
    # 月系
    ("天巫", "生月", "吉", "升遷、遺產、宗教靈感。"),
    ("天月", "生月", "凶", "主病，身體易有小恙。"),
    ("陰煞", "生月", "凶", "小人暗害、陰邪之事。"),
    ("解神", "生月", "吉", "解厄，化解糾紛與訴訟。"),
    # 日系
    ("三台", "生日", "吉", "地位、排場，利升遷；與八座成對更佳。"),
    ("八座", "生日", "吉", "地位、排場，利升遷；與三台成對更佳。"),
    ("恩光", "生日", "吉", "受恩寵、特殊榮譽與提拔。"),
    ("天貴", "生日", "吉", "貴人、貴氣、受敬重。"),
    # 時系
    ("台輔", "生時", "吉", "輔佐助力，地位提升。"),
    ("封誥", "生時", "吉", "受封賞、名譽、證照。"),
    # 命身系
    ("天才", "命宮", "吉", "聰明才智、反應快。"),
    ("天壽", "身宮", "吉", "長壽、穩重老成。"),
    ("天傷", "交友宮", "凶", "固定在交友宮，主虛耗損失；大限流年行經須防損。"),
    ("天使", "疾厄宮", "凶", "固定在疾厄宮，主災病；大限流年行經注意健康。"),
]
SHENSHA_BY_NAME = {s[0]: s for s in SHENSHA_LIST}

_TIANGUAN = [7, 4, 5, 2, 3, 9, 11, 9, 10, 6]
_TIANFU = [9, 8, 0, 11, 3, 2, 6, 5, 6, 5]
_TIANCHU = [5, 6, 0, 5, 6, 8, 2, 6, 9, 11]
_FEILIAN = [8, 9, 10, 5, 6, 7, 2, 3, 4, 11, 0, 1]
_DAHAO = [7, 6, 9, 8, 11, 10, 1, 0, 3, 2, 5, 4]
_TIANYUE = [10, 5, 4, 2, 7, 3, 11, 7, 2, 6, 10, 2]


def jiekong(year_gan: int) -> int:
    """截空：甲己申酉、乙庚午未、丙辛辰巳、丁壬寅卯、戊癸子丑；陽干取陽支、陰干取陰支。"""
    return [8, 6, 4, 2, 0][year_gan % 5] + (year_gan % 2)


def xunkong(year_gan: int, year_zhi: int) -> int:
    """旬空：生年所在旬的兩個空亡地支，陽年取陽支、陰年取陰支。"""
    start = (year_zhi - year_gan) % 12
    a, b = (start + 10) % 12, (start + 11) % 12
    return a if (a % 2 == 0) == (year_gan % 2 == 0) else b


def shensha_positions(year_gan: int, year_zhi: int, month: int, day: int,
                      hour_zhi: int, ming_index: int, shen_index: int) -> dict[str, int]:
    """雜曜位置（地支序，子＝0）。month 為排盤用農曆月（1–12），day 為農曆日。"""
    yz, yg, m, hz = year_zhi, year_gan, month - 1, hour_zhi
    zuofu, youbi = (CHEN + m) % 12, (XU - m) % 12
    chang, qu = (XU - hz) % 12, (CHEN + hz) % 12
    return {
        "孤辰": [2, 5, 8, 11][((yz + 1) // 3) % 4],
        "寡宿": [10, 1, 4, 7][((yz + 1) // 3) % 4],
        "破碎": [5, 1, 9][yz % 3],
        "華蓋": [4, 1, 10, 7][yz % 4],
        "天哭": (WU - yz) % 12,
        "天虛": (WU + yz) % 12,
        "龍池": (CHEN + yz) % 12,
        "鳳閣": (XU - yz) % 12,
        "蜚廉": _FEILIAN[yz],
        "天空": (yz + 1) % 12,
        "大耗": _DAHAO[yz],
        "天德": (YOU + yz) % 12,
        "月德": (SI + yz) % 12,
        "年解": (XU - yz) % 12,
        "天官": _TIANGUAN[yg],
        "天福": _TIANFU[yg],
        "天廚": _TIANCHU[yg],
        "截空": jiekong(yg),
        "旬空": xunkong(yg, yz),
        "天巫": [5, 8, 2, 11][m % 4],
        "天月": _TIANYUE[m],
        "陰煞": [2, 0, 10, 8, 6, 4][m % 6],
        "解神": [8, 10, 0, 2, 4, 6][m // 2],
        "三台": (zuofu + day - 1) % 12,
        "八座": (youbi - (day - 1)) % 12,
        "恩光": (chang + day - 2) % 12,
        "天貴": (qu + day - 2) % 12,
        "台輔": (WU + hz) % 12,
        "封誥": (YIN + hz) % 12,
        "天才": (ming_index + yz) % 12,
        "天壽": (shen_index + yz) % 12,
        "天傷": (ming_index - 7) % 12,   # 交友宮：命宮逆數第 7 宮
        "天使": (ming_index - 5) % 12,   # 疾厄宮：命宮逆數第 5 宮
    }


def shensha_of(chart: Chart) -> dict[str, int]:
    """命盤上的雜曜位置。"""
    return shensha_positions(chart.year_gan, chart.year_zhi, chart.month or chart.lunar.month,
                             chart.lunar.day, chart.hour_zhi, chart.ming_index, chart.shen_index)


def shensha_by_palace(chart: Chart) -> list[list[str]]:
    """每宮雜曜清單（依 SHENSHA_LIST 順序）。"""
    pos = shensha_of(chart)
    out: list[list[str]] = [[] for _ in range(12)]
    for name, *_ in SHENSHA_LIST:
        out[pos[name]].append(name)
    return out


if __name__ == "__main__":
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(1)
    dt = datetime.strptime(f"{sys.argv[1]} {sys.argv[2]}", "%Y-%m-%d %H:%M")
    c = chart_from_solar(dt, sys.argv[3])
    for i, names in enumerate(shensha_by_palace(c)):
        p = c.palaces[i]
        print(f"{p.name}（{ZHI[i]}）　" + "、".join(f"{n}{SHENSHA_BY_NAME[n][2]}" for n in names))
