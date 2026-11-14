"""三代論與引動（吳明光第 16–18、26 節）。

三代論：本命（爺爺）→ 大限（父母）→ 流年（孫子）。流年不單獨存在，
「三代都有徵兆，事件才會發生」：好事三代都有好徵兆，壞事三代都有壞徵兆。

四種引動（第 18 節）：命宮疊關鍵宮位、命宮疊命宮、星曜疊星曜（煞疊煞、疊祿、疊忌）、四化疊四化。

主題判斷式（第 26 節疾厄案例的四條，主題宮 P 可換成財帛、夫妻、官祿…）：
  1. 三代論：本命 P、大限 P、流年 P 都有同向徵兆
  2. 命踩關鍵宮位：流年命宮踩在大限 P
  3. 流年四化引動關鍵宮位：進入大限 P 或本命 P 那條線（P 宮或其對宮）
  4. 引動災宮／祿宮：兩個以上化忌（化祿、祿存）疊在同一宮，流年命宮、流年四化或流年 P 那條線碰到它

0.29.0 起時間層可切換（scope）：上面是「流年」（本命 → 大限 → 流年）。
  流月：大限 → 流年 → 流月 三代，流月命宮踩流年 P、流月四化入流年或大限 P 線、流月引動災宮
  大限：只有本命 → 大限 兩代（兩代論），大限命宮踩本命 P、大限四化入本命 P 線、大限引動災宮
  四條判斷式不變，分數仍為 0–4，結論門檻與流年相同（本專案的延伸規則，講義以流年示範）。

徵兆的判定是本專案的簡化規則（講義未給量化定義），只看最直接的訊號：
  凶：本宮或對宮見化忌；或本宮見煞（四煞、空劫、大羊大陀、年羊年陀）
  吉：本宮或對宮見化祿、化權、化科、祿存（含大祿、年祿）
"""
from __future__ import annotations

import sys
from datetime import datetime

from patterns import find_patterns
from periods import Overlay, overlay
from ziwei import PALACE_NAMES, ZHI, Chart, opposite, palace_name

LAYERS = ("本命", "大限", "流年")
SHA = {"擎羊", "陀羅", "火星", "鈴星", "地空", "地劫", "大羊", "大陀", "年羊", "年陀", "月羊", "月陀"}
LU = {"祿存", "大祿", "年祿", "月祿"}
SCOPES = ("流年", "大限", "流月")

Item = tuple[str, str, str]   # (層, 記號, 說明)：記號如「化忌」「擎羊」「大羊」


def chain_items(natal: Chart, chain: list, n: int | None = None) -> list[list[Item]]:
    """疊盤：本命再疊上 chain 的前 n 層（chain 為 [(層名, Period)…]，由大到小）。"""
    out: list[list[Item]] = [[] for _ in range(12)]
    for p in natal.palaces:
        for s in p.stars:
            out[p.index].append(("本命", s, s))
        for s, mk in p.sihua.items():
            out[p.index] += [("本命", "化" + mk, f"{s}化{mk}"), ("本命", f"{s}化{mk}", f"{s}化{mk}")]
    for layer, per in chain[: len(chain) if n is None else n]:
        for s, mk in per.sihua.items():
            p = natal.palace_of(s)
            if p is not None:
                d = f"{layer}{s}化{mk}"
                out[p.index] += [(layer, "化" + mk, d), (layer, f"{s}化{mk}", d)]
        for name, i in per.stars.items():
            out[i].append((layer, name, name))
    return out


def layer_items(ov: Overlay, upto: str = "流年") -> list[list[Item]]:
    """疊盤：每宮的 (層, 記號, 說明)。upto 決定疊到哪一層。"""
    return chain_items(ov.natal, [("大限", ov.decade), ("流年", ov.annual)], LAYERS.index(upto))


def scope_chain(chart: Chart, year: int, scope: str = "流年", month: int | None = None, leap: bool = False):
    """時間層：回傳 (overlay, chain)。流年＝[大限, 流年]；大限＝[大限]；流月＝[大限, 流年, 流月]。"""
    from periods import month_period
    ov = overlay(chart, year)
    if scope == "大限":
        return ov, [("大限", ov.decade)]
    if scope == "流月":
        return ov, [("大限", ov.decade), ("流年", ov.annual), ("流月", month_period(chart, year, month or 1, leap))]
    return ov, [("大限", ov.decade), ("流年", ov.annual)]


