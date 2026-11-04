"""以 OCR 座標切出「星曜入十二宮」的 12 段說明。

每個宮名是一列的錨點：取同欄、位於該宮名下方到下一個宮名之間的所有文字行，
即為該宮的說明。比單純依句號切段可靠，因為 OCR 常漏掉句末標點。
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BOXES = ROOT / "ocr" / "boxes"
OUT = ROOT / "knowledge" / "raw_star_palaces.json"

PALACES = ["命宮", "遷移宮", "兄弟宮", "僕役宮", "夫妻宮", "官祿宮",
           "財帛宮", "福德宮", "子女宮", "田宅宮", "父母宮", "疾厄宮"]
STAR_PAGES = {
    "紫微": 71, "天機": 72, "太陽": 73, "武曲": 74, "天同": 75, "廉貞": 76,
    "天府": 77, "太陰": 78, "貪狼": 79, "巨門": 80, "天相": 81, "天梁": 82,
    "七殺": 83, "破軍": 84,
}
SHA_PAGES = {"擎羊": 86, "陀羅": 87, "火星": 88, "鈴星": 89}


def norm(t: str) -> str:
    return re.sub(r"\s+", "", t)


def split_columns(items: list[dict]) -> list[list[dict]]:
    """依 x 中點把行分成左右兩欄。"""
    xs = sorted(i["x"] + i["w"] / 2 for i in items)
    if len(xs) < 2:
        return [items]
    # 找最大水平間隙
    gap, cut = -1, None
    for a, b in zip(xs, xs[1:]):
        if b - a > gap:
            gap, cut = b - a, (a + b) / 2
    if gap < 200:            # 間隙太小，視為單欄
        return [items]
    left = [i for i in items if i["x"] + i["w"] / 2 <= cut]
    right = [i for i in items if i["x"] + i["w"] / 2 > cut]
    return [left, right]


def parse(page: int) -> tuple[dict[str, str], list[str]]:
    """版型：宮名在左、說明在右，逐列排列（一列一宮）。

    以宮名為錨點，取「同列右側 + 到下一列為止」的文字。
    """
    data = json.loads((BOXES / f"p{page:03d}.json").read_text(encoding="utf-8-sig"))
    items = data if isinstance(data, list) else [data]
    for it in items:
        it["t"] = norm(it["t"])
    items = [i for i in items
             if i["t"] and not i["t"].startswith("以上請參考")
             and not re.fullmatch(r"[\d\\/]+", i["t"])]

    warnings: list[str] = []
    labels = sorted([i for i in items if i["t"] in PALACES], key=lambda i: i["y"])
    if len(labels) != 12:
        warnings.append(f"p{page}: 找到 {len(labels)} 個宮名（應 12）")

    result: dict[str, str] = {}
    rows = sorted(items, key=lambda i: i["y"])
    for k, lab in enumerate(labels):
        right_edge = lab["x"] + lab["w"] - 5
        y0 = lab["y"] - 55
        y1 = labels[k + 1]["y"] - 55 if k + 1 < len(labels) else 10 ** 6
        block = [i for i in rows
                 if i["t"] not in PALACES
                 and i["x"] >= right_edge
                 and y0 <= i["y"] < y1]
        block.sort(key=lambda i: (i["y"], i["x"]))
        text = "".join(i["t"] for i in block)
        if text:
            result[lab["t"]] = text

    if len(result) != 12:
        warnings.append(f"p{page}: 只切出 {len(result)} 宮有內容")
    return result, warnings


def main() -> None:
    out = {"stars": {}, "sha": {}}
    warnings: list[str] = []
    for star, page in STAR_PAGES.items():
        d, w = parse(page)
        out["stars"][star] = {"page": page, "palaces": d}
        warnings += w
    for star, page in SHA_PAGES.items():
        d, w = parse(page)
        out["sha"][star] = {"page": page, "palaces": d}
        warnings += w

    OUT.parent.mkdir(exist_ok=True)
    OUT.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")

    n_main = sum(len(v["palaces"]) for v in out["stars"].values())
    n_sha = sum(len(v["palaces"]) for v in out["sha"].values())
    print(f"主星×宮位 {n_main} 條、四煞×宮位 {n_sha} 條")
    for w in warnings:
        print("  !", w)
    shorts = [(s, p, t) for s, v in {**out["stars"], **out["sha"]}.items()
              for p, t in v["palaces"].items() if len(t) < 8]
    for s, p, t in shorts:
        print(f"  ! 過短 {s}/{p}: {t!r}")


if __name__ == "__main__":
    main()
