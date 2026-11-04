"""從 OCR 文字抽出「星曜入本命盤十二宮」條目。

講義版型：兩欄各 6 個宮名（命、遷、兄、僕、夫、官｜財、福、子、田、父、疾），
下方依同序給 12 段說明。此腳本負責切出 12 段並檢查是否完整。

用法: python extract_star_palaces.py
輸出: knowledge/raw_star_palaces.json（未經人工校訂的初稿）
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TXT = ROOT / "ocr" / "txt" / "紫微斗数课程讲义入门班"
OUT = ROOT / "knowledge" / "raw_star_palaces.json"

PALACES = ["命宮", "遷移宮", "兄弟宮", "僕役宮", "夫妻宮", "官祿宮",
           "財帛宮", "福德宮", "子女宮", "田宅宮", "父母宮", "疾厄宮"]

STAR_PAGES = {
    "紫微": 71, "天機": 72, "太陽": 73, "武曲": 74, "天同": 75, "廉貞": 76,
    "天府": 77, "太陰": 78, "貪狼": 79, "巨門": 80, "天相": 81, "天梁": 82,
    "七殺": 83, "破軍": 84,
}
SHA_PAGES = {"擎羊": 86, "陀羅": 87, "火星": 88, "鈴星": 89}


def load_lines(page: int) -> list[str]:
    raw = (TXT / f"p{page:03d}.txt").read_text(encoding="utf-8", errors="ignore")
    return [re.sub(r"\s+", "", l) for l in raw.splitlines() if l.strip()]


def parse_page(page: int) -> tuple[dict[str, str], list[str]]:
    """回傳 ({宮名: 說明}, 警告清單)。"""
    lines = load_lines(page)
    warnings: list[str] = []

    # 找連續 12 個宮名
    start = None
    for i in range(len(lines) - 11):
        if all(lines[i + k] == PALACES[k] for k in range(12)):
            start = i
            break
    if start is None:
        return {}, [f"p{page}: 找不到 12 宮名序列"]

    body = lines[start + 12:]
    # 去掉頁尾
    body = [l for l in body if not re.fullmatch(r"\d+", l) and not l.startswith("以上請參考")]

    # 合併被換行切斷的句子
    merged: list[str] = []
    for l in body:
        if merged and not merged[-1].endswith(("。", "！", "？")):
            merged[-1] += l
        else:
            merged.append(l)

    if len(merged) != 12:
        warnings.append(f"p{page}: 切出 {len(merged)} 段（應為 12）")

    return dict(zip(PALACES, merged)), warnings


def main() -> None:
    out: dict[str, dict] = {"stars": {}, "sha": {}}
    warnings: list[str] = []
    for star, page in STAR_PAGES.items():
        data, warn = parse_page(page)
        out["stars"][star] = {"page": page, "palaces": data}
        warnings += warn
    for star, page in SHA_PAGES.items():
        data, warn = parse_page(page)
        out["sha"][star] = {"page": page, "palaces": data}
        warnings += warn

    OUT.parent.mkdir(exist_ok=True)
    OUT.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")

    total = sum(len(v["palaces"]) for v in out["stars"].values())
    print(f"抽出 {total} 條主星×宮位、{sum(len(v['palaces']) for v in out['sha'].values())} 條四煞×宮位")
    for w in warnings:
        print("  !", w)

    # 品質檢查：過短、含異常字元
    for star, v in {**out["stars"], **out["sha"]}.items():
        for pal, text in v["palaces"].items():
            if len(text) < 6:
                print(f"  ! {star}/{pal} 過短: {text!r}")
            if re.search(r"[0-9A-Za-z]{2,}", text):
                print(f"  ! {star}/{pal} 含異常字元: {text[:30]!r}")


if __name__ == "__main__":
    main()
