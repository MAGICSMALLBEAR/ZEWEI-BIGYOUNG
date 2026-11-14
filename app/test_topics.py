"""主題報告驗證：結構、結論規則、解方條件，以及吳明光第 26 節案例 2 的健康報告。"""
from __future__ import annotations

from datetime import datetime

from periods import overlay
from topics import STEPS, load_topics, topic_report, verdict
from ziwei import ZHI, chart_from_solar, sanfang_sizheng

FAILS: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        FAILS.append(msg)


DATA = load_topics()
V = {x["when"]: x["text"] for x in DATA["verdicts"]}

# ------------------------------------------------- 結論規則
check(verdict(1, 4, DATA) == V["凶≥3且凶>吉"], "凶 4 吉 1 應判凶")
check(verdict(4, 1, DATA) == V["吉≥3且吉>凶"], "吉 4 凶 1 應判吉")
check(verdict(3, 3, DATA) == V["吉≥3且凶≥3"], "吉凶各 3 應判交雜")
check(verdict(2, 2, DATA) == V["其他"], "2/2 應判不明顯")
check(verdict(4, 3, DATA) == V["吉≥3且吉>凶"], "吉 4 凶 3 應判吉")

# ------------------------------------------------- 案例 2：2016 健康
c2 = chart_from_solar(datetime(1991, 9, 29, 12, 0), "男")
r = topic_report(c2, 2016, "health")
check(r["palaces"][0]["bad"]["score"] == 4, "案例2 健康 凶應 4/4")
check(r["verdict"] == V["凶≥3且凶>吉"], f"案例2 健康結論 {r['verdict']}")
check(any(rm["star"] == "廉貞" and rm["layer"] == "流年" for rm in r["palaces"][0]["remedies"]),
      "案例2 流年廉貞化忌在流年疾厄，應附解方")

# ------------------------------------------------- 結構（多張盤 × 七主題）
ids = [t["id"] for t in DATA["topics"]]
check(len(ids) == 14 and len(set(ids)) == 14, "應有十四個主題（0.27.0 新增七個）")
for t in DATA["topics"]:
    for f in t["factors"]:
        check(f["kind"] in ("吉", "凶", "中") and f["items"], f"{t['title']} 要素 {f['label']}")
for s in ("太陽", "太陰", "廉貞", "巨門", "天機", "文曲", "天同", "天相", "文昌", "武曲", "貪狼"):
    check(s in DATA["remedies"], f"缺 {s} 化忌解方")

charts = [chart_from_solar(datetime(*a), g) for a, g in [
    ((1990, 7, 12, 4, 56), "男"), ((1983, 6, 14, 16, 19), "女"), ((1992, 4, 6, 7, 34), "男"),
    ((1964, 10, 11, 6, 0), "男"), ((2001, 2, 13, 18, 40), "女")]]
for c in charts:
    for year in (c.lunar.year + 30, c.lunar.year + 45):
        ov = overlay(c, year)
        for tid in ids:
            r = topic_report(c, year, tid, DATA)
            t = next(x for x in DATA["topics"] if x["id"] == tid)
            tag = f"{c.birth_solar} {year} {r['title']}"
            check([p["name"] for p in r["palaces"]] == t["palaces"], f"{tag} 宮位")
            for p in r["palaces"]:
                check([s["layer"] for s in p["steps"]] == list(STEPS), f"{tag} 三步驟順序")
                names = {"流年": ov.annual.names, "大限": ov.decade.names,
                         "本命": {q.index: q.name for q in c.palaces}}
                for s in p["steps"]:
                    check(names[s["layer"]][s["index"]] == p["name"], f"{tag} {s['layer']}宮位錯")
                    check(bool(s["main_stars"]) != bool(s["borrowed"]) or not s["borrowed"],
                          f"{tag} 有主星不應借星")
                szz = sanfang_sizheng(p["steps"][0]["index"])
                for rm in p["remedies"]:
                    check(rm["index"] in szz and rm["star"] in DATA["remedies"], f"{tag} 解方條件")
                check(p["bad"]["score"] == sum(x[1] for x in p["bad"]["rules"]), f"{tag} 分數")
            main = r["palaces"][0]
            good = main["good"]["score"] if "吉" in r["directions"] else 0
            check(r["verdict"] == verdict(good, main["bad"]["score"], DATA), f"{tag} 結論")
            check(r["directions"] == t.get("directions", ["凶", "吉"]), f"{tag} 方向")

# ------------------------------------------------- 0.29.0 時間層：大限（兩代）、流月（三代：大限→流年→流月）
for c in charts[:3]:
    year = c.lunar.year + 35
    for tid in ids:
        d = topic_report(c, year, tid, DATA, scope="大限")
        check([s["layer"] for s in d["palaces"][0]["steps"]] == ["大限", "本命"], f"{tid} 大限版步驟")
        check([r[0] for r in d["palaces"][0]["bad"]["rules"]][:3] == ["兩代論", "命踩關鍵宮位", "大限四化引動"], f"{tid} 大限版判斷式")
        check("三代" not in d["verdict"] and "這一年" not in d["verdict"], f"{tid} 大限版結論用詞")
        m = topic_report(c, year, tid, DATA, scope="流月", month=5)
        check([s["layer"] for s in m["palaces"][0]["steps"]] == ["流月", "流年", "大限", "本命"], f"{tid} 流月版步驟")
        check([r[0] for r in m["palaces"][0]["bad"]["rules"]][:3] == ["三代論", "命踩關鍵宮位", "流月四化引動"], f"{tid} 流月版判斷式")
        check(m["label"].startswith("5月"), f"{tid} 流月版標籤 {m['label']}")
        for r in (d, m):
            check(all(p["bad"]["score"] == sum(x[1] for x in p["bad"]["rules"]) for p in r["palaces"]), f"{tid} {r['scope']}分數")

print(f"{'PASS' if not FAILS else 'FAIL'}  {len(FAILS)} problems / {len(ids)} topics")
for f in FAILS[:20]:
    print(" -", f)
