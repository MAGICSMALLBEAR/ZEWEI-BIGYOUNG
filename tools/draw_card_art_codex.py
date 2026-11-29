"""請 Codex CLI（以 ChatGPT 帳號登入）依提示詞逐張畫紫微牌卡插畫，存到 art/cards/<檔名>.png。

提示詞與 tools/build_card_prompts.py 相同（共用風格＋該牌主體＋主色）。畫完執行 python tools/sync_card_art.py 放進 App 與 PWA。

用法：
    python tools/draw_card_art_codex.py main_01 main_08          # 指定幾張
    python tools/draw_card_art_codex.py --all                    # 還沒畫的全部（已有檔案的跳過）
    python tools/draw_card_art_codex.py --all --ref art/cards/main_01.png   # 附一張參考圖固定畫風
    python tools/draw_card_art_codex.py main_01 --redo           # 重畫（覆蓋）
常用參數：--model（預設 gpt-5.6-sol；ChatGPT 帳號不支援的模型會回 model_not_found）
"""
import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

for stream in (sys.stdout, sys.stderr):
    if hasattr(stream, 'reconfigure'):
        stream.reconfigure(encoding='utf-8', errors='replace')

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'tools'))
import build_card_prompts as P  # noqa: E402

ART = ROOT / 'art' / 'cards'


def prompts():
    """檔名 → (牌名, 英文完整提示詞)"""
    data = json.loads((ROOT / 'app/fixtures/cards_draw.json').read_text(encoding='utf-8'))
    out = {}
    for f in data['faces']:
        tone = P.PAL_TONE[f['palette'][0]]
        _, en = P.subject(f['id'])
        _, cen = P.colors(f['id'], tone)
        out[f['art']] = (''.join(f['title']), f'{P.STYLE_EN} Subject: {en}. Dominant colors: {cen}.')
    back_style = P.STYLE_EN.replace(
        'Keep the main subject in the upper three quarters; keep the bottom quarter simple and slightly darker (the app adds a name plate there). ', '')
    out['back'] = ('牌背', f'{back_style} Subject: {P.BACK[1]}. Dominant colors: deep purple and antique gold.')
    return out


def draw(stem, prompt, model, ref):
    target = f'art/cards/{stem}.png'
    task = (f'Use your image generation tool to create exactly ONE image, then save it to the file {target} '
            '(relative to the current working directory). Do not create, modify or delete any other file in this repository. '
            'Do not run git commands.\n\nImage requirements: vertical portrait 1024x1536 (2:3).\n\n'
            + ('The attached image is a style reference from the same card deck: match its painting style, brushwork, '
               'texture and level of detail, but draw the new subject below.\n\n' if ref else '')
            + f'Prompt for the image:\n{prompt}\n\nWhen finished, reply with the saved file path and the image size in pixels.')
    cmd = ['codex', 'exec', '-m', model, '-s', 'workspace-write', '--skip-git-repo-check']
    if ref:
        cmd += ['-i', str(ref)]
    cmd.append('-')
    r = subprocess.run(' '.join(f'"{c}"' if ' ' in c else c for c in cmd), input=task.encode('utf-8'), cwd=ROOT,
                       capture_output=True, shell=True, timeout=900)
    return r.returncode, r.stdout.decode('utf-8', 'replace')[-600:] + r.stderr.decode('utf-8', 'replace')[-300:]


def main():
    ap = argparse.ArgumentParser(description='請 Codex 畫紫微牌卡插畫')
    ap.add_argument('stems', nargs='*', help='檔名，例如 main_01 aux_04 back')
    ap.add_argument('--all', action='store_true', help='全部還沒畫的')
    ap.add_argument('--redo', action='store_true', help='已有檔案也重畫')
    ap.add_argument('--ref', help='風格參考圖路徑')
    ap.add_argument('--model', default='gpt-5.6-sol')
    args = ap.parse_args()
    table = prompts()
    stems = list(table) if args.all else args.stems
    bad = [s for s in stems if s not in table]
    if bad or not stems:
        raise SystemExit('請指定檔名或 --all；不認得：' + '、'.join(bad))
    ref = (ROOT / args.ref).resolve() if args.ref else None
    done = failed = 0
    for i, stem in enumerate(stems, 1):
        existing = list(ART.glob(stem + '.*'))
        if existing and not args.redo:
            print(f'[{i}/{len(stems)}] {stem} 已有 {existing[0].name}，跳過')
            continue
        name, prompt = table[stem]
        t0 = time.time()
        print(f'[{i}/{len(stems)}] {stem}（{name}）繪製中…', flush=True)
        code, tail = draw(stem, prompt, args.model, ref)
        if (ART / f'{stem}.png').exists() and code == 0:
            done += 1
            print(f'    完成 {time.time() - t0:.0f} 秒', flush=True)
        else:
            failed += 1
            print(f'    失敗（exit {code}）：{tail.strip()[-400:]}', flush=True)
            if 'usage limit' in tail.lower() or 'rate limit' in tail.lower():
                print('已達使用上限，先停止；之後用 --all 會從沒畫的繼續。')
                break
    print(f'完成 {done} 張、失敗 {failed} 張。接著執行 python tools/sync_card_art.py')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
