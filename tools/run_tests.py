"""一次跑完 Python 與 Node 的對跑測試，任何一支失敗就回傳非零（給 CI 與本機用）。

部分舊測試失敗時只印 FAIL 而不 sys.exit(1)，所以除了結束碼也檢查輸出：
任一行以 FAIL 開頭、或出現 Traceback，都算失敗。

用法：
    python tools/run_tests.py            # 兩套都跑
    python tools/run_tests.py python     # 只跑 Python
    python tools/run_tests.py node       # 只跑 Node
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FAIL_LINE = re.compile(r"^\s*FAIL\b", re.M)


def suites(which: set[str]) -> list[tuple[str, list[str], Path]]:
    out: list[tuple[str, list[str], Path]] = []
    if "python" in which:
        for f in sorted((ROOT / "app").glob("test_*.py")):
            out.append((f"py   {f.name}", [sys.executable, "-X", "utf8", f.name], ROOT / "app"))
    if "node" in which:
        node = shutil.which("node")
        if not node:
            sys.exit("找不到 node，無法跑 mobile/ 的測試")
        for f in sorted((ROOT / "mobile").glob("*_test.mjs")):
            out.append((f"node {f.name}", [node, f.name], ROOT / "mobile"))
        # 三語言對跑（Python 產生 app/fixtures/expected.json，JS 逐盤比對，含主題報告三種時間層）
        out.append(("node parity.mjs", [node, "parity.mjs"], ROOT / "mobile"))
    return out


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    which = set(sys.argv[1:]) or {"python", "node"}
    bad = which - {"python", "node"}
    if bad:
        sys.exit(f"未知的測試組：{', '.join(sorted(bad))}")

    env = {**os.environ, "PYTHONIOENCODING": "utf-8", "PYTHONUTF8": "1"}
    failed: list[str] = []
    for name, cmd, cwd in suites(which):
        t0 = time.time()
        p = subprocess.run(cmd, cwd=cwd, env=env, capture_output=True,
                           text=True, encoding="utf-8", errors="replace")
        output = (p.stdout or "") + (p.stderr or "")
        ok = p.returncode == 0 and not FAIL_LINE.search(output) and "Traceback" not in output
        print(f"{'ok  ' if ok else 'FAIL'}  {name}  ({time.time() - t0:.1f}s)")
        if not ok:
            failed.append(name)
            print("\n".join("      " + line for line in output.strip().splitlines()[-30:]))

    print()
    if failed:
        print(f"{len(failed)} 組失敗：{', '.join(failed)}")
        return 1
    print("全部通過")
    return 0


if __name__ == "__main__":
    sys.exit(main())
