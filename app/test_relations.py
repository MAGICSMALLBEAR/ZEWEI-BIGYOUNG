"""宮位四面（三方四正・三合拱・夾宮・暗合）測試：簡少年 ch11-1 範例盤＋規則不變式。"""
from __future__ import annotations

import sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from periods import overlay  # noqa: E402
from relations import palace_relations, relation_layers  # noqa: E402
from ziwei import LIUHE, chart_from_solar, flanking  # noqa: E402

fails: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        fails.append(msg)


# 簡少年 ch11 p9 範例盤：1983-06-14 16:19 男，命宮在戌（天同），對宮辰巨門化權
ch = chart_from_solar(datetime(1983, 6, 14, 16, 19), "男")
r = palace_relations(ch, ch.ming_index)
check(r["index"] == 10 and r["layers"] == ["本命"], "命宮在戌、只有本命層")
check([x["role"] for x in r["szz"]] == ["本宮", "對宮", "三方", "三方"], "三方四正順序")
check([x["index"] for x in r["szz"]] == [10, 4, 2, 6], "三方四正宮位")
check([x["weight"] for x in r["szz"]] == [1.0, 1.0, 0.5, 0.5], "權重：本宮對宮 100%、三方 50%")
check(r["szz"][1]["hua"] == [["本命", "巨門", "權"]], "對宮巨門化權")
check(r["szz"][2]["hua"] == [["本命", "太陰", "科"]], "三方官祿太陰化科")
check(r["flank"] == {"index": [9, 11], "pairs": []}, "左右兩宮沒有成對的星，夾宮不起作用")
check(r["anhe"]["index"] == 3 and r["anhe"]["hua"] == [["本命", "貪狼", "忌"]], "暗合卯宮貪狼化忌（暗忌）")
check(r["gong"] == [["煞忌沖", "凶", [["鈴星", 6]]]], "三方財帛鈴星沖")
check(r["tally"] == {"祿": 0.0, "權": 1.0, "科": 0.5, "忌": 1.0, "吉": 1.0, "煞": 0.5},
      f"加權 {r['tally']}")

# 疊 2026 大限、流年
ov = overlay(ch, 2026)
r2 = palace_relations(ch, ch.ming_index, relation_layers(ch, ov))
check(r2["layers"] == ["本命", "大限", "流年"], "三層")
check(r2["szz"][0]["hua"] == [["流年", "天同", "祿"]], "流年天同化祿入命")
check(["魁鉞夾", "吉", ["年魁", "年鉞"], True] in r2["flank"]["pairs"], "流魁流鉞夾命")
check(any(g[0] == "三奇拱（流年）" for g in r2["gong"]), "流年祿權科拱命")
check(any(g[0] == "昌曲拱" for g in r2["gong"]), "文昌與流曲拱命")
check(r2["anhe"]["hua"] == [["本命", "貪狼", "忌"], ["大限", "貪狼", "祿"]], "暗合宮兩層四化")
check(r2["anhe"]["combos"] == [["明祿暗祿", "吉"], ["明祿暗忌", "凶"]], f"明暗 {r2['anhe']['combos']}")

# 不變式（多張盤）
for y in (1962, 1975, 1988, 1990, 2001, 2014):
    for m in (2, 6, 11):
        for h in (0, 5, 11, 18, 23):
            c = chart_from_solar(datetime(y, m, 13, h, 20), "男" if y % 2 else "女")
            ly = relation_layers(c, overlay(c, y + 36))
            for i in range(12):
                rr = palace_relations(c, i, ly)
                tag = f"{y}-{m} {h}時 宮{i}"
                check(rr["anhe"]["index"] == LIUHE[i], f"{tag} 暗合宮")
                check(rr["flank"]["index"] == list(flanking(i)), f"{tag} 夾宮")
                # 祿存宮一定被本命羊陀夾；本宮見忌稱羊陀夾忌，無忌無煞則不成立
                if "祿存" in c.palaces[i].stars:
                    yt = [p for p in rr["flank"]["pairs"] if p[2] == ["擎羊", "陀羅"]]
                    check(len(yt) == 1, f"{tag} 祿存宮應有羊陀夾")
                    if yt:
                        ji = any(x[2] == "忌" for x in rr["szz"][0]["hua"])
                        bad = ji or bool(rr["szz"][0]["bad"])
                        check(yt[0][3] == bad and (yt[0][0] == "羊陀夾忌") == ji, f"{tag} 羊陀夾成立條件 {yt}")
                # 夾宮四化：兩邊都要有
                for name, kind, pair, ok in rr["flank"]["pairs"]:
                    if "化" in pair[0]:
                        check(kind == ("凶" if "忌" in name else "吉"), f"{tag} {name} 吉凶")
                for x in rr["szz"]:
                    check(all(h[0] in rr["layers"] for h in x["hua"]), f"{tag} 層名")

print(f"relations: {'FAIL ' + str(len(fails)) if fails else 'ok'}")
for f in fails[:20]:
    print("FAIL", f)
sys.exit(1 if fails else 0)
