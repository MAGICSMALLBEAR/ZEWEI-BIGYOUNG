"""疊宮規則引擎：把三盤的同一格疊起來，套用講義的組合規則與暗合宮。

資料：knowledge/overlay_rules.json（來自進階班 p7–p10、p15）；App／PWA 對應實作見 lib/overlay_rules.dart、mobile/ziwei.js
"""
from __future__ import annotations

import json
from dataclasses import dataclass
from pathlib import Path

from periods import Overlay, anhe_pairs, decade_of, overlay, xiaoxian, year_period
from ziwei import MAIN_STARS, ZHI, chart_from_solar

RULES_PATH = Path(__file__).resolve().parent.parent / "knowledge" / "overlay_rules.json"

# 通用模板：沒有專門規則時，用「流年宮位 × 本命宮位」組句
TEMPLATES = {
    "命宮": "今年的主題被推到本命的「{natal}」上",
    "財帛": "今年的賺錢機會與本命的「{natal}」相連",
    "官祿": "今年工作上的變化，與本命的「{natal}」互相牽動",
    "夫妻": "今年的感情與人際，與本命的「{natal}」互相牽動",
    "福德": "今年的心情與享受，與本命的「{natal}」互相牽動",
    "遷移": "今年在外的發展，與本命的「{natal}」互相牽動",
}


@dataclass
class Hit:
    index: int
    layers: dict
    reading: str
    rule_id: str
    source: dict


def load_rules() -> dict:
    return json.loads(RULES_PATH.read_text(encoding="utf-8"))


def _cell(ov: Overlay, idx: int) -> dict[str, str]:
    return {
        "natal": ov.natal.palaces[idx].name,
        "decade": ov.decade.name_at(idx),
        "annual": ov.annual.name_at(idx),
        "small": ov.small.name_at(idx),
    }


def _stars(ov: Overlay, idx: int) -> list[str]:
    return [s for s in ov.natal.palaces[idx].stars if s in MAIN_STARS]


def match_stack(ov: Overlay, rules: dict | None = None) -> list[Hit]:
    rules = rules or load_rules()
    hits: list[Hit] = []
    for idx in range(12):
        cell = _cell(ov, idx)
        stars = _stars(ov, idx)
        for r in rules["stack"]:
            when = r["when"]
            if any(cell[k] != v for k, v in when.items()):
                continue
            need = r.get("stars")
            if need and not set(need) & set(stars):
                continue
            hits.append(Hit(idx, cell, r["reading"], r["id"], r["source"]))
    return hits


ALIAS = {"交友": "僕役宮"}


def _name(palace: str) -> str:
    return ALIAS.get(palace, palace if palace.endswith("宮") else palace + "宮")


def match_anhe(ov: Overlay, rules: dict | None = None) -> list[dict]:
    """回傳六組暗合宮；有對應示例者附上解讀。"""
    rules = rules or load_rules()
    out = []
    for i, j in anhe_pairs(ov.natal):
        a, b = _name(ov.natal.palaces[i].name), _name(ov.natal.palaces[j].name)
        pair = {a, b}
        reading = source = None
        for r in rules["anhe"]:
            if set(r["pair"]) == pair:
                reading, source = r["reading"], r["source"]
                break
        out.append({"index": (i, j), "pair": [a, b], "reading": reading,
                    "source": source})
    return out


def generic_line(ov: Overlay, idx: int) -> str:
    cell = _cell(ov, idx)
    tpl = TEMPLATES.get(cell["annual"])
    if tpl:
        return tpl.format(natal=cell["natal"])
    return f"「{cell['annual']}」落在本命的「{cell['natal']}」"


def report(ov: Overlay, detail: bool = True) -> str:
    rules = load_rules()
    lines = [
        f"{ov.year} 年　{ov.annual.gz}年　虛歲 {ov.age}　"
        f"大限 {ov.decade.label}（{ov.decade.gz}）",
        f"流年命宮 {ZHI[ov.annual.ming_index]}　小限 {ZHI[ov.small.ming_index]}　"
        f"斗君 {ZHI[ov.doujun_index]}",
        "",
        "【三盤定位】",
    ]
    for layer in rules["layers"]:
        lines.append(f"  {layer['layer']}＝{layer['role']}：{layer['text']}")
    lines.append("")
    lines.append("【疊宮規則命中】")
    hits = match_stack(ov, rules)
    if not hits:
        lines.append("  （今年沒有命中講義中的特定疊宮組合）")
    for h in hits:
        c = h.layers
        lines.append(f"  {ZHI[h.index]}宮　流年{c['annual']}／大限{c['decade']}／"
                     f"本命{c['natal']}")
        lines.append(f"    → {h.reading}")
        lines.append(f"    （{h.source['book']} p{h.source['page']}）")
    lines.append("")
    lines.append("【暗合宮】")
    for a in match_anhe(ov, rules):
        i, j = a["index"]
        head = (f"  {a['pair'][0]}（{ZHI[i]}）暗合 {a['pair'][1]}（{ZHI[j]}）")
        if a["reading"]:
            lines.append(f"{head}：{a['reading']}")
        else:
            lines.append(f"{head}：（講義未列此組合的示例）")
    lines.append("")
    if detail:
        lines.append("【十二宮疊宮一覽】")
        for idx in range(12):
            c = _cell(ov, idx)
            line = (f"  {ZHI[idx]}　本命{c['natal']}／大限{c['decade']}／"
                    f"流年{c['annual']}／小限{c['small']}")
            if not any(h.index == idx for h in hits):
                line += f"\n      → {generic_line(ov, idx)}"
            lines.append(line)
    return "\n".join(lines)


def main() -> None:
    import argparse
    from datetime import datetime

    ap = argparse.ArgumentParser(description="三盤疊宮報告")
    ap.add_argument("date")
    ap.add_argument("time")
    ap.add_argument("gender", choices=["男", "女"])
    ap.add_argument("--year", type=int, required=True)
    ap.add_argument("--brief", action="store_true", help="不看十二宮明細")
    args = ap.parse_args()

    dt = datetime.strptime(f"{args.date} {args.time}", "%Y-%m-%d %H:%M")
    chart = chart_from_solar(dt, args.gender)
    print(report(overlay(chart, args.year), detail=not args.brief))


if __name__ == "__main__":
    main()
