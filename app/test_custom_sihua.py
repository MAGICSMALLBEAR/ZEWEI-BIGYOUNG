"""自訂十干四化（門派 custom_sihua）：與 Flutter 版對跑。

對照資料 app/fixtures/custom_sihua.json 由 flutter_app/tool/export_custom_sihua.dart 產生。
"""
import json
import sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from ziwei import chart_from_solar, normalize_custom_sihua, sihua_quad  # noqa: E402

DATA = json.loads((Path(__file__).parent / "fixtures" / "custom_sihua.json").read_text(encoding="utf-8"))
fails: list[str] = []
n = 0


def check(cond: bool, msg: str) -> None:
    global n
    n += 1
    if not cond:
        fails.append(msg)


for raw, want in DATA["normalize"]:
    got = normalize_custom_sihua(raw)
    check(got == want, f"正規化 {raw!r}：{got!r} ≠ {want!r}")

for c in DATA["cases"]:
    y, m, d, h, mi, g = c["input"]
    chart = chart_from_solar(datetime(y, m, d, h, mi), g, custom_sihua=c["custom"])
    tag = " ".join(map(str, c["input"])) + " " + c["custom"][:12]
    got_birth = [dict(sorted(p.sihua.items())) for p in chart.palaces]
    check(got_birth == c["birth"], f"{tag} 生年四化落宮：{got_birth} ≠ {c['birth']}")
    quads = [list(sihua_quad(gan, chart.geng, chart.wu, chart.ren, chart.gui, chart.custom_sihua)) for gan in range(10)]
    check(quads == c["quads"], f"{tag} 十干四化：{quads} ≠ {c['quads']}")

if fails:
    print(f"FAIL {len(fails)}/{n}")
    for f in fails[:10]:
        print(" -", f)
    sys.exit(1)
print(f"PASS 自訂十干四化 {n} 項與 App 一致")
