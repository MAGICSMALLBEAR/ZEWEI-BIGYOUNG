"""疊宮規則引擎驗證。"""
from __future__ import annotations

from datetime import datetime

import overlay_rules as orl
from periods import anhe_pairs, overlay
from ziwei import ZHI, chart_from_solar

FAILS: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        FAILS.append(msg)


chart = chart_from_solar(datetime(1990, 7, 12, 4, 56), "男", leap="本月")
rules = orl.load_rules()

# --- 規則資料本身 -----------------------------------------------------
check(len(rules["layers"]) == 4, "應有四層定義")
check(len(rules["anhe"]) == 5, "暗合示例應為 5 條")
check(all("source" in r and r["source"].get("page") for r in rules["anhe"]),
      "暗合示例缺來源")
check(all("source" in r for r in rules["stack"]), "疊宮規則缺來源")

# --- 暗合宮：六組合、五組有示例 ---------------------------------------
ov = overlay(chart, 2026)
anhe = orl.match_anhe(ov, rules)
check(len(anhe) == 6, f"暗合宮應 6 組，實得 {len(anhe)}")
check(sum(1 for a in anhe if a["reading"]) == 5, "應有 5 組暗合示例命中")
pairs = {tuple(a["pair"]) for a in anhe}
check(("命宮", "僕役宮") in pairs, f"命宮應暗合僕役宮，實得 {pairs}")
check(("夫妻宮", "疾厄宮") in pairs, "夫妻宮應暗合疾厄宮")

# --- 疊宮命中：2026 流年財帛疊本命夫妻 --------------------------------
hits = orl.match_stack(ov, rules)
check(len(hits) >= 1, "2026 應命中至少一條疊宮規則")
ids = {h.rule_id for h in hits}
check("stack.annual.caibo.natal.fuqi" in ids,
      f"應命中流年財帛×本命夫妻，實得 {ids}")
for h in hits:
    check(h.source["page"] > 0, "命中規則缺頁碼")
    check(h.layers["natal"] and h.layers["annual"], "命中規則缺層次")

# --- 運限命宮疊夫妻宮（進階班 p7、p15）：找出流年命宮落在本命夫妻宮的年份 --
love = [y for y in range(2020, 2040)
        if any(c["annual"] == "命宮" and c["natal"] == "夫妻"
               for c in (orl._cell(overlay(chart, y), i) for i in range(12)))]
check(bool(love), "2020–2039 應有流年命宮落在本命夫妻宮的年份")
for y in love:
    ids = {h.rule_id for h in orl.match_stack(overlay(chart, y), rules)}
    check("stack.annual.ming.natal.fuqi" in ids, f"{y} 應命中流年命宮×本命夫妻，實得 {ids}")
dec = overlay(chart, 2026)
dec_hit = any(c["decade"] == "命宮" and c["natal"] == "夫妻"
              for c in (orl._cell(dec, i) for i in range(12)))
check(("stack.decade.ming.natal.fuqi" in {h.rule_id for h in orl.match_stack(dec, rules)}) == dec_hit,
      "大限命宮×本命夫妻的命中應與盤面一致")

# --- 通用組句：每宮都要有 ---------------------------------------------
for idx in range(12):
    line = orl.generic_line(ov, idx)
    check("本命" in line or "「" in line, f"{ZHI[idx]} 通用組句失敗")

# --- 報告結構 ---------------------------------------------------------
text = orl.report(ov, detail=True)
for section in ("三盤定位", "疊宮規則命中", "暗合宮", "十二宮疊宮一覽"):
    check(section in text, f"報告缺段落：{section}")
check("進階班 p9" in text or "進階班 p10" in text, "報告缺來源引用")

# --- 穩定度：連續十年不得丟錯 -----------------------------------------
for year in range(2020, 2031):
    o = overlay(chart, year)
    orl.report(o, detail=True)
    hits = orl.match_stack(o, rules)
    check(all(0 <= h.index < 12 for h in hits), f"{year} 命中索引異常")

print(f"{'PASS' if not FAILS else 'FAIL'}  {len(FAILS)} problems / "
      f"{len(rules['stack'])} stack rules / {len(rules['anhe'])} anhe rules")
for f in FAILS[:10]:
    print(" -", f)
