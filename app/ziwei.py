"""紫微斗數排盤引擎（本命盤 + 大限 + 生年四化）。

規則全部以資料表呈現，方便與講義／門派版本逐條比對與替換。
參考体系：中州派／紫雲常用的安星法（與大耕講義的星曜組合表一致）。
"""
from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, datetime

from lunar import LunarDate, is_valid_solar_date, jd_from_datetime, solar_term_local, to_lunar

GAN = "甲乙丙丁戊己庚辛壬癸"
ZHI = "子丑寅卯辰巳午未申酉戌亥"

# 地支索引（子=0 … 亥=11）
ZI, CHOU, YIN, MAO, CHEN, SI, WU, WEI, SHEN, YOU, XU, HAI = range(12)

PALACE_NAMES = [
    "命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
    "遷移", "交友", "官祿", "田宅", "福德", "父母",
]

MAIN_STARS_ZIWEI = ["紫微", "天機", "太陽", "武曲", "天同", "廉貞"]
MAIN_STARS_TIANFU = ["天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍"]
MAIN_STARS = MAIN_STARS_ZIWEI + MAIN_STARS_TIANFU

AUX_STARS = [
    "左輔", "右弼", "文昌", "文曲", "天魁", "天鉞",
    "祿存", "擎羊", "陀羅", "火星", "鈴星", "天馬", "紅鸞", "天喜",
]

# 六十甲子納音五行（30 組，每組兩個干支）
NAYIN_WUXING = [
    "金", "火", "木", "土", "金", "火", "水", "土", "金", "木",
    "水", "土", "火", "木", "水", "金", "火", "木", "土", "金",
    "火", "水", "土", "金", "木", "水", "土", "火", "木", "水",
]

# 五行局：局名 -> (數字, 五行)
BUREAU = {"水二局": 2, "木三局": 3, "金四局": 4, "土五局": 5, "火六局": 6}

# 五虎遁：年干 -> 寅宮天干索引
WUHU = {0: 2, 5: 2, 1: 4, 6: 4, 2: 6, 7: 6, 3: 8, 8: 8, 4: 0, 9: 0}

# 生年四化：年干 -> (祿, 權, 科, 忌)。庚干有門派差異，見 GENG_VARIANTS。
SIHUA = {
    0: ("廉貞", "破軍", "武曲", "太陽"),
    1: ("天機", "天梁", "紫微", "太陰"),
    2: ("天同", "天機", "文昌", "廉貞"),
    3: ("太陰", "天同", "天機", "巨門"),
    4: ("貪狼", "太陰", "右弼", "天機"),
    5: ("武曲", "貪狼", "天梁", "文曲"),
    6: ("太陽", "武曲", "天同", "天相"),
    7: ("巨門", "太陽", "文曲", "文昌"),
    8: ("天梁", "紫微", "左輔", "武曲"),
    9: ("破軍", "巨門", "太陰", "貪狼"),
}

# 庚干四化兩派。大耕講義（初階班 p75–76）：「本門根據驗證採用天相化忌的版本」，
# 吳明光同；簡少年兩種都列（ch7-8 p137–138）；文墨天機、iztro 預設為陽武陰同。
GENG_VARIANTS = {
    "陽武同相": ("太陽", "武曲", "天同", "天相"),
    "陽武陰同": ("太陽", "武曲", "太陰", "天同"),
}
DEFAULT_GENG = "陽武同相"

WU_VARIANTS = {
    "貪陰右機": ("貪狼", "太陰", "右弼", "天機"),
    "貪陰陽機": ("貪狼", "太陰", "太陽", "天機"),
}
DEFAULT_WU = "貪陰右機"

REN_VARIANTS = {
    "梁紫左武": ("天梁", "紫微", "左輔", "武曲"),
    "梁紫府武": ("天梁", "紫微", "天府", "武曲"),
}
DEFAULT_REN = "梁紫左武"

GUI_VARIANTS = {
    "破巨陰貪": ("破軍", "巨門", "太陰", "貪狼"),
    "破巨陽貪": ("破軍", "巨門", "太陽", "貪狼"),
}
DEFAULT_GUI = "破巨陰貪"


