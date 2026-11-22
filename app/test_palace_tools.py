"""欽天四化／飛星進階工具測試：對拍 Flutter export_prefs.dart 產出的 prefs.json。"""
from __future__ import annotations

import json
import sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from palace_tools import (  # noqa: E402
    HUA_ORDER,
    FlyingTable,
    birth_self_reactions,
    evaluate_internal_external_matrix,
    faxiang_of,
    heluo_and_anhe_of,
    laiyin_detail,
    period_flying_from,
    rotate_taiji,
    scan_collision_radar,
    scan_special_ji_patterns,
    self_hua_chains,
)
from periods import decade_of, year_period  # noqa: E402
from ziwei import chart_from_solar  # noqa: E402

DATA = json.loads((Path(__file__).parent / "fixtures" / "prefs.json").read_text(encoding="utf-8"))
fails: list[str] = []


def eq(got: object, want: object, label: str) -> None:
    if got != want:
        fails.append(f"{label}\n  got:  {got!r}\n  want: {want!r}")


for c in DATA["table"]:
    y, m, d, h, mi, g = c["input"]
    chart = chart_from_solar(datetime(y, m, d, h, mi), g)
    t = FlyingTable(chart)
    tag = "table " + " ".join(str(x) for x in c["input"])
    eq(t.order, c["order"], tag + " order")
    eq([[ [m[1], m[2], m[3]] for m in row ] for row in t.out], c["out"], tag + " out")
    eq([[t.count(i, hua) for hua in HUA_ORDER] for i in range(12)], c["count"], tag + " count")
    eq([t.clash_count(i) for i in range(12)], c["clashCount"], tag + " clashCount")
    eq([t.birth_hua(i) for i in range(12)], c["birth"], tag + " birth")
    eq(t.most_hit("忌"), c["mostJi"], tag + " mostJi")
    eq(t.most_hit("祿"), c["mostLu"], tag + " mostLu")
    eq(t.most_clashed(), c["mostClashed"], tag + " mostClashed")
    eq(
        [[r["palace"], r["kind"], r["birth_star"], r["birth_hua"], r["self_hua"][2], r["self_hua"][1], r["self_hua"][3]]
         for r in birth_self_reactions(chart)],
        c["reactions"],
        tag + " reactions",
    )
    eq(
        [{"group": ch["group"], "items": [[s[0], s[1], s[3]] for s in ch["items"]]} for ch in self_hua_chains(chart)],
        c["chains"],
        tag + " chains",
    )
    ly = laiyin_detail(chart)
    eq(
        {
            "palace": ly["palace"],
            "opp": ly["opposite_palace"],
            "qishu": ly["qishu_palace"],
            "stars": [list(s) for s in ly["birth_stars"]],
        },
        c["laiyin"],
        tag + " laiyin",
    )
    eq(
        [
            {
                "heluo": h["heluo_partner"],
                "anhe": h["anhe_partner"],
                "heluoLinks": [list(m) for m in h["heluo_links"]],
                "anheLinks": [list(m) for m in h["anhe_links"]],
                "shared": len(h["shared_targets"]),
            }
            for h in (heluo_and_anhe_of(chart, i) for i in range(12))
        ],
        c["heluoAnhe"],
        tag + " heluoAnhe",
    )
    layers = [("本命", None), ("大限", decade_of(chart, 25)), ("流年", year_period(chart, 2025))]
    eq(
        [
            {
                "hua": pm["mark"][2],
                "target": pm["mark"][1],
                "targetRoles": [r[1] for r in pm["target_roles"]],
                "clashRoles": [r[1] for r in pm["clash_roles"]],
            }
            for pm in period_flying_from(chart, 0, layers)
        ],
        c["periodFly"],
        tag + " periodFly",
    )
    if "faxiang" in c:
        fx = faxiang_of(chart)
        eq(
            [
                {
                    "palace": x["palace"],
                    "hua": x["self_hua"][1],
                    "birthPalace": x["birth_palace"],
                    "birthStar": x["birth_star"],
                    "relType": x["relation_type"],
                }
                for x in fx
            ],
            c["faxiang"],
            tag + " faxiang",
        )
    if "specialJi" in c:
        sj = scan_special_ji_patterns(chart)
        eq(
            [
                {
                    "name": x["name"],
                    "auspicious": x["is_auspicious"],
                    "source": x["source_palace"],
                    "target": x["target_palace"],
                }
                for x in sj
            ],
            c["specialJi"],
            tag + " specialJi",
        )
    if "matrix" in c:
        m = evaluate_internal_external_matrix(chart)
        eq(
            {
                "inToIn": m["in_to_in"]["total"],
                "inToOut": m["in_to_out"]["total"],
                "outToIn": m["out_to_in"]["total"],
                "outToOut": m["out_to_out"]["total"],
                "netBenefit": m["net_benefit"],
                "lossRisk": m["loss_risk"],
                "archetype": m["archetype"],
            },
            c["matrix"],
            tag + " matrix",
        )
    if "collision" in c:
        col = scan_collision_radar(chart, decade=layers[1][1], annual=layers[2][1])
        eq(
            {
                "dangerCount": col["danger_count"],
                "auspiciousCount": col["auspicious_count"],
                "items": [
                    {
                        "kind": it["kind"],
                        "danger": it["is_danger"],
                        "palaces": it["palaces"],
                        "stars": it["stars"],
                    }
                    for it in col["items"]
                ],
            },
            c["collision"],
            tag + " collision",
        )
    if "taiji" in c:
        t = rotate_taiji(chart, (chart.ming_index - 1 + 12) % 12)
        eq(
            {
                "baseIndex": t["base_index"],
                "roleLabel": t["role_label"],
                "palaces": [
                    {
                        "index": p["index"],
                        "taijiName": p["taiji_name"],
                        "stars": p["main_stars"],
                    }
                    for p in t["palaces"]
                ],
            },
            c["taiji"],
            tag + " taiji",
        )

if fails:
    print(f"FAIL {len(fails)} 項與 Flutter 版不一致：")
    for f in fails[:8]:
        print(" ", f)
    sys.exit(1)
print(f"PASS 飛化總表與欽天飛星進階 {len(DATA['table'])} 盤全項與 Flutter 版一致")
