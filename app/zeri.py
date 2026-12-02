"""擇日：依個人命盤替指定事項挑流日與流時。與 Flutter 版 lib/zeri.dart 逐條對應。

評分：流日（流時）化祿入 +3、化權／化科入 +2、化忌入 −4、化忌沖（落對宮）−3；
日祿（時祿）入 +1、日羊陀（時羊陀）入 −1。第一個相關宮位為主宮，分數加倍。僅供參考。

用法：python zeri.py 1990-07-12 04:56 男 contract [起始日 2026-11-10] [天數 30]
"""
from __future__ import annotations

import sys
from dataclasses import dataclass, field
from datetime import date, datetime, timedelta

from lunar import to_lunar
from periods import Period, day_period, decade_of, hour_period, year_period
from ziwei import (GAN, ZHI, Chart, LunarDate, anhe, chart_from_solar,
                   opposite, sanhe, wuxing_relation)

EVENTS: list[dict] = [
    {"key": "contract", "label": "簽約／投資", "palaces": ["財帛", "官祿", "命宮"],
     "note": "看流日財帛、官祿：錢與事業有祿權科、沒有忌沖為佳。"},
    {"key": "job", "label": "求職／面試", "palaces": ["官祿", "命宮", "遷移"],
     "note": "看流日官祿與命遷：表現受肯定、出外順利。"},
    {"key": "exam", "label": "考試／發表", "palaces": ["官祿", "父母", "命宮"],
     "note": "官祿為學業、父母為文書與考官，科權最利。"},
    {"key": "money", "label": "求財／收款", "palaces": ["財帛", "田宅", "命宮"],
     "note": "財帛進財、田宅為財庫，化祿入最佳。"},
    {"key": "open", "label": "開業／開工", "palaces": ["官祿", "財帛", "田宅"],
     "note": "事業、財源與店面（田宅）同看。"},
    {"key": "move", "label": "搬家／入宅", "palaces": ["田宅", "命宮", "疾厄"],
     "note": "田宅為家宅、疾厄為身體與住得舒不舒服。"},
    {"key": "love", "label": "約會／告白／求婚", "palaces": ["夫妻", "命宮", "福德"],
     "note": "夫妻為對象、福德為心情與享受。"},
    {"key": "travel", "label": "出行／旅遊", "palaces": ["遷移", "命宮", "疾厄"],
     "note": "遷移為外出、疾厄為身體平安。"},
    {"key": "medical", "label": "就醫／手術", "palaces": ["疾厄", "命宮", "父母"],
     "note": "疾厄為身體；忌入、忌沖疾厄的日子盡量避開。"},
]
EVENT_BY_KEY = {e["key"]: e for e in EVENTS}
HUA_SCORE = {"祿": 3, "權": 2, "科": 2, "忌": -4}
JI_CLASH = -3


def grade(score: int) -> str:
    return "大吉" if score >= 6 else "吉" if score >= 2 else "平" if score > -2 else "凶"


def hour_text(hz: int) -> str:
    """時辰的鐘點範圍：子時（23–01）…"""
    return f"{ZHI[hz]}時（{(hz * 2 + 23) % 24:02d}–{(hz * 2 + 1) % 24:02d}）"


def _star_index(chart: Chart, star: str) -> int:
    return next((p.index for p in chart.palaces if star in p.stars), -1)


def score(chart: Chart, p: Period, ev: dict) -> tuple[int, list[str]]:
    """某一層（流日或流時）對事項的分數與理由。"""
    total = 0
    reasons: list[str] = []
    hua_star = {h: s for s, h in p.sihua.items()}
    for k, name in enumerate(ev["palaces"]):
        w = 2 if k == 0 else 1
        i = next(x for x, n in p.names.items() if n == name)
        where = f"{p.kind}{name}（本命{chart.palaces[i].name}）"
        for hua in ("祿", "權", "科", "忌"):
            star = hua_star[hua]
            at = _star_index(chart, star)
            if at == i:
                v = HUA_SCORE[hua] * w
                total += v
                reasons.append(f"{where}：{star}化{hua}入 {'+' if v > 0 else ''}{v}")
                b = chart.palaces[i].brightness.get(star, "")
                if hua != "忌" and b in ("廟", "旺"):
                    total += 1
                    reasons.append(f"{where}：{star}{b}助旺 +1")
                elif hua != "忌" and b == "陷":
                    total -= 1
                    reasons.append(f"{where}：{star}陷減力 -1")
                elif hua == "忌" and b in ("陷", "不", "閒"):
                    total -= 1
                    reasons.append(f"{where}：{star}{b}化忌加重 -1")
                wx_rel, _ = wuxing_relation(star, i)
                if hua != "忌" and wx_rel == "宮生星":
                    total += 1
                    reasons.append(f"{where}：五行宮生{star} +1")
                elif wx_rel == "宮剋星":
                    total -= 1
                    reasons.append(f"{where}：五行宮剋{star} -1")
            elif hua == "忌" and at == (i + 6) % 12:
                v = JI_CLASH * w
                total += v
                reasons.append(f"{where}：{star}化忌沖 {v}")
        for key, at in p.stars.items():
            if at != i:
                continue
            v = (1 if key.endswith("祿") else -1) * w
            total += v
            reasons.append(f"{where}：{key}入 {'+' if v > 0 else ''}{v}")
    return total, reasons


@dataclass
class ZeriHour:
    hour_zhi: int
    score: int
    reasons: list[str]

    @property
    def hour_text(self) -> str:
        return hour_text(self.hour_zhi)


