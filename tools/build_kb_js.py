"""把知識庫轉成瀏覽器可直接載入的 kb.js（window.KB），並複製一份給 App（flutter_app/assets/kb.json）。"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "knowledge" / "base.json"
OUT = ROOT / "mobile" / "kb.js"
APP = ROOT / "flutter_app" / "assets" / "kb.json"


def main() -> None:
    data = json.loads(SRC.read_text(encoding="utf-8"))
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    OUT.write_text("window.KB=" + payload + ";\n", encoding="utf-8")
    print(f"{OUT}  ({OUT.stat().st_size / 1024:.0f} KB, {len(data['entries'])} 條)")
    APP.write_bytes(SRC.read_bytes())
    print(f"{APP}  （與 base.json 相同）")


if __name__ == "__main__":
    main()