# 門派設定（與 Flutter 版 School 相同；預設值＝大耕講義，排出的盤與舊版完全相同）
LATE_ZI_OPTIONS = {
    "隔日": "晚子時（23:00 後）日期算隔天（大耕講義）",
    "當日": "晚子時仍用當天日期，時辰同為子時",
}
LEAP_OPTIONS = {
    "本月": "閏月視同本月（例：閏四月＝四月）",
    "下月": "閏月整個月視為下個月",
    "月中": "閏月 1–15 日算本月，16 日起算下個月",
}
HUOLING_OPTIONS = {
    "全書順行": "火星、鈴星皆自起點宮順數至生時（大耕／全書通行）",
    "火順鈴逆": "火星順數至生時，鈴星逆數至生時",
    "陰男陽女逆": "陽男陰女火鈴順數，陰男陽女火鈴皆逆數（部分古法）",
}
KUIYUE_OPTIONS = {
    "通行午寅": "辛年天魁在午、天鉞在寅（大耕／iztro／全書通行；預設）",
    "文墨寅午": "辛年天魁在寅、天鉞在午（文墨天機／簡少年講義）",
}
TIANMA_OPTIONS = {
    "年馬": "依生年地支三合起天馬（通行）",
    "月馬": "依生月地支三合起天馬（寅月申、卯月巳…）",
}
XIAOXIAN_OPTIONS = {
    "男順女逆": "男命順行、女命逆行（通行）",
    "皆順": "男女小限皆順行",
}
SHENSHA_RULE_OPTIONS = {
    "通行順數": "天才天壽順數年支；三台順數、八座逆數生日（全書／中州）",
    "陰陽順逆": "天才天壽及三台八座皆依陽男陰女順、陰男陽女逆",
}
YEAR_SWITCH_OPTIONS = {
    "正月初一": "年干支與安星以農曆正月初一為界（傳統紫微通行）",
    "立春": "依太陽到達黃經 315° 立春時刻換年干支（部分派別／與八字同步）",
}
FLOW_STAR_LEVEL_OPTIONS = {
    "精簡祿羊陀": "流月／流日／流時只排祿存、擎羊、陀羅（大耕入門班／預設）",
    "完整十流曜": "流月／流日／流時排齊祿羊陀魁鉞昌曲馬鸞喜十流曜",
}
BRIGHTNESS_SCHOOL_OPTIONS = {
    "全書": "依《紫微斗數全書》傳統廟旺利陷表（含 14 主星＋核心輔煞＋重要雜曜共 60 星，預設）",
    "中州": "依中州派五檔制（廟旺平閒陷）調整後亮度表（含 14 主星＋六吉六煞＋祿馬）",
}
CHART_MODE_OPTIONS = {
    "天盤": "以本命命宮立極排十二宮（標準本命盤）",
    "地盤": "中州地盤（後天盤）：以身宮作命宮立極重排十二宮職稱",
    "人盤": "中州人盤（精神盤）：以原命福德宮作命宮立極重排十二宮職稱",
}


def effective_month(month: int, is_leap: bool, day: int, rule: str = "月中") -> int:
    """依閏月設定取「排盤用的月份」。"""
    if not is_leap:
        return month
    nxt = month % 12 + 1
    if rule == "下月":
        return nxt
    if rule == "月中":
        return nxt if day >= 16 else month
    return month


# 自訂十干四化（門派設定 custom_sihua；同 ziwei.dart normalizeCustomSihua、ziwei.js）
SIHUA_STAR_CHOICES = (
    "紫微", "天機", "太陽", "武曲", "天同", "廉貞", "天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍",
    "左輔", "右弼", "文昌", "文曲",
)


def normalize_custom_sihua(raw: str | None) -> str:
    """「干:祿,權,科,忌」以分號分隔、依甲到癸排序；不合規的干略過，同干以後者為準；空字串＝不自訂。"""
    out: dict[int, list[str]] = {}
    for part in (raw or "").split(";"):
        kv = part.split(":")
        if len(kv) != 2:
            continue
        g = kv[0].strip()
        gan = GAN.index(g) if len(g) == 1 and g in GAN else -1
        stars = [s.strip() for s in kv[1].split(",")]
        if gan < 0 or len(stars) != 4 or len(set(stars)) != 4 or not all(s in SIHUA_STAR_CHOICES for s in stars):
            continue
        out[gan] = stars
    return ";".join(f"{GAN[g]}:{','.join(out[g])}" for g in sorted(out))


def parse_custom_sihua(raw: str | None) -> dict[int, tuple[str, str, str, str]]:
    """自訂四化：天干索引 -> (祿, 權, 科, 忌)（只含有自訂的干）。"""
    norm = normalize_custom_sihua(raw)
    if not norm:
        return {}
    return {GAN.index(kv[0]): tuple(kv[1].split(",")) for kv in (p.split(":") for p in norm.split(";"))}


def sihua_quad(
    gan: int,
    geng: str = DEFAULT_GENG,
    wu: str = DEFAULT_WU,
    ren: str = DEFAULT_REN,
    gui: str = DEFAULT_GUI,
    custom: str = "",
) -> tuple[str, str, str, str]:
    """天干 -> (祿, 權, 科, 忌)，依門派設定；custom（自訂四化）有這一干時優先。"""
    if custom:
        c = parse_custom_sihua(custom).get(gan)
        if c:
            return c
    if gan == 6:
        return GENG_VARIANTS[geng]
    if gan == 4:
        return WU_VARIANTS[wu]
    if gan == 8:
        return REN_VARIANTS[ren]
    if gan == 9:
        return GUI_VARIANTS[gui]
    return SIHUA[gan]

# 天魁天鉞：年干 -> (魁, 鉞)
KUIYUE = {
    0: (CHOU, WEI), 4: (CHOU, WEI), 6: (CHOU, WEI),
    1: (ZI, SHEN), 5: (ZI, SHEN),
    2: (HAI, YOU), 3: (HAI, YOU),
    7: (WU, YIN),
    8: (MAO, SI), 9: (MAO, SI),
}


def kuiyue_of(gan: int, kuiyue: str = "通行午寅") -> tuple[int, int]:
    """天干對應的（天魁, 天鉞）；僅辛年有門派分歧。"""
    if gan == 7 and kuiyue == "文墨寅午":
        return (YIN, WU)
    return KUIYUE[gan]

# 祿存：年干 -> 宮位
LUCUN = {0: YIN, 1: MAO, 2: SI, 4: SI, 3: WU, 5: WU, 6: SHEN, 7: YOU, 8: HAI, 9: ZI}

# 天馬：年支三合局 -> 馬位
TIANMA = {
    YIN: SHEN, WU: SHEN, XU: SHEN,
    SHEN: YIN, ZI: YIN, CHEN: YIN,
    SI: HAI, YOU: HAI, CHOU: HAI,
    HAI: SI, MAO: SI, WEI: SI,
}

# 火星／鈴星起點：年支 -> 起點（子時）
HUOXING_START = {YIN: CHOU, WU: CHOU, XU: CHOU, SHEN: YIN, ZI: YIN, CHEN: YIN,
                 SI: MAO, YOU: MAO, CHOU: MAO, HAI: YOU, MAO: YOU, WEI: YOU}