@dataclass
class ZeriDay:
    solar: date
    lunar: LunarDate
    period: Period
    score: int
    reasons: list[str]
    hours: list[ZeriHour] = field(default_factory=list)

    @property
    def date_text(self) -> str:
        return self.solar.isoformat()

    @property
    def grade(self) -> str:
        return grade(self.score)

    @property
    def best_hours(self) -> list[ZeriHour]:
        return [h for h in self.hours if h.score > 0][:3]


def _birth_day_gz(chart: Chart) -> tuple[int, int]:
    bh = int(str(chart.birth_time or "0:0").split(":")[0])
    bd = chart.birth_solar + (timedelta(days=1) if chart.late_zi and bh == 23 else timedelta())
    gz = (bd.toordinal() - date(1949, 10, 1).toordinal()) % 60
    return gz % 10, gz % 12


def _apply_advanced_zeri(chart: Chart, lun: LunarDate, dp: Period, ev: dict,
                         base_score: int, base_reasons: list[str]) -> tuple[int, list[str]]:
    total = base_score
    reasons = list(base_reasons)
    day_zhi, day_gan, yz = dp.zhi, dp.gan, chart.year_zhi
    if day_zhi == opposite(yz):
        total -= 3
        reasons.append(f"避沖：當日{ZHI[day_zhi]}沖命主生年生肖{ZHI[yz]}（歲破日忌大事） -3")
    elif anhe(yz) == day_zhi:
        total += 1
        reasons.append(f"合太歲：當日{ZHI[day_zhi]}與生年{ZHI[yz]}六合 +1")
    elif day_zhi in sanhe(yz):
        total += 1
        reasons.append(f"三合日：當日{ZHI[day_zhi]}與生年{ZHI[yz]}三合 +1")

    b_gan, b_zhi = _birth_day_gz(chart)
    if day_zhi == opposite(b_zhi):
        if abs(b_gan - day_gan) == 6:
            total -= 4
            reasons.append(f"避沖：當日天剋地沖出生日柱（{GAN[b_gan]}{ZHI[b_zhi]}） -4")
        else:
            total -= 2
            reasons.append(f"避沖：當日{ZHI[day_zhi]}沖出生日支{ZHI[b_zhi]} -2")
    elif anhe(b_zhi) == day_zhi:
        total += 1
        reasons.append(f"日柱六合：當日{ZHI[day_zhi]}與出生日支{ZHI[b_zhi]}六合 +1")

    main_name = ev["palaces"][0]
    main_idx = next(x for x, n in dp.names.items() if n == main_name)
    age = lun.year - chart.lunar.year + 1
    layers: list[Period] = []
    if any(p.decade and p.decade[0] <= age <= p.decade[1] for p in chart.palaces):
        layers.append(decade_of(chart, age))
    layers.append(year_period(chart, lun.year))
    for layer in layers:
        by_hua = {h: s for s, h in layer.sihua.items()}
        for hua in ("祿", "權", "科", "忌"):
            star = by_hua[hua]
            at = _star_index(chart, star)
            if at == main_idx:
                if hua == "祿":
                    total += 2
                    reasons.append(f"{layer.kind}連動：{star}化祿護持流日{main_name} +2")
                elif hua in ("權", "科"):
                    total += 1
                    reasons.append(f"{layer.kind}連動：{star}化{hua}照應流日{main_name} +1")
                else:
                    total -= 2
                    reasons.append(f"{layer.kind}警示：{star}化忌入流日{main_name} -2")
            elif hua == "忌" and at == opposite(main_idx):
                total -= 2
                reasons.append(f"{layer.kind}警示：{star}化忌沖流日{main_name} -2")
    return total, reasons


def zeri_day(chart: Chart, event_key: str, d: date, advanced: bool = False) -> ZeriDay:
    ev = EVENT_BY_KEY[event_key]
    lun = to_lunar(d)
    dp, _ = day_period(chart, lun.year, lun.month, lun.day, lun.is_leap)
    s, reasons = score(chart, dp, ev)
    if advanced:
        s, reasons = _apply_advanced_zeri(chart, lun, dp, ev, s, reasons)
    hours = [ZeriHour(hz, *score(chart, hour_period(chart, dp, hz), ev)) for hz in range(12)]
    hours.sort(key=lambda h: (-h.score, h.hour_zhi))
    return ZeriDay(d, lun, dp, s, reasons, hours)


def zeri_range(chart: Chart, event_key: str, start: date, days: int, advanced: bool = False) -> list[ZeriDay]:
    return [zeri_day(chart, event_key, start + timedelta(days=k), advanced=advanced) for k in range(days)]


def zeri_best(days: list[ZeriDay], n: int = 10) -> list[ZeriDay]:
    return sorted(days, key=lambda x: (-x.score, x.date_text))[:n]


if __name__ == "__main__":
    if len(sys.argv) < 5 or sys.argv[4] not in EVENT_BY_KEY:
        print(__doc__)
        print("事項：" + "、".join(f"{e['key']}＝{e['label']}" for e in EVENTS))
        sys.exit(1)
    c = chart_from_solar(datetime.strptime(f"{sys.argv[1]} {sys.argv[2]}", "%Y-%m-%d %H:%M"), sys.argv[3])
    start = date.fromisoformat(sys.argv[5]) if len(sys.argv) > 5 else date.today()
    span = int(sys.argv[6]) if len(sys.argv) > 6 else 30
    ev = EVENT_BY_KEY[sys.argv[4]]
    print(f"{ev['label']}：{ev['note']}")
    for x in zeri_best(zeri_range(c, ev["key"], start, span)):
        print(f"{x.date_text} {x.grade} {x.score:+d}　宜 {'、'.join(h.hour_text for h in x.best_hours) or '—'}")
        for r in x.reasons:
            print(f"    ・{r}")
