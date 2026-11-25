"""由 knowledge/board_themes.json 產生 App 與 PWA 共用的盤面配色色票。

    python tools/build_board_themes.py          # 寫出 flutter_app/lib/board_themes_data.dart、mobile/board_themes.js
    python tools/build_board_themes.py --check  # 只檢查兩份產出是否與 JSON 同步（不同步回傳 1）

四化配色攤平成 'hua.祿'、'layer.本命'、'label.大限'、'onBadge' 這類鍵。
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "knowledge" / "board_themes.json"
DART = ROOT / "flutter_app" / "lib" / "board_themes_data.dart"
JS = ROOT / "mobile" / "board_themes.js"
MODES = ("light", "dark")
HEADER = "由 tools/build_board_themes.py 從 knowledge/board_themes.json 產生，請勿手改"


def load() -> dict:
    return json.loads(SRC.read_text(encoding="utf-8"))


def flat_hua(v: dict) -> dict[str, str]:
    out: dict[str, str] = {}
    for group in ("hua", "layer", "label"):
        for k, c in v[group].items():
            out[f"{group}.{k}"] = c
    out["onBadge"] = v["onBadge"]
    return out


def _argb(c: str) -> str:
    return "0xFF" + c.lstrip("#").upper()


def dart(data: dict) -> str:
    q = lambda s: "'" + s + "'"  # noqa: E731
    lines = [f"// {HEADER}", "// ignore_for_file: lines_longer_than_80_chars", ""]
    lines.append("/// 盤面主題名稱（順序即設定頁的排列）")
    lines.append("const boardThemeNames = <String, String>{")
    lines += [f"  {q(k)}: {q(t['name'])}," for k, t in data["themes"].items()]
    lines += ["};", "", "/// 主題預設的四化配色", "const boardThemeHua = <String, String>{"]
    lines += [f"  {q(k)}: {q(t['hua'])}," for k, t in data["themes"].items()]
    lines += ["};", "", "/// 主題色票：主題 → light／dark → 角色 → ARGB", "const boardThemeColors = <String, Map<String, Map<String, int>>>{"]
    for k, t in data["themes"].items():
        lines.append(f"  {q(k)}: {{")
        for m in MODES:
            body = ", ".join(f"{q(r)}: {_argb(c)}" for r, c in t[m].items())
            lines.append(f"    {q(m)}: {{{body}}},")
        lines.append("  },")
    lines += ["};", "", "/// 四化配色名稱", "const huaSchemeNames = <String, String>{"]
    lines += [f"  {q(k)}: {q(h['name'])}," for k, h in data["hua"].items()]
    lines += ["};", "", "/// 四化配色：配色 → light／dark → 'hua.祿'、'layer.本命'、'label.大限'、'onBadge' → ARGB",
              "const huaSchemeColors = <String, Map<String, Map<String, int>>>{"]
    for k, h in data["hua"].items():
        lines.append(f"  {q(k)}: {{")
        for m in MODES:
            body = ", ".join(f"{q(r)}: {_argb(c)}" for r, c in flat_hua(h[m]).items())
            lines.append(f"    {q(m)}: {{{body}}},")
        lines.append("  },")
    lines.append("};")
    return "\r\n".join(lines) + "\r\n"


def js(data: dict) -> str:
    themes = {k: {m: t[m] for m in MODES} for k, t in data["themes"].items()}
    hua = {k: {m: flat_hua(h[m]) for m in MODES} for k, h in data["hua"].items()}
    payload = {
        "THEME_NAMES": {k: t["name"] for k, t in data["themes"].items()},
        "THEME_HUA": {k: t["hua"] for k, t in data["themes"].items()},
        "THEME_COLORS": themes,
        "HUA_NAMES": {k: h["name"] for k, h in data["hua"].items()},
        "HUA_COLORS": hua,
    }
    body = json.dumps(payload, ensure_ascii=False, indent=1)
    return (f"// mobile/board_themes.js - {HEADER}\n"
            "(function (root, factory) {\n"
            "  if (typeof module === 'object' && module.exports) module.exports = factory();\n"
            "  else root.ZiweiBoardThemes = factory();\n"
            "})(typeof self !== 'undefined' ? self : this, function () {\n"
            f"  return {body};\n"
            "});\n")


def main() -> int:
    data = load()
    outs = {DART: dart(data), JS: js(data)}
    if "--check" in sys.argv:
        stale = [p.name for p, s in outs.items() if not p.exists() or p.read_bytes() != s.encode("utf-8")]
        if stale:
            print("過期：" + "、".join(stale) + "（執行 python tools/build_board_themes.py）")
            return 1
        print("board_themes：產出與 JSON 同步")
        return 0
    for p, s in outs.items():
        p.write_bytes(s.encode("utf-8"))
        print(f"寫出 {p.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