LINGXING_START = {YIN: MAO, WU: MAO, XU: MAO, SHEN: XU, ZI: XU, CHEN: XU,
                  SI: XU, YOU: XU, CHOU: XU, HAI: XU, MAO: XU, WEI: XU}

YANG_GAN = {0, 2, 4, 6, 8}

# 雜曜（簡少年講義 Ch5–6；安法同文墨天機）
MINOR_STARS = ["地空", "地劫", "天刑", "天姚", "咸池"]

# 咸池：年支三合局 -> 宮位（桃花位）
XIANCHI = {
    YIN: MAO, WU: MAO, XU: MAO,
    SHEN: YOU, ZI: YOU, CHEN: YOU,
    SI: WU, YOU: WU, CHOU: WU,
    HAI: ZI, MAO: ZI, WEI: ZI,
}

# 廟旺利陷：字串第 i 個字 = 該星在地支 i（子起）的亮度；"-" 表示此星不會落在該宮。
# 表格取自 iztro（MIT），已與簡少年講義範例盤（文墨天機）抽查一致：
#   寅宮 天機得／太陰旺／文昌陷（ch9 p7）、天機巨門在卯／酉皆「旺廟」（ch4 p330–331）。
BRIGHTNESS = {
    "紫微": "平廟旺旺得旺廟廟旺旺得旺",
    "天機": "廟陷得旺利平廟陷得旺利平",
    "太陽": "陷不旺廟旺旺旺得得平不陷",
    "武曲": "旺廟得利廟平旺廟得利廟平",
    "天同": "旺不利平平廟陷不旺平平廟",
    "廉貞": "平利廟平利陷平利廟平利陷",
    "天府": "廟廟廟得廟得旺廟得旺廟得",
    "太陰": "廟廟旺陷陷陷不不利旺旺廟",
    "貪狼": "旺廟平利廟陷旺廟平利廟陷",
    "巨門": "旺不廟廟陷旺旺不廟廟陷旺",
    "天相": "廟廟廟陷得得廟得廟陷得得",
    "天梁": "廟旺廟廟廟陷廟旺陷得廟陷",
    "七殺": "旺廟廟旺廟平旺廟廟旺廟平",
    "破軍": "廟旺得陷旺平廟旺得陷旺平",
    "文昌": "得廟陷利得廟陷利得廟陷利",
    "文曲": "得廟平旺得廟陷旺得廟陷旺",
    "火星": "陷得廟利陷得廟利陷得廟利",
    # 鈴星亮度已逐宮核對簡少年講義 12 張文墨天機截圖（ch11-26 p33/35/38/39/41/44/46/47/55/61/108、ch7-8 p12）：子陷丑得寅廟卯利辰陷巳得午廟未利申陷酉得戌廟亥利，與《全書》主流口徑一致
    "鈴星": "陷得廟利陷得廟利陷得廟利",
    "擎羊": "陷廟-陷廟-陷廟-陷廟-",
    "陀羅": "-廟陷-廟陷-廟陷-廟陷",
    # 13 顆核心輔煞與乙級星
    "左輔": "旺廟廟陷廟平旺廟平陷廟不",
    "右弼": "廟廟旺陷廟平旺廟不陷廟平",
    "天魁": "旺旺-廟--廟----旺",
    "天鉞": "--旺--旺-旺廟廟--",
    "祿存": "廟-廟廟-廟廟-廟廟-廟",
    "天馬": "--旺--平--旺--平",
    "地空": "平陷陷平陷廟廟平廟廟陷陷",
    "地劫": "陷陷平平陷不廟平廟平平陷",
    "紅鸞": "廟陷旺廟廟旺旺陷廟旺陷廟",
    "天喜": "旺陷廟旺陷廟廟陷旺廟陷旺",
    "天刑": "平陷廟廟平陷平陷陷廟廟陷",
    "天姚": "陷平旺廟陷平平旺陷廟廟陷",
    "咸池": "陷--平--陷--平--",
    # 27 顆重要雜曜（供 star_brightness 查詢與神煞詳情顯示）
    "大耗": "旺平陷不平陷旺平陷不平陷",
    "解神": "廟平廟廟廟旺廟平不旺廟平",
    "截空": "陷不陷平陷廟廟廟廟廟--",
    "副截空": "陷不陷平陷廟廟廟廟廟--",
    "旬空": "陷平陷平陷廟廟陷廟廟陷平",
    "副旬空": "陷平陷平陷廟廟陷廟廟陷平",
    "天官": "--平旺旺旺廟廟-平平旺",
    "天福": "平-旺平-旺平-廟廟-廟",
    "三台": "平廟平陷廟平旺廟旺廟旺平",
    "八座": "陷廟廟平旺廟旺平廟廟平廟",
    "恩光": "平廟平廟廟平廟旺平陷廟不",
    "天貴": "廟旺平旺旺平廟旺陷廟旺平",
    "天才": "旺平廟旺陷廟旺平廟旺陷廟",
    "天壽": "平廟旺陷廟平平旺旺平廟旺",
    "龍池": "旺平平廟廟陷不廟平廟陷旺",
    "鳳閣": "廟平廟旺陷廟平陷不廟廟旺",
    "天空": "陷平陷平廟廟廟陷旺旺陷平",
    "天哭": "平廟平廟平不陷平廟不平平",
    "天虛": "陷廟旺廟陷旺平陷廟旺陷平",
    "孤辰": "--平--陷--平--陷",
    "寡宿": "-平--陷--不--陷-",
    "破碎": "-陷---陷---平--",
    "華蓋": "-陷--廟--陷--平-",
    "天德": "廟廟平平廟旺旺廟平不廟平",
    "年解": "廟得廟廟廟旺廟得利旺廟得",
    "天傷": "陷平平陷平平陷陷平平平旺",
    "天使": "陷陷平平陷平平平平陷陷旺",
}

