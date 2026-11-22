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

EXTENDED_SHENSHA_LIST: list[tuple[str, str, str, str]] = [
    ("月馬", "生月", "吉", "生月天馬，主近期差旅、走動、遷動、求財活躍；與生年天馬同宮時驛馬動能倍增。"),
    ("副截空", "年干", "凶", "截路空亡之副空（傍空），力量約為正空之半，主行事偶有阻延、稍受牽絆。"),
    ("副旬空", "年干支", "凶", "旬中空亡之副空（傍空），力量約為正空之半，主該宮事項略顯虛浮或進展遲滯。"),
    ("月破", "生月", "凶", "生月地支對沖之宮，古法用於月令相沖避忌，該宮主暗耗、謀事宜防波折。"),
    ("天赦", "生季", "吉", "天赦星，主天降恩澤、遇難呈祥、逢凶化吉，能化解刑煞災非與冤愆。"),
    ("劫煞", "年支", "凶", "年支劫煞，主突發波折、阻礙生變、財物受奪，喜見吉曜化解。"),
]

SHENSHA_BY_NAME = {s[0]: s for s in (SHENSHA_LIST + EXTENDED_SHENSHA_LIST)}

_TIANGUAN = [7, 4, 5, 2, 3, 9, 11, 9, 10, 6]
_TIANFU = [9, 8, 0, 11, 3, 2, 6, 5, 6, 5]
_TIANCHU = [5, 6, 0, 5, 6, 8, 2, 6, 9, 11]
_FEILIAN = [8, 9, 10, 5, 6, 7, 2, 3, 4, 11, 0, 1]
_DAHAO = [7, 6, 9, 8, 11, 10, 1, 0, 3, 2, 5, 4]
_TIANYUE = [10, 5, 4, 2, 7, 3, 11, 7, 2, 6, 10, 2]


def jiekong(year_gan: int) -> int:
    """截空：甲己申酉、乙庚午未、丙辛辰巳、丁壬寅卯、戊癸子丑；陽干取陽支、陰干取陰支。"""
    return [8, 6, 4, 2, 0][year_gan % 5] + (year_gan % 2)


def fujiekong(year_gan: int) -> int:
    """副截空：陽干取陰支、陰干取陽支。"""
    return [8, 6, 4, 2, 0][year_gan % 5] + (0 if year_gan % 2 == 1 else 1)


def xunkong(year_gan: int, year_zhi: int) -> int:
    """旬空：生年所在旬的兩個空亡地支，陽年取陽支、陰年取陰支。"""
    start = (year_zhi - year_gan) % 12
    a, b = (start + 10) % 12, (start + 11) % 12
    return a if (a % 2 == 0) == (year_gan % 2 == 0) else b


def fuxunkong(year_gan: int, year_zhi: int) -> int:
    """副旬空：陽年取陰支、陰年取陽支。"""
    start = (year_zhi - year_gan) % 12
    a, b = (start + 10) % 12, (start + 11) % 12
    return b if (a % 2 == 0) == (year_gan % 2 == 0) else a


