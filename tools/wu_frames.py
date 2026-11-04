"""吳明光影片 -> 投影片畫格（去重）-> ocr/wu_frames/<集>/t<秒>.png，供 tools/ocr.ps1 辨識。

每 3 秒取一格，裁掉下方字幕；與上一張保留的畫格比較（遮掉右下角講者），
差異夠大才保留，並放大 2 倍以利 OCR。檔名的秒數即影片時間點。
每格另存右側文字區 p<秒>.png。
用法：python tools/wu_frames.py 03 04 ...（不給則跑 03–11）；課程大綱：python tools/wu_frames.py --outline 12 13 14 16 … 29
"""
from __future__ import annotations


import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parent.parent
VIDEO_DIR = next(ROOT.glob("394*"))
OUT = ROOT / "ocr" / "wu_frames"
STEP = 3          # 秒
CROP_H = 632      # 1280x720 畫面中，字幕約在 y=640 以下
KEEP_EVERY = 15   # 同一張投影片每 15 秒至少再留一格（多幾票給 OCR 多數決）
PANEL = (550, 140, 1240, 478)   # 右側「宮名：重點」文字區（1280x720 座標），另存 p<秒>.png 單獨辨識
THRESH = 0.002    # 縮圖中明顯變動（灰階差 >40）的像素比例


def thumb(img: Image.Image) -> Image.Image:
    g = img.convert("L").resize((320, 158))
    # 右下角講者（約 x>940, y>420）會動，不列入比較
    g.paste(0, (235, 105, 320, 158))
    return g


def run(ep: str, outline: bool = False) -> None:
    """outline=True：課程大綱模式（第 12 集以後）——只在換投影片時留格、不存右側文字區。"""
    video = next(VIDEO_DIR.glob(f"{ep}_*.mp4"))
    dst = OUT / ep
    if dst.exists() and any(dst.iterdir()):
        print(ep, "已存在，略過")
        return
    dst.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(video),
                        "-vf", f"fps=1/{STEP},scale=1280:720,crop=1280:{CROP_H}:0:0", "-q:v", "2",
                        str(Path(tmp) / "f%05d.jpg")], check=True)
        prev = None
        last = -999
        kept = 0
        frames = sorted(Path(tmp).glob("f*.jpg"))
        for i, f in enumerate(frames):
            img = Image.open(f)
            t = thumb(img)
            changed = 0 if prev is None else sum(ImageChops.difference(t, prev).point(lambda v: 255 if v > 40 else 0)
                                                 .histogram()[255:]) / (320 * 158)
            sec = i * STEP
            if prev is None or changed > (0.01 if outline else THRESH) or (not outline and sec - last >= KEEP_EVERY):
                img.resize((img.width * 2, img.height * 2), Image.LANCZOS).save(dst / f"t{sec:05d}.png")
                if not outline:
                    panel = img.crop(PANEL)
                    panel.resize((panel.width * 2, panel.height * 2), Image.LANCZOS).save(dst / f"p{sec:05d}.png")
                prev = t
                last = sec
                kept += 1
        print(ep, f"{len(frames)} 格 -> 保留 {kept}")


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    outline = "--outline" in sys.argv
    eps = args or [f"{i:02d}" for i in range(3, 12)]
    for ep in eps:
        run(ep, outline)
