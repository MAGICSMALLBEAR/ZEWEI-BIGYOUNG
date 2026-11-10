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
from periods import Period, day_period, hour_period
from ziwei import ZHI, Chart, LunarDate, chart_from_solar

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


def zeri_day(chart: Chart, event_key: str, d: date) -> ZeriDay:
    ev = EVENT_BY_KEY[event_key]
    lun = to_lunar(d)
    dp, _ = day_period(chart, lun.year, lun.month, lun.day, lun.is_leap)
    s, reasons = score(chart, dp, ev)
    hours = [ZeriHour(hz, *score(chart, hour_period(chart, dp, hz), ev)) for hz in range(12)]
    hours.sort(key=lambda h: (-h.score, h.hour_zhi))
    return ZeriDay(d, lun, dp, s, reasons, hours)


def zeri_range(chart: Chart, event_key: str, start: date, days: int) -> list[ZeriDay]:
    return [zeri_day(chart, event_key, start + timedelta(days=k)) for k in range(days)]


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
