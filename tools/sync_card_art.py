"""紫微牌卡插畫：檢查檔名與比例，轉成 WebP 後複製到 App 與 PWA。

用法：
    python tools/sync_card_art.py            # 把 art/cards/ 的插畫整理後複製到 flutter_app/assets/cards/ 與 mobile/cards/
    python tools/sync_card_art.py --check    # 只列出缺哪幾張、兩端是否一致，不寫檔

插畫放在 art/cards/，檔名照 docs/紫微牌卡_牌面繪圖提示詞.md 的對照表（main_01…main_39、aux_01…aux_19、life_01…life_12、back），
副檔名可以是 .webp、.png 或 .jpg（png／jpg 需要 Pillow，會轉成 WebP）。圖片會縮到 1024×1536 以內，比例要接近 2:3（直式）。
缺少的牌，App 與 PWA 會自動改用程式繪製的牌面，所以可以分批補圖。
"""
import argparse
import io
import json
import sys
from pathlib import Path

for stream in (sys.stdout, sys.stderr):
    if hasattr(stream, 'reconfigure'):
        stream.reconfigure(encoding='utf-8', errors='replace')

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / 'art' / 'cards'
TARGETS = [ROOT / 'flutter_app' / 'assets' / 'cards', ROOT / 'mobile' / 'cards']
MAX_W, MAX_H = 1024, 1536
MAX_BYTES = 400 * 1024


def expected():
    """檔名 → 牌名（來自 app/fixtures/cards_draw.json，由 flutter_app/tool/export_cards_draw.dart 產生）"""
    data = json.loads((ROOT / 'app' / 'fixtures' / 'cards_draw.json').read_text(encoding='utf-8'))
    names = {f['art']: ''.join(f['title']) for f in data['faces']}
    names[data['back']['art']] = '牌背'
    assert list(names) == data['art'], '對照資料的插畫檔名順序不一致'
    return names


def load(path):
    """讀圖並回傳 WebP 位元組；沒有 Pillow 時只接受 .webp 原檔"""
    try:
        from PIL import Image
    except ImportError:
        if path.suffix.lower() != '.webp':
            raise SystemExit(f'{path.name}：沒有安裝 Pillow，只能用 .webp（pip install pillow 後可轉 png／jpg）')
        return path.read_bytes(), None
    with Image.open(path) as im:
        im = im.convert('RGB')
        w, h = im.size
        ratio = w / h
        if abs(ratio - 2 / 3) > 0.03:
            raise SystemExit(f'{path.name}：比例 {w}×{h} 不是 2:3 直式（容許 ±0.03），請裁切後再放')
        if w > MAX_W or h > MAX_H:
            im = im.resize((min(MAX_W, round(MAX_H * ratio)), min(MAX_H, round(MAX_W / ratio))), Image.LANCZOS)
        for q in (82, 74, 66, 58):
            buf = io.BytesIO()
            im.save(buf, 'WEBP', quality=q, method=6)
            if buf.tell() <= MAX_BYTES:
                break
        return buf.getvalue(), im.size


def main():
    ap = argparse.ArgumentParser(description='檢查並複製紫微牌卡插畫')
    ap.add_argument('--check', action='store_true', help='只檢查，不寫檔')
    args = ap.parse_args()
    names = expected()
    SRC.mkdir(parents=True, exist_ok=True)
    sources = {}
    unknown = []
    for p in sorted(SRC.iterdir()):
        if p.suffix.lower() not in ('.webp', '.png', '.jpg', '.jpeg'):
            continue
        if p.stem not in names:
            unknown.append(p.name)
        elif p.stem in sources and sources[p.stem].suffix.lower() == '.webp':
            continue  # 同名有 .webp 時以 .webp 為準
        else:
            sources[p.stem] = p
    if unknown:
        print('不認得的檔名（請對照提示詞文件的檔名）：' + '、'.join(unknown))
    written = 0
    if not args.check:
        for stem, p in sources.items():
            data, size = load(p)
            for t in TARGETS:
                t.mkdir(parents=True, exist_ok=True)
                dst = t / f'{stem}.webp'
                if not dst.exists() or dst.read_bytes() != data:
                    dst.write_bytes(data)
                    written += 1
            print(f'  {stem}.webp　{names[stem]}　{len(data) // 1024} KB' + (f'　{size[0]}×{size[1]}' if size else ''))
    have = [{p.stem for p in t.glob('*.webp')} for t in TARGETS]
    missing = [s for s in names if s not in have[0]]
    print(f'插畫 {len(names) - len(missing)}／{len(names)} 張' + (f'，寫入 {written} 個檔' if not args.check else ''))
    if missing:
        print('缺少（會用程式繪製的牌面）：' + '、'.join(f'{s}（{names[s]}）' for s in missing))
    if have[0] != have[1]:
        print('App 與 PWA 的插畫不一致：App 多 ' + '、'.join(sorted(have[0] - have[1])) + '；PWA 多 ' + '、'.join(sorted(have[1] - have[0])))
        return 1
    for s in have[0]:
        if (TARGETS[0] / f'{s}.webp').read_bytes() != (TARGETS[1] / f'{s}.webp').read_bytes():
            print(f'App 與 PWA 的 {s}.webp 內容不同，請重新執行同步')
            return 1
    stray = sorted(s for s in have[0] if s not in names)
    if stray:
        print('多出的檔案（不會被使用）：' + '、'.join(stray))
    return 1 if unknown else 0


if __name__ == '__main__':
    sys.exit(main())
