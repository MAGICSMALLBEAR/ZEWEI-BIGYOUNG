"""主題報告：「今年感情如何？」這類問題，依簡少年「流年 → 大限 → 本命」三步驟整理。

報告核心（宮位、徵兆、格局、要素、判斷式、化忌解方）為純計算，JS／Dart 逐條對應；
星曜在該宮的講義解讀由各介面自行查知識庫（本檔的 report() 用 kb.py）。

結論句依吉凶兩組判斷式分數套 topics.json 的 verdicts（本專案訂的對照規則，講義未給量化結論）。
"""
from __future__ import annotations

import json
import sys
from datetime import datetime
from pathlib import Path

from patterns import find_patterns, load_patterns
from periods import overlay
from yindong import board_tokens, chain_items, scope_chain, signs, topic_check
from ziwei import MAIN_STARS, ZHI, Chart, opposite, palace_strength_summary, sanfang_sizheng

ROOT = Path(__file__).resolve().parent.parent
TOPICS_PATH = ROOT / "knowledge" / "topics.json"
STEPS = ("流年", "大限", "本命")             # 簡少年：由近而遠
SHAPOLANG = {"七殺", "破軍", "貪狼"}


def load_topics(path: Path = TOPICS_PATH) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def verdict(good: int, bad: int, data: dict) -> str:
    v = {x["when"]: x["text"] for x in data["verdicts"]}
    if bad >= 3 and bad > good:
        return v["凶≥3且凶>吉"]
    if good >= 3 and good > bad:
        return v["吉≥3且吉>凶"]
    if good >= 3 and bad >= 3:
        return v["吉≥3且凶≥3"]
    return v["其他"]


def _found(items, indices, wanted) -> list[str]:
    """在指定宮位的疊盤中找要素，回傳說明（去重、保留順序）。"""
    out: list[str] = []
    for i in indices:
        for _, tok, desc in items[i]:
            if tok in wanted and desc not in out:
                out.append(desc)
    return out


# 結論句裡的「這一年」依時間層換掉；大限版只有兩代
PERIOD_WORD = {"流年": "這一年", "大限": "這十年", "流月": "這個月"}


def scope_verdict(text: str, scope: str) -> str:
    text = text.replace("這一年", PERIOD_WORD[scope])
    return text.replace("三代", "兩代") if scope == "大限" else text


def topic_report(chart: Chart, year: int, topic_id: str,
                 data: dict | None = None, pat: dict | None = None,
                 scope: str = "流年", month: int | None = None, leap: bool = False) -> dict:
    data = data or load_topics()
    pat = pat or load_patterns()
    t = next(x for x in data["topics"] if x["id"] == topic_id)
    ov, chain = scope_chain(chart, year, scope, month, leap)
    order = ["本命"] + [layer for layer, _ in chain]
    steps_order = list(reversed(order))            # 由近而遠
    natal_names = {p.index: p.name for p in chart.palaces}
    names = {"本命": natal_names, **{layer: per.names for layer, per in chain}}
    top, top_per = chain[-1]
    full = chain_items(chart, chain)
    upto = {layer: chain_items(chart, chain, order.index(layer)) for layer in order}
    hits = {layer: find_patterns(chart, board=board_tokens(upto[layer]), data=pat) for layer in order}
    kw = {"scope": scope, "month": month, "leap": leap}

    palaces = []
    for name in t["palaces"]:
        bad = topic_check(chart, year, name, "凶", **kw)
        good = topic_check(chart, year, name, "吉", **kw)
        steps = []
        for layer in steps_order:
            i = next(k for k, n in names[layer].items() if n == name)
            sg = signs(upto[layer], i)
            mains = [s for s in chart.palaces[i].stars if s in MAIN_STARS]
            borrowed = [] if mains else [s for s in chart.palaces[opposite(i)].stars if s in MAIN_STARS]
            steps.append({
                "layer": layer, "index": i, "zhi": ZHI[i],
                "main_stars": mains, "borrowed": borrowed,
                "brightness": {s: chart.palaces[i].brightness.get(s, "") for s in mains},
                "hua": [d for _, tok, d in upto[layer][i] if tok.startswith("化")],
                "bad": sg["凶"], "good": sg["吉"],
                "patterns": [[h["name"], h["kind"]] for h in hits[layer] if h["index"] == i],
            })
        a_idx = next(k for k, n in names[top].items() if n == name)
        szz = sanfang_sizheng(a_idx)
        factors = [{"label": f["label"], "kind": f["kind"],
                    "found": _found(full, szz, set(f["items"]))} for f in t["factors"]]
        # 化忌解方：本命、大限、流年的化忌落在流年主題宮三方四正內，取該星解方
        remedies = []
        natal_sihua = {s: mk for p in chart.palaces for s, mk in p.sihua.items()}
        for layer, sihua in [("本命", natal_sihua)] + [(layer, per.sihua) for layer, per in chain]:
            for s, mk in sihua.items():
                p = chart.palace_of(s)
                if mk == "忌" and p is not None and p.index in szz and s in data["remedies"]:
                    remedies.append({"layer": layer, "star": s, "index": p.index,
                                     "entries": data["remedies"][s]})
        palaces.append({
            "name": name, "steps": steps,
            "bad": {"score": bad["score"], "rules": [[r["rule"], r["ok"], r["detail"]] for r in bad["rules"]]},
            "good": {"score": good["score"], "rules": [[r["rule"], r["ok"], r["detail"]] for r in good["rules"]]},
            "factors": factors, "remedies": remedies,
        })

    main = palaces[0]
    directions = t.get("directions", ["凶", "吉"])
    good_score = main["good"]["score"] if "吉" in directions else 0
    related = []
    rf = next((f for f in t["factors"] if f["label"] == t.get("related_factor")), None)
    for rname in t.get("related", []):
        i = next(k for k, n in names[top].items() if n == rname)
        entry = {"name": rname, "index": i,
                 "bad": topic_check(chart, year, rname, "凶", **kw)["score"],
                 "good": topic_check(chart, year, rname, "吉", **kw)["score"]}
        if rf:
            entry["found"] = _found(full, [i], set(rf["items"]))
        related.append(entry)

    notes = []
    if t.get("decade_ming_shapolang"):
        dm = [s for s in chart.palaces[ov.decade.ming_index].stars if s in SHAPOLANG]
        if dm:
            notes.append(f"大限命宮有{'、'.join(dm)}（殺破狼），這十年工作波動加劇。")
    primary_top_idx = next(k for k, n in names[top].items() if n == main["name"])
    _, strength_note = palace_strength_summary(chart, primary_top_idx, f"{top}{main['name']}")
    if strength_note:
        notes.append(strength_note)

    return {
        "id": t["id"], "title": t["title"], "question": t["question"], "year": year, "age": ov.age,
        "scope": scope, "label": top_per.label if scope != "流年" else str(year),
        "directions": directions,
        "verdict": scope_verdict(verdict(good_score, main["bad"]["score"], data), scope),
        "palaces": palaces, "related": related, "notes": notes,
        "teaching": t["note"], "source": t["source"],
    }


