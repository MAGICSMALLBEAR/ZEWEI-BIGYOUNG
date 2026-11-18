"""在暫存副本重建教材資產，比對來源與兩端產物；不修改工作目錄。"""
from __future__ import annotations

import json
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
    for name in ("cities", "almanac", "lecture_pages"):
        if payload(ROOT / "mobile" / f"{name}.json") != payload(ROOT / "flutter_app/assets" / f"{name}.json"):
            failures.append(f"{name}.json: Flutter/PWA mismatch")
    for name in failures:
        print(f"FAIL {name}")
    print(f"{'FAIL' if failures else 'PASS'} generated assets ({len(failures)} mismatches)")
    return int(bool(failures))


if __name__ == "__main__":
    raise SystemExit(main())
