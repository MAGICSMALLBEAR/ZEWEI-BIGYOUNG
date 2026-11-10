"""命主、身主、十二神：與 Flutter 版（fixtures/gods.json）及 iztro（fixtures/iztro_gods.json）對跑。

用法：python test_gods.py
"""
from __future__ import annotations

import json
import sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from shensha import (MING_ZHU, SHEN_ZHU, TWELVE_GOD_GROUPS, jiangqian_of, ming_zhu,  # noqa: E402
                     shen_zhu, suiqian_of, twelve_gods_of)
from palace_tools import LAIYIN_MEANING, laiyin_index, self_hua_of  # noqa: E402
from ziwei import chart_from_solar  # noqa: E402

FIX = Path(__file__).parent / "fixtures"
DATA = json.loads((FIX / "gods.json").read_text(encoding="utf-8"))
IZ = json.loads((FIX / "iztro_gods.json").read_text(encoding="utf-8"))
fails: list[str] = []
n = 0


def check(ok: bool, msg: str) -> None:
    global n
    n += 1
    if not ok:
        fails.append(msg)


def chart(b: list, leap: str):
    return chart_from_solar(datetime(b[0], b[1], b[2], b[3], b[4]), b[5], leap=leap)


check(TWELVE_GOD_GROUPS == DATA["groups"], "十二神名稱、說明與 Flutter 版不一致")
check(LAIYIN_MEANING == DATA["laiyinMeaning"], "來因宮白話不一致")
check(MING_ZHU == DATA["mingZhu"] and SHEN_ZHU == DATA["shenZhu"], "命主／身主表不一致")
for z in range(12):
    f = DATA["flow"][str(z)]
    check(suiqian_of(z) == f["suiqian"] and jiangqian_of(z) == f["jiangqian"], f"流年歲前／將前 {z} 不符")
for e in DATA["charts"]:
    c = chart(e["in"], e["leap"])
    tag = f"{e['in']} {e['leap']}"
    check(ming_zhu(c) == e["ming"] and shen_zhu(c) == e["shen"], f"{tag} 命主身主不符")
    check(twelve_gods_of(c) == e["gods"], f"{tag} 十二神不符")
    check(laiyin_index(c) == e["laiyin"], f"{tag} 來因宮不符")
    b = e["in"]
    for geng, exp in e["selfHua"].items():
        cg = chart_from_solar(datetime(b[0], b[1], b[2], b[3], b[4]), b[5], leap=e["leap"], geng=geng)
        check([list(x) for x in self_hua_of(cg)] == exp, f"{tag} {geng} 向心／離心自化不符")
for e in IZ["charts"]:
    c = chart(e["in"], "月中")  # iztro 閏月採「月中」
    check(ming_zhu(c) == e["ming"] and shen_zhu(c) == e["shen"], f"iztro {e['in']} 命主身主不符")
    check(twelve_gods_of(c) == e["gods"], f"iztro {e['in']} 十二神不符")

if fails:
    print(f"FAIL {len(fails)} / {n}")
    for f in fails[:20]:
        print("  ", f)
    sys.exit(1)
print(f"PASS 命主身主／十二神／來因宮／向心離心自化 {n} 項與 Flutter 版、iztro 一致")