def board_tokens(items: list[list[Item]]) -> list[list[str]]:
    """給格局判斷用的盤面（與 patterns.board_of 同格式，另含大限／流年的四化與流曜）。"""
    return [[tok for _, tok, _ in cell] for cell in items]


def signs(items: list[list[Item]], i: int) -> dict[str, list[str]]:
    """第 i 宮的吉凶徵兆（說明文字）。"""
    here, opp = items[i], items[opposite(i)]
    bad = [d for _, t, d in here + opp if t == "化忌"]
    bad += [d for _, t, d in here if t in SHA]
    good = [d for _, t, d in here + opp if t in ("化祿", "化權", "化科") or t in LU]
    return {"凶": bad, "吉": good}


def _index_of(names: dict[int, str], name: str) -> int:
    return next(i for i, n in names.items() if n == name)


def stacks(items: list[list[Item]]) -> list[dict]:
    """星曜疊星曜、四化疊四化：同一宮出現兩層以上的同類記號。"""
    out = []
    kinds = {
        "疊忌": lambda t: t == "化忌",
        "疊祿": lambda t: t == "化祿" or t in LU,
        "煞疊煞": lambda t: t in SHA,
    }
    for i, cell in enumerate(items):
        for kind, f in kinds.items():
            hit = [(layer, d) for layer, t, d in cell if f(t)]
            if len({layer for layer, _ in hit}) >= 2:
                out.append({"index": i, "kind": kind, "items": [d for _, d in hit]})
        layers = {layer for layer, t, _ in cell if t.startswith("化")}
        if len(layers) >= 2:
            out.append({"index": i, "kind": "四化疊四化",
                        "items": [d for _, t, d in cell if t.startswith("化")]})
    return out


def disaster_palaces(items: list[list[Item]], kind: str = "凶") -> list[int]:
    """災宮（兩個以上化忌）／祿宮（兩個以上化祿或祿存）。"""
    want = (lambda t: t == "化忌") if kind == "凶" else (lambda t: t == "化祿" or t in LU)
    return [i for i, cell in enumerate(items) if sum(1 for _, t, _ in cell if want(t)) >= 2]


def yuji(items: list[list[Item]]) -> list[dict]:
    """雙忌找餘忌：兩忌同宮時，其他化忌所在宮即原因所在。"""
    ji = [(i, d) for i, cell in enumerate(items) for _, t, d in cell if t == "化忌"]
    out = []
    for z in {i for i, _ in ji if sum(1 for j, _ in ji if j == i) >= 2}:
        rest = [(i, d) for i, d in ji if i != z]
        if rest:
            out.append({"index": z, "rest": rest})
    return sorted(out, key=lambda x: x["index"])


def year_overview(chart: Chart, year: int) -> dict:
    """一年的引動總覽（不限主題）。"""
    ov = overlay(chart, year)
    items = layer_items(ov)
    natal_names = {p.index: p.name for p in chart.palaces}
    natal_hits = {(h["id"], h["index"]) for h in find_patterns(chart)}
    year_hits = [h for h in find_patterns(chart, board=board_tokens(items))
                 if (h["id"], h["index"]) not in natal_hits]
    return {
        "year": year, "age": ov.age,
        "ming_ming": ov.decade.ming_index == ov.annual.ming_index,
        "annual_ming_on": {"本命": natal_names[ov.annual.ming_index],
                           "大限": ov.decade.names[ov.annual.ming_index]},
        "decade_ming_on": natal_names[ov.decade.ming_index],
        "stacks": stacks(items),
        "yuji": yuji(items),
        "new_patterns": year_hits,
    }