ZHONGZHOU_BRIGHTNESS = {
    # 中州派五檔制（廟旺平閒陷）：14 主星＋六吉六煞＋祿存天馬共 28 顆核心星
    "紫微": "平廟廟旺陷旺廟廟旺平閒旺",
    "天機": "廟陷旺旺廟平廟陷平旺廟平",
    "太陽": "陷陷旺廟旺旺廟平閒閒陷陷",
    "武曲": "旺廟閒陷廟平旺廟平旺廟平",
    "天同": "旺陷閒廟平廟陷陷旺平平廟",
    "廉貞": "平旺廟閒旺陷平廟廟平旺陷",
    "天府": "廟廟廟平廟平旺廟平陷廟旺",
    "太陰": "廟廟閒陷閒陷陷平平旺旺廟",
    "貪狼": "旺廟平閒廟陷旺廟平平廟陷",
    "巨門": "旺旺廟廟平平旺陷廟廟旺旺",
    "天相": "廟廟廟陷旺平旺閒廟陷閒平",
    "天梁": "廟旺廟廟旺陷廟旺陷閒旺陷",
    "七殺": "旺廟廟陷旺平旺旺廟閒廟平",
    "破軍": "廟旺陷旺旺閒廟廟陷陷旺平",
    "左輔": "旺廟廟陷廟平旺廟平陷廟閒",
    "右弼": "廟廟旺陷廟平旺廟閒陷廟平",
    "文昌": "旺廟陷平旺廟陷平旺廟陷旺",
    "文曲": "廟廟平旺廟廟陷旺平廟陷旺",
    "天魁": "旺旺-廟--廟----旺",
    "天鉞": "--旺--旺-旺廟廟--",
    "祿存": "旺-廟旺-廟旺-廟旺-廟",
    "天馬": "--旺--平--旺--平",
    "火星": "平旺廟平閒旺廟閒陷陷廟平",
    "鈴星": "陷陷廟廟旺旺廟旺旺陷廟廟",
    "擎羊": "陷廟-陷廟-平廟-陷廟-",
    "陀羅": "-廟陷-廟陷-廟陷-廟陷",
    "地空": "平陷陷平陷廟廟平廟廟陷陷",
    "地劫": "陷陷平平陷閒廟平廟平平旺",
}


def brightness_table_for(brightness_school: str = "全書") -> dict[str, str]:
    return ZHONGZHOU_BRIGHTNESS if brightness_school == "中州" else BRIGHTNESS


def star_brightness(star: str, zhi_index: int, brightness_school: str = "全書") -> str:
    """查詢任意星曜（含雜曜）在指定地支宮位的亮度；無定義或 '-' 回傳空字串。"""
    t = brightness_table_for(brightness_school).get(star, "")
    b = t[zhi_index % 12 : zhi_index % 12 + 1]
    return "" if not b or b == "-" else b

# 星曜五行（陰陽＋五行）。主星與六吉六煞依簡少年講義各星首頁；
# 天刑、咸池講義未載，採古籍通行說法。貪狼講義作「陽木、陰水」，取第一個為主。
STAR_WUXING = {
    "紫微": "陰土", "天機": "陰木", "太陽": "陽火", "武曲": "陰金",
    "天同": "陽水", "廉貞": "陰火", "天府": "陽土", "太陰": "陰水",
    "貪狼": "陽木", "巨門": "陰水", "天相": "陽水", "天梁": "陽土",
    "七殺": "陽金", "破軍": "陰水",
    "文昌": "陰金", "文曲": "陰水", "左輔": "陽土", "右弼": "陰水",
    "天魁": "陽火", "天鉞": "陰火", "祿存": "陰土", "天馬": "陽火",
    "擎羊": "陽金", "陀羅": "陰金", "火星": "陽火", "鈴星": "陰火",
    "地空": "陰火", "地劫": "陽火",
    "紅鸞": "陰水", "天喜": "陽水", "天姚": "陰水",
    "天刑": "陽火", "咸池": "陰水",
}

# 地支五行（子起）
ZHI_WUXING = "水土木木土火火土金金土水"

BRIGHTNESS_WEIGHTS = {
    "廟": 2.0,
    "旺": 1.5,
    "得": 1.0,
    "利": 0.5,
    "平": 0.0,
    "不": -1.0,
    "閒": -1.0,
    "陷": -2.0,
}
_WUXING_CYCLE = "木火土金水"


def brightness_score(b: str) -> float:
    return BRIGHTNESS_WEIGHTS.get(b, 0.0)


def star_element(star: str) -> str:
    wx = STAR_WUXING.get(star, "")
    return wx[1:2] if len(wx) >= 2 else ""


def wuxing_relation(star: str, palace_index: int) -> tuple[str, float]:
    se = star_element(star)
    pe = ZHI_WUXING[palace_index % 12]
    si = _WUXING_CYCLE.find(se) if se else -1
    pi = _WUXING_CYCLE.find(pe) if pe else -1
    if si < 0 or pi < 0:
        return ("", 0.0)
    if si == pi:
        return ("比旺", 0.5)
    if (pi + 1) % 5 == si:
        return ("宮生星", 1.0)
    if (si + 1) % 5 == pi:
        return ("星生宮", 0.5)
    if (si + 2) % 5 == pi:
        return ("星剋宮", -0.5)
    return ("宮剋星", -1.0)


