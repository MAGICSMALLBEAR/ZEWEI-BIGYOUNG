"""時間尺度疊併測試：大耕進階班 p9 範例（流年財帛貪狼對宮武曲，疊大限官祿、本命夫妻）＋規則不變式。"""
from __future__ import annotations

import sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from time_stack import SCALES, WINDOWS, flow_kind, stack_periods, time_stack  # noqa: E402
from ziwei import chart_from_solar, opposite  # noqa: E402

fails: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        fails.append(msg)


# 進階班 p9：流年財帛宮貪狼對宮武曲，疊大限官祿宮、本命夫妻宮（1960-01-15 13:00 男，2028 年，辰宮）
ch = chart_from_solar(datetime(1960, 1, 15, 13, 0), "男")
ps = stack_periods(ch, 2028)
r = time_stack(ch, "流年", ps)
c = r["cells"][4]
check(r["window"] == ["本命", "大限", "流年"] and r["missing"] == [], "流年尺度三張盤")
check(c["names"] == ["夫妻", "官祿", "財帛"], f"辰宮疊併 {c['names']}")
check(c["stars"] == ["貪狼"] and "武曲" in ch.palaces[opposite(4)].stars, "貪狼對宮武曲")
check(c["small"] == ps["小限"].names[4], "流年尺度附小限宮名")

# 缺層：沒有選流月時，流月以下的尺度列出缺的層
r2 = time_stack(ch, "流日", ps)
check(r2["missing"] == ["流月", "流日"] and r2["window"] == ["流年"], f"缺層 {r2['missing']}")
check(WINDOWS["大限"] == ("本命", "大限"), "大限尺度只有兩張盤")

# 不變式（多張盤、五種尺度）
for y in (1962, 1975, 1988, 2001):
    for m in (2, 6, 11):
        for h in (0, 5, 11, 18):
            chart = chart_from_solar(datetime(y, m, 13, h, 20), "男" if y % 2 else "女")
            periods = stack_periods(chart, y + 36, m, (h % 28) + 1, h // 2)
            for sc in SCALES:
                res = time_stack(chart, sc, periods)
                tag = f"{y}-{m} {h}時 {sc}"
                check(res["window"] == list(WINDOWS[sc]), f"{tag} 視窗")
                check(sorted(res["highlights"]) == sorted(
                    x["index"] for x in res["cells"] if x["layers"][-1]["bad"] or x["layers"][-1]["good"]), f"{tag} 重點")
                for x in res["cells"]:
                    top = x["layers"][-1]
                    rev = bool(top["hua"] or top["chong"] or any(flow_kind(n) in ("羊", "陀") for n in top["flow"]))
                    check(x["reverse"] == rev, f"{tag} 逆反定義")
                    for k, key in (("凶", "bad"), ("吉", "good")):
                        lower = any(l[key] for l in x["layers"][:-1])
                        check((k in x["weak"]) == bool(top[key] and not lower), f"{tag} 影響較小定義")
                    # 視窗不含本命時不算生年四化與本命煞
                    if "本命" not in res["window"]:
                        check(all(l["layer"] != "本命" for l in x["layers"]), f"{tag} 視窗外的層")
                    check((sc == "流年") == (x["small"] is not None), f"{tag} 小限只在流年尺度")

print(f"time_stack: {'FAIL ' + str(len(fails)) if fails else 'ok'}")
for f in fails[:20]:
    print("FAIL", f)
sys.exit(1 if fails else 0)
