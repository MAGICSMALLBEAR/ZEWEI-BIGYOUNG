"""Windows Release 桌面版打包、驗證與本機安裝部署。

本專案根目錄含中文，Windows CMake／Flutter 桌面工具鏈要在英文路徑建置，所以預設先把
flutter_app 的 lib／assets／windows 與設定檔複製到英文路徑副本（逐檔比對），在副本執行
flutter build windows --release，驗證執行檔與離線資產一致後，打包可攜式 ZIP 到
flutter_app/release/ziwei-<版本>-windows-x64.zip（附 .sha256），紀錄寫到 --log-dir
（預設 .local-tools/，不進版控）。

用法（本機）：
    python tools/build_windows.py --install --shortcut
常用參數：
    --stage DIR        建置副本位置（預設 Windows：C:/ziwei_win_build_<版本>_<build>）
    --in-place         直接在 flutter_app 建置（路徑沒有中文時）
    --flutter PATH     flutter 執行檔（預設：FLUTTER、PATH、C:/src/flutter/bin/flutter.bat）
    --install          部署執行檔與資料夾到本機固定資料夾
    --install-dir DIR  安裝目標資料夾（預設：%LOCALAPPDATA%/ZiweiDesktop）
    --shortcut         在桌面與開始功能表建立「紫微斗數.lnk」捷徑
    --no-zip           略過產生 release/ziwei-<版本>-windows-x64.zip
    --log-dir DIR      建置紀錄與 manifest 輸出資料夾（預設：.local-tools）
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

for stream in (sys.stdout, sys.stderr):
    if hasattr(stream, 'reconfigure'):
        stream.reconfigure(encoding='utf-8', errors='replace')

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / 'flutter_app'
MIN_ASSETS = 83


def run(argv, cwd=None):
    """執行子程序並以 UTF-8 讀取輸出。"""
    return subprocess.run(
        [str(a) for a in argv],
        cwd=None if cwd is None else str(cwd),
        capture_output=True,
        encoding='utf-8',
        errors='replace',
    )


def find_flutter(arg):
    for cand in [arg, os.environ.get('FLUTTER'), shutil.which('flutter'), r'C:\src\flutter\bin\flutter.bat']:
        if cand and Path(cand).exists():
            return Path(cand)
    raise SystemExit('找不到 flutter，請用 --flutter 指定')


def default_install_dir():
    local = os.environ.get('LOCALAPPDATA')
    if local:
        return Path(local) / 'ZiweiDesktop'
    return Path.home() / 'AppData' / 'Local' / 'ZiweiDesktop'


def ensure_not_running(exe_path):
    if os.name != 'nt':
        return
    res = run(['tasklist', '/FI', 'IMAGENAME eq ziwei.exe', '/NH'])
    if 'ziwei.exe' in (res.stdout or '').lower():
        raise SystemExit(
            f'偵測到 ziwei.exe 正在執行，請先關閉「紫微斗數」視窗後再安裝到 {exe_path.parent}'
        )


def sync_install(release_dir, install_dir):
    install_dir.mkdir(parents=True, exist_ok=True)
    ensure_not_running(install_dir / 'ziwei.exe')
    for child in list(install_dir.iterdir()):
        if child.is_dir():
            shutil.rmtree(child)
        else:
            child.unlink()
    for item in release_dir.iterdir():
        dest = install_dir / item.name
        if item.is_dir():
            shutil.copytree(item, dest)
        else:
            shutil.copy2(item, dest)


def create_shortcuts(exe_path, install_dir):
    if os.name != 'nt':
        raise SystemExit('--shortcut 僅支援 Windows')
    ps_script = f"""
