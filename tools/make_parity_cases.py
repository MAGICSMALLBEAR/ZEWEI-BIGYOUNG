"""產生「Python 版」的標準答案，供 JS 版對跑（parity test）。"""
from __future__ import annotations

import json
import sys
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "app"))

import overlay_rules as orl
from patterns import find_patterns
from periods import overlay, tongxian_of
from relations import palace_relations, relation_layers
from time_stack import SCALES, stack_periods, time_stack
from topics import load_topics, topic_report
from yindong import topic_check, year_overview
from ziwei import (MAIN_STARS, ZHI, borrowed_stars, chart_from_solar, influence,
                   relative_palace)

# 三語言對照基準：放在 app/fixtures（不在會部署的 mobile/，也不進 App 的 assets）
OUTS = [ROOT / "app" / "fixtures" / "expected.json"]

CASES = []
for y in (1962, 1975, 1988, 1990, 2001, 2014, 2023):
    for m in (2, 6, 11):
        for h, mi in ((0, 30), (4, 56), (11, 10), (18, 40), (23, 20)):
            CASES.append({"y": y, "m": m, "d": 13, "h": h, "mi": mi,
                          "g": "男" if y % 2 else "女"})


TOPICS = ("疾厄", "財帛", "夫妻", "官祿")
OVERLAY_RULES = orl.load_rules()


def _overlay_rules(ch, year: int) -> dict:
    """進階班疊宮：連續 12 年的規則命中 [年, 宮位, 規則 id]；暗合示例：12 宮各自對應的 anhe 規則序號（無則 -1）。"""
    stack = [[y, h.index, h.rule_id] for y in range(year, year + 12)
             for h in orl.match_stack(overlay(ch, y), OVERLAY_RULES)]
    anhe = [-1] * 12
    for a in orl.match_anhe(overlay(ch, year), OVERLAY_RULES):
        if a["reading"]:
            k = next(n for n, r in enumerate(OVERLAY_RULES["anhe"]) if set(r["pair"]) == set(a["pair"]))
            for i in a["index"]:
                anhe[i] = k
    return {"stack": stack, "anhe": anhe}


def _yindong(ch, year: int) -> dict:
    o = year_overview(ch, year)
    return {
        "ming_ming": o["ming_ming"],
        "annual_ming_on": o["annual_ming_on"],
        "decade_ming_on": o["decade_ming_on"],
        "stacks": [[s["index"], s["kind"], s["items"]] for s in o["stacks"]],
        "yuji": [[y["index"], [list(r) for r in y["rest"]]] for y in o["yuji"]],
        "new_patterns": [[h["index"], h["id"]] for h in o["new_patterns"]],
        "topics": [[t, d, [[r["rule"], r["ok"], r["detail"]] for r in tc["rules"]],
                    [[x["layer"], x["index"], x["signs"]["凶"], x["signs"]["吉"]] for x in tc["layers"]]]
                   for t in TOPICS for d in ("凶", "吉") for tc in [topic_check(ch, year, t, d)]],
    }


def _tongxian(ch) -> list:
    """童限（起運前虛歲 1–5）：[虛歲, 命宮索引, 干支, 標籤, 四化, 流曜]；已入大限為 None。另附出生年疊盤的大限標籤。"""
    out = []
    for age in range(1, 7):
        t = tongxian_of(ch, age)
        out.append(None if t is None else [age, t.ming_index, t.gz, t.label, t.sihua, t.stars])
    return out


def main() -> None:
    out = []
    topic_ids = [t["id"] for t in load_topics()["topics"]]
    for n, c in enumerate(CASES):
        dt = datetime(c["y"], c["m"], c["d"], c["h"], c["mi"])
        ch = chart_from_solar(dt, c["g"])
        year = c["y"] + 36
        ov = overlay(ch, year)
        alt = chart_from_solar(dt, c["g"], geng="陽武陰同")
        ov_alt = overlay(alt, year)
        out.append({
            "input": c,
            "lunar": [ch.lunar.year, ch.lunar.month, ch.lunar.day, ch.lunar.is_leap],
            "year_gz": ch.year_gz,
            "ming": ch.ming_index,
            "shen": ch.shen_index,
            "bureau": ch.bureau,
            "ziwei": ch.ziwei_index,
            "palaces": [
                {"i": p.index, "name": p.name, "gan": p.gan,
                 "stars": sorted(p.stars), "sihua": p.sihua,
                 "decade": list(p.decade) if p.decade else None,
                 "brightness": p.brightness,
                 "borrowed": borrowed_stars(ch, p.index)}
                for p in ch.palaces
            ],
            "relative": {k: relative_palace(ch, k).index for k in ("父之疾", "夫之官", "子之財")},
            "influence": [[j, r, w] for j, r, w in influence(ch.ming_index)],
            "patterns": [[h["index"], h["id"]] for h in find_patterns(ch)],
            "year": year,
            "overlay": {
                "age": ov.age,
                "decade": [ov.decade.ming_index, ov.decade.gz, ov.decade.label],
                "annual": [ov.annual.ming_index, ov.annual.gz],
                "small": ov.small.ming_index,
                "doujun": ov.doujun_index,
                "month1": ov.months[1],
                "decade_sihua": ov.decade.sihua,
                "annual_sihua": ov.annual.sihua,
                "decade_stars": ov.decade.stars,
                "annual_stars": ov.annual.stars,
            },
            "tongxian": _tongxian(ch),
            "birth_year_decade": overlay(ch, ch.lunar.year).decade.label,
            "yindong": _yindong(ch, year),
            "overlay_rules": _overlay_rules(ch, year),
            "topic": {k: v for k, v in topic_report(ch, year, topic_ids[n % len(topic_ids)]).items()
                      if k not in ("teaching", "source")},
            # 0.29.0 時間層：大限版、流月版（流月輪流取 1–12 月）
            "topic_decade": {k: v for k, v in topic_report(ch, year, topic_ids[(n + 3) % len(topic_ids)],
                                                           scope="大限").items()
                             if k not in ("teaching", "source")},
            "topic_month": {k: v for k, v in topic_report(ch, year, topic_ids[(n + 7) % len(topic_ids)],
                                                          scope="流月", month=n % 12 + 1).items()
                            if k not in ("teaching", "source")},
            # 0.49.0 宮位四面：本命單層一宮＋疊大限流年的命宮與另一宮
            "relations": [palace_relations(ch, n % 12),
                          palace_relations(ch, ch.ming_index, relation_layers(ch, ov)),
                          palace_relations(ch, (n * 5 + 3) % 12, relation_layers(ch, ov))],
            # 0.51.0 時間尺度疊併：每張盤輪流取兩個尺度（農曆月、日、時支依序號變化）
            "time_stack": {sc: time_stack(ch, sc, stack_periods(ch, year, n % 12 + 1, n % 28 + 1, n % 12))
                           for sc in (SCALES[n % 5], SCALES[(n + 2) % 5])},
            "alt_geng": {
                "sihua": [p.sihua for p in alt.palaces],
                "decade_sihua": ov_alt.decade.sihua,
                "annual_sihua": ov_alt.annual.sihua,
            },
        })
    text = json.dumps(out, ensure_ascii=False, indent=1)
    for o in OUTS:
        o.write_text(text, encoding="utf-8")
        print(f"{o}  {len(out)} cases")


if __name__ == "__main__":
    main()
