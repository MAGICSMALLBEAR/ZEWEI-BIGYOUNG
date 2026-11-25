"""盤面配色色票檢查：角色齊全、App／PWA 產出同步、文字對比（WCAG 相對亮度）。

門檻：主星、宮名、中宮文字 4.5；其他星曜與次要文字 3.0（盤面字小但多為粗體）；
選取、三方、夾宮底色上的主星 4.5、吉煞星 3.0；四化徽章上的字 3.0；運限宮名對宮格底 3.0。
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import build_board_themes as bbt  # noqa: E402

fails: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        fails.append(msg)


def lum(c: str) -> float:
    def ch(v: int) -> float:
        s = v / 255
        return s / 12.92 if s <= 0.03928 else ((s + 0.055) / 1.055) ** 2.4
    r, g, b = (int(c.lstrip("#")[i:i + 2], 16) for i in (0, 2, 4))
    return 0.2126 * ch(r) + 0.7152 * ch(g) + 0.0722 * ch(b)


def ratio(a: str, b: str) -> float:
    x, y = sorted((lum(a), lum(b)), reverse=True)
    return (x + 0.05) / (y + 0.05)


data = bbt.load()
roles = list(data["meta"]["roles"])
for k, t in data["themes"].items():
    check(t["hua"] in data["hua"], f"{k} 的四化配色 {t['hua']} 不存在")
    for m in bbt.MODES:
        v = t[m]
        check(sorted(v) == sorted(roles), f"{k}/{m} 角色不齊：{sorted(set(roles) ^ set(v))}")
        if sorted(v) != sorted(roles):
            continue
        for bg in ("tile", "center"):
            for r in ("main", "palaceName", "text"):
                if bg == "center" and r != "text":
                    continue
                check(ratio(v[r], v[bg]) >= 4.5, f"{k}/{m} {r} 對 {bg} 對比 {ratio(v[r], v[bg]):.2f} < 4.5")
        for r in ("good", "bad", "minor", "ganZhi", "muted", "shensha", "gods"):
            check(ratio(v[r], v["tile"]) >= 3.0, f"{k}/{m} {r} 對宮格 {ratio(v[r], v['tile']):.2f} < 3")
        for hl in ("selfBg", "szzBg", "flankBg"):
            check(ratio(v["main"], v[hl]) >= 4.5, f"{k}/{m} 主星對 {hl} {ratio(v['main'], v[hl]):.2f} < 4.5")
            for r in ("good", "bad"):
                check(ratio(v[r], v[hl]) >= 3.0, f"{k}/{m} {r} 對 {hl} {ratio(v[r], v[hl]):.2f} < 3")
        check(ratio(v["selfRing"], v["tile"]) >= 2.0, f"{k}/{m} 選取框太淡")
        check(ratio(v["anheRing"], v["tile"]) >= 2.0, f"{k}/{m} 暗合框太淡")

hua_keys = None
for k, h in data["hua"].items():
    for m in bbt.MODES:
        f = bbt.flat_hua(h[m])
        hua_keys = hua_keys or sorted(f)
        check(sorted(f) == hua_keys, f"四化配色 {k}/{m} 角色不齊")
        for r, c in f.items():
            if r.startswith(("hua.", "layer.")):
                check(ratio(f["onBadge"], c) >= 3.0, f"四化 {k}/{m} {r} 徽章字對比 {ratio(f['onBadge'], c):.2f} < 3")
        for tk, t in data["themes"].items():
            for r, c in f.items():
                if r.startswith("label."):
                    check(ratio(c, t[m]["tile"]) >= 3.0,
                          f"四化 {k}/{m} {r} 在 {tk} 宮格上 {ratio(c, t[m]['tile']):.2f} < 3")

# App／PWA 產出與 JSON 同步
for p, s in ((bbt.DART, bbt.dart(data)), (bbt.JS, bbt.js(data))):
    check(p.exists() and p.read_bytes() == s.encode("utf-8"), f"{p.name} 過期，執行 python tools/build_board_themes.py")

print(f"board_themes: {'FAIL ' + str(len(fails)) if fails else 'ok'}（{len(data['themes'])} 主題 × 2、{len(data['hua'])} 四化配色）")
for x in fails[:40]:
    print("FAIL", x)
sys.exit(1 if fails else 0)