$ErrorActionPreference = 'Stop'
$shell = New-Object -ComObject WScript.Shell
$targets = @(
  (Join-Path ([Environment]::GetFolderPath('Desktop')) '紫微斗數.lnk'),
  (Join-Path ([Environment]::GetFolderPath('Programs')) '紫微斗數.lnk')
)
$created = @()
foreach ($lnkPath in $targets) {{
  $dir = Split-Path -Parent $lnkPath
  if (-not (Test-Path $dir)) {{ New-Item -ItemType Directory -Force -Path $dir | Out-Null }}
  $sc = $shell.CreateShortcut($lnkPath)
  $sc.TargetPath = '{str(exe_path).replace("'", "''")}'
  $sc.WorkingDirectory = '{str(install_dir).replace("'", "''")}'
  $sc.IconLocation = '{str(exe_path).replace("'", "''")},0'
  $sc.Description = '紫微斗數離線桌面版'
  $sc.Save()
  $created += $lnkPath
}}
$created | ConvertTo-Json -Compress
"""
    res = run(['powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', ps_script])
    if res.returncode != 0:
        raise SystemExit(f'建立捷徑失敗：{res.stderr or res.stdout}')
    return json.loads((res.stdout or '[]').strip() or '[]')


def main():
    ap = argparse.ArgumentParser(description='打包並驗證 Windows Release 桌面版')
    ap.add_argument('--stage')
    ap.add_argument('--in-place', action='store_true')
    ap.add_argument('--flutter')
    ap.add_argument('--install', action='store_true')
    ap.add_argument('--install-dir', default=str(default_install_dir()))
    ap.add_argument('--shortcut', action='store_true')
    ap.add_argument('--no-zip', action='store_true')
    ap.add_argument('--log-dir', default=str(ROOT / '.local-tools'))
    args = ap.parse_args()

    m = re.search(
        r'^version: (\d+\.\d+\.\d+)\+(\d+)',
        (SOURCE / 'pubspec.yaml').read_text(encoding='utf-8'),
        re.M,
    )
    if not m:
        raise SystemExit('無法從 flutter_app/pubspec.yaml 讀取版本號')
    version, build = m.group(1), m.group(2)
    log_dir = Path(args.log_dir)
    log_dir.mkdir(parents=True, exist_ok=True)
    flutter = find_flutter(args.flutter)

    # 1. 準備建置目錄
    manifest = {}
    if args.in_place:
        stage = SOURCE
        print(f'=== 1. 直接在 {stage} 建置 ===')
    else:
        default_stage = (
            (Path('C:/') if os.name == 'nt' else Path(tempfile.gettempdir()))
            / f'ziwei_win_build_{version.replace(".", "_")}_{build}'
        )
        stage = Path(args.stage) if args.stage else default_stage
        if not str(stage).isascii():
            raise SystemExit(f'建置副本路徑不可含非 ASCII 字元：{stage}')
        stage.mkdir(parents=True, exist_ok=True)
        print(f'=== 1. 複製來源到 {stage} ===')
        for folder in ['lib', 'assets', 'windows']:
            dest = stage / folder
            if dest.exists():
                shutil.rmtree(dest)
            ignore = shutil.ignore_patterns('ephemeral', 'build', '.DS_Store')
            shutil.copytree(SOURCE / folder, dest, ignore=ignore, symlinks=False)
        for name in ['pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml', '.metadata']:
            if (SOURCE / name).is_file():
                shutil.copy2(SOURCE / name, stage / name)

    for folder in ['lib', 'assets', 'windows']:
        for file in sorted((stage / folder).rglob('*')):
            if not file.is_file():
                continue
            rel = file.relative_to(stage)
            if any(part in ('ephemeral', 'build') for part in rel.parts):
                continue
            data = file.read_bytes()
            if not args.in_place:
                assert data == (SOURCE / rel).read_bytes(), f'副本與來源不同：{rel}'
            manifest[rel.as_posix()] = hashlib.sha256(data).hexdigest()
    for name in ['pubspec.yaml', 'analysis_options.yaml']:
        if not args.in_place:
            assert (stage / name).read_bytes() == (SOURCE / name).read_bytes(), name
        manifest[name] = hashlib.sha256((SOURCE / name).read_bytes()).hexdigest()
    (log_dir / f'windows_{version}_source_manifest.json').write_text(
        json.dumps(manifest, indent=2), encoding='utf-8'
    )
    print(f'來源 {len(manifest)} 個檔案已比對並記錄')

    # 2. 建置 Windows Release
    print('\n=== 2. flutter build windows --release ===')
    res = run([flutter, 'build', 'windows', '--release'], cwd=stage)
    build_log = log_dir / f'windows_{version}_build.log'
    build_log.write_text((res.stdout or '') + '\n' + (res.stderr or ''), encoding='utf-8')
    if res.returncode != 0:
        print((res.stdout or '')[-4000:])
        print((res.stderr or '')[-4000:])
        raise SystemExit(f'flutter build windows 失敗（{res.returncode}），完整紀錄：{build_log}')
    print('建置成功')

    # 3. 驗證執行檔與資產
    print('\n=== 3. 驗證執行檔與資產 ===')
    release_dir = stage / 'build/windows/x64/runner/Release'
    required = [
        release_dir / 'ziwei.exe',
        release_dir / 'flutter_windows.dll',
        release_dir / 'data/icudtl.dat',
        release_dir / 'data/app.so',
    ]
    for p in required:
        assert p.is_file() and p.stat().st_size > 0, f'缺少或空的建置輸出：{p}'

    bundled_assets_root = release_dir / 'data/flutter_assets/assets'
    asset_count = 0
    for file in sorted((SOURCE / 'assets').rglob('*')):
        if file.is_file():
            rel = file.relative_to(SOURCE / 'assets')
            target = bundled_assets_root / rel
            assert target.is_file(), f'缺少內建資產：{rel}'
            assert target.read_bytes() == file.read_bytes(), f'內建資產不一致：{rel}'
            asset_count += 1
    assert asset_count >= MIN_ASSETS, f'資產數量異常：{asset_count}'
    print(f'執行檔與 {asset_count} 個離線資產驗證通過')

    # 4. 打包可攜式 ZIP
    zip_out = SOURCE / f'release/ziwei-{version}-windows-x64.zip'
    zip_digest = None
    if not args.no_zip:
        print('\n=== 4. 打包可攜式 ZIP ===')
        zip_out.parent.mkdir(exist_ok=True)
        if zip_out.exists():
            zip_out.unlink()
        with zipfile.ZipFile(zip_out, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as z:
            for file in sorted(release_dir.rglob('*')):
                if file.is_file():
                    z.write(file, f'ziwei-{version}-windows-x64/{file.relative_to(release_dir).as_posix()}')
        with zipfile.ZipFile(zip_out) as z:
            assert z.testzip() is None, 'Windows ZIP 損壞'
        zip_digest = hashlib.sha256(zip_out.read_bytes()).hexdigest().upper()
        Path(str(zip_out) + '.sha256').write_text(f'{zip_digest}  {zip_out.name}\n', encoding='ascii')

    # 5. 本機部署與捷徑
    install_dir = Path(args.install_dir)
    installed_exe = None
    shortcuts = []
    if args.install:
        print(f'\n=== 5. 安裝到 {install_dir} ===')
        sync_install(release_dir, install_dir)
        installed_exe = install_dir / 'ziwei.exe'
        assert installed_exe.is_file(), f'安裝失敗：{installed_exe}'
    if args.shortcut:
        exe_for_shortcut = install_dir / 'ziwei.exe'
        if not exe_for_shortcut.is_file():
            raise SystemExit(f'建立捷徑前請先加上 --install，找不到：{exe_for_shortcut}')
        shortcuts = create_shortcuts(exe_for_shortcut, install_dir)

    metadata = {
        'version': f'{version}+{build}',
        'exe_bytes': (release_dir / 'ziwei.exe').stat().st_size,
        'verified_files': len(manifest),
        'assets': asset_count,
        'zip_path': None if args.no_zip else zip_out.relative_to(ROOT).as_posix(),
        'zip_bytes': None if args.no_zip else zip_out.stat().st_size,
        'zip_mib': None if args.no_zip else round(zip_out.stat().st_size / 1024**2, 1),
        'zip_sha256': zip_digest,
        'installed_exe': None if installed_exe is None else str(installed_exe),
        'shortcuts': shortcuts,
    }
    (log_dir / f'windows_{version}_metadata.json').write_text(
        json.dumps(metadata, indent=2, ensure_ascii=False), encoding='utf-8'
    )
    print('\n=== 完成 ===')
    print(json.dumps(metadata, indent=2, ensure_ascii=False))


if __name__ == '__main__':
    main()
