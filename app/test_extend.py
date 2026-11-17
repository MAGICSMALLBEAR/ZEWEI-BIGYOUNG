"""2026-11-17 四項擴充：年代 1600–2600、第 3–12 胎手動立極、童限算法切換——與 Flutter 版對跑。

對照資料 fixtures/extend.json 由 flutter_app/tool/export_extend.dart 產生。
用法：python test_extend.py
"""
from __future__ import annotations

import json
import sys
from datetime import datetime
from pathlib import Path

from periods import solar_from_lunar, tongxian_of
from ziwei import GAN, ZHI, chart_from_solar

DATA = json.loads((Path(__file__).parent / "fixtures" / "extend.json").read_text(encoding="utf-8"))
fails: list[str] = []
total = 0


def check(ok: bool, msg: str) -> None:
    global total
    total += 1
    if not ok:
        fails.append(msg)


def make_chart(inp, school=None, twin=1):
    y, m, d, h, mi, g = inp
    s = school or {}
    return chart_from_solar(
        datetime(y, m, d, h, mi), g, s.get("lateZi", "隔日") == "隔日",
        geng=s.get("geng", "陽武同相"), leap=s.get("leap", "月中"), twin_order=twin,
        xiaoxian=s.get("xiaoxian", "男順女逆"), chart_mode=s.get("chartMode", "天盤"),
        childhood=s.get("childhood", "全書童限"), multiple_birth_palace=s.get("multipleBirthPalace", "命宮"),
    )


def compare_chart(c, e, tag: str) -> None:
    got = {
        "lunar": [c.lunar.year, c.lunar.month, c.lunar.day, c.lunar.is_leap],
        "month": c.month,
        "year_gz": GAN[c.year_gan] + ZHI[c.year_zhi],
        "ming": c.ming_index,
        "shen": c.shen_index,
        "bureau": c.bureau,
        "ziwei": c.ziwei_index,
    }
    for k, v in got.items():
        check(v == e[k], f"{tag} {k}: {v} ≠ {e[k]}")
    for i, p in enumerate(c.palaces):
        x = e["palaces"][i]
        check(p.name == x["name"] and p.gan == x["gan"], f"{tag} 宮{i} 宮名／宮干 {p.name}{p.gan} ≠ {x['name']}{x['gan']}")
        check(sorted(p.stars) == x["stars"], f"{tag} 宮{i} 星曜不符")
        check(p.sihua == x["sihua"], f"{tag} 宮{i} 四化不符")
        check(p.brightness == x["brightness"], f"{tag} 宮{i} 亮度不符")
        check((list(p.decade) if p.decade else None) == x["decade"], f"{tag} 宮{i} 大限不符")


def period_json(p):
    # Python 的 sihua 是 星→化；Flutter 是 化→星
    return {"label": p.label, "gan": p.gan, "zhi": p.zhi, "ming": p.ming_index,
            "sihua": {mk: star for star, mk in p.sihua.items()}, "stars": p.stars}


for case in DATA["charts"]:
    compare_chart(make_chart(case["input"]), case["chart"], f"年代 {case['input']}")

for t in DATA["lunarToSolar"]:
    y, m, d, leap = t["lunar"]
    s = solar_from_lunar(y, m, d, leap=leap)
    check([s.year, s.month, s.day] == t["solar"], f"農曆 {t['lunar']} → {s} ≠ {t['solar']}")

for case in DATA["multiples"]:
    sc = case["school"]
    compare_chart(make_chart(case["input"], sc, case["twin"]), case["chart"],
                  f"第 {case['twin']} 胎 {sc['multipleBirthPalace']} {sc['chartMode']} {case['input']}")

for case in DATA["childhood"]:
    c = make_chart(case["input"], case["school"])
    for age, e in enumerate(case["periods"]):
        p = tongxian_of(c, age)
        tag = f"童限 {case['school']['childhood']}／{case['school']['xiaoxian']} {case['input']} 虛歲{age}"
        if e is None:
            check(p is None, tag + " 應為 None")
        else:
            check(p is not None and period_json(p) == e, f"{tag}：{p and period_json(p)} ≠ {e}")

# 超出範圍、錯誤胎次要拒絕
for bad, what in [((datetime(1599, 12, 31, 12), 1), "1599 年"), ((datetime(2601, 1, 1, 12), 1), "2601 年"),
                  ((datetime(1990, 7, 12, 4, 56), 13), "胎次 13"), ((datetime(1990, 7, 12, 4, 56), 0), "胎次 0")]:
    try:
        chart_from_solar(bad[0], "男", twin_order=bad[1])
        check(False, what + " 應拒絕")
    except ValueError:
        check(True, "")

if fails:
    print(f"FAIL {len(fails)} / {total}")
    for f in fails[:20]:
        print("  ", f)
    sys.exit(1)
print(f"PASS 四項擴充 {total} 項（年代 {len(DATA['charts'])} 盤、農曆換算 {len(DATA['lunarToSolar'])}、"
      f"多胞胎 {len(DATA['multiples'])}、童限 {len(DATA['childhood'])} 組）與 Flutter 版一致")
