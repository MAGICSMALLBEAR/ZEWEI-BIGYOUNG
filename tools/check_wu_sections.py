"""吳明光課程分節回看時間全量檢查：以逐字稿比對 61 分節的標題與重點。

做法：分節標題＋重點取中文二字詞（去常用虛詞），在同一部影片的逐字稿以 90 秒視窗計分
（詞頻倒數加權）。列出「標示時間的分數」與「全片最佳視窗」，差距大的分節需人工看原片。
用法：python tools/check_wu_sections.py [--json 輸出路徑]
"""
from __future__ import annotations

import json
import math
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from wu_norm import norm  # noqa: E402

LECT = json.loads((ROOT / "knowledge/wu_lectures.json").read_text(encoding="utf-8"))
TRANS = ROOT / "ocr/transcripts/吳明光"
WINDOW = 90
STOP = set("我們這個一個就是所以那麼然後的話可以如果因為他們你們什麼時候還是或者已經"
           "所謂沒有不是是不老師同學大家今天課程一下這樣那個比較進行以及透過結合觀察整理")


def secs(t: str) -> int:
    parts = [int(x) for x in t.split(":")]
    return parts[0] * 60 + parts[1] if len(parts) == 2 else parts[0] * 3600 + parts[1] * 60 + parts[2]


def lines_of(video: int):
    f = next(TRANS.glob(f"{video:02d}_*.txt"))
    out = []
    for ln in f.read_text(encoding="utf-8").splitlines():
        m = re.match(r"\[(\d+:\d+(?::\d+)?)\]\s*(.*)", ln)
        if m:
            out.append((secs(m.group(1)), norm(m.group(2))))
    return out


def bigrams(s: str):
    s = re.sub(r"[^\u4e00-\u9fff]", "", s)
    return [s[i:i + 2] for i in range(len(s) - 1)
            if not (s[i] in STOP and s[i + 1] in STOP)]


def analyze() -> list[dict]:
    """每個分節的標示時間分數、全片最佳視窗與旗標"""
    report = []
    for ep in LECT["episodes"]:
        video = ep["video"]
        lines = lines_of(video)
        end = lines[-1][0] if lines else 0
        # 每個起點（逐字稿行）的 90 秒視窗詞袋
        windows = []
        for i, (t0, _) in enumerate(lines):
            bag = Counter()
            for t, txt in lines[i:]:
                if t >= t0 + WINDOW:
                    break
                bag.update(bigrams(txt))
            windows.append((t0, bag))
        df = Counter()
        for _, bag in windows:
            df.update(set(bag))
        n = len(windows)
        prev = -1
        for sec in ep["sections"]:
            t = secs(sec["time"])
            kw = Counter(bigrams(sec["title"] + "".join(sec.get("points", []))))
            def score(bag):
                return sum(min(c, 3) * math.log(n / (1 + df[w])) for w, c in kw.items() if w in bag
                           for c in [bag[w]])
            scored = [(score(bag), t0) for t0, bag in windows]
            best_s, best_t = max(scored)
            # 標示時間：取起點最接近（不超過）標示時間的視窗，前後 30 秒取最大
            near = max((s for s, t0 in scored if t - 30 <= t0 <= t + 30), default=0.0)
            ratio = near / best_s if best_s else 1.0
            flag = []
            if t > end + 5:
                flag.append("超過片長")
            if t <= prev:
                flag.append("順序倒置")
            if ratio < 0.5 and abs(best_t - t) > 60:
                flag.append("內容較符合他處")
            prev = t
            report.append({"video": video, "time": sec["time"], "title": sec["title"],
                           "score": round(near, 1), "best": round(best_s, 1),
                           "best_time": f"{best_t // 60:02d}:{best_t % 60:02d}",
                           "ratio": round(ratio, 2), "flags": flag})
    return report


def main() -> None:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    report = analyze()
    if "--json" in sys.argv:
        Path(sys.argv[sys.argv.index("--json") + 1]).write_text(
            json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    for r in report:
        mark = "⚠ " + "、".join(r["flags"]) if r["flags"] else "OK"
        print(f"{r['video']:>2} {r['time']:>6} → 最佳 {r['best_time']:>6} 比 {r['ratio']:.2f}  {mark}  {r['title']}")
    print(f"共 {len(report)} 分節，需人工確認 {sum(1 for r in report if r['flags'])} 項")


if __name__ == "__main__":
    main()