def shensha_positions(year_gan: int, year_zhi: int, month: int, day: int,
                      hour_zhi: int, ming_index: int, shen_index: int,
                      shensha_rule: str = "通行順數", dayun_direction: int = 1,
                      include_extended: bool = False) -> dict[str, int]:
    """雜曜位置（地支序，子＝0）。month 為排盤用農曆月（1–12），day 為農曆日。"""
    yz, yg, m, hz = year_zhi, year_gan, month - 1, hour_zhi
    zuofu, youbi = (CHEN + m) % 12, (XU - m) % 12
    chang, qu = (XU - hz) % 12, (CHEN + hz) % 12
    step_dir = dayun_direction if shensha_rule == "陰陽順逆" else 1
    out = {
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
        "三台": (zuofu + step_dir * (day - 1)) % 12,
        "八座": (youbi - step_dir * (day - 1)) % 12,
        "恩光": (chang + day - 2) % 12,
        "天貴": (qu + day - 2) % 12,
        "台輔": (WU + hz) % 12,
        "封誥": (YIN + hz) % 12,
        "天才": (ming_index + step_dir * yz) % 12,
        "天壽": (shen_index + step_dir * yz) % 12,
        "天傷": (ming_index - 7) % 12,   # 交友宮：命宮逆數第 7 宮
        "天使": (ming_index - 5) % 12,   # 疾厄宮：命宮逆數第 5 宮
    }
    if include_extended:
        out["月馬"] = [8, 5, 2, 11][m % 4]
        out["副截空"] = fujiekong(yg)
        out["副旬空"] = fuxunkong(yg, yz)
        out["月破"] = (m + 8) % 12
        out["天赦"] = [2, 6, 8, 0][m // 3]
        out["劫煞"] = [5, 2, 11, 8][yz % 4]
    return out


def shensha_of(chart: Chart, include_extended: bool = False) -> dict[str, int]:
    """命盤上的雜曜位置。"""
    return shensha_positions(chart.year_gan, chart.year_zhi, chart.month or chart.lunar.month,
                             chart.lunar.day, chart.hour_zhi, chart.ming_index, chart.shen_index,
                             chart.shensha_rule, chart.dayun_direction,
                             include_extended=include_extended)


def shensha_by_palace(chart: Chart, include_extended: bool = False) -> list[list[str]]:
    """每宮雜曜清單（依 SHENSHA_LIST 或 extended 順序）。"""
    pos = shensha_of(chart, include_extended=include_extended)
    out: list[list[str]] = [[] for _ in range(12)]
    s_list = (SHENSHA_LIST + EXTENDED_SHENSHA_LIST) if include_extended else SHENSHA_LIST
    for name, *_ in s_list:
        out[pos[name]].append(name)
    return out


# ------------------------------------------------------------ 命主、身主、十二神
# 與 Flutter 版 lib/shensha.dart 同一套表；與 iztro 300 張盤對照（test_gods.py）
MING_ZHU = ["貪狼", "巨門", "祿存", "文曲", "廉貞", "武曲", "破軍", "武曲", "廉貞", "文曲", "祿存", "巨門"]
SHEN_ZHU = ["火星", "天相", "天梁", "天同", "文昌", "天機", "火星", "天相", "天梁", "天同", "文昌", "天機"]


def ming_zhu(chart: Chart) -> str:
    """命主：依命宮地支。"""
    return MING_ZHU[chart.ming_index]


def shen_zhu(chart: Chart) -> str:
    """身主：依生年地支。"""
    return SHEN_ZHU[chart.year_zhi]


TWELVE_GOD_GROUPS: list[dict] = [
    {"key": "changsheng", "label": "長生十二神", "rule": "依五行局起長生（水土申、木亥、金巳、火寅），陽男陰女順行、陰男陽女逆行",
     "names": ["長生", "沐浴", "冠帶", "臨官", "帝旺", "衰", "病", "死", "墓", "絕", "胎", "養"],
     "meanings": [
         "生機萌發，該宮事項有開始、有成長。",
         "如嬰孩洗浴，主桃花、喜打扮，也主不穩定。",
         "漸成形象，重儀表、名聲，事有雛形。",
         "自立當家，能力發揮，事業漸成。",
         "氣勢最盛，主強旺；過剛易折。",
         "盛極轉衰，力量減退，宜守成。",
         "氣弱，該宮事項力不從心，注意健康。",
         "氣盡，事情停滯，宜沉潛等待。",
         "收藏、儲蓄；財宮見之主守財。",
         "斷絕，人事緣分易斷，須另起爐灶。",
         "孕育新機，事在醞釀，未成形。",
         "休養生息，受照顧、培養。"
     ]},
    {"key": "boshi", "label": "博士十二神", "rule": "由祿存起博士，陽男陰女順行、陰男陽女逆行",
     "names": ["博士", "力士", "青龍", "小耗", "將軍", "奏書", "飛廉", "喜神", "病符", "大耗", "伏兵", "官府"],
     "meanings": [
         "聰明、學識，利文書考試。",
         "權勢、有力量，主擔當。",
         "喜氣、進財，事有好消息。",
         "小破財、小耗損。",
         "威猛、衝勁，也主急躁。",
         "文書、奏章，利申請與發表。",
         "孤立、小人、是非。",
         "吉慶、喜事。",
         "小病、拖延不順。",
         "破財、耗損較大。",
         "暗中阻礙、被扯後腿。",
         "官非、口舌、文書糾紛。"
     ]},
    {"key": "suiqian", "label": "歲前十二星", "rule": "由太歲地支起歲建，一律順行（本命看生年支，流年看流年支）",
     "names": ["歲建", "晦氣", "喪門", "貫索", "官符", "小耗", "大耗", "龍德", "白虎", "天德", "弔客", "病符"],
     "meanings": [
         "太歲所在，一年主事之宮，吉凶皆加重。",
         "晦暗不明，運勢阻滯、心情鬱悶。",
         "喪服、孝事，注意長輩健康。",
         "牽連、束縛、被綁住。",
         "官司、口舌、文書是非。",
         "小破財、小損失。",
         "破財、耗損較大。",
         "貴人、逢凶化吉。",
         "血光、意外、官災，宜謹慎。",
         "福德庇蔭，逢凶化吉。",
         "弔喪、悲傷、遠方消息。",
         "疾病、身體小恙。"
     ]},
    {"key": "jiangqian", "label": "將前十二星", "rule": "依太歲三合局起將星（寅午戌午、申子辰子、巳酉丑酉、亥卯未卯），一律順行",
     "names": ["將星", "攀鞍", "歲驛", "息神", "華蓋", "劫煞", "災煞", "天煞", "指背", "咸池", "月煞", "亡神"],
     "meanings": [
         "權威、領導，有掌權之象。",
         "功名、升遷，得助力。",
         "遷移、出行、變動。",
         "消沉、意志不振，宜休養。",
         "孤高、玄學藝術天分。",
         "劫奪、破財、被侵佔。",
         "災禍、意外，宜防範。",
         "刑剋長上、壓力大。",
         "背後議論、被中傷。",
         "桃花、酒色。",
         "陰暗、小人、不順。",
         "失落、遺失、耗損。"
     ]}
]
GROUP_BY_KEY = {g["key"]: g for g in TWELVE_GOD_GROUPS}
# 長生起點：水二局、土五局申，木三局亥，金四局巳，火六局寅
CHANGSHENG_START = {"水二局": 8, "木三局": 11, "金四局": 5, "土五局": 8, "火六局": 2}


def jiangxing_of(zhi: int) -> int:
    """將星：寅午戌在午、申子辰在子、巳酉丑在酉、亥卯未在卯。"""
    return [0, 9, 6, 3][zhi % 4]


def _ring(names: list[str], start: int, direction: int) -> list[str]:
    out = [""] * 12
    for k in range(12):
        out[(start + direction * k) % 12] = names[k]
    return out


def suiqian_of(taisui: int) -> list[str]:
    """歲前十二星（太歲地支：本命用生年支，流年用流年支），依地支序。"""
    return _ring(TWELVE_GOD_GROUPS[2]["names"], taisui, 1)


def jiangqian_of(taisui: int) -> list[str]:
    """將前十二星，依地支序。"""
    return _ring(TWELVE_GOD_GROUPS[3]["names"], jiangxing_of(taisui), 1)


def twelve_gods_of(chart: Chart) -> dict[str, list[str]]:
    """本命十二神：key -> 依地支序的 12 個名稱。"""
    lucun = next(i for i, p in enumerate(chart.palaces) if "祿存" in p.stars)
    return {
        "changsheng": _ring(TWELVE_GOD_GROUPS[0]["names"], CHANGSHENG_START[chart.bureau], chart.dayun_direction),
        "boshi": _ring(TWELVE_GOD_GROUPS[1]["names"], lucun, chart.dayun_direction),
        "suiqian": suiqian_of(chart.year_zhi),
        "jiangqian": jiangqian_of(chart.year_zhi),
    }


def twelve_god_meaning(key: str, name: str) -> str:
    g = GROUP_BY_KEY[key]
    return g["meanings"][g["names"].index(name)]


if __name__ == "__main__":
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(1)
    dt = datetime.strptime(f"{sys.argv[1]} {sys.argv[2]}", "%Y-%m-%d %H:%M")
    c = chart_from_solar(dt, sys.argv[3])
    for i, names in enumerate(shensha_by_palace(c)):
        p = c.palaces[i]
        print(f"{p.name}（{ZHI[i]}）　" + "、".join(f"{n}{SHENSHA_BY_NAME[n][2]}" for n in names))
    gods = twelve_gods_of(c)
    print(f"命主 {ming_zhu(c)}　身主 {shen_zhu(c)}")
    for i in range(12):
        print(f"{c.palaces[i].name}（{ZHI[i]}）　十二神：" + "、".join(gods[g['key']][i] for g in TWELVE_GOD_GROUPS))
