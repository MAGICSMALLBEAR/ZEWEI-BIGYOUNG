"""中州派星系架構深化測試：對拍 Flutter export_star_system.dart 產出的 star_system.json。"""
from __future__ import annotations

import json
import sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from star_system import (  # noqa: E402
    evaluate_sanfang_weights,
    identify_star_system,
    scan_zhongzhou_patterns,
)
from ziwei import chart_from_solar  # noqa: E402

DATA = json.loads((Path(__file__).parent / "fixtures" / "star_system.json").read_text(encoding="utf-8"))
fails: list[str] = []


def eq(got: object, want: object, label: str) -> None:
    if got != want:
        fails.append(f"{label}：\n  got  {got}\n  want {want}")


for case_idx, case in enumerate(DATA["cases"]):
    b = case["birth"]
    dt = datetime(b[0], b[1], b[2], b[3], b[4])
    chart = chart_from_solar(dt, b[5])
    tag = f"[{case_idx}] {b[0]}-{b[1]}-{b[2]} {b[3]}:{b[4]} {b[5]}"

    # 1. 12 宮星系原型檢驗
    got_systems = [
        {
            "palace": i,
            "systemName": s["system_name"],
            "archetype": s["archetype"],
            "mainStars": s["main_stars"],
            "isBorrowed": s["is_borrowed"],
        }
        for i in range(12)
        for s in [identify_star_system(chart, i)]
    ]
    eq(got_systems, case["systems"], f"{tag} systems")

    # 2. 三方四正星情量化檢驗
    sanfang_palaces = [
        chart.ming_index,
        (chart.ming_index - 4 + 12) % 12,
        (chart.ming_index - 8 + 12) % 12,
        (chart.ming_index + 6) % 12,
    ]
    got_sanfang = [
        {
            "palace": p,
            "baiguanScore": ev["baiguan_score"],
            "shajiScore": ev["shaji_score"],
            "netScore": ev["net_score"],
            "baiguanTier": ev["baiguan_tier"],
            "structureGrade": ev["structure_grade"],
        }
        for p in sanfang_palaces
        for ev in [evaluate_sanfang_weights(chart, p)]
    ]
    eq(got_sanfang, case["sanfang"], f"{tag} sanfang")

    # 3. 中州派特殊格局檢驗
    got_patterns = [
        {
            "name": pt["name"],
            "auspicious": pt["is_auspicious"],
            "palaces": pt["palaces"],
            "stars": pt["stars"],
        }
        for pt in scan_zhongzhou_patterns(chart)
    ]
    eq(got_patterns, case["patterns"], f"{tag} patterns")

if fails:
    print(f"FAIL 中州派星系架構深化 {len(fails)} 項不一致")
    for f in fails[:10]:
        print(" ", f)
    sys.exit(1)
print(f"PASS 中州派星系架構深化 6 盤全項與 Flutter 版一致")
