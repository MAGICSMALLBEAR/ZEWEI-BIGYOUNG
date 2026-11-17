"""運限：大限、流年、小限、斗君、流月，以及三盤疊宮。

規則來源：
  - 大限順逆、起運歲數：本命盤（陽男陰女順行）
  - 流年命宮：流年地支所在宮位；流年四化依流年天干
  - 小限：寅午戌起辰、申子辰起戌、巳酉丑起未、亥卯未起丑；男順女逆
  - 斗君：講義版（入門班 p15）＝本命寅宮之宮名，於流年盤中對應宮位起正月，順行；
          另備古法版（流年命宮起正月逆數至生月，再起子時順數至生時）
"""
from __future__ import annotations

from dataclasses import dataclass, field

from datetime import date

from lunar import _labeled_months, datetime_from_jd
from ziwei import (CHEN, CHOU, GAN, HAI, LUCUN, MAO, PALACE_NAMES, SHEN, SI,
                   WEI, WU, WUHU, XU, YIN, YOU, ZHI, ZI, Chart, LIUHE,
                   effective_month, flow_stars, sihua_quad)

XIAOXIAN_START = {
    YIN: CHEN, WU: CHEN, XU: CHEN,
    SHEN: XU, ZI: XU, CHEN: XU,
    SI: WEI, YOU: WEI, CHOU: WEI,
    HAI: CHOU, MAO: CHOU, WEI: CHOU,
}


@dataclass
class Period:
    """一層盤（大限／流年／小限）。"""
    kind: str                  # '大限' / '童限' / '流年' / '小限'
    label: str
    gan: int
    zhi: int
    ming_index: int
    names: dict[int, str] = field(default_factory=dict)      # 宮位 -> 宮名
    sihua: dict[str, str] = field(default_factory=dict)      # 星 -> 祿權科忌
    stars: dict[str, int] = field(default_factory=dict)      # 流曜 -> 宮位（大祿、年羊…）

    @property
    def gz(self) -> str:
        return GAN[self.gan] + ZHI[self.zhi]

    def name_at(self, idx: int) -> str:
        return self.names[idx]


def _rotate(ming: int) -> dict[int, str]:
    return {i: PALACE_NAMES[(ming - i) % 12] for i in range(12)}


def _sihua_of(gan: int, chart: Chart) -> dict[str, str]:
    quad = sihua_quad(gan, chart.geng, chart.wu, chart.ren, chart.gui)
    return {star: mark for mark, star in zip(("祿", "權", "科", "忌"), quad)}


# 童限（《紫微斗數全書》卷二「安童限訣」）：一命二財三疾厄，四妻五福六官祿。
# 起大限前（虛歲小於五行局數）依虛歲取本命宮位，當作這一年的「大限」層。
TONGXIAN_PALACES = ("命宮", "財帛", "疾厄", "夫妻", "福德", "官祿")


def tongxian_of(chart: Chart, age: int) -> Period | None:
    """起運前的童限盤；虛歲已入大限或不在 1 歲以上時回傳 None。"""
    start = min(p.decade[0] for p in chart.palaces if p.decade)
    if not 1 <= age < start:
        return None
    if chart.childhood == "小限":
        p = xiaoxian(chart, age)
        return Period(kind="童限", label=f"起運前小限 虛歲{age}", gan=p.gan, zhi=p.zhi, ming_index=p.ming_index, names=p.names)
    p = next(x for x in chart.palaces if x.name == TONGXIAN_PALACES[age - 1])
    gan = GAN.index(p.gan)
    return Period(
        kind="童限",
        label=f"童限 虛歲{age}",
        gan=gan,
        zhi=p.index,
        ming_index=p.index,
        names=_rotate(p.index),
        sihua=_sihua_of(gan, chart),
        stars=flow_stars(gan, p.index, "大"),
    )


def decade_of(chart: Chart, age: int) -> Period:
    """依虛歲取大限盤；起運前回傳童限盤。"""
    tx = tongxian_of(chart, age)
    if tx is not None:
        return tx
    for p in chart.palaces:
        if p.decade and p.decade[0] <= age <= p.decade[1]:
            gan = GAN.index(p.gan)
            return Period(
                kind="大限",
                label=f"{p.decade[0]}-{p.decade[1]}歲",
                gan=gan,
                zhi=p.index,
                ming_index=p.index,
                names=_rotate(p.index),
                sihua=_sihua_of(gan, chart),
                stars=flow_stars(gan, p.index, "大"),
            )
    raise ValueError(f"虛歲 {age} 不在此盤的大限範圍內")


