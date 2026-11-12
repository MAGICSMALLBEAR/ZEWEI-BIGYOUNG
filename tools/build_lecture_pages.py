"""把講義逐頁 OCR 文字打包成 App 資產，供宮位詳情的「看講義」連結使用。

來源（皆已在版控）：
    ocr/簡少年_pages.json                       簡少年 ch1-6、ch7-8、ch9-10、ch11-26
    ocr/txt/紫微斗数课程讲义{入门,初阶,进阶}班/pNNN.txt   大耕 入門班、初階班、進階班
輸出（內容相同）：
    flutter_app/assets/lecture_pages.json
    mobile/lecture_pages.json（PWA 第一次點「講義 pN」時才下載）
    {"meta": {...}, "books": {"ch9-10": {"teacher": "簡少年", "pages": {"104": "…", …}}, "入門班": {…}}}

書名鍵與 teachers.json／kb.json／patterns.json 的 source.book 相同。
大耕講義的 OCR 每個字之間有空格，這裡去掉中文字旁的空格。

用法：python tools/build_lecture_pages.py
"""
from __future__ import annotations

import json
import re
import sys
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "flutter_app" / "assets" / "lecture_pages.json"
OUT_PWA = ROOT / "mobile" / "lecture_pages.json"

DAGENG = {"入門班": "入门班", "初階班": "初阶班", "進階班": "进阶班"}

# 中文字（含全形標點）旁的空白：OCR 把每個字分開了
_CJK = r"[⺀-鿿豈-﫿＀-￯　-〿]"
_GAP = re.compile(rf"(?<={_CJK})[ \t]+|[ \t]+(?={_CJK})")


def clean(text: str) -> str:
    text = text.replace("﻿", "")
    lines = [_GAP.sub("", line).strip() for line in text.splitlines()]
    return "\n".join(line for line in lines if line)


def main() -> int:
    books: dict[str, dict] = {}

    jian = json.loads((ROOT / "ocr" / "簡少年_pages.json").read_text(encoding="utf-8"))
    for book, pages in jian.items():
        books[book] = {"teacher": "簡少年", "pages": {
            str(p["p"]): clean(p["text"]) for p in pages if clean(p["text"])}}

    for book, folder in DAGENG.items():
        d = ROOT / "ocr" / "txt" / f"紫微斗数课程讲义{folder}"
        pages = {}
        for f in sorted(d.glob("p*.txt")):
            t = clean(f.read_text(encoding="utf-8"))
            if t:
                pages[str(int(f.stem[1:]))] = t
        books[book] = {"teacher": "大耕", "pages": pages}

    data = {
        "meta": {
            "built": date.today().isoformat(),
            "note": "講義逐頁 OCR 文字（私人自用）。由 tools/build_lecture_pages.py 產生，勿手改。",
            "counts": {b: len(v["pages"]) for b, v in books.items()},
        },
        "books": books,
    }
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    OUT.write_text(text, encoding="utf-8")
    OUT_PWA.write_text(text, encoding="utf-8")

    # 檢查：教材條目引用到的頁都找得到
    assets = ROOT / "flutter_app" / "assets"
    refs: list[tuple[str, str, int]] = []
    for e in json.loads((assets / "teachers.json").read_text(encoding="utf-8"))["entries"]:
        s = e["source"]
        for p in s.get("pages") or ([s["page"]] if "page" in s else []):
            if "book" in s:
                refs.append(("teachers", s["book"], p))
    for e in json.loads((assets / "kb.json").read_text(encoding="utf-8"))["entries"]:
        s = e["source"]
        refs.append(("kb", s["book"], s["page"]))
    for e in json.loads((assets / "patterns.json").read_text(encoding="utf-8"))["patterns"]:
        s = e["source"]
        if "book" in s:
            refs.append(("patterns", s["book"], s["page"]))
    missing = sorted({(src, b, p) for src, b, p in refs
                      if str(p) not in books.get(b, {}).get("pages", {})})

    size = OUT.stat().st_size // 1024
    print(f"{OUT.relative_to(ROOT)}  {size} KB  " +
          "  ".join(f"{b}:{n}" for b, n in data["meta"]["counts"].items()))
    print(f"引用 {len(refs)} 處，缺頁 {len(missing)} 處")
    for m in missing[:20]:
        print("  缺", *m)
    return 0


if __name__ == "__main__":
    sys.exit(main())
