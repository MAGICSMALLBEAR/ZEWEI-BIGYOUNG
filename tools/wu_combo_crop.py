"""雙星集（第 10、11 集）：從全畫面 t<秒>.png 裁出雙星投影片的文字區 -> c<秒>.png（牌卡右側、標題以下）。
用法：python tools/wu_combo_crop.py 10 11，之後對 ocr/wu_frames/<集>/c*.png 跑 tools/ocr.ps1 -> ocr/wu_ocr_c/<集>/。"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
BOX = (500, 300, 2420, 1264)   # 2x 畫面座標（原 1280x720 的 x250–1210、y150–632）

for ep in sys.argv[1:]:
    src = ROOT / "ocr" / "wu_frames" / ep
    dst = ROOT / "ocr" / "wu_frames_c" / ep
    dst.mkdir(parents=True, exist_ok=True)
    n = 0
    for f in sorted(src.glob("t*.png")):
        Image.open(f).convert("L").crop(BOX).save(dst / ("c" + f.name[1:]))
        n += 1
    print(ep, n)
