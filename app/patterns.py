"""格局判斷式：讀 knowledge/patterns.json，在命盤上找出命中的格局。

判斷的對象是「盤面」：每宮一串記號（星名、化祿…、文曲化忌）。
本命盤用 board_of(chart)；第 4 階段疊大限／流年時，只要把該層的四化與流曜加進同一個盤面，
同一份格局定義就能判斷「雙忌夾」這類需要多個化忌的格局。

JS（mobile/ziwei.js 的 findPatterns）與 Dart（flutter_app/lib/patterns.dart）逐條對應。
"""
from __future__ import annotations

import json
import sys
from datetime import datetime
from pathlib import Path

from ziwei import MAIN_STARS, ZHI, Chart, anhe, flanking, opposite, sanhe

ROOT = Path(__file__).resolve().parent.parent
PATTERNS_PATH = ROOT / "knowledge" / "patterns.json"

Board = list[list[str]]   # 12 宮（地支索引），每宮一串記號


def load_patterns(path: Path = PATTERNS_PATH) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def with_borrowed_main_stars(chart: Chart, base_board: Board) -> Board:
    """空宮借入對宮主星及其四化記號。"""
    out = [list(row) for row in base_board]
    for i in range(12):
        if any(s in MAIN_STARS for s in chart.palaces[i].stars):
            continue
        opp = opposite(i)
        borrowed_mains = {s for s in chart.palaces[opp].stars if s in MAIN_STARS}
        if not borrowed_mains:
            continue
        for s in chart.palaces[opp].stars:
            if s in borrowed_mains and s not in out[i]:
                out[i].append(s)
        for tok in base_board[opp]:
            for s in borrowed_mains:
                if tok.startswith(s + "化"):
                    mark_tok = "化" + tok[len(s) + 1:]
                    if tok not in out[i]:
                        out[i].append(tok)
                    if mark_tok not in out[i]:
                        out[i].append(mark_tok)
    return out


def board_of(chart: Chart, include_borrowed: bool = False) -> Board:
    """本命盤面：星名，加上每個四化的「化X」與「星化X」兩種記號。"""
    out: Board = []
    for p in chart.palaces:
        tokens = list(p.stars)
        for star, mark in p.sihua.items():
            tokens += ["化" + mark, star + "化" + mark]
        out.append(tokens)
    return with_borrowed_main_stars(chart, out) if include_borrowed else out


def _palaces(where: str, i: int) -> list[int]:
    if where == "self":
        return [i]
    if where == "opp":
        return [opposite(i)]
    if where == "self_opp":
        return [i, opposite(i)]
    if where == "sanfang":
        return list(sanhe(i))
    if where == "szz":
        return [i, opposite(i), *sanhe(i)]
    if where == "anhe":
        return [anhe(i)]
    if where == "flank":
        return list(flanking(i))
    raise ValueError(f"未知的位置：{where}")


def _pair(kind: str, i: int) -> tuple[int, int]:
    if kind == "flank":
        return flanking(i)
    if kind == "self_opp":
        return (i, opposite(i))
    raise ValueError(f"未知的配對：{kind}")


class Matcher:
    def __init__(self, data: dict):
        self.data = data
        self.groups: dict[str, list[str]] = data.get("groups", {})

    def expand(self, item: str) -> list[str]:
        """「@群組」展開成成員；其餘原樣。"""
        if item.startswith("@"):
            return self.groups[item[1:]]
        return [item]

    def _count(self, tokens: list[str], items: list[str]) -> int:
        wanted = {t for it in items for t in self.expand(it)}
        return sum(1 for t in tokens if t in wanted)

    def _has(self, tokens: list[str], item: str) -> bool:
        return any(t in tokens for t in self.expand(item))

    def cond(self, c: dict, board: Board, i: int) -> bool:
        if "not" in c:
            return not self.cond(c["not"], board, i)
        if "or" in c:
            return any(self.cond(s, board, i) for s in c["or"])
        if "and" in c:
            return all(self.cond(s, board, i) for s in c["and"])
        if "zhi" in c:
            return ZHI[i] in c["zhi"]
        if "pair" in c:
            x, y = _pair(c["pair"], i)
            a, b = c["a"], c["b"]
            hx = lambda items, k: any(self._has(board[k], it) for it in items)  # noqa: E731
            return (hx(a, x) and hx(b, y)) or (hx(b, x) and hx(a, y))
        tokens = [t for k in _palaces(c["in"], i) for t in board[k]]
        if "any" in c:
            return any(self._has(tokens, it) for it in c["any"])
        if "all" in c:
            return all(self._has(tokens, it) for it in c["all"])
        if "count" in c:
            return self._count(tokens, c["count"]) >= c.get("min", 1)
        raise ValueError(f"未知的條件：{c}")

    def anchors(self, pat: dict, board: Board, names: list[str]) -> list[int]:
        a = pat["anchor"]
        idx = [i for i in range(12) if a == "*" or self._has(board[i], a)]
        if "anchor_zhi" in pat:
            idx = [i for i in idx if ZHI[i] in pat["anchor_zhi"]]
        if "anchor_palace" in pat:
            idx = [i for i in idx if names[i] in pat["anchor_palace"]]
        return idx

    def match(self, pat: dict, board: Board, names: list[str]) -> list[int]:
        """回傳格局成立的宮位（地支索引，由小到大）。"""
        return [i for i in self.anchors(pat, board, names)
                if all(self.cond(c, board, i) for c in pat["cond"])]


def find_patterns(chart: Chart, board: Board | None = None,
                  data: dict | None = None, include_borrowed: bool = False) -> list[dict]:
    """命中的格局：[{id, name, kind, index, palace, reading, source, (borrowed)}]"""
    data = data or load_patterns()
    m = Matcher(data)
    direct_board = board or board_of(chart)
    names = [p.name for p in chart.palaces]
    seen: set[tuple[str, int]] = set()
    hits = []
    for pat in data["patterns"]:
        for i in m.match(pat, direct_board, names):
            seen.add((pat["id"], i))
            entry = {"id": pat["id"], "name": pat["name"], "kind": pat["kind"],
                     "index": i, "palace": names[i], "reading": pat["reading"],
                     "source": pat["source"]}
            if include_borrowed:
                entry["borrowed"] = False
            hits.append(entry)
    if include_borrowed:
        borrowed_board = with_borrowed_main_stars(chart, direct_board)
        for pat in data["patterns"]:
            for i in m.match(pat, borrowed_board, names):
                if (pat["id"], i) in seen:
                    continue
                seen.add((pat["id"], i))
                hits.append({"id": pat["id"], "name": pat["name"], "kind": pat["kind"],
                             "index": i, "palace": names[i], "reading": pat["reading"],
                             "source": pat["source"], "borrowed": True})
    pat_order = {p["id"]: idx for idx, p in enumerate(data["patterns"])}
    hits.sort(key=lambda h: (h["index"], pat_order[h["id"]]))
    return hits


def report(chart: Chart) -> str:
    hits = find_patterns(chart)
    if not hits:
        return "（未命中任何格局）"
    lines = []
    for h in hits:
        lines.append(f"{h['palace']}（{ZHI[h['index']]}）【{h['name']}】{h['kind']}　{h['reading']}")
    return "\n".join(lines)


def main() -> None:
    from ziwei import chart_from_solar
    if len(sys.argv) < 4:
        print("用法: python patterns.py 1990-07-12 04:56 男")
        return
    dt = datetime.strptime(f"{sys.argv[1]} {sys.argv[2]}", "%Y-%m-%d %H:%M")
    print(report(chart_from_solar(dt, sys.argv[3])))


if __name__ == "__main__":
    main()
