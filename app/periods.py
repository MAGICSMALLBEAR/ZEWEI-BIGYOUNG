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

from ziwei import (CHEN, CHOU, GAN, HAI, MAO, PALACE_NAMES, SHEN, SI, WEI, WU,
                   XU, YIN, YOU, ZHI, ZI, Chart, LIUHE, flow_stars,
                   sihua_quad)

XIAOXIAN_START = {
    YIN: CHEN, WU: CHEN, XU: CHEN,
    SHEN: XU, ZI: XU, CHEN: XU,
    SI: WEI, YOU: WEI, CHOU: WEI,
    HAI: CHOU, MAO: CHOU, WEI: CHOU,
}


@dataclass
class Period:
    """一層盤（大限／流年／小限）。"""
    kind: str                  # '大限' / '流年' / '小限'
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


def _sihua_of(gan: int, geng: str) -> dict[str, str]:
    quad = sihua_quad(gan, geng)
    return {star: mark for mark, star in zip(("祿", "權", "科", "忌"), quad)}


def decade_of(chart: Chart, age: int) -> Period:
    """依虛歲取大限盤。"""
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
                sihua=_sihua_of(gan, chart.geng),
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
        sihua=_sihua_of(gan, chart.geng),
        stars=flow_stars(gan, zhi, "年"),
    )


def xiaoxian(chart: Chart, age: int) -> Period:
    """小限：以虛歲起算，男順女逆。"""
    start = XIAOXIAN_START[chart.year_zhi]
    step = age - 1
    if chart.gender != "男":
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
