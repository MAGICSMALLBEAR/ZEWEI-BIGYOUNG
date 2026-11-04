"""用 Pillow 把 share.js 的繪製指令畫成 PNG（僅供預覽，實際分享由手機 Canvas 產生）。

用法:
    node mobile/dump_ops.mjs > docs/ops.json
    python tools/preview_share.py docs/ops.json docs/share_preview.png
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

FONT = r"C:\Windows\Fonts\msjh.ttc"
FONT_BOLD = r"C:\Windows\Fonts\msjhbd.ttc"

ANCHOR = {"left": "l", "right": "r", "center": "m"}
BASE = {"middle": "m", "alphabetic": "s", "top": "a", "bottom": "d"}


def main() -> None:
    src = Path(sys.argv[1])
    dst = Path(sys.argv[2])
    built = json.loads(src.read_text(encoding="utf-8"))
    size = built["size"]
    img = Image.new("RGB", (size["width"], size["height"]), "white")
    d = ImageDraw.Draw(img)

    for op in built["ops"]:
        if op["t"] == "fill":
            d.rectangle([0, 0, size["width"], size["height"]], fill=op["color"])
        elif op["t"] == "line":
            d.line([op["x1"], op["y1"], op["x2"], op["y2"]],
                   fill=op["color"], width=int(round(op["width"])))
        elif op["t"] == "rect":
            d.rectangle([op["x"], op["y"], op["x"] + op["w"], op["y"] + op["h"]], fill=op["color"])
        elif op["t"] == "text":
            font = ImageFont.truetype(FONT_BOLD if op["weight"] == "bold" else FONT,
                                      int(round(op["size"])))
            anchor = ANCHOR.get(op["align"], "l") + BASE.get(op["baseline"], "s")
            d.text((op["x"], op["y"]), op["text"], font=font, fill=op["color"],
                   anchor=anchor)

    dst.parent.mkdir(parents=True, exist_ok=True)
    img.save(dst)
    print(f"{dst}  ({size['width']}x{size['height']}, {len(built['ops'])} ops)")


if __name__ == "__main__":
    main()