def topic_check(chart: Chart, year: int, topic: str, direction: str = "凶",
                scope: str = "流年", month: int | None = None, leap: bool = False) -> dict:
    """主題判斷式：topic 為宮名（疾厄、財帛…），direction 為「凶」或「吉」；scope 見 SCOPES。"""
    topic = palace_name(topic)
    ov, chain = scope_chain(chart, year, scope, month, leap)
    natal_names = {p.index: p.name for p in chart.palaces}
    names = {"本命": natal_names, **{layer: per.names for layer, per in chain}}
    order = ["本命"] + [layer for layer, _ in chain]
    gen = order[-3:]                       # 三代（大限版只有兩代）
    full = chain_items(chart, chain)

    layers = []
    for layer in gen:
        i = _index_of(names[layer], topic)
        sg = signs(chain_items(chart, chain, order.index(layer)), i)
        layers.append({"layer": layer, "index": i, "signs": sg, "ok": bool(sg[direction])})

    top, top_per = chain[-1]
    mid = gen[-2]
    grand = gen[-3] if len(gen) == 3 else None
    m_idx = _index_of(names[mid], topic)
    t_idx = _index_of(names[top], topic)
    # 吳明光第 26 節案例 2：流年文昌科、天機權進入本命父疾線也算第三條，故大限、本命兩條線都看
    line = {m_idx, opposite(m_idx)}
    if grand:
        g_idx = _index_of(names[grand], topic)
        line |= {g_idx, opposite(g_idx)}
    top_hua = [(chart.palace_of(s).index, f"{top}{s}化{mk}")
               for s, mk in top_per.sihua.items() if chart.palace_of(s)]
    hua_in = [d for i, d in top_hua if i in line]

    zai = disaster_palaces(full, direction)
    zai_hit = []
    for z in zai:
        zl = {z, opposite(z)}
        why = []
        if top_per.ming_index in zl:
            why.append(f"{top}命宮")
        why += [d for i, d in top_hua if i == z]
        if {t_idx, opposite(t_idx)} & zl:
            why.append(f"{top}{topic}線")
        if why:
            zai_hit.append({"index": z, "by": why})

    rules = [
        {"rule": "三代論" if len(gen) == 3 else "兩代論", "ok": all(x["ok"] for x in layers),
         "detail": "、".join(f"{x['layer']}{topic}" + ("✓" if x["ok"] else "✗") for x in layers)},
        {"rule": "命踩關鍵宮位", "ok": top_per.ming_index == m_idx,
         "detail": f"{top}命宮在{ZHI[top_per.ming_index]}，{mid}{topic}在{ZHI[m_idx]}"},
        {"rule": f"{top}四化引動", "ok": bool(hua_in),
         "detail": "、".join(hua_in) or (f"{top}四化未入{mid}或{grand}{topic}線" if grand else f"{top}四化未入{mid}{topic}線")},
        {"rule": "引動災宮" if direction == "凶" else "引動祿宮", "ok": bool(zai_hit),
         "detail": "；".join(f"{ZHI[z['index']]}宮由{'、'.join(z['by'])}引動" for z in zai_hit)
                   or ("無" + ("災宮" if direction == "凶" else "祿宮") + "或未被引動")},
    ]
    return {"year": year, "topic": topic, "direction": direction, "layers": layers,
            "rules": rules, "score": sum(r["ok"] for r in rules), "scope": scope}


def report(chart: Chart, year: int, topic: str | None = None) -> str:
    o = year_overview(chart, year)
    lines = [f"{year} 年　虛歲 {o['age']}"]
    if o["ming_ming"]:
        lines.append("命宮疊命宮：大限命宮與流年命宮同宮，十二宮相疊，力量特別強")
    lines.append(f"流年命宮踩本命{o['annual_ming_on']['本命']}、大限{o['annual_ming_on']['大限']}；"
                 f"大限命宮踩本命{o['decade_ming_on']}")
    for s in o["stacks"]:
        lines.append(f"{ZHI[s['index']]}宮 {s['kind']}：{'、'.join(s['items'])}")
    for y in o["yuji"]:
        rest = "、".join(f"{d}（{ZHI[i]}宮）" for i, d in y["rest"])
        lines.append(f"雙忌找餘忌：{ZHI[y['index']]}宮成災宮，餘忌 {rest}")
    for h in o["new_patterns"]:
        lines.append(f"本年新增格局 {h['palace']}（{ZHI[h['index']]}）【{h['name']}】")
    if topic:
        for direction in ("凶", "吉"):
            t = topic_check(chart, year, topic, direction)
            lines.append(f"\n【{t['topic']}・{direction}】判斷式 {t['score']}/4")
            for r in t["rules"]:
                lines.append(f"  {'✓' if r['ok'] else '　'} {r['rule']}：{r['detail']}")
    return "\n".join(lines)


def main() -> None:
    from ziwei import chart_from_solar
    if len(sys.argv) < 5:
        print("用法: python yindong.py 1990-07-12 04:56 男 2026 [疾厄]")
        return
    dt = datetime.strptime(f"{sys.argv[1]} {sys.argv[2]}", "%Y-%m-%d %H:%M")
    topic = sys.argv[5] if len(sys.argv) > 5 else None
    print(report(chart_from_solar(dt, sys.argv[3]), int(sys.argv[4]), topic))


if __name__ == "__main__":
    main()