def year_period(chart: Chart, year: int) -> Period:
    """流年盤：流年命宮在該年地支之宮。"""
    gan = (year - 4) % 10
    zhi = (year - 4) % 12
    return Period(
        kind="流年",
        label=f"{year} " + GAN[gan] + ZHI[zhi] + "年",
        gan=gan,
        zhi=zhi,
        ming_index=zhi,
        names=_rotate(zhi),
        sihua=_sihua_of(gan, chart),
        stars=flow_stars(gan, zhi, "年"),
    )


def xiaoxian(chart: Chart, age: int) -> Period:
    """小限：以虛歲起算，依門派男順女逆或皆順。"""
    start = XIAOXIAN_START[chart.year_zhi]
    step = age - 1
    if chart.xiaoxian == "男順女逆" and chart.gender != "男":
        step = -step
    idx = (start + step) % 12
    return Period(
        kind="小限",
        label=f"虛歲 {age}",
        gan=chart.year_gan,
        zhi=idx,
        ming_index=idx,
        names=_rotate(idx),
        sihua={},
    )


def doujun(chart: Chart, year: int, rule: str = "school") -> int:
    """斗君＝流年正月的宮位。回傳地支索引。"""
    if rule == "school":
        # 講義：本命寅宮落在哪個宮名，流年盤中同名之宮即斗君
        yin_name = chart.palaces[YIN].name
        target = PALACE_NAMES.index(yin_name)
        # 流年盤中宮名為 yin_name 的宮位
        return (year_period(chart, year).ming_index - target) % 12
    # 古法：流年命宮起正月，逆數至生月；再從該宮起子時，順數至生時
    month_pos = (year_period(chart, year).ming_index - (chart.lunar.month - 1)) % 12
    return (month_pos + chart.hour_zhi) % 12


def months_of(chart: Chart, year: int, rule: str = "school") -> dict[int, int]:
    """流月：月序(1-12) -> 宮位索引，自斗君起順行。"""
    start = doujun(chart, year, rule)
    return {m: (start + m - 1) % 12 for m in range(1, 13)}


# ── 流月／流日／流時 ─────────────────────────────────────────
# 大耕入門班 p021–022：流年斗君起正月順行；流日自該流月宮位起初一、流時自該流日宮位起子時，皆順行。
# 四化查農民曆天干（月干五虎遁、日干支、時干五鼠遁），並落祿羊陀。與 Flutter 版 monthPeriod 等逐條對應。

def lu_yang_tuo(gan: int, prefix: str) -> dict[str, int]:
    """流月、流日、流時精簡模式只落祿存、擎羊、陀羅。"""
    lu = LUCUN[gan]
    return {f"{prefix}祿": lu, f"{prefix}羊": (lu + 1) % 12, f"{prefix}陀": (lu - 1) % 12}


def _flow_stars_for(chart: Chart, gan: int, zhi: int, prefix: str) -> dict[str, int]:
    return flow_stars(gan, zhi, prefix) if chart.flow_star_level == "完整十流曜" else lu_yang_tuo(gan, prefix)


def lunar_month_of(lunar_year: int, month: int, leap: bool = False):
    """農曆某年某月（含閏月）：(起始JD, 結束JD)。十二月在下一個歲實表裡，所以兩年都找。"""
    for sui in (lunar_year, lunar_year + 1):
        for s, e, m, lp, ly in _labeled_months(sui):
            if ly == lunar_year and m == month and lp == leap:
                return s, e
    return None


def leap_month_of(lunar_year: int) -> int | None:
    """該農曆年的閏月月份（沒有回傳 None）。"""
    for sui in (lunar_year, lunar_year + 1):
        for _s, _e, m, lp, ly in _labeled_months(sui):
            if ly == lunar_year and lp:
                return m
    return None


def days_in_lunar_month(lunar_year: int, month: int, leap: bool = False) -> int:
    """農曆月的天數（29 或 30）。"""
    mo = lunar_month_of(lunar_year, month, leap)
    return 30 if mo is None else round(mo[1] - mo[0])


def solar_from_lunar(year: int, month: int, day: int, leap: bool = False) -> date:
    """農曆生日轉國曆；不存在的閏月與初三十會明確拒絕，不自動滾到下個月。"""
    mo = lunar_month_of(year, month, leap)
    if mo is None or day < 1 or day > round(mo[1] - mo[0]):
        raise ValueError("不存在的農曆日期")
    return datetime_from_jd(mo[0] + day - 1 + 0.5).date()


def day_ganzhi_index(civil_midnight_jd: float) -> int:
    """日干支（0＝甲子）：JDN + 49 對 60 取餘。"""
    return (round(civil_midnight_jd + 0.5) + 49) % 60


