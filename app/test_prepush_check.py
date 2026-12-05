"""tools/prepush_check.py 的分類規則。"""
import importlib.util
import sys
from pathlib import Path

spec = importlib.util.spec_from_file_location(
    "prepush_check", Path(__file__).resolve().parent.parent / "tools" / "prepush_check.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

cases = [
    (["docs/a.md", "README.md", "flutter_app/release/ziwei-0.77.0.apk.sha256"], dict(code=False, engine=False, flutter=False)),
    (["mobile/app.js"], dict(code=True, engine=True, flutter=False)),
    (["flutter_app/lib/main.dart", "docs/x.md"], dict(code=True, engine=False, flutter=True)),
    (["flutter_app/README.md"], dict(code=False, engine=False, flutter=False)),
    ([".github/workflows/test.yml"], dict(code=True, engine=True, flutter=False)),
    (["knowledge/patterns.json", "flutter_app/assets/x.json"], dict(code=True, engine=True, flutter=True)),
]
bad = 0
for paths, want in cases:
    got = m.classify(paths)
    if got != want:
        bad += 1
        print("FAIL", paths, got, want)
if bad:
    sys.exit(1)
print(f"prepush classify ok ({len(cases)} cases)")