def report(chart: Chart, year: int, topic_id: str) -> str:
    import kb
    r = topic_report(chart, year, topic_id)
    lines = [f"【{r['title']}】{r['question']}　{year} 年（虛歲 {r['age']}）", r["verdict"], ""]
    for p in r["palaces"]:
        score = f"凶 {p['bad']['score']}/4" + (f"　吉 {p['good']['score']}/4" if "吉" in r["directions"] else "")
        lines.append(f"── {p['name']}　{score}")
        for s in p["steps"]:
            stars = "、".join(m + s["brightness"][m] for m in s["main_stars"]) or \
                f"空宮（借對宮 {'、'.join(s['borrowed'])}）"
            lines.append(f"  {s['layer']}{p['name']}（{s['zhi']}）：{stars}")
            if s["hua"]:
                lines.append(f"    四化：{'、'.join(s['hua'])}")
            if s["good"] or s["bad"]:
                lines.append(f"    吉：{'、'.join(s['good']) or '—'}　凶：{'、'.join(s['bad']) or '—'}")
            if s["patterns"]:
                lines.append("    格局：" + "、".join(f"{n}（{k}）" for n, k in s["patterns"]))
            for m in s["main_stars"] or s["borrowed"]:
                e = kb.star_palace(m, p["name"])
                if e:
                    lines.append(f"    {m}：{e['summary']}")
        for f in p["factors"]:
            if f["found"]:
                lines.append(f"  {f['label']}：{'、'.join(f['found'])}")
        # 判斷式第 2、3 條不分吉凶，只印一次
        for k, (rule, ok, detail) in enumerate(p["bad"]["rules"]):
            if k in (1, 2) and ok:
                lines.append(f"  ✓ {rule}：{detail}")
        for side, label in (("bad", "凶"), ("good", "吉")):
            if label not in r["directions"]:
                continue
            for k, (rule, ok, detail) in enumerate(p[side]["rules"]):
                if k in (0, 3) and ok:
                    lines.append(f"  ✓ {label}・{rule}：{detail}")
        for rm in p["remedies"]:
            lines.append(f"  建議（{rm['layer']}{rm['star']}化忌）：")
            for e in rm["entries"]:
                issues = f"［{'、'.join(e['issues'])}］" if e.get("issues") else ""
                lines.append(f"    {e['teacher']}{issues} {'；'.join(e['text'])}")
        lines.append("")
    for rel in r["related"]:
        extra = f"　{'、'.join(rel['found'])}" if rel.get("found") else ""
        lines.append(f"聯動 流年{rel['name']}（{ZHI[rel['index']]}）凶 {rel['bad']}/4 吉 {rel['good']}/4{extra}")
    lines += r["notes"]
    lines.append(f"\n※ {r['teaching']}")
    return "\n".join(lines)


def main() -> None:
    from ziwei import chart_from_solar
    if len(sys.argv) < 6:
        ids = "、".join(t["id"] + t["title"] for t in load_topics()["topics"])
        print(f"用法: python topics.py 1990-07-12 04:56 男 2026 wealth　主題：{ids}")
        return
    dt = datetime.strptime(f"{sys.argv[1]} {sys.argv[2]}", "%Y-%m-%d %H:%M")
    print(report(chart_from_solar(dt, sys.argv[3]), int(sys.argv[4]), sys.argv[5]))


if __name__ == "__main__":
    main()
