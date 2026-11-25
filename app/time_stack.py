"""時間尺度疊併：大限、流年、流月、流日、流時各取三張盤一組，看每一格的宮位、星曜、四化疊併。

依據大耕進階班 p7–9「疊宮」：
- 本命是地基、大限是房子、小限是自己今年的想法做法、流年是外界給的影響（小限與流年同一層）。
- 疊併的宮位（時間單位小、在上面）是在乎與追求；下面的宮位是影響的基礎，通常下面影響上面，
  怎麼影響要看宮內星曜。
- 上面的盤出現四化或煞忌等變動因素時，也要考量上方逆反影響下方。
- 一次最多疊三張盤：本命・大限・小限／本命・大限・流年／大限・流年・流月／流年・流月・流日／流月・流日・流時。
- 大的時間單位沒出現的跡象，小的時間區段影響也小。

本專案的操作定義（講義未量化，標為本專案規則）：
- 徵兆沿用三代論（yindong.py）：凶＝本宮見該層化忌、對宮該層化忌來沖、本宮見該層煞（本命看四煞空劫，
  運限看該層羊陀）；吉＝本宮或對宮見該層祿權科、本宮見該層祿（祿存、流祿）。
- 逆反：最上層在本宮有四化、羊陀，或其化忌從對宮沖入。
- 影響較小：最上層有某向徵兆，但視窗內較大的層在本宮都沒有同向徵兆。
- 不在視窗內的層不算徵兆（例如流月尺度不看生年四化）；星曜仍用本命盤宮內的星解讀。

與 flutter_app/lib/time_stack.dart、mobile/time_stack.js 逐條對應，由 app/fixtures/expected.json 三語言對跑。
"""
from __future__ import annotations

try:
    from .ziwei import MAIN_STARS, Chart, opposite
except ImportError:
    from ziwei import MAIN_STARS, Chart, opposite

# 尺度 → 三張盤（由下而上：時間單位大 → 小）
WINDOWS = {
    "大限": ("本命", "大限"),
    "流年": ("本命", "大限", "流年"),
    "流月": ("大限", "流年", "流月"),
    "流日": ("流年", "流月", "流日"),
    "流時": ("流月", "流日", "流時"),
}
SCALES = tuple(WINDOWS)
NATAL_SHA = ("擎羊", "陀羅", "火星", "鈴星", "地空", "地劫")
FLOW_PREFIX = "大年月日時"


def flow_kind(name: str) -> str | None:
    """流曜（大羊、年祿、日陀…）去掉層字頭；不是流曜回傳 None。"""
    return name[1] if len(name) == 2 and name[0] in FLOW_PREFIX else None


def _view(chart: Chart, label: str, per) -> dict:
    """一層：宮名、星→祿權科忌、流曜→宮位。本命層 per 為 None。"""
    if per is None:
        hua: dict[str, str] = {}
        for p in chart.palaces:
            hua.update(p.sihua)
        return {"label": label, "names": {p.index: p.name for p in chart.palaces}, "hua": hua, "flow": {}}
    return {"label": label, "names": dict(per.names), "hua": dict(per.sihua), "flow": dict(per.stars)}


def _cell_layer(chart: Chart, v: dict, i: int) -> dict:
    here = sorted(chart.palaces[i].stars)
    there = sorted(chart.palaces[opposite(i)].stars)
    hua = [[s, v["hua"][s]] for s in here if s in v["hua"]]
    chong = [[s, "忌"] for s in there if v["hua"].get(s) == "忌"]
    zhao = [[s, v["hua"][s]] for s in there if v["hua"].get(s) in ("祿", "權", "科")]
    flow = sorted(n for n, k in v["flow"].items() if k == i and flow_kind(n))
    sha = [s for s in here if s in NATAL_SHA] if v["label"] == "本命" else []
    sha += [n for n in flow if flow_kind(n) in ("羊", "陀")]
    lu = (["祿存"] if v["label"] == "本命" and "祿存" in here else []) + [n for n in flow if flow_kind(n) == "祿"]
    bad = [f"{s}化忌" for s, m in hua if m == "忌"] + [f"{s}化忌（沖）" for s, _ in chong] + sha
    good = [f"{s}化{m}" for s, m in hua if m != "忌"] + [f"{s}化{m}（照）" for s, m in zhao] + lu
    return {"layer": v["label"], "name": v["names"][i], "hua": hua, "chong": chong, "flow": flow,
            "bad": bad, "good": good}


