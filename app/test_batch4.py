"""第四批進階功能測試：合盤交叉飛星、擇日避沖與連動流年大限。"""
from __future__ import annotations

from datetime import date, datetime

import synastry as SY
import zeri as ZR
from ziwei import chart_from_solar

me_dt = datetime(1990, 7, 12, 4, 56)
ot_dt = datetime(1992, 3, 18, 14, 20)
me = chart_from_solar(me_dt, "男")
other = chart_from_solar(ot_dt, "女")

deep = SY.synastry_deep(me, me_dt, other, ot_dt, target_year=2026)
assert len(deep["a_to_b"]) == 6
assert len(deep["b_to_a"]) == 6
assert all(
    any(it["hua"] == "忌" and it["clash_palace"] for it in row["items"] if it["to_palace"])
    for row in deep["a_to_b"]
)
assert deep["star_match"]["me_stars"]
assert deep["decade_sync"]["year"] == 2026
assert 20 <= deep["composite_score"] <= 99

# 擇日：預設與進階模式比較，進階模式應可納入避沖／合日與大限流年連動
days_plain = ZR.zeri_range(me, "contract", date(2026, 11, 10), 15)
days_adv = ZR.zeri_range(me, "contract", date(2026, 11, 10), 15, advanced=True)
assert len(days_plain) == len(days_adv) == 15
assert any(
    any(k in r for r in d.reasons for k in ("避沖", "合太歲", "三合日", "日柱六合", "連動", "警示"))
    for d in days_adv
)
assert all(
    not any(k in r for r in d.reasons for k in ("避沖", "合太歲", "三合日", "日柱六合", "連動", "警示"))
    for d in days_plain
)

print(
    f"PASS  batch4_py  score={deep['composite_score']} "
    f"meDec={deep['decade_sync']['me']['palace']} "
    f"otDec={deep['decade_sync']['other']['palace']} "
    f"zeri_adv0={days_adv[0].score}"
)
