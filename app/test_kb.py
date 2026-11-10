"""知識庫驗證：382 條完整性、覆蓋率，以及「命盤 → 條目」不漏接。"""
from __future__ import annotations

from datetime import datetime

import kb
from periods import anhe_pairs, overlay
from ziwei import MAIN_STARS, chart_from_solar

FAILS: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        FAILS.append(msg)


data = kb.load()
entries = data["entries"]

# --- 1. 數量與結構 -----------------------------------------------------
check(len(entries) == 304, f"應為 304 條，實得 {len(entries)}")
counts = kb.stats()
expect = {"star_palace": 216, "combo": 56, "star_nature": 14,
          "palace": 12, "sihua": 4, "concept": 2}
check(counts == expect, f"條目組成不符：{counts}")
ids = [e["id"] for e in entries]
check(len(ids) == len(set(ids)), "id 有重複")

for e in entries:
    check(bool(e.get("summary")), f"{e['id']} 沒有內容")
    check(e["summary"].endswith(("。", "！", "？")), f"{e['id']} 缺句末標點")
    check("source" in e and "page" in e["source"], f"{e['id']} 缺來源頁碼")

# --- 2. 覆蓋率 --------------------------------------------------------
STARS = ["紫微", "天機", "太陽", "武曲", "天同", "廉貞", "天府", "太陰",
         "貪狼", "巨門", "天相", "天梁", "七殺", "破軍"]
SHA = ["擎羊", "陀羅", "火星", "鈴星"]
PALACES = ["命宮", "兄弟宮", "夫妻宮", "子女宮", "財帛宮", "疾厄宮",
           "遷移宮", "僕役宮", "官祿宮", "田宅宮", "福德宮", "父母宮"]
for s in STARS:
    check(kb.star_nature(s) is not None, f"缺星性：{s}")
    for p in PALACES:
        check(kb.star_palace(s, p) is not None, f"缺條目：{s}×{p}")
for s in SHA:
    for p in PALACES:
        e = kb.star_palace(s, p)
        check(e is not None and e.get("category") == "aux", f"缺四煞：{s}×{p}")
for p in PALACES:
    check(kb.palace_meaning(p) is not None, f"缺宮位：{p}")
for n in ("化祿", "化權", "化科", "化忌"):
    check(kb.sihua(n) is not None, f"缺四化：{n}")

combos = [e for e in entries if e["type"] == "combo"]
check(len(combos) == 56, f"雙星組合應 56 條，實得 {len(combos)} 條")
for c in combos:
    check(bool(c.get("summary")), f"{c['id']} 缺摘要")
    check(isinstance(c.get("notes"), list), f"{c['id']} 缺 notes")
    check(c.get("paragraphs", 0) == len(c["notes"]) + 1,
          f"{c['id']} 段落數不符")

# --- 3. 命盤接條目 ----------------------------------------------------
cases = []
for y in (1962, 1975, 1988, 1990, 2001, 2014, 2023):
    for m in (2, 6, 11):
        for h in (0, 4, 11, 18, 23):
            cases.append((datetime(y, m, 13, h, 30), "男" if y % 2 else "女"))

for dt, gender in cases:
    chart = chart_from_solar(dt, gender)
    rows = kb.reading_for_chart(chart)
    check(len(rows) == 12, f"{dt} 應有 12 宮")
    for r in rows:
        check(r["palace_meaning"], f"{dt} {r['palace']} 沒有宮位說明")
        for s in r["stars"]:
            check(s["reading"], f"{dt} {r['palace']} {s['star']} 沒有解讀")
            if s["kind"] == "main":
                check(s["nature"], f"{dt} {s['star']} 沒有星性")
            check(s["source"]["page"] > 0, f"{dt} {s['star']} 來源頁碼異常")

# --- 4. 組合接得對不對 -------------------------------------------------
# 命宮七殺（辰）對宮廉貞天府 → 應命中「七殺獨坐對宮廉貞天府」
chart = chart_from_solar(datetime(1990, 7, 12, 4, 56), "男", leap="本月")
rows = {r["palace"]: r for r in kb.reading_for_chart(chart)}
titles = [c["title"] for c in rows["命宮"]["combos"]]
check("七殺獨坐對宮廉貞天府" in titles, f"命宮組合接錯：{titles}")
# 同宮組合：太陽＋天梁在兄弟宮
titles = [c["title"] for c in rows["兄弟"]["combos"]]
check("太陽、天梁" in titles, f"兄弟宮組合接錯：{titles}")

# --- 5. 暗合宮：六合對應 -------------------------------------------------
check(len(anhe_pairs(chart)) == 6, "暗合宮應為 6 組")
offsets = {abs(i - j) % 12 for i, j in anhe_pairs(chart)}
check(offsets <= {1, 3, 5, 7, 9, 11}, f"暗合宮地支距離異常：{offsets}")

# --- 6. 文字抽樣 -------------------------------------------------------
sample = kb.star_palace("七殺", "命宮")
check(sample and sample["summary"].startswith("為了目標能夠堅忍前行"),
      "七殺命宮文字與講義不符")
check(sample["source"]["page"] == 83, "七殺來源頁碼應為 p83")
check("帝星" in kb.star_nature("紫微")["summary"], "紫微星性未收錄")

print(f"{'PASS' if not FAILS else 'FAIL'}  {len(FAILS)} problems / "
      f"{len(entries)} entries / {len(cases)} charts")
for f in FAILS[:12]:
    print(" -", f)
