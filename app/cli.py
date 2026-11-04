"""命令列排盤。

用法:
    python cli.py 1990-07-12 04:56 男
    python cli.py 1990-07-12 04:56 男 --out chart.png
    python cli.py 1990-07-12 04:56 男 --year 2026 --overlay overlay.png
"""
from __future__ import annotations

import argparse
from datetime import datetime

from periods import overlay
from render_chart import render
from render_overlay import render_overlay
from ziwei import MAIN_STARS, chart_from_solar

ZHI = "子丑寅卯辰巳午未申酉戌亥"
PALACE_ORDER = ["命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
                "遷移", "交友", "官祿", "田宅", "福德", "父母"]


def summarize(chart) -> str:
    lines = [
        f"西曆 {chart.birth_solar} {chart.birth_time}　{chart.gender}命",
        f"農曆 {chart.lunar}　{chart.year_gz}年　{chart.bureau}",
        f"命宮 {ZHI[chart.ming_index]}　身宮 {ZHI[chart.shen_index]}",
        "",
    ]
    for name in PALACE_ORDER:
        p = chart.palace(name)
        stars = "、".join(
            s + (f"（{p.sihua[s]}）" if s in p.sihua else "") for s in p.stars
        ) or "（空宮）"
        decade = f"{p.decade[0]:>3}-{p.decade[1]:<3}" if p.decade else "   -   "
        lines.append(f"{p.name}　{ZHI[p.index]}{p.gan}　{decade}　{stars}")
    mains = [s for p in chart.palaces for s in p.stars if s in MAIN_STARS]
    lines += ["", f"十四主星 {len(mains)} 顆；大限"
              + ("順行" if chart.dayun_direction > 0 else "逆行")]
    return "\n".join(lines)


def main() -> None:
    ap = argparse.ArgumentParser(description="紫微斗數排盤（原型）")
    ap.add_argument("date", help="西曆生日 YYYY-MM-DD")
    ap.add_argument("time", help="出生時間 HH:MM（24 小時制）")
    ap.add_argument("gender", choices=["男", "女"])
    ap.add_argument("--out", help="本命盤 PNG 輸出路徑")
    ap.add_argument("--year", type=int, help="流年（西曆），會輸出三盤疊宮摘要")
    ap.add_argument("--overlay", help="三盤疊宮 PNG 輸出路徑")
    args = ap.parse_args()

    dt = datetime.strptime(f"{args.date} {args.time}", "%Y-%m-%d %H:%M")
    chart = chart_from_solar(dt, args.gender)
    print(summarize(chart))

    if args.out:
        render(chart).save(args.out)
        print(f"\n本命盤圖：{args.out}")

    if args.year or args.overlay:
        year = args.year or dt.year + 1
        ov = overlay(chart, year)
        print("\n" + "=" * 40 + "\n")
        print(ov.describe())
        if args.overlay:
            render_overlay(ov, "三盤疊宮").save(args.overlay)
            print(f"\n疊宮圖：{args.overlay}")


if __name__ == "__main__":
    main()
