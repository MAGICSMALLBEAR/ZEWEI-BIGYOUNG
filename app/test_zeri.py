"""擇日：與 Flutter 版對跑（fixtures/zeri.json 由 flutter_app/tool/export_zeri.dart 產生）。

用法：python test_zeri.py
"""
from __future__ import annotations

import json
import sys
from datetime import date, datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from zeri import EVENTS, hour_text, zeri_best, zeri_range  # noqa: E402
from ziwei import chart_from_solar  # noqa: E402

DATA = json.loads((Path(__file__).parent / "fixtures" / "zeri.json").read_text(encoding="utf-8"))
fails: list[str] = []
n = 0


def check(ok: bool, msg: str) -> None:
    global n
    n += 1
    if not ok:
        fails.append(msg)


check(EVENTS == DATA["events"], "事項清單與 Flutter 版不一致")
check([hour_text(z) for z in range(12)] == DATA["hourText"], "時辰文字不一致")
for cs in DATA["cases"]:
    y, m, d, h, mi, g = cs["input"]
    sc = cs["school"]
    c = chart_from_solar(datetime(y, m, d, h, mi), g, sc["lateZi"] == "隔日", geng=sc["geng"], leap=sc["leap"])
    ry, rm, rd, span = cs["range"]
    days = zeri_range(c, cs["event"], date(ry, rm, rd), span)
    tag = f"{cs['input']} {sc['geng']} {cs['event']} {ry}-{rm}"
    for x, exp in zip(days, cs["days"]):
        got = [x.date_text, x.period.label, x.score, x.grade, x.reasons,
               [[hh.hour_zhi, hh.score] for hh in x.hours], [hh.reasons for hh in x.best_hours]]
        for f, (a, b) in enumerate(zip(got, exp)):
            check(a == b, f"{tag} {exp[0]} 欄位 {f}：{a} ≠ {b}")
    check([x.date_text for x in zeri_best(days)] == cs["best"], f"{tag} 最佳日不符")

if fails:
    print(f"FAIL {len(fails)} / {n}")
    for f in fails[:20]:
        print("  ", f)
    sys.exit(1)
print(f"PASS 擇日 {n} 項與 Flutter 版一致（{len(DATA['cases'])} 組）")
