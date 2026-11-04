"""OCR 後處理：清理空白與雜訊、合併成冊、產生離線全文檢索 HTML。

用法:
    python build_corpus.py            # 產生 ocr/text/*.txt、ocr/all.txt、ocr/search.html
"""
from __future__ import annotations

import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TXT = ROOT / "ocr" / "txt"
OUT = ROOT / "ocr"

CJK = r"\u3400-\u9fff"
PUNCT = "，。、；：！？）】》」』…·"

# 少量高頻 OCR 誤字（僅限明確無爭議者）
FIXES = {
    "人門班": "入門班",
    "入門斑": "入門班",
    "紫微門數": "紫微斗數",
    "命盤": "命盤",
    "子平八字": "子平八字",
}


def clean_line(line: str) -> str:
    s = line.strip()
    if not s:
        return ""
    if re.fullmatch(r"[\d\s]+", s):          # 純頁碼
        return ""
    cjk = len(re.findall(f"[{CJK}]", s))
    dots = len(re.findall(r"[.·…]", s))
    if cjk <= 2 and dots >= 4:               # 目錄的點線雜訊
        return ""
    # 去掉中文字之間被 OCR 插入的空白
    s = re.sub(f"(?<=[{CJK}{PUNCT}])[ \t]+(?=[{CJK}{PUNCT}])", "", s)
    s = re.sub(f"(?<=[{CJK}])[ \t]+(?=[「『（])", "", s)
    s = re.sub(f"(?<=[」』）])[ \t]+(?=[{CJK}])", "", s)
    # 半形標點轉全形（只在中文段落）
    if cjk >= 4:
        s = s.replace(",", "，").replace(";", "；").replace("?", "？").replace("!", "！")
    for bad, good in FIXES.items():
        s = s.replace(bad, good)
    return s.strip()


def clean_page(text: str) -> str:
    lines = [clean_line(l) for l in text.splitlines()]
    lines = [l for l in lines if l]
    # 合併被 OCR 切斷的行：上一行結尾不是句末標點，且下一行不是標題式短行
    merged: list[str] = []
    for l in lines:
        if merged and len(merged[-1]) > 12 and not re.search(r"[。！？：；」』）]$", merged[-1]) \
                and len(l) > 12:
            merged[-1] += l
        else:
            merged.append(l)
    return "\n".join(merged)


def build_book(book_dir: Path) -> tuple[str, list[dict]]:
    pages = []
    for f in sorted(book_dir.glob("*.txt")):
        raw = f.read_text(encoding="utf-8", errors="ignore")
        pages.append({"page": int(f.stem.lstrip("p")), "text": clean_page(raw)})
    parts = [
        f"# {book_dir.name}\n",
        *[f"\n--- p{p['page']:03d} ---\n{p['text']}\n" for p in pages],
    ]
    return "".join(parts), pages


def main() -> None:
    books = [d for d in sorted(TXT.iterdir()) if d.is_dir()]
    OUT.joinpath("text").mkdir(exist_ok=True)
    corpus = []
    total_chars = 0
    for d in books:
        merged, pages = build_book(d)
        (OUT / "text" / f"{d.name}.txt").write_text(merged, encoding="utf-8")
        corpus.append({"book": d.name, "pages": pages})
        chars = sum(len(p["text"]) for p in pages)
        total_chars += chars
        print(f"{d.name}: {len(pages)} 頁, {chars:,} 字")

    (OUT / "all.txt").write_text(
        "\n\n".join(f"# {b['book']}\n\n" + "\n\n".join(
            f"--- p{p['page']:03d} ---\n{p['text']}" for p in b["pages"])
            for b in corpus), encoding="utf-8")

    # 關鍵詞出現次數（品質與完整性參考）
    full = "\n".join(p["text"] for b in corpus for p in b["pages"])
    terms = ["紫微", "天機", "太陽", "武曲", "天同", "廉貞", "天府", "太陰",
             "貪狼", "巨門", "天相", "天梁", "七殺", "破軍",
             "四化", "化祿", "化權", "化科", "化忌", "三方四正", "疊宮",
             "大限", "小限", "流年", "斗君", "暗合", "定盤", "格局", "空劫"]
    counts = {t: full.count(t) for t in terms}
    (OUT / "corpus.json").write_text(
        json.dumps({"books": corpus, "terms": counts}, ensure_ascii=False),
        encoding="utf-8")

    print(f"\n總計 {sum(len(p['pages']) for p in corpus)} 頁 / {total_chars:,} 字")
    print("關鍵詞:", ", ".join(f"{k}={v}" for k, v in counts.items() if v))


if __name__ == "__main__":
    main()
