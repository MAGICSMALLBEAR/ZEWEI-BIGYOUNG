"""簡少年條目校對：只裁講義右側文字區重新 OCR，與 knowledge/jian.json 比對。

整頁 OCR 會把中央「落在各宮」、圖上標籤混進正文，也常漏行首／行尾字。
這支程式：
  crop  依條目來源頁裁出文字區 -> ocr/jian_panel/<冊>/p<頁>.png（之後跑 tools/ocr.ps1）
  diff  讀 ocr/jian_panel_txt/<冊>/p<頁>.txt，與條目文字比對，輸出不一致清單 -> docs/jian_proof.tsv
用法：python tools/reocr_jian.py crop|diff
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
BOOK_DIR = {"ch1-6": "簡少年_ch1-6", "ch7-8": "簡少年_ch7-8", "ch9-10": "簡少年_ch9-10", "ch11-26": "簡少年_ch11-26"}
# 1920x1080 頁面座標
BOX_GRID = (905, 520, 1820, 975)     # 左邊命盤、右邊「X 在 Y 宮：」＋內文（不含標題列）
BOX_CARD = (960, 600, 1760, 900)     # 星性頁：左邊牌卡、右邊「事件形象」＋內文
PANEL = ROOT / "ocr" / "jian_panel"
PANEL_TXT = ROOT / "ocr" / "jian_panel_txt"


def entries():
    return json.loads((ROOT / "knowledge" / "jian.json").read_text(encoding="utf-8"))["entries"]


def box_of(e) -> tuple[int, int, int, int]:
    return BOX_CARD if e["type"] == "star_nature" else BOX_GRID


def crop() -> None:
    done = set()
    for e in entries():
        if e["type"] == "palace_rule":
            continue   # 宮位規則版面不固定，另行抽查
        s = e["source"]
        for pg in s["pages"]:
            key = (s["book"], pg)
            if key in done:
                continue
            done.add(key)
            src = ROOT / "ocr" / "img" / BOOK_DIR[s["book"]] / f"p{pg:04d}.png"
            dst = PANEL / s["book"] / f"p{pg:04d}.png"
            dst.parent.mkdir(parents=True, exist_ok=True)
            Image.open(src).convert("L").crop(box_of(e)).save(dst)
    print(len(done), "頁")


def squash(s: str) -> str:
    return re.sub(r"[\s、丶，,。:：;；·•()（）\[\]]", "", s)


def panel_text(book: str, pg: int) -> list[str]:
    f = PANEL_TXT / book / f"p{pg:04d}.txt"
    if not f.exists():
        return []
    lines = [l.replace(" ", "").replace("丶", "、").strip() for l in f.read_text(encoding="utf-8-sig").splitlines()]
    # 去掉「X在Y宮：」標題與「事件形象」等欄名
    return [l for l in lines if l and not re.search(r"在.{1,3}宮(/僕役宮)?[:：·•.]?$|形象$|^[男女]命$", l)]


def diff() -> None:
    rows = []
    n = 0
    for e in entries():
        if e["type"] == "palace_rule":
            continue
        n += 1
        s = e["source"]
        new = [l for pg in s["pages"] for l in panel_text(s["book"], pg)]
        old = e["text"]
        if squash("".join(new)) != squash("".join(old)):
            rows.append("\t".join([e["id"], "；".join(old), "；".join(new), s["book"], str(s["pages"][0])]))
    out = ROOT / "docs" / "jian_proof.tsv"
    out.write_text("id\t原條目\t重新OCR\t冊\t頁\n" + "\n".join(rows) + "\n", encoding="utf-8")
    print(f"{n} 條比對，{len(rows)} 條不一致 -> {out.relative_to(ROOT)}")


if __name__ == "__main__":
    {"crop": crop, "diff": diff}[sys.argv[1]]()
