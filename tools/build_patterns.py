"""把規則資料發佈到手機端：
  knowledge/patterns.json -> mobile/patterns.js（window.PATTERNS）、flutter_app/assets/patterns.json
  knowledge/topics.json   -> mobile/topics.js（window.TOPICS）、flutter_app/assets/topics.json
  knowledge/natal_topics.json -> mobile/natal_topics.js（window.NATAL_TOPICS）、assets/natal_topics.json
  knowledge/overlay_rules.json -> mobile/overlay_rules.js（window.OVERLAY_RULES）、assets/overlay_rules.json
  knowledge/jian.json、jian_practice.json、wu.json（各老師條目）合併 -> mobile/teachers.js（window.TEACHERS）、assets/teachers.json
  knowledge/wu_lectures.json -> mobile/lectures.js（window.LECTURES）、assets/lectures.json
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TARGETS = [("patterns", "PATTERNS"), ("topics", "TOPICS"), ("natal_topics", "NATAL_TOPICS"),
           ("overlay_rules", "OVERLAY_RULES"), ("classical_encyclopedia", "CLASSICAL_ENCYCLOPEDIA"),
           ("classical_texts", "CLASSICAL_TEXTS")]


def main() -> None:
    for name, var in TARGETS:
        data = json.loads((ROOT / "knowledge" / f"{name}.json").read_text(encoding="utf-8"))
        payload = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
        (ROOT / "mobile" / f"{name}.js").write_text(f"window.{var}=" + payload + ";\n", encoding="utf-8")
        (ROOT / "flutter_app" / "assets" / f"{name}.json").write_text(payload, encoding="utf-8")
        print(f"{name}: {len(data.get('patterns') or data.get('topics') or data.get('stack') or data.get('books'))} 筆 -> mobile/{name}.js、assets/{name}.json")

    # 各老師條目：有檔案才併入（wu.json 由投影片 OCR 產生；jian_practice.json 為 ch11-26 人工謄寫）
    entries = []
    for f in ("jian.json", "jian_practice.json", "wu.json"):
        path = ROOT / "knowledge" / f
        if path.exists():
            entries += json.loads(path.read_text(encoding="utf-8"))["entries"]
    payload = json.dumps({"entries": entries}, ensure_ascii=False, separators=(",", ":"))
    (ROOT / "mobile" / "teachers.js").write_text("window.TEACHERS=" + payload + ";\n", encoding="utf-8")
    (ROOT / "flutter_app" / "assets" / "teachers.json").write_text(payload, encoding="utf-8")
    print(f"teachers: {len(entries)} 條 -> mobile/teachers.js、assets/teachers.json")

    # 吳明光第 12–28 節課程大綱（tools/extract_wu_lectures.py 產生）
    lec = ROOT / "knowledge" / "wu_lectures.json"
    if lec.exists():
        data = json.loads(lec.read_text(encoding="utf-8"))
        payload = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
        (ROOT / "mobile" / "lectures.js").write_text("window.LECTURES=" + payload + ";\n", encoding="utf-8")
        (ROOT / "flutter_app" / "assets" / "lectures.json").write_text(payload, encoding="utf-8")
        print(f"lectures: {len(data['episodes'])} 集 -> mobile/lectures.js、assets/lectures.json")


if __name__ == "__main__":
    main()