def palace_strength_summary(chart: Chart, palace_index: int, title: str = "") -> tuple[float, str]:
    p = chart.palaces[palace_index]
    mains = [s for s in p.stars if s in MAIN_STARS]
    borrowed = False
    if not mains:
        borrowed = True
        mains = [s for s in chart.palaces[opposite(palace_index)].stars if s in MAIN_STARS]
    if not mains:
        return (0.0, "")
    total = 0.0
    parts: list[str] = []
    for s in mains:
        b = p.brightness.get(s, "")
        if not b:
            t = brightness_table_for(chart.brightness_school).get(s, "")
            if palace_index < len(t) and t[palace_index] != "-":
                b = t[palace_index]
        rel, w = wuxing_relation(s, palace_index)
        total += (brightness_score(b) + w) * (0.7 if borrowed else 1.0)
        parts.append(f"{s}{b}({rel or '平'})")
    tier = "得地助旺" if total >= 2.5 else "平穩順氣" if total >= 0.5 else "中性微耗" if total > -1.5 else "落陷受剋"
    label = title or p.name
    prefix = "借 " if borrowed else ""
    note = f"【廟旺五行】{label}（{ZHI[palace_index]}{ZHI_WUXING[palace_index]}）：{prefix}{'、'.join(parts)} → {tier}"
    return (total, note)

# 流曜：流昌、流曲依天干（甲巳乙午、丙戊申、丁己酉、庚亥辛子、壬寅癸卯；流曲對稱）
LIU_CHANG = {0: SI, 1: WU, 2: SHEN, 3: YOU, 4: SHEN, 5: YOU, 6: HAI, 7: ZI, 8: YIN, 9: MAO}
LIU_QU = {0: YOU, 1: SHEN, 2: WU, 3: SI, 4: WU, 5: SI, 6: MAO, 7: YIN, 8: ZI, 9: HAI}
FLOW_STARS = ["祿", "羊", "陀", "魁", "鉞", "昌", "曲", "馬", "鸞", "喜"]


def flow_stars(gan: int, zhi: int, prefix: str, kuiyue: str = "通行午寅") -> dict[str, int]:
    """大限／流年的流曜（文墨天機標示為「大祿」「年羊」…）。
    祿羊陀、魁鉞、昌曲依天干；天馬、紅鸞天喜依地支。"""
    lu = LUCUN[gan]
    luan = (MAO - zhi) % 12
    ky = kuiyue_of(gan, kuiyue)
    pos = {"祿": lu, "羊": (lu + 1) % 12, "陀": (lu - 1) % 12,
           "魁": ky[0], "鉞": ky[1],
           "昌": LIU_CHANG[gan], "曲": LIU_QU[gan],
           "馬": TIANMA[zhi], "鸞": luan, "喜": (luan + 6) % 12}
    return {prefix + k: pos[k] for k in FLOW_STARS}


# 地支六合：暗合宮
LIUHE = {ZI: CHOU, CHOU: ZI, YIN: HAI, HAI: YIN, MAO: XU, XU: MAO,
         CHEN: YOU, YOU: CHEN, SI: SHEN, SHEN: SI, WU: WEI, WEI: WU}


@dataclass
class Palace:
    index: int              # 地支索引
    zhi: str
    gan: str
    name: str = ""
    stars: list[str] = field(default_factory=list)
    sihua: dict[str, str] = field(default_factory=dict)   # 星 -> 祿/權/科/忌
    decade: tuple[int, int] | None = None                 # 大限虛歲範圍
    brightness: dict[str, str] = field(default_factory=dict)  # 星 -> 廟旺得利平不陷


@dataclass
class Chart:
    birth_solar: date
    birth_time: str
    gender: str
    lunar: LunarDate
    year_gan: int
    year_zhi: int
    hour_zhi: int
    ming_index: int
    shen_index: int
    bureau: str
    ziwei_index: int
    palaces: list[Palace]
    dayun_direction: int    # +1 順行, -1 逆行
    geng: str = DEFAULT_GENG  # 庚干四化門派
    late_zi: bool = True      # 晚子時算隔日
    leap: str = "月中"        # 閏月規則，見 LEAP_OPTIONS（0.23.0 起預設月中，與 iztro 相同）
    twin_order: int = 1       # 1＝長胎或一般盤；2＝同性別次胎（以遷移宮立極）
    month: int = 0            # 排盤用月份（閏月依門派換算後）
    wu: str = DEFAULT_WU
    ren: str = DEFAULT_REN
    gui: str = DEFAULT_GUI
    huo_ling: str = "全書順行"
    kuiyue: str = "通行午寅"
    tianma: str = "年馬"
    xiaoxian: str = "男順女逆"
    shensha_rule: str = "通行順數"
    year_switch: str = "正月初一"
    flow_star_level: str = "精簡祿羊陀"
    brightness_school: str = "全書"
    chart_mode: str = "天盤"
    childhood: str = "全書童限"
    multiple_birth_palace: str = "命宮"
    custom_sihua: str = ""      # 自訂十干四化，見 normalize_custom_sihua
    orig_ming_index: int | None = None

    def __post_init__(self) -> None:
        if self.orig_ming_index is None:
            self.orig_ming_index = self.ming_index

    @property
    def is_twin_second(self) -> bool:
        return self.twin_order == 2

    @property
    def year_gz(self) -> str:
        return GAN[self.year_gan] + ZHI[self.year_zhi]

    def palace_of(self, star: str) -> Palace | None:
        for p in self.palaces:
            if star in p.stars:
                return p
        return None

    def palace(self, name: str) -> Palace:
        for p in self.palaces:
            if p.name == name:
                return p
        raise KeyError(name)


