"""Android Release APK 打包與驗證。

本專案根目錄含中文，Android 工具鏈要在英文路徑建置，所以預設先把 flutter_app 的 lib／assets／android
與設定檔複製到英文路徑副本（逐檔比對），在副本執行 flutter build apk --release，再驗證：
套件名稱與版本、ABI、v2 簽章、與上一版憑證相同、ZIP 完整、資產與來源一致；最後輸出到
flutter_app/release/ziwei-<版本>.apk 與 .sha256，紀錄寫到 --log-dir（預設 .local-tools/，不進版控）。

用法（本機）：
    python tools/build_apk.py
常用參數：
    --stage DIR        建置副本位置（預設 Windows：C:/ziwei_build_<版本>_<build>；其他：系統暫存）
    --in-place         直接在 flutter_app 建置（路徑沒有中文時，例如 CI）
    --flutter PATH     flutter 執行檔（預設：環境變數 FLUTTER、PATH 上的 flutter、C:/src/flutter/bin/flutter.bat）
    --android-sdk DIR  Android SDK（預設：ANDROID_HOME／ANDROID_SDK_ROOT／%LOCALAPPDATA%/Android/Sdk）
    --java PATH        執行 apksigner 的 java（預設：JAVA_HOME、PATH、~/.bubblewrap/jdk 內的 JDK）
    --prev-apk PATH    比對憑證的上一版 APK（預設：release/ 內版本最新且小於本版者）
    --no-compare-prev  不比對上一版憑證（例如 CI 沒有上一版 APK）
    --allow-debug-sign 沒有 key.properties／release.jks 時仍繼續（只適合測試，不可覆蓋安裝正式版）
    --abi arm64|all    arm64（預設，0.78.0 起）：只含 64 位元 ARM，約 30 MB，輸出 ziwei-<版本>.apk；
                       all：三種 ABI 通用版約 68 MB，輸出 ziwei-<版本>-universal.apk（舊 32 位元手機或 x86 模擬器用）。
                       兩者 versionCode 相同（不用 --split-per-abi，那會把 versionCode 乘 1000，之後無法改回通用版覆蓋安裝）。

簽章檔 flutter_app/android/key.properties 與 android/app/release.jks 不進版控，只在本機。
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

# Windows 主控台預設 cp950：輸出與子程序讀取一律用 UTF-8，讀不懂的位元組以替代字元顯示，不再中斷
for stream in (sys.stdout, sys.stderr):
    if hasattr(stream, 'reconfigure'):
        stream.reconfigure(encoding='utf-8', errors='replace')

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / 'flutter_app'
ABI_SETS = {
    'arm64': ({'arm64-v8a'}, ['--target-platform', 'android-arm64'], ''),
    'all': ({'armeabi-v7a', 'arm64-v8a', 'x86_64'}, [], '-universal'),
}
MIN_ASSETS = 83


def run(argv, cwd=None):
    """執行子程序並以 UTF-8 讀取輸出（Flutter／Gradle 的輸出含中文路徑與符號）。"""
    return subprocess.run([str(a) for a in argv], cwd=None if cwd is None else str(cwd),
                          capture_output=True, encoding='utf-8', errors='replace')


def version_key(v):
    return tuple(int(x) for x in v.split('.'))


def find_flutter(arg):
    for cand in [arg, os.environ.get('FLUTTER'), shutil.which('flutter'), r'C:\src\flutter\bin\flutter.bat']:
        if cand and Path(cand).exists():
            return Path(cand)
    raise SystemExit('找不到 flutter，請用 --flutter 指定')


def find_sdk(arg):
    local = os.environ.get('LOCALAPPDATA')
    for cand in [arg, os.environ.get('ANDROID_HOME'), os.environ.get('ANDROID_SDK_ROOT'),
                 local and str(Path(local) / 'Android' / 'Sdk')]:
        if cand and (Path(cand) / 'build-tools').is_dir():
            return Path(cand)
    raise SystemExit('找不到 Android SDK，請用 --android-sdk 指定')


def find_build_tools(sdk):
    versions = [p for p in (sdk / 'build-tools').iterdir()
                if p.is_dir() and re.fullmatch(r'\d+(\.\d+)*', p.name) and (p / 'lib' / 'apksigner.jar').exists()]
    if not versions:
        raise SystemExit(f'{sdk}/build-tools 內沒有含 apksigner 的版本')
    return max(versions, key=lambda p: version_key(p.name))


def find_java(arg):
    exe = 'java.exe' if os.name == 'nt' else 'java'
    cands = [arg]
    if os.environ.get('JAVA_HOME'):
        cands.append(str(Path(os.environ['JAVA_HOME']) / 'bin' / exe))
    cands.append(shutil.which('java'))
    jdk_root = Path.home() / '.bubblewrap' / 'jdk'
    if jdk_root.is_dir():
        cands += [str(p / 'bin' / exe) for p in sorted(jdk_root.iterdir(), reverse=True)]
    for cand in cands:
        if cand and Path(cand).exists():
            return Path(cand)
    raise SystemExit('找不到 java（執行 apksigner 用），請用 --java 指定')


def main():
    ap = argparse.ArgumentParser(description='打包並驗證 Android Release APK')
    ap.add_argument('--stage')
    ap.add_argument('--in-place', action='store_true')
    ap.add_argument('--flutter')
    ap.add_argument('--android-sdk')
    ap.add_argument('--java')
    ap.add_argument('--prev-apk')
    ap.add_argument('--no-compare-prev', action='store_true')
    ap.add_argument('--allow-debug-sign', action='store_true')
    ap.add_argument('--log-dir', default=str(ROOT / '.local-tools'))
    ap.add_argument('--abi', choices=sorted(ABI_SETS), default='arm64')
    args = ap.parse_args()
    expected_abis, abi_flags, out_suffix = ABI_SETS[args.abi]

    m = re.search(r'^version: (\d+\.\d+\.\d+)\+(\d+)', (SOURCE / 'pubspec.yaml').read_text(encoding='utf-8'), re.M)
    version, build = m.group(1), m.group(2)
    log_dir = Path(args.log_dir)
    log_dir.mkdir(parents=True, exist_ok=True)
    signed_release = (SOURCE / 'android/key.properties').is_file() and (SOURCE / 'android/app/release.jks').is_file()
    if not signed_release and not args.allow_debug_sign:
        raise SystemExit('缺 android/key.properties 或 android/app/release.jks（正式簽章）；只測試打包請加 --allow-debug-sign')

    prev = None
    if not args.no_compare_prev:
        if args.prev_apk:
            prev = Path(args.prev_apk)
        else:
            older = sorted((p for p in (SOURCE / 'release').glob('ziwei-*.apk')
                            if re.fullmatch(r'ziwei-\d+\.\d+\.\d+(-universal)?', p.stem)
                            and version_key(p.stem[6:].removesuffix('-universal')) < version_key(version)),
                           key=lambda p: version_key(p.stem[6:].removesuffix('-universal')))
            if not older:
                raise SystemExit('找不到上一版 APK 做憑證比對；用 --prev-apk 指定或加 --no-compare-prev')
            prev = older[-1]
        if not prev.is_file():
            raise SystemExit(f'找不到上一版 APK：{prev}')

    flutter = find_flutter(args.flutter)
    sdk = find_sdk(args.android_sdk)
    build_tools = find_build_tools(sdk)
    java = find_java(args.java)

    # 1. 建置位置
    manifest = {}
    if args.in_place:
        stage = SOURCE
        print(f'=== 1. 直接在 {stage} 建置 ===')
    else:
        default_stage = (Path('C:/') if os.name == 'nt' else Path(tempfile.gettempdir())) / f'ziwei_build_{version.replace(".", "_")}_{build}'
        stage = Path(args.stage) if args.stage else default_stage
        if not str(stage).isascii():
            raise SystemExit(f'建置副本路徑不可含非 ASCII 字元：{stage}')
        stage.mkdir(parents=True, exist_ok=True)
        print(f'=== 1. 複製來源到 {stage}（上一版 {prev.name if prev else "不比對"}）===')
        for folder in ['lib', 'assets', 'android']:
            dest = stage / folder
            if dest.exists():
                shutil.rmtree(dest)
            shutil.copytree(SOURCE / folder, dest,
                            ignore=shutil.ignore_patterns('.gradle', 'build', '.cxx', '.DS_Store', 'GeneratedPluginRegistrant.java'))
        for name in ['pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml', '.metadata']:
            if (SOURCE / name).is_file():
                shutil.copy2(SOURCE / name, stage / name)
    for folder in ['lib', 'assets', 'android']:
        for file in sorted((stage / folder).rglob('*')):
            if not file.is_file():
                continue
            rel = file.relative_to(stage)
            if (file.name in ['key.properties', 'local.properties', 'GeneratedPluginRegistrant.java'] or file.suffix == '.jks'
                    or any(part in ('build', '.gradle', '.cxx') for part in rel.parts)):
                continue
            data = file.read_bytes()
            if not args.in_place:
                assert data == (SOURCE / rel).read_bytes(), f'副本與來源不同：{rel}'
            manifest[rel.as_posix()] = hashlib.sha256(data).hexdigest()
    for name in ['pubspec.yaml', 'analysis_options.yaml']:
        if not args.in_place:
            assert (stage / name).read_bytes() == (SOURCE / name).read_bytes(), name
        manifest[name] = hashlib.sha256((SOURCE / name).read_bytes()).hexdigest()
    (log_dir / f'apk_{version}_source_manifest.json').write_text(json.dumps(manifest, indent=2), encoding='utf-8')
    print(f'來源 {len(manifest)} 個檔案已比對並記錄')

    # 2. 建置
    print(f'\n=== 2. flutter build apk --release（ABI：{", ".join(sorted(expected_abis))}）===')
    res = run([flutter, 'build', 'apk', '--release', *abi_flags], cwd=stage)
    (log_dir / f'apk_{version}_build.log').write_text(res.stdout + '\n' + res.stderr, encoding='utf-8')
    if res.returncode != 0:
        print(res.stdout[-4000:])
        print(res.stderr[-4000:])
        raise SystemExit(f'flutter build apk 失敗（{res.returncode}），完整紀錄：{log_dir / f"apk_{version}_build.log"}')
    print('建置成功')

    # 3. 驗證
    print('\n=== 3. 驗證套件、簽章與內容 ===')
    apk = stage / 'build/app/outputs/flutter-apk/app-release.apk'

    def tool(argv, log):
        r = run(argv)
        out = (r.stdout or '') + (r.stderr or '')
        (log_dir / log).write_text(out, encoding='utf-8')
        if r.returncode:
            raise SystemExit(f'{Path(str(argv[0])).name} 失敗：{out[-2000:]}')
        return out

    aapt2 = build_tools / ('aapt2.exe' if os.name == 'nt' else 'aapt2')
    apksigner = [java, '-jar', build_tools / 'lib' / 'apksigner.jar']
    badging = tool([aapt2, 'dump', 'badging', apk], f'apk_{version}_badging.log')
    assert "name='tw.dageng.ziwei'" in badging
    assert f"versionCode='{build}'" in badging and f"versionName='{version}'" in badging
    assert "minSdkVersion:'24'" in badging and "targetSdkVersion:'36'" in badging
    abis = set(re.findall(r"'([^']+)'", re.search(r'native-code: (.+)', badging).group(1)))
    assert abis == expected_abis, abis

    signed = tool([*apksigner, 'verify', '--verbose', '--print-certs', apk], f'apk_{version}_signature.log')
    assert 'Verified using v2 scheme (APK Signature Scheme v2): true' in signed
    assert 'Number of signers: 1' in signed
    certificate = re.search(r'certificate SHA-256 digest: ([0-9a-fA-F]+)', signed).group(1).lower()
    if prev:
        previous = tool([*apksigner, 'verify', '--verbose', '--print-certs', prev], f'apk_{version}_signature_ref.log')
        old_cert = re.search(r'certificate SHA-256 digest: ([0-9a-fA-F]+)', previous).group(1).lower()
        assert certificate == old_cert, '簽章憑證與上一版不同，手機無法覆蓋安裝'

    asset_count = 0
    with zipfile.ZipFile(apk) as z:
        assert z.testzip() is None, 'APK ZIP 損壞'
        assert not any(n.endswith(('.jks', 'key.properties')) for n in z.namelist()), 'APK 內含簽章檔'
        for file in sorted((SOURCE / 'assets').rglob('*')):
            if file.is_file():
                assert z.read('assets/flutter_assets/' + file.relative_to(SOURCE).as_posix()) == file.read_bytes(), str(file)
                asset_count += 1
    assert asset_count >= MIN_ASSETS, asset_count

    # 4. 輸出
    out = SOURCE / f'release/ziwei-{version}{out_suffix}.apk'
    out.parent.mkdir(exist_ok=True)
    if out.resolve() != apk.resolve():
        if out.exists():
            out.unlink()
        shutil.copy2(apk, out)
    digest = hashlib.sha256(apk.read_bytes()).hexdigest().upper()
    assert hashlib.sha256(out.read_bytes()).hexdigest().upper() == digest
    Path(str(out) + '.sha256').write_text(f'{digest}  {out.name}\n', encoding='ascii')

    metadata = dict(version=f'{version}+{build}', path=out.relative_to(ROOT).as_posix(),
                    bytes=out.stat().st_size, mib=round(out.stat().st_size / 1024**2, 1),
                    sha256=digest, certificate_sha256=certificate, release_signed=signed_release,
                    verified_files=len(manifest), assets=asset_count, zip_ok=True,
                    signature_matches_previous=bool(prev), previous=prev.name if prev else None,
                    abis=sorted(expected_abis), min_sdk=24, target_sdk=36, build_tools=build_tools.name)
    (log_dir / f'apk_{version}{out_suffix}_metadata.json').write_text(json.dumps(metadata, indent=2, ensure_ascii=False), encoding='utf-8')
    print('\n=== 4. 完成 ===')
    print(json.dumps(metadata, indent=2, ensure_ascii=False))


if __name__ == '__main__':
    main()
