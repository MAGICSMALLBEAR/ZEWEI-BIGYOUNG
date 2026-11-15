"""格局判斷式驗證。

  1. 每個格局各用一個「應命中」與一個「不應命中」的人工盤面測試（盤面只放相關記號）
  2. 講義範例盤 ch11-26 p113：命中清單逐條人工核對過，作為回歸
  3. 定義檔結構：id 唯一、群組都有定義、條件語法正確
"""
from __future__ import annotations

import json
from datetime import datetime
from pathlib import Path

from patterns import Matcher, find_patterns, load_patterns
from ziwei import MAIN_STARS, PALACE_NAMES, ZHI, anhe, chart_from_solar, flanking, sanfang_sizheng

FAILS: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        FAILS.append(msg)


DATA = load_patterns()
M = Matcher(DATA)
PAT = {p["id"]: p for p in DATA["patterns"]}
NAMES = [PALACE_NAMES[(0 - i) % 12] for i in range(12)]   # 命宮在子的宮名排列


def hits(pid: str, b) -> list[str]:
    return [ZHI[i] for i in M.match(PAT[pid], b, NAMES)]


# 每個格局的正反盤面放在 fixtures/pattern_boards.json，JS／Dart 的對跑也讀同一份。
# 盤面為 12 宮（子起）的記號串列；命中宮位以地支表示。新增格局時請在該檔補一組正反例。
FIX = json.loads((Path(__file__).resolve().parent / "fixtures" / "pattern_boards.json")
                 .read_text(encoding="utf-8"))
CASES = [(c["id"], c["pos"], c["want"], c["neg"]) for c in FIX["cases"]]

for pid, pos, want, neg in CASES:
    check(pid in PAT, f"未定義的格局 {pid}")
    if pid not in PAT:
        continue
    got = hits(pid, pos)
    check(got == want, f"{PAT[pid]['name']} 應命中 {want}，實得 {got}")
    got = hits(pid, neg)
    check(got == [], f"{PAT[pid]['name']} 不應命中，實得 {got}")
check({c[0] for c in CASES} == set(PAT), f"沒有測試的格局：{set(PAT) - {c[0] for c in CASES}}")

# ------------------------------------------------- 講義 p113 範例盤（人工核對過）
c = chart_from_solar(datetime(1992, 4, 6, 7, 34), "男")
got = [(ZHI[h["index"]], h["name"]) for h in find_patterns(c)]
want = [("子", "機月同梁"), ("丑", "日月夾"), ("寅", "巨日同宮"), ("辰", "魁鉞夾"),
        ("巳", "吉化相夾"), ("未", "昌曲夾"), ("未", "左右夾"), ("亥", "祿逢沖破")]
check(got == want, f"p113 命中清單 {got}")
with_b = find_patterns(c, include_borrowed=True)
check(
    len(with_b) >= len(got)
    and all(
        any(
            not any(s in MAIN_STARS for s in c.palaces[k].stars)
            for k in (*sanfang_sizheng(h["index"]), *flanking(h["index"]), anhe(h["index"]))
        )
        for h in with_b if h["borrowed"]
    ),
    "p113 借星格局應與空宮借星相關",
)

# ------------------------------------------------- 定義檔結構
ids = [p["id"] for p in DATA["patterns"]]
check(len(ids) == len(set(ids)), "格局 id 重複")


def walk_items(p):
    if p["anchor"] != "*":
        yield p["anchor"]
    stack = list(p["cond"])
    while stack:
        cnd = stack.pop()
        if "not" in cnd:
            stack.append(cnd["not"])
            continue
        if "or" in cnd:
            stack.extend(cnd["or"])
            continue
        if "and" in cnd:
            stack.extend(cnd["and"])
            continue
        for k in ("any", "all", "count", "a", "b"):
            yield from cnd.get(k, [])


for p in DATA["patterns"]:
    check(p["kind"] in ("吉", "凶", "中"), f"{p['name']} kind")
    check(bool(p["reading"]) and "teacher" in p["source"], f"{p['name']} 缺解讀或出處")
    for it in walk_items(p):
        if it.startswith("@"):
            check(it[1:] in DATA["groups"], f"{p['name']} 未定義群組 {it}")

print(f"{'PASS' if not FAILS else 'FAIL'}  {len(FAILS)} problems / {len(PAT)} patterns")
for f in FAILS:
    print(" -", f)
