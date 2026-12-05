#!/usr/bin/env python3
"""發版一條龍：改版本號 → 全套檢查 → 本機打包 → 等 CI → 取回 iOS IPA → 列出三平台雜湊。

推送（git push）刻意不在這裡做：推送前請自己看過 diff 並提交。

用法（在專案根目錄）：
    python tools/release.py bump 0.78.0            # 版本號 +1 build、PWA 快取 +1（--dry-run 只列出變更）
    python tools/release.py check [--browser]       # run_tests、check_assets、check_ios_widget、flutter analyze/test
    python tools/release.py build [--windows]       # Android APK（arm64）與選用的 Windows zip
    python tools/release.py ci [--run ID] [--no-wait]   # 等 build-mobile 跑完、下載產物、IPA 歸位並寫 .sha256
    python tools/release.py hashes                  # 列出本版 release/ 檔案大小與 SHA-256（貼進文件用）
    python tools/release.py all [--windows] [--browser] # check → build → hashes（不含 bump 與 ci）

版本號分布（check_assets.py 會驗證一致）：
    flutter_app/pubspec.yaml            version: X.Y.Z+N
    flutter_app/lib/app_version.dart    appVersion / appBuildNumber
    mobile/app.js                       APP_VERSION / APP_SW_VERSION
    mobile/sw.js                        VERSION
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / 'flutter_app'
RELEASE = APP / 'release'
PUBSPEC = APP / 'pubspec.yaml'
APP_VERSION = APP / 'lib' / 'app_version.dart'
APP_JS = ROOT / 'mobile' / 'app.js'
SW_JS = ROOT / 'mobile' / 'sw.js'
WORKFLOW = 'mobile.yml'


# ---------------------------------------------------------------- 版本號（純文字轉換，可單元測試）

def read_text(path: Path) -> str:
    return path.read_bytes().decode('utf-8')


def write_text(path: Path, text: str) -> None:
    """保留原檔換行：不經過 Python 的換行轉換"""
    path.write_bytes(text.encode('utf-8'))


def current_version() -> tuple[str, int, int]:
    """回傳（版本, build, PWA 快取號）"""
    m = re.search(r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$', read_text(PUBSPEC), re.M)
    s = re.search(r"const VERSION = 'v(\d+)';", read_text(SW_JS))
    if not m or not s:
        raise SystemExit('讀不到 pubspec.yaml 版本或 sw.js VERSION')
    return m.group(1), int(m.group(2)), int(s.group(1))


def _sub1(pattern: str, repl: str, text: str, what: str) -> str:
    out, n = re.subn(pattern, repl, text, count=1, flags=re.M)
    if n != 1:
        raise SystemExit(f'找不到要改的版本欄位：{what}')
    return out


def bump_texts(texts: dict[str, str], version: str, build: int, sw: int | None) -> dict[str, str]:
    """把四個檔案的文字改成新版本；sw 為 None 時不動 PWA 快取號"""
    out = dict(texts)
    out['pubspec'] = _sub1(r'^version:\s*\S+', f'version: {version}+{build}', texts['pubspec'], 'pubspec version')
    v = _sub1(r"const String appVersion = '[^']*';", f"const String appVersion = '{version}';", texts['app_version'], 'appVersion')
    out['app_version'] = _sub1(r'const int appBuildNumber = \d+;', f'const int appBuildNumber = {build};', v, 'appBuildNumber')
    a = _sub1(r"const APP_VERSION = '[^']*';", f"const APP_VERSION = '{version}';", texts['app_js'], 'APP_VERSION')
    if sw is not None:
        a = _sub1(r"const APP_SW_VERSION = 'v\d+';", f"const APP_SW_VERSION = 'v{sw}';", a, 'APP_SW_VERSION')
        out['sw_js'] = _sub1(r"const VERSION = 'v\d+';", f"const VERSION = 'v{sw}';", texts['sw_js'], 'sw.js VERSION')
    out['app_js'] = a
    return out


FILES = {'pubspec': PUBSPEC, 'app_version': APP_VERSION, 'app_js': APP_JS, 'sw_js': SW_JS}


def cmd_bump(args: argparse.Namespace) -> int:
    old_v, old_b, old_sw = current_version()
    if not re.fullmatch(r'\d+\.\d+\.\d+', args.version):
        raise SystemExit('版本格式應為 X.Y.Z')
    if tuple(map(int, args.version.split('.'))) <= tuple(map(int, old_v.split('.'))) and not args.force:
        raise SystemExit(f'新版本 {args.version} 不大於目前 {old_v}（真的要用請加 --force）')
    build = args.build or old_b + 1
    sw = None if args.keep_sw else old_sw + 1
    texts = {k: read_text(p) for k, p in FILES.items()}
    new = bump_texts(texts, args.version, build, sw)
    print(f'{old_v}+{old_b} → {args.version}+{build}；PWA 快取 v{old_sw} → {"不變" if sw is None else f"v{sw}"}')
    for k, p in FILES.items():
        if new[k] != texts[k]:
            print(('（試跑）' if args.dry_run else '') + f'改 {p.relative_to(ROOT).as_posix()}')
            if not args.dry_run:
                write_text(p, new[k])
    if not args.dry_run:
        print('提醒：CHANGELOG.md、README.md 首頁版本、未來功能待辦與當日工作日誌請手動補上本版內容。')
    return 0


# ---------------------------------------------------------------- 檢查與打包

def run(cmd: list[str], cwd: Path = ROOT, label: str | None = None) -> None:
    print(f'\n== {label or " ".join(cmd)}', flush=True)
    exe = shutil.which(cmd[0]) or cmd[0]
    r = subprocess.run([exe, *cmd[1:]], cwd=cwd)
    if r.returncode:
        raise SystemExit(f'失敗：{label or " ".join(cmd)}（exit {r.returncode}）')


def cmd_check(args: argparse.Namespace) -> int:
    py = [sys.executable, '-X', 'utf8']
    run([*py, 'tools/run_tests.py'], label='Python／Node／對跑測試')
    run([*py, 'tools/check_assets.py'], label='資產與版本號一致')
    run([*py, 'tools/check_ios_widget.py'], label='iOS 小工具設定')
    run(['flutter', 'analyze', '--no-pub'], cwd=APP, label='flutter analyze')
    run(['flutter', 'test', '--no-pub'], cwd=APP, label='flutter test')
    if args.browser:
        run(['node', 'tools/pwa_browser_check/check.mjs'], label='PWA 真瀏覽器檢查')
    print('\n全部檢查通過')
    return 0


def cmd_build(args: argparse.Namespace) -> int:
    py = [sys.executable, '-X', 'utf8']
    run([*py, 'tools/build_apk.py', '--abi', args.abi], label=f'Android APK（{args.abi}）')
    if args.windows:
        run([*py, 'tools/build_windows.py'], label='Windows zip')
    return 0


# ---------------------------------------------------------------- CI 產物

def gh(*a: str) -> str:
    exe = shutil.which('gh')
    if not exe:
        raise SystemExit('找不到 gh（GitHub CLI），請先安裝並 gh auth login')
    r = subprocess.run([exe, *a], cwd=ROOT, capture_output=True, text=True, encoding='utf-8')
    if r.returncode:
        raise SystemExit(f'gh {" ".join(a)} 失敗：{r.stderr.strip()}')
    return r.stdout


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest().upper()


def write_sha(path: Path) -> str:
    digest = sha256_file(path)
    Path(str(path) + '.sha256').write_bytes(f'{digest}  {path.name}\r\n'.encode('ascii'))
    return digest


def cmd_ci(args: argparse.Namespace) -> int:
    version = current_version()[0]
    run_id = args.run
    if not run_id:
        head = subprocess.run(['git', 'rev-parse', 'HEAD'], cwd=ROOT, capture_output=True, text=True).stdout.strip()
        runs = json.loads(gh('run', 'list', '--workflow', WORKFLOW, '--commit', head, '--limit', '5',
                             '--json', 'databaseId,status,conclusion,headSha'))
        if not runs:
            raise SystemExit(f'HEAD {head[:7]} 還沒有 {WORKFLOW} 的執行（推送了嗎？只改文件不會觸發）')
        run_id = str(runs[0]['databaseId'])
    print(f'build-mobile Run #{run_id}')
    if not args.no_wait:
        exe = shutil.which('gh')
        subprocess.run([exe, 'run', 'watch', run_id, '--exit-status', '--interval', '30'], cwd=ROOT)
    info = json.loads(gh('run', 'view', run_id, '--json', 'conclusion,status,jobs'))
    for j in info.get('jobs', []):
        print(f"  {j['name']}: {j.get('conclusion') or j.get('status')}")
    dest = RELEASE / f'ci_{run_id}'
    if dest.exists():
        shutil.rmtree(dest)
    dest.mkdir(parents=True)
    exe = shutil.which('gh')
    r = subprocess.run([exe, 'run', 'download', run_id, '--dir', str(dest)], cwd=ROOT)
    if r.returncode:
        print('部分產物下載失敗（例如 iOS 工作沒跑成），已下載的照樣處理')
    ipas = sorted(dest.rglob(f'ziwei-{version}-ios-unsigned.ipa'))
    if ipas:
        out = RELEASE / ipas[0].name
        shutil.copy2(ipas[0], out)
        print(f'IPA 歸位：{out.relative_to(ROOT).as_posix()}  {out.stat().st_size:,} bytes  {write_sha(out)}')
    else:
        print(f'沒有找到 ziwei-{version}-ios-unsigned.ipa（iOS 工作失敗或尚未產出）')
    for apk in sorted(dest.rglob('ziwei-*.apk')):
        print(f'CI APK（debug／CI 簽章，與本機版不可互相覆蓋）：{apk.name}  {apk.stat().st_size:,} bytes  {sha256_file(apk)}')
    print(f'CI 產物在 {dest.relative_to(ROOT).as_posix()}（不進版控）')
    return 0 if info.get('conclusion') == 'success' else 1


def cmd_hashes(args: argparse.Namespace) -> int:
    version = args.version or current_version()[0]
    files = sorted(p for p in RELEASE.glob(f'ziwei-{version}*') if p.suffix != '.sha256' and p.is_file())
    if not files:
        print(f'release/ 沒有 {version} 的安裝檔')
        return 1
    print(f'| 檔案 | 大小 | SHA-256 |\n|---|---:|---|')
    for p in files:
        sha = Path(str(p) + '.sha256')
        digest = sha256_file(p)
        if sha.exists() and not sha.read_text(encoding='ascii').upper().startswith(digest):
            print(f'警告：{sha.name} 與實際檔案不符', file=sys.stderr)
        print(f'| `{p.name}` | {p.stat().st_size:,} bytes | `{digest}` |')
    return 0


def cmd_all(args: argparse.Namespace) -> int:
    cmd_check(args)
    cmd_build(args)
    return cmd_hashes(argparse.Namespace(version=None))


def main(argv: list[str] | None = None) -> int:
    if hasattr(sys.stdout, 'reconfigure'):
        sys.stdout.reconfigure(encoding='utf-8')
    ap = argparse.ArgumentParser(description='紫微 App 發版工具（不會自動推送）')
    sub = ap.add_subparsers(dest='cmd', required=True)
    b = sub.add_parser('bump', help='改版本號')
    b.add_argument('version')
    b.add_argument('--build', type=int, help='build 號（預設目前 +1）')
    b.add_argument('--keep-sw', action='store_true', help='PWA 快取號不變（只改 App 時）')
    b.add_argument('--dry-run', action='store_true')
    b.add_argument('--force', action='store_true')
    c = sub.add_parser('check', help='全套檢查')
    c.add_argument('--browser', action='store_true', help='加跑 PWA 真瀏覽器檢查（需要 Chrome／Edge）')
    d = sub.add_parser('build', help='本機打包')
    d.add_argument('--abi', choices=['arm64', 'all'], default='arm64')
    d.add_argument('--windows', action='store_true')
    e = sub.add_parser('ci', help='等 CI 並取回 IPA')
    e.add_argument('--run', help='指定 Run ID（預設 HEAD 的最新一次 build-mobile）')
    e.add_argument('--no-wait', action='store_true')
    h = sub.add_parser('hashes', help='列出安裝檔雜湊')
    h.add_argument('--version')
    a = sub.add_parser('all', help='check → build → hashes')
    a.add_argument('--browser', action='store_true')
    a.add_argument('--abi', choices=['arm64', 'all'], default='arm64')
    a.add_argument('--windows', action='store_true')
    args = ap.parse_args(argv)
    return {'bump': cmd_bump, 'check': cmd_check, 'build': cmd_build, 'ci': cmd_ci,
            'hashes': cmd_hashes, 'all': cmd_all}[args.cmd](args)


if __name__ == '__main__':
    raise SystemExit(main())