def month_period(chart: Chart, year: int, month: int, leap: bool = False) -> Period:
    """流月盤：斗君起正月順行；閏月依本命盤的閏月規則換算（月中以初一計）。"""
    m = effective_month(month, True, 1, chart.leap) if leap else month
    idx = (doujun(chart, year) + m - 1) % 12
    g = (WUHU[(year - 4) % 10] + m - 1) % 10
    z = (YIN + m - 1) % 12
    return Period(
        kind="流月",
        label=f"{'閏' if leap else ''}{month}月 {GAN[g]}{ZHI[z]}",
        gan=g, zhi=z, ming_index=idx, names=_rotate(idx),
        sihua=_sihua_of(g, chart), stars=_flow_stars_for(chart, g, z, "月"),
    )


def day_period(chart: Chart, year: int, month: int, day: int, leap: bool = False) -> tuple[Period, date]:
    """流日盤：自流月宮位起初一順行。回傳（流日盤, 國曆日期）。"""
    mp = month_period(chart, year, month, leap)
    idx = (mp.ming_index + day - 1) % 12
    mo = lunar_month_of(year, month, leap)
    if mo is None:
        raise ValueError(f"找不到農曆 {year} 年 {'閏' if leap else ''}{month} 月")
    jd = mo[0] + day - 1
    gz = day_ganzhi_index(jd)
    g, z = gz % 10, gz % 12
    period = Period(
        kind="流日",
        label=f"{'閏' if leap else ''}{month}月{day}日 {GAN[g]}{ZHI[z]}",
        gan=g, zhi=z, ming_index=idx, names=_rotate(idx),
        sihua=_sihua_of(g, chart), stars=_flow_stars_for(chart, g, z, "日"),
    )
    return period, datetime_from_jd(jd + 0.5).date()


def hour_period(chart: Chart, day_p: Period, hz: int) -> Period:
    """流時盤：自流日宮位起子時順行；時干五鼠遁（甲己日起甲子時）。"""
    idx = (day_p.ming_index + hz) % 12
    g = (day_p.gan * 2 + hz) % 10
    return Period(
        kind="流時",
        label=f"{ZHI[hz]}時 {GAN[g]}{ZHI[hz]}",
        gan=g, zhi=hz, ming_index=idx, names=_rotate(idx),
        sihua=_sihua_of(g, chart), stars=_flow_stars_for(chart, g, hz, "時"),
    )


def age_at(chart: Chart, year: int) -> int:
    """西曆年的虛歲（農曆年差 + 1）。"""
    lunar_year = year if chart.lunar.month >= 1 else year
    return year - chart.lunar.year + 1


# 地支六合：暗合宮（講義進階班 p10）；表定義在 ziwei.LIUHE


def anhe_pairs(chart: Chart) -> list[tuple[int, int]]:
    """回傳 12 組暗合宮（每組只出現一次）。"""
    out = []
    for i in range(12):
        j = LIUHE[i]
        if i < j:
            out.append((i, j))
    return out


@dataclass
class Overlay:
    """三盤疊宮結果。"""
    year: int
    age: int
    natal: Chart
    decade: Period
    annual: Period
    small: Period
    doujun_index: int
    months: dict[int, int]

    def cell(self, idx: int) -> dict[str, str]:
        return {
            "地支": ZHI[idx],
            "本命": self.natal.palaces[idx].name,
            "大限": self.decade.name_at(idx),
            "流年": self.annual.name_at(idx),
            "小限": self.small.name_at(idx),
        }

    def describe(self) -> str:
        lines = [
            f"{self.year} 年　虛歲 {self.age}　"
            f"大限 {self.decade.label}（{self.decade.gz}）　"
            f"流年 {self.annual.gz}年",
            f"流年命宮 {ZHI[self.annual.ming_index]}　"
            f"小限 {ZHI[self.small.ming_index]}　"
            f"斗君 {ZHI[self.doujun_index]}",
            "",
        ]
        for i in range(12):
            c = self.cell(i)
            lines.append(
                f"{ZHI[i]}　本命{c['本命']}　大限{c['大限']}　流年{c['流年']}"
                f"　小限{c['小限']}")
        lines.append("")
        for star, mark in self.annual.sihua.items():
            p = self.natal.palace_of(star)
            where = f"{p.name}（{ZHI[p.index]}）" if p else "—"
            lines.append(f"流年{mark}：{star} 在 {where}")
        for per in (self.decade, self.annual):
            lines.append("　".join(f"{s}{ZHI[i]}" for s, i in per.stars.items()))
        return "\n".join(lines)


def overlay(chart: Chart, year: int, month: int | None = None,
            rule: str = "school") -> Overlay:
    age = age_at(chart, year)
    return Overlay(
        year=year,
        age=age,
        natal=chart,
        decade=decade_of(chart, age),
        annual=year_period(chart, year),
        small=xiaoxian(chart, age),
        doujun_index=doujun(chart, year, rule),
        months=months_of(chart, year, rule),
    )
