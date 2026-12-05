"""把 Dart 排盤引擎（flutter_app/lib/ziwei.dart）編成 JS，給 PWA 的轉接層 mobile/ziwei_compiled.js 使用（T3）。

用法（專案根目錄）：
  python tools/build_engine_js.py           # dart compile js -O2 → mobile/ziwei_dart.js
  python tools/build_engine_js.py --check   # 只檢查 mobile/ziwei_dart.js 是否與 Dart 原始碼同步（不需 Dart SDK）

產物第一行記錄原始碼雜湊；check_assets.py 用 --check 的同一套比對，改了 ziwei.dart 卻沒重編就會失敗。
改完請跑：node mobile/engine_compiled_test.mjs（逐欄比對手寫 ziwei.js）
"""
from __future__ import annotations

import argparse
import hashlib
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FLUTTER = ROOT / 'flutter_app'
SOURCES = [FLUTTER / 'lib' / 'ziwei.dart', FLUTTER / 'tool' / 'engine_js' / 'entry.dart']
OUT = ROOT / 'mobile' / 'ziwei_dart.js'
TMP = FLUTTER / 'build' / 'engine_js' / 'ziwei_dart.js'
HEADER_RE = re.compile(r'^// .*來源雜湊 sha256:([0-9a-f]{64})')


def source_hash() -> str:
    h = hashlib.sha256()
    for p in SOURCES:
        h.update(p.relative_to(ROOT).as_posix().encode('utf-8') + b'\n')
        h.update(p.read_bytes().replace(b'\r\n', b'\n'))
    return h.hexdigest()


def recorded_hash() -> str | None:
    if not OUT.exists():
        return None
    with OUT.open('r', encoding='utf-8') as f:
        m = HEADER_RE.match(f.readline())
    return m.group(1) if m else None


def check() -> list[str]:
    """回傳問題清單（空＝同步）"""
    rec = recorded_hash()
    if rec is None:
        return ['mobile/ziwei_dart.js 不存在或缺少來源雜湊，請執行 python tools/build_engine_js.py']
    if rec != source_hash():
        return ['mobile/ziwei_dart.js 與 flutter_app/lib/ziwei.dart 不同步，請執行 python tools/build_engine_js.py 後重跑 node mobile/engine_compiled_test.mjs']
    return []


def build() -> int:
    dart = shutil.which('dart') or shutil.which('dart.bat')
    if not dart:
        print('找不到 dart（Flutter SDK 內附），請先安裝或加進 PATH', file=sys.stderr)
        return 1
    TMP.parent.mkdir(parents=True, exist_ok=True)
    cmd = [dart, 'compile', 'js', '-O2', '--no-source-maps', '-o', str(TMP), 'tool/engine_js/entry.dart']
    r = subprocess.run(cmd, cwd=FLUTTER, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if r.returncode != 0:
        print(r.stdout + r.stderr, file=sys.stderr)
        return r.returncode
    js = TMP.read_text(encoding='utf-8')
    js = re.sub(r'\n//# sourceMappingURL=.*\s*$', '\n', js)
    header = (f'// 由 tools/build_engine_js.py 自動產生（dart compile js -O2），請勿手改；'
              f'來源雜湊 sha256:{source_hash()}（flutter_app/lib/ziwei.dart＋tool/engine_js/entry.dart）\n')
    OUT.write_bytes((header + js).encode('utf-8'))
    print(f'mobile/ziwei_dart.js：{OUT.stat().st_size:,} bytes')
    return 0


def main(argv=None) -> int:
    if hasattr(sys.stdout, 'reconfigure'):
        sys.stdout.reconfigure(encoding='utf-8')
    ap = argparse.ArgumentParser(description='Dart 排盤引擎編成 JS（PWA 轉接層用）')
    ap.add_argument('--check', action='store_true', help='只檢查產物是否與原始碼同步')
    args = ap.parse_args(argv)
    if args.check:
        problems = check()
        for p in problems:
            print(p)
        if not problems:
            print('mobile/ziwei_dart.js 與 Dart 原始碼同步')
        return 1 if problems else 0
    return build()


if __name__ == '__main__':
    raise SystemExit(main())
