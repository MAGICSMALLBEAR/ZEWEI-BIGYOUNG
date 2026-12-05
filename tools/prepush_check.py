"""推送前檢查（由 tools/git-hooks/pre-push 呼叫）。

依這次推送實際改到的檔案決定要跑哪些檢查：
- 只改文件（docs/、*.md、flutter_app/release/ 的雜湊紀錄）→ 不跑測試，直接放行。
- 改到 app/、mobile/、knowledge/、tools/ → `run_tests.py`＋`check_assets.py`。
- 改到 flutter_app/（release/ 除外）→ 另跑 `flutter analyze`。

另外擋下「最後一個提交帶 [skip ci] 但這次推送含程式碼」的情況：
GitHub 只看推送最後一個提交的訊息，帶 [skip ci] 會讓前面的程式碼提交整批不跑 CI
（12-02 就因此帶著編譯錯誤停在 main 一天）。文件提交已由 workflow 的 paths 篩掉，
不需要再手寫 [skip ci]。

略過檢查：`ZIWEI_SKIP_PREPUSH=1 git push`（只在確定要跳過時用）。
只想看會跑什麼：`python tools/prepush_check.py --dry-run < 推送參數`。
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ZERO = "0" * 40

DOC_PREFIXES = ("docs/", "flutter_app/release/", ".vscode/")
ENGINE_PREFIXES = ("app/", "mobile/", "knowledge/", "tools/", ".github/workflows/")


def git(*args: str) -> str:
    p = subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True,
                       encoding="utf-8", errors="replace")
    if p.returncode != 0:
        raise RuntimeError(p.stderr.strip() or f"git {' '.join(args)} 失敗")
    return p.stdout


def is_doc(path: str) -> bool:
    return path.startswith(DOC_PREFIXES) or path.lower().endswith(".md")


def classify(paths: list[str]) -> dict[str, bool]:
    code = [p for p in paths if not is_doc(p)]
    return {
        "code": bool(code),
        "engine": any(p.startswith(ENGINE_PREFIXES) for p in code),
        "flutter": any(p.startswith("flutter_app/") for p in code),
    }


def changed_paths(local_sha: str, remote_sha: str) -> list[str]:
    if local_sha == ZERO:  # 刪除遠端分支
        return []
    if remote_sha == ZERO:  # 新分支：和 origin/main 的分岔點比
        try:
            base = git("merge-base", local_sha, "origin/main").strip()
        except RuntimeError:
            base = ""
        rng = f"{base}..{local_sha}" if base else local_sha
    else:
        rng = f"{remote_sha}..{local_sha}"
    out = git("diff", "--name-only", rng) if ".." in rng else git(
        "show", "--name-only", "--format=", rng)
    return [line.strip() for line in out.splitlines() if line.strip()]


def tip_has_skip_ci(local_sha: str) -> bool:
    msg = git("log", "-1", "--format=%B", local_sha).lower()
    return any(tag in msg for tag in ("[skip ci]", "[ci skip]", "[no ci]", "[skip actions]"))


def run(label: str, cmd: list[str], cwd: Path) -> bool:
    print(f"[pre-push] {label} …", flush=True)
    p = subprocess.run(cmd, cwd=cwd)
    if p.returncode != 0:
        print(f"[pre-push] ✗ {label} 失敗", flush=True)
        return False
    print(f"[pre-push] ✓ {label}", flush=True)
    return True


def main(argv: list[str]) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    dry = "--dry-run" in argv
    if os.environ.get("ZIWEI_SKIP_PREPUSH") == "1":
        print("[pre-push] ZIWEI_SKIP_PREPUSH=1，略過檢查")
        return 0

    paths: list[str] = []
    tips: list[str] = []
    for line in sys.stdin.read().splitlines():
        parts = line.split()
        if len(parts) != 4:
            continue
        _lref, lsha, _rref, rsha = parts
        paths += changed_paths(lsha, rsha)
        if lsha != ZERO:
            tips.append(lsha)
    paths = sorted(set(paths))
    kind = classify(paths)

    if kind["code"] and any(tip_has_skip_ci(t) for t in tips):
        print("[pre-push] ✗ 最後一個提交帶 [skip ci]，但這次推送含程式碼變更，CI 會整批不跑。")
        print("           文件提交已由 workflow 的 paths 自動略過，請改掉提交訊息再推。")
        return 1
    if not kind["code"]:
        print(f"[pre-push] 只有文件／雜湊紀錄變更（{len(paths)} 檔），不跑測試")
        return 0

    plan: list[tuple[str, list[str], Path]] = []
    py = sys.executable
    if kind["engine"] or kind["flutter"]:
        plan.append(("Python／Node 測試", [py, "tools/run_tests.py"], ROOT))
        plan.append(("共用資產一致性", [py, "tools/check_assets.py"], ROOT))
    if kind["flutter"]:
        flutter = shutil.which("flutter") or shutil.which("flutter.bat")
        if not flutter:
            print("[pre-push] ✗ 改到 flutter_app/ 但找不到 flutter，無法跑 analyze")
            return 1
        plan.append(("flutter analyze", [flutter, "analyze", "--no-pub"], ROOT / "flutter_app"))
        plan.append(("iOS 小工具設定", [py, "tools/check_ios_widget.py"], ROOT))

    if dry:
        print(f"[pre-push] 變更 {len(paths)} 檔，將執行：")
        for label, cmd, _ in plan:
            print(f"  - {label}: {' '.join(Path(c).name if i == 0 else c for i, c in enumerate(cmd))}")
        return 0
    for label, cmd, cwd in plan:
        if not run(label, cmd, cwd):
            print("[pre-push] 推送已取消；修好後再推，或確定要略過時用 ZIWEI_SKIP_PREPUSH=1")
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