def time_stack(chart: Chart, scale: str, periods: dict) -> dict:
    """periods：層名 → Period（大限、流年、小限、流月、流日、流時；本命不用給）。
    視窗內缺的層列在 missing，其餘照算。"""
    window = WINDOWS[scale]
    missing = [w for w in window if w != "本命" and periods.get(w) is None]
    views = [_view(chart, w, None if w == "本命" else periods[w]) for w in window if w not in missing]
    small = periods.get("小限") if scale == "流年" else None
    cells = []
    for i in range(12):
        layers = [_cell_layer(chart, v, i) for v in views]
        mains = sorted(s for s in chart.palaces[i].stars if s in MAIN_STARS)
        borrowed = [] if mains else sorted(s for s in chart.palaces[opposite(i)].stars if s in MAIN_STARS)
        top = layers[-1]
        reverse = bool(top["hua"] or top["chong"] or any(flow_kind(n) in ("羊", "陀") for n in top["flow"]))
        weak = [k for k, key in (("凶", "bad"), ("吉", "good"))
                if top[key] and len(layers) > 1 and not any(x[key] for x in layers[:-1])]
        stack = []
        for kind, test in (("疊忌", lambda x: any(m == "忌" for _, m in x["hua"])),
                           ("疊祿", lambda x: any(m == "祿" for _, m in x["hua"]) or any(
                               s == "祿存" or flow_kind(s) == "祿" for s in x["good"])),
                           ("煞疊煞", lambda x: any(not s.endswith("）") and "化" not in s for s in x["bad"]))):
            hit = [x["layer"] for x in layers if test(x)]
            if len(hit) >= 2:
                stack.append([kind, hit])
        same = [[a["layer"], b["layer"]] for n, a in enumerate(layers) for b in layers[n + 1:] if a["name"] == b["name"]]
        cells.append({
            "index": i,
            "names": [x["name"] for x in layers],
            "small": small.names[i] if small is not None else None,
            "stars": mains,
            "borrowed": borrowed,
            "layers": layers,
            "reverse": reverse,
            "weak": weak,
            "stack": stack,
            "same": same,
            "bad_layers": sum(1 for x in layers if x["bad"]),
            "good_layers": sum(1 for x in layers if x["good"]),
        })
    # 全盤重點：最上層有徵兆的格，依「幾層同時有凶徵兆、幾層有吉徵兆」排序（三代都有最重）
    focus = [c["index"] for c in sorted(
        (c for c in cells if c["layers"] and (c["layers"][-1]["bad"] or c["layers"][-1]["good"])),
        key=lambda c: (-c["bad_layers"], -c["good_layers"], c["index"]))]
    return {"scale": scale, "window": [v["label"] for v in views], "missing": missing,
            "cells": cells, "highlights": focus}


def stack_periods(chart: Chart, year: int, month: int | None = None, day: int | None = None,
                  hour_zhi: int | None = None, leap: bool = False) -> dict:
    """依年（與選填的農曆月、日、時支）取各層 Period；給測試與 CLI 用，介面直接用運限列選好的盤。"""
    try:
        from .periods import day_period, hour_period, month_period, overlay
    except ImportError:
        from periods import day_period, hour_period, month_period, overlay
    ov = overlay(chart, year)
    out = {"大限": ov.decade, "流年": ov.annual, "小限": ov.small}
    if month is not None:
        out["流月"] = month_period(chart, year, month, leap)
        if day is not None:
            dp, _ = day_period(chart, year, month, day, leap)
            out["流日"] = dp
            if hour_zhi is not None:
                out["流時"] = hour_period(chart, dp, hour_zhi)
    return out
