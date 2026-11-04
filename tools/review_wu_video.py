"""從原始影片擷取 0.9.0 課程抽查畫面；不重跑 OCR 或音訊轉錄。"""
from __future__ import annotations

import json
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
VIDEO_DIR = next(ROOT.glob("394*"))
OUT = ROOT / "docs/video_review_0.9.0"
# 影片序號、課程分節時間；每段取起點及 12 秒後的原片畫面。
SAMPLES = [(12, "07:18"), (13, "06:36"), (17, "21:35"), (18, "19:18"),
           (19, "07:24"), (20, "52:48"), (22, "09:18"), (23, "04:15"),
           (25, "07:36"), (26, "19:27"), (27, "23:51"), (28, "13:39"), (29, "09:24")]
EXTRA_FRAMES = [(12, 444), (19, 450), (19, 1215), (28, 825), (26, 2004), (26, 2056), (26, 2136)]


def run(sample: tuple[int, str]) -> dict:
    video, time = sample
    minute, second = map(int, time.split(":"))
    start = minute * 60 + second
    src = next(VIDEO_DIR.glob(f"{video:02d}_*.mp4"))
    frames = []
    for offset in (0, 12):
        dst = OUT / f"v{video:02d}_{start + offset:04d}.png"
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
                        "-ss", str(start + offset), "-i", str(src), "-frames:v", "1",
                        "-vf", "scale=1280:720", "-threads", "1", str(dst)], check=True)
        frames.append(dst)
    board = Image.new("RGB", (1280, 1496), "white")
    draw = ImageDraw.Draw(board)
    font = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 20)
    for i, (frame, offset) in enumerate(zip(frames, (0, 12))):
        sec = start + offset
        draw.text((12, i * 748 + 4), f"VIDEO {video:02d} / {sec // 60:02d}:{sec % 60:02d}", fill="black", font=font)
        with Image.open(frame) as img:
            board.paste(img, (0, i * 748 + 28))
    dst = OUT / f"sample_v{video:02d}.jpg"
    board.save(dst, quality=93)
    return {"video": video, "time": time, "video_file": src.name,
            "frames": [f.relative_to(ROOT).as_posix() for f in frames],
            "board": dst.relative_to(ROOT).as_posix()}


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(max_workers=3) as pool:
        samples = list(pool.map(run, SAMPLES))
    for video, second in EXTRA_FRAMES:
        src = next(VIDEO_DIR.glob(f"{video:02d}_*.mp4"))
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-ss", str(second),
                        "-i", str(src), "-frames:v", "1", "-vf", "scale=1280:720", "-threads", "1",
                        str(OUT / f"confirmed_v{video:02d}_{second}.png")], check=True)
    (OUT / "samples.json").write_text(json.dumps(samples, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Extracted {len(samples)} initial samples + {len(EXTRA_FRAMES)} recheck frames / "
          f"{len(samples) * 2 + len(EXTRA_FRAMES)} original video frames to {OUT}")
