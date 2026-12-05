"""吳明光第 12–28 節：人工聽校工作單與寫回。

逐字稿比對（tools/check_wu_sections.py）找出「分節標示時間和內容對不上」的地方，這些只能開原片聽。
本工具把它們整理成工作單、記錄聽校結果，最後把確認的時間寫回 knowledge/wu_lectures.json。

用法（專案根目錄）：
  python tools/wu_listen_sheet.py sheet [--out docs/吳明光聽校工作單.md]   # 產生工作單（附兩處逐字稿片段）
  python tools/wu_listen_sheet.py mark 12 01:48 ok [--note 說明]           # 聽過：標示時間正確
  python tools/wu_listen_sheet.py mark 12 01:48 move 56:30 [--note 說明]   # 聽過：改到 56:30
  python tools/wu_listen_sheet.py mark 12 01:48 skip --note 原因            # 暫不處理
  python tools/wu_listen_sheet.py status                                  # 進度
  python tools/wu_listen_sheet.py apply [--dry-run]                       # 把 move／ok 寫回 wu_lectures.json
寫回後請重跑：python tools/build_patterns.py、python tools/check_assets.py、node mobile/dom_test.mjs
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'tools'))
LECT_PATH = ROOT / 'knowledge' / 'wu_lectures.json'
PROGRESS = ROOT / 'knowledge' / 'wu_listen_progress.json'
TRANS = ROOT / 'ocr' / 'transcripts' / '吳明光'
VIDEO_DIR = '394(1).吴明光 紫微斗数易学零基础提高营 61集完整版'
TIME_RE = re.compile(r'^\d{1,3}:[0-5]\d$')
STATUSES = ('ok', 'move', 'skip')


def key(video: int, time: str) -> str:
    return f'{video}@{time}'


def secs(t: str) -> int:
    m, s = t.split(':')
    return int(m) * 60 + int(s)


def load_progress() -> dict:
    if PROGRESS.exists():
        return json.loads(PROGRESS.read_text(encoding='utf-8'))
    return {'note': '吳明光分節聽校紀錄（tools/wu_listen_sheet.py）：ok＝標示時間正確，move＝改到 time，skip＝暫不處理', 'items': {}}


def save_progress(p: dict) -> None:
    PROGRESS.write_bytes((json.dumps(p, ensure_ascii=False, indent=1) + '\n').encode('utf-8'))


def flagged() -> list[dict]:
    from check_wu_sections import analyze
    return [r for r in analyze() if r['flags']]


def excerpt(video: int, at: str, before: int = 15, after: int = 45) -> list[str]:
    """逐字稿在某時間點附近的幾行"""
    files = list(TRANS.glob(f'{video:02d}_*.txt'))
    if not files:
        return []
    t = secs(at)
    out = []
    for ln in files[0].read_text(encoding='utf-8').splitlines():
        m = re.match(r'\[(\d+):(\d+)\]\s*(.*)', ln)
        if m and t - before <= int(m.group(1)) * 60 + int(m.group(2)) <= t + after:
            out.append(ln.strip())
    return out[:8]


def video_name(video: int) -> str:
    files = list(TRANS.glob(f'{video:02d}_*.txt'))
    return files[0].with_suffix('.mp4').name if files else f'{video:02d}_*.mp4'


def cmd_sheet(args) -> int:
    items = flagged()
    prog = load_progress()['items']
    lines = ['# 吳明光第 12–28 節：人工聽校工作單', '',
             f'由 `python tools/wu_listen_sheet.py sheet` 產生（{dt.date.today().isoformat()}）。逐字稿比對認為下列分節的**標示時間**和內容對不上，'
             '請開原片在兩個時間點各聽 1 分鐘，判斷分節應該從哪裡開始。',
             f'原片在專案根目錄 `{VIDEO_DIR}/`（不進版控）。聽完用 `mark` 記錄，最後 `apply` 寫回。', '',
             f'共 {len(items)} 處；已聽 {sum(1 for r in items if key(r["video"], r["time"]) in prog)} 處。', '']
    cur = None
    for r in items:
        if r['video'] != cur:
            cur = r['video']
            lines += [f'## 影片 {cur:02d}（`{video_name(cur)}`）', '']
        done = prog.get(key(r['video'], r['time']))
        state = '未聽' if not done else {'ok': '✔ 標示正確', 'move': f'✔ 改到 {done.get("time")}', 'skip': '略過'}[done['status']]
        lines += [f'### {r["time"]}　{r["title"]}（{state}）', '',
                  f'- 程式判斷：{ "、".join(r["flags"]) }；內容最吻合的位置在 **{r["best_time"]}**（標示處分數只有最佳處的 {r["ratio"]:.0%}）',
                  f'- 記錄指令：`python tools/wu_listen_sheet.py mark {r["video"]} {r["time"]} ok` 或 `… move {r["best_time"]}`', '']
        for label, at in (('標示時間', r['time']), ('最吻合處', r['best_time'])):
            ex = excerpt(r['video'], at)
            lines += [f'<details><summary>{label} {at} 附近的逐字稿</summary>', '', *(f'    {x}' for x in ex), '', '</details>', '']
    out = Path(args.out) if args.out else ROOT / 'docs' / '吳明光聽校工作單.md'
    out.write_bytes('\n'.join(lines).encode('utf-8'))
    print(f'{out.relative_to(ROOT).as_posix()}：{len(items)} 處')
    return 0


def cmd_mark(args) -> int:
    lect = json.loads(LECT_PATH.read_text(encoding='utf-8'))
    ep = next((e for e in lect['episodes'] if e['video'] == args.video), None)
    if not ep or not any(s['time'] == args.time for s in ep['sections']):
        raise SystemExit(f'影片 {args.video} 沒有 {args.time} 的分節')
    if args.status == 'move' and not (args.to and TIME_RE.match(args.to)):
        raise SystemExit('move 要給新的時間，例如 move 56:30')
    if args.status == 'skip' and not args.note:
        raise SystemExit('skip 請用 --note 寫原因')
    p = load_progress()
    item = {'status': args.status, 'date': dt.date.today().isoformat()}
    if args.status == 'move':
        item['time'] = args.to
    if args.note:
        item['note'] = args.note
    p['items'][key(args.video, args.time)] = item
    save_progress(p)
    print(f'已記錄 {key(args.video, args.time)}：{item}')
    return 0


def cmd_status(args) -> int:
    items = flagged()
    prog = load_progress()['items']
    done = [r for r in items if key(r['video'], r['time']) in prog]
    print(f'待聽 {len(items) - len(done)}／共 {len(items)} 處')
    for r in items:
        if key(r['video'], r['time']) not in prog:
            print(f'  {r["video"]:>2} {r["time"]:>6} → 可能 {r["best_time"]:>6}  {r["title"]}')
    return 0


def apply_progress(lect: dict, prog: dict) -> list[str]:
    """把聽校結果套進課程資料：move 改時間（含出處時間），ok 與 move 都標 review=human_listen；回傳變更說明"""
    changes = []
    for ep in lect['episodes']:
        for s in ep['sections']:
            item = prog.get(key(ep['video'], s['time']))
            if not item or item['status'] == 'skip':
                continue
            if item['status'] == 'move' and item['time'] != s['time']:
                changes.append(f'{ep["video"]} {s["time"]} → {item["time"]} {s["title"]}')
                s['time'] = item['time']
                if isinstance(s.get('source'), dict):
                    s['source']['time'] = item['time']
            elif s.get('review') != 'human_listen':
                changes.append(f'{ep["video"]} {s["time"]} 確認 {s["title"]}')
            s['review'] = 'human_listen'
        times = [secs(s['time']) for s in ep['sections']]
        if times != sorted(times):
            raise SystemExit(f'影片 {ep["video"]} 改完後分節時間順序倒置，請檢查聽校紀錄')
    return changes


def cmd_apply(args) -> int:
    lect = json.loads(LECT_PATH.read_text(encoding='utf-8'))
    changes = apply_progress(lect, load_progress()['items'])
    for c in changes:
        print(('（試跑）' if args.dry_run else '') + c)
    if changes and not args.dry_run:
        LECT_PATH.write_bytes((json.dumps(lect, ensure_ascii=False, indent=2) + '\n').encode('utf-8'))
        print('已寫回 knowledge/wu_lectures.json；接著跑 python tools/build_patterns.py 與 python tools/check_assets.py')
    if not changes:
        print('沒有要寫回的變更')
    return 0


def main(argv=None) -> int:
    if hasattr(sys.stdout, 'reconfigure'):
        sys.stdout.reconfigure(encoding='utf-8')
    ap = argparse.ArgumentParser(description='吳明光分節人工聽校')
    sub = ap.add_subparsers(dest='cmd', required=True)
    s = sub.add_parser('sheet'); s.add_argument('--out')
    m = sub.add_parser('mark')
    m.add_argument('video', type=int); m.add_argument('time'); m.add_argument('status', choices=STATUSES)
    m.add_argument('to', nargs='?'); m.add_argument('--note')
    sub.add_parser('status')
    a = sub.add_parser('apply'); a.add_argument('--dry-run', action='store_true')
    args = ap.parse_args(argv)
    return {'sheet': cmd_sheet, 'mark': cmd_mark, 'status': cmd_status, 'apply': cmd_apply}[args.cmd](args)


if __name__ == '__main__':
    raise SystemExit(main())
