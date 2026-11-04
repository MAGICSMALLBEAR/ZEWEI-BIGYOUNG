"""OCR 前置：把掃描頁放大 2 倍（Windows OCR 對小字辨識率明顯提升）。

用法: python prep_images.py [專案根目錄]
輸出: ocr/img/<書名>/pNNN.jpg   （中間產物，OCR 完成後可刪）
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

SCALE = 2
QUALITY = 92


def prep(src_root: Path, out_root: Path) -> None:
    for book_dir in sorted(p for p in src_root.iterdir() if p.is_dir()):
        out_dir = out_root / book_dir.name
        out_dir.mkdir(parents=True, exist_ok=True)
        files = sorted(book_dir.glob('*.jpg'))
        for f in files:
            dst = out_dir / (f.stem + '.jpg')
            if dst.exists():
                continue
            im = Image.open(f).convert('L')
            im.resize((im.width * SCALE, im.height * SCALE), Image.LANCZOS).save(
                dst, quality=QUALITY, optimize=True)
        print(f'{book_dir.name}: {len(files)} 頁 -> {out_dir}')


def main() -> None:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else '.')
    prep(root / '_pages', root / 'ocr' / 'img')


if __name__ == '__main__':
    main()
