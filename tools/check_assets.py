"""在暫存副本重建教材資產，比對來源與兩端產物；不修改工作目錄。"""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def payload(path: Path):
    text = path.read_text(encoding="utf-8")
    if path.suffix == ".js":
        text = text.split("=", 1)[1].strip().removesuffix(";")
    return json.loads(text)


def check_versions(failures: list[str]) -> None:
    pub_raw = (ROOT / "flutter_app" / "pubspec.yaml").read_text(encoding="utf-8")
    ver_dart_raw = (ROOT / "flutter_app" / "lib" / "app_version.dart").read_text(encoding="utf-8")
    app_js_raw = (ROOT / "mobile" / "app.js").read_text(encoding="utf-8")
    sw_js_raw = (ROOT / "mobile" / "sw.js").read_text(encoding="utf-8")

    m_pub = re.search(r"^version:\s*(\d+\.\d+\.\d+)\+(\d+)", pub_raw, re.M)
    m_dart_v = re.search(r"const String appVersion\s*=\s*'([^']+)';", ver_dart_raw)
    m_dart_b = re.search(r"const int appBuildNumber\s*=\s*(\d+);", ver_dart_raw)
    m_js_v = re.search(r"const APP_VERSION\s*=\s*'([^']+)';", app_js_raw)
    m_js_sw = re.search(r"const APP_SW_VERSION\s*=\s*'([^']+)';", app_js_raw)
    m_sw = re.search(r"const VERSION\s*=\s*'([^']+)';", sw_js_raw)

    if not m_pub:
        failures.append("flutter_app/pubspec.yaml: 找不到 version")
        return
    pub_v, pub_b = m_pub.group(1), m_pub.group(2)
    if not m_dart_v or m_dart_v.group(1) != pub_v or not m_dart_b or m_dart_b.group(1) != pub_b:
        failures.append(f"flutter_app/lib/app_version.dart: 與 pubspec.yaml ({pub_v}+{pub_b}) 不一致")
    if not m_js_v or m_js_v.group(1) != pub_v:
        failures.append(f"mobile/app.js APP_VERSION: 與 pubspec.yaml ({pub_v}) 不一致")
    if not m_sw or not m_js_sw or m_js_sw.group(1) != m_sw.group(1):
        failures.append("mobile/app.js APP_SW_VERSION 與 mobile/sw.js VERSION 不一致")


def main() -> int:
    failures: list[str] = []
    with tempfile.TemporaryDirectory(prefix="ziwei-assets-") as directory:
        temp = Path(directory)
        shutil.copytree(ROOT / "knowledge", temp / "knowledge")
        for name in ("tools", "mobile", "flutter_app/assets"):
            (temp / name).mkdir(parents=True)
        for name in ("build_kb_js.py", "build_patterns.py"):
            shutil.copy2(ROOT / "tools" / name, temp / "tools" / name)
            subprocess.run([sys.executable, "-X", "utf8", str(temp / "tools" / name)],
                           check=True, capture_output=True)
        for folder in ("mobile", "flutter_app/assets"):
            for generated in (temp / folder).iterdir():
                actual = ROOT / folder / generated.name
                if not actual.exists() or payload(actual) != payload(generated):
                    failures.append(str(actual.relative_to(ROOT)))
    # 這些資料的完整產生器需要離線 OCR 或外部資料集；CI 先保證雙端一致。
    for name in ("cities", "almanac", "lecture_pages", "learning_path"):
        if payload(ROOT / "mobile" / f"{name}.json") != payload(ROOT / "flutter_app/assets" / f"{name}.json"):
            failures.append(f"{name}.json: Flutter/PWA mismatch")
    # 三師說法對照（F8）：由 kb.json + teachers.json 重算，必須與兩端資產相同
    sys.path.insert(0, str(ROOT / "tools"))
    import build_teacher_compare
    expected = build_teacher_compare.build()
    for out in build_teacher_compare.OUTS:
        if not out.exists() or payload(out) != expected:
            failures.append(f"{out.relative_to(ROOT)}: 請重跑 tools/build_teacher_compare.py")
    # Dart 排盤引擎編譯版（T3）：mobile/ziwei_dart.js 檔頭雜湊須與 ziwei.dart＋entry.dart 相同
    import build_engine_js
    failures.extend(build_engine_js.check())
    check_versions(failures)
    for name in failures:
        print(f"FAIL {name}")
    print(f"{'FAIL' if failures else 'PASS'} generated assets ({len(failures)} mismatches)")
    return int(bool(failures))


if __name__ == "__main__":
    raise SystemExit(main())