def _sexagenary_index(gan: int, zhi: int) -> int:
    """天干、地支 -> 六十甲子序（0-59）。"""
    for i in range(60):
        if i % 10 == gan and i % 12 == zhi:
            return i
    raise ValueError("干支不匹配")


def nayin(gan: int, zhi: int) -> str:
    return NAYIN_WUXING[_sexagenary_index(gan, zhi) // 2]


def hour_zhi_index(hour: int, minute: int = 0) -> int:
    """時辰地支索引：23:00-00:59 子，01:00-02:59 丑 …"""
    if (
        isinstance(hour, bool)
        or isinstance(minute, bool)
        or not isinstance(hour, int)
        or not isinstance(minute, int)
        or not (0 <= hour <= 23 and 0 <= minute <= 59)
    ):
        raise ValueError(f"時間須在 00:00–23:59：{hour}:{minute}")
    if hour == 23 or hour == 0:
        return ZI
    return ((hour + 1) // 2) % 12


def ziwei_position(bureau_num: int, day: int) -> int:
    """起紫微：生日除以局數，得商與餘數；餘數偶數順行、奇數逆行。"""
    q = (day + bureau_num - 1) // bureau_num      # 進位取整
    r = q * bureau_num - day                       # 補足到局數的差
    if r % 2 == 0:
        return (YIN + (q - 1) + r) % 12
    return (YIN + (q - 1) - r) % 12


def star_positions(ziwei: int) -> dict[str, int]:
    """十四主星位置：紫微星系逆行隔位，天府星系順行；天府與紫微以寅申為軸對稱。"""
    tf = (2 * YIN - ziwei) % 12          # YIN=2，故天府的鏡射公式為 4 - 紫微
    pos = {
        "紫微": ziwei,
        "天機": (ziwei - 1) % 12,
        "太陽": (ziwei - 3) % 12,
        "武曲": (ziwei - 4) % 12,
        "天同": (ziwei - 5) % 12,
        "廉貞": (ziwei - 8) % 12,
        "天府": tf,
        "太陰": (tf + 1) % 12,
        "貪狼": (tf + 2) % 12,
        "巨門": (tf + 3) % 12,
        "天相": (tf + 4) % 12,
        "天梁": (tf + 5) % 12,
        "七殺": (tf + 6) % 12,
        "破軍": (tf + 10) % 12,
    }
    return pos


_LICHUN_JD_CACHE: dict[int, float] = {}


def lichun_jd(year: int) -> float:
    """某西曆年份立春（太陽黃經 315°）當地 JD（UTC+8）。"""
    if year not in _LICHUN_JD_CACHE:
        guess = jd_from_datetime(datetime(year - 1, 3, 20, 12)) + 21 * 365.2422 / 24
        _LICHUN_JD_CACHE[year] = solar_term_local(guess, 315.0)
    return _LICHUN_JD_CACHE[year]


def effective_stem_branch_year(dt: datetime, lunar_year: int, year_switch: str = "正月初一") -> int:
    if year_switch != "立春":
        return lunar_year
    return dt.year - 1 if jd_from_datetime(dt) < lichun_jd(dt.year) else dt.year


def chart_from_solar(
    dt: datetime,
    gender: str = "男",
    late_zi: bool = True,
    *,
    leap_month_as_this: bool | None = None,
    geng: str = DEFAULT_GENG,
    leap: str | None = None,
    twin_order: int = 1,
    wu: str = DEFAULT_WU,
    ren: str = DEFAULT_REN,
    gui: str = DEFAULT_GUI,
    huo_ling: str = "全書順行",
    kuiyue: str = "通行午寅",
    tianma: str = "年馬",
    xiaoxian: str = "男順女逆",
    shensha_rule: str = "通行順數",
    year_switch: str = "正月初一",
    flow_star_level: str = "精簡祿羊陀",
    brightness_school: str = "全書",
    chart_mode: str = "天盤",
    childhood: str = "全書童限",
    multiple_birth_palace: str = "命宮",
    custom_sihua: str = "",
) -> Chart:
    """西曆時間 -> 命盤。gender 為 '男' 或 '女'。

    門派設定（與 Flutter 版相同）：late_zi 晚子時算隔日；leap 閏月規則「月中（預設）／本月／下月」
    （舊參數 leap_month_as_this=True 等同「本月」、False 等同「下月」）；geng／wu／ren／gui 四化；
    huo_ling 火鈴起法；tianma 天馬起法；xiaoxian 小限順逆；shensha_rule 雜曜安星順逆；
    year_switch 換年分界（正月初一／立春）；flow_star_level 流曜精簡／完整十流曜；
    brightness_school 亮度流派（全書／中州）；chart_mode 天盤／地盤／人盤立極。
    twin_order=2：同性別雙胞胎次胎，以遷移宮立極當命宮，身宮與紫微位置不變（簡少年 Ch19）。
    """
    if leap is None:
        leap = "月中" if leap_month_as_this is None else ("本月" if leap_month_as_this else "下月")
    if leap not in LEAP_OPTIONS:
        raise ValueError(f"不認識的閏月規則：{leap}")
    if geng not in GENG_VARIANTS:
        raise ValueError(f"不認識的庚干四化：{geng}")
    if wu not in WU_VARIANTS:
        raise ValueError(f"不認識的戊干四化：{wu}")
    if ren not in REN_VARIANTS:
        raise ValueError(f"不認識的壬干四化：{ren}")
    if gui not in GUI_VARIANTS:
        raise ValueError(f"不認識的癸干四化：{gui}")
    if huo_ling not in HUOLING_OPTIONS:
        raise ValueError(f"不認識的火鈴起法：{huo_ling}")
    if kuiyue not in KUIYUE_OPTIONS:
        raise ValueError(f"不認識的魁鉞起法：{kuiyue}")
    if tianma not in TIANMA_OPTIONS:
        raise ValueError(f"不認識的天馬起法：{tianma}")
    if xiaoxian not in XIAOXIAN_OPTIONS:
        raise ValueError(f"不認識的小限順逆：{xiaoxian}")
    if shensha_rule not in SHENSHA_RULE_OPTIONS:
        raise ValueError(f"不認識的雜曜規則：{shensha_rule}")
    if year_switch not in YEAR_SWITCH_OPTIONS:
        raise ValueError(f"不認識的換年分界：{year_switch}")
    if flow_star_level not in FLOW_STAR_LEVEL_OPTIONS:
        raise ValueError(f"不認識的流曜選項：{flow_star_level}")
    if brightness_school not in BRIGHTNESS_SCHOOL_OPTIONS:
        raise ValueError(f"不認識的亮度流派：{brightness_school}")
    if chart_mode not in CHART_MODE_OPTIONS:
        raise ValueError(f"不認識的天地人三盤：{chart_mode}")
    if childhood not in ("全書童限", "小限"):
        raise ValueError("童限算法不正確")
    if type(twin_order) is not int or not 1 <= twin_order <= 12:
        raise ValueError("胎次需為 1–12")
    if multiple_birth_palace not in PALACE_NAMES:
        raise ValueError("多胞胎立極宮位不正確")
    if not 1600 <= dt.year <= 2600:
        raise ValueError("生日須在 1600–2600")
    hour = dt.hour
    hz = hour_zhi_index(hour, dt.minute)
    d = dt.date()
    if late_zi and hour == 23:
        d = date.fromordinal(d.toordinal() + 1)   # 晚子時視為隔日
    lun = to_lunar(d)

    eff_year = effective_stem_branch_year(dt, lun.year, year_switch)
    year_gan = (eff_year - 4) % 10
    year_zhi = (eff_year - 4) % 12
    month = effective_month(lun.month, lun.is_leap, lun.day, leap)

    orig_ming = (YIN + (month - 1) - hz) % 12
    shen_index = (YIN + (month - 1) + hz) % 12

    yin_gan = WUHU[year_gan]
    # 五虎遁自寅宮起，寅卯…亥子丑順排：子丑接在亥之後，不是倒推
    gans = [(yin_gan + (i - YIN) % 12) % 10 for i in range(12)]
    to_bureau = {"水": "水二局", "木": "木三局", "金": "金四局",
                 "土": "土五局", "火": "火六局"}

    # 紫微依原命宮的五行局起；雙胞胎次胎／中州地盤／人盤調整命宮立極
    orig_bureau = to_bureau[nayin(gans[orig_ming], orig_ming)]
    zw = ziwei_position(BUREAU[orig_bureau], lun.day)
    positions = star_positions(zw)

    offset = 6 if twin_order == 2 else -PALACE_NAMES.index(multiple_birth_palace) if twin_order >= 3 else 0
    base_ming = (orig_ming + offset) % 12
    if chart_mode == "地盤":
        ming_index = shen_index
    elif chart_mode == "人盤":
        ming_index = (base_ming + 2) % 12
    else:
        ming_index = base_ming
    bureau = to_bureau[nayin(gans[ming_index], ming_index)]
    bureau_num = BUREAU[bureau]
    # 六吉
    positions["左輔"] = (CHEN + (month - 1)) % 12
    positions["右弼"] = (XU - (month - 1)) % 12
    positions["文昌"] = (XU - hz) % 12
    positions["文曲"] = (CHEN + hz) % 12
    positions["天魁"], positions["天鉞"] = kuiyue_of(year_gan, kuiyue)
    # 祿存與羊陀
    positions["祿存"] = LUCUN[year_gan]
    positions["擎羊"] = (LUCUN[year_gan] + 1) % 12
    positions["陀羅"] = (LUCUN[year_gan] - 1) % 12
    yang = year_gan in YANG_GAN
    male = gender == "男"
    direction = 1 if (yang == male) else -1
    huo_dir = direction if huo_ling == "陰男陽女逆" else 1
    ling_dir = -1 if huo_ling == "火順鈴逆" else (direction if huo_ling == "陰男陽女逆" else 1)
    # 火鈴
    positions["火星"] = (HUOXING_START[year_zhi] + huo_dir * hz) % 12
    positions["鈴星"] = (LINGXING_START[year_zhi] + ling_dir * hz) % 12
    # 天馬、紅鸞天喜
    positions["天馬"] = TIANMA[(YIN + month - 1) % 12] if tianma == "月馬" else TIANMA[year_zhi]
    positions["紅鸞"] = (MAO - year_zhi) % 12     # 卯宮起子年，逆數至生年支
    positions["天喜"] = (positions["紅鸞"] + 6) % 12
    # 空劫：亥宮起子時，順數為地劫、逆數為地空
    positions["地空"] = (HAI - hz) % 12
    positions["地劫"] = (HAI + hz) % 12
    # 天刑：酉宮起正月順數；天姚：丑宮起正月順數；咸池：依年支
    positions["天刑"] = (YOU + (month - 1)) % 12
    positions["天姚"] = (CHOU + (month - 1)) % 12
    positions["咸池"] = XIANCHI[year_zhi]

    custom_sihua = normalize_custom_sihua(custom_sihua)
    sihua = sihua_quad(year_gan, geng, wu, ren, gui, custom_sihua)
    sihua_map = {"祿": sihua[0], "權": sihua[1], "科": sihua[2], "忌": sihua[3]}

    b_table = brightness_table_for(brightness_school)
    palaces: list[Palace] = []
    for i in range(12):
        p = Palace(index=i, zhi=ZHI[i], gan=GAN[gans[i]])
        p.name = PALACE_NAMES[(ming_index - i) % 12]
        p.stars = [s for s, pos in positions.items() if pos == i]
        for mark, star in sihua_map.items():
            if positions.get(star) == i:
                p.sihua[star] = mark
        for s in p.stars:
            b = b_table.get(s, "")[i:i + 1]
            if b and b != "-":
                p.brightness[s] = b
        palaces.append(p)

    # 大限：陽男陰女順行、陰男陽女逆行；起運虛歲 = 局數
    for k in range(12):
        idx = (ming_index + direction * k) % 12
        start = bureau_num + 10 * k
        palaces[idx].decade = (start, start + 9)

    return Chart(
        birth_solar=dt.date(),
        birth_time=f"{dt.hour:02d}:{dt.minute:02d}",
        gender=gender,
        lunar=lun,
        year_gan=year_gan,
        year_zhi=year_zhi,
        hour_zhi=hz,
        ming_index=ming_index,
        shen_index=shen_index,
        bureau=bureau,
        ziwei_index=zw,
        palaces=palaces,
        dayun_direction=direction,
        geng=geng,
        late_zi=late_zi,
        leap=leap,
        twin_order=twin_order,
        month=month,
        wu=wu,
        ren=ren,
        gui=gui,
        huo_ling=huo_ling,
        kuiyue=kuiyue,
        tianma=tianma,
        xiaoxian=xiaoxian,
        shensha_rule=shensha_rule,
        year_switch=year_switch,
        flow_star_level=flow_star_level,
        brightness_school=brightness_school,
        chart_mode=chart_mode,
        childhood=childhood,
        multiple_birth_palace=multiple_birth_palace,
        custom_sihua=custom_sihua,
        orig_ming_index=base_ming,
    )


# ── 宮位關係（簡少年 Ch11-1、Ch10-1）────────────────────────────
# 一律以地支索引（子=0）運算，與 Palace.index 相同。

def opposite(i: int) -> int:
    """對宮。"""
    return (i + 6) % 12


def sanhe(i: int) -> tuple[int, int]:
    """三方的左右兩宮（三合）。"""
    return ((i + 4) % 12, (i + 8) % 12)


def sanfang_sizheng(i: int) -> list[int]:
    """三方四正：本宮、對宮、三合兩宮。"""
    return [i, opposite(i), *sanhe(i)]


def flanking(i: int) -> tuple[int, int]:
    """夾宮：前一宮與後一宮（地支順序）。"""
    return ((i - 1) % 12, (i + 1) % 12)


def anhe(i: int) -> int:
    """暗合宮（地支六合）。"""
    return LIUHE[i]


# 影響權重（簡少年 ch11 p14、ch10 p130）
INFLUENCE_WEIGHTS = {"本宮": 1.0, "對宮": 1.0, "三方": 0.5, "夾宮": 1.0, "暗合": 1.0}


def influence(i: int) -> list[tuple[int, str, float]]:
    """看一個宮位要一起考慮的宮位：[(地支索引, 角色, 權重)]。
    暗合宮可能同時是夾宮（如子丑），兩個角色都保留。"""
    w = INFLUENCE_WEIGHTS
    out = [(i, "本宮", w["本宮"]), (opposite(i), "對宮", w["對宮"])]
    out += [(j, "三方", w["三方"]) for j in sanhe(i)]
    out += [(j, "夾宮", w["夾宮"]) for j in flanking(i)]
    out.append((anhe(i), "暗合", w["暗合"]))
    return out


def borrowed_stars(chart: Chart, i: int) -> list[str]:
    """宮位無主星時，借對宮所有星曜（簡少年 ch2 p27）；有主星則回傳空串列。"""
    if any(s in MAIN_STARS for s in chart.palaces[i].stars):
        return []
    return list(chart.palaces[opposite(i)].stars)


# 宮名正規化：接受「父母宮」「僕役」「交友宮」與單字簡稱（父之疾）
_SHORT = dict(zip("命兄夫子財疾遷友官田福父", PALACE_NAMES))
_ALIAS = {"僕役": "交友", "奴僕": "交友", "事業": "官祿", "身體": "疾厄", "相貌": "父母"}


def palace_name(name: str) -> str:
    n = name.strip()
    if n in PALACE_NAMES:
        return n
    if n.endswith("宮") and n != "命宮":
        n = n[:-1]
    n = _ALIAS.get(n, n)
    if n in PALACE_NAMES:
        return n
    if n in ("命", "命宮"):
        return "命宮"
    if len(n) == 1 and n in _SHORT:
        return _SHORT[n]
    raise KeyError(name)


def relative_palace(chart: Chart, base: str, target: str | None = None) -> Palace:
    """宮位轉換：以 base 宮為命宮，取其 target 宮。
    relative_palace(c, "父母", "疾厄") 或 relative_palace(c, "父之疾") 皆為父親的疾厄宮。"""
    if target is None:
        if "之" not in base:
            raise ValueError(f"需要「父之疾」格式：{base}")
        base, target = base.split("之", 1)
    b = chart.palace(palace_name(base)).index
    k = PALACE_NAMES.index(palace_name(target))
    return chart.palaces[(b - k) % 12]
