"""命令列排盤。

用法:
    python cli.py 1990-07-12 04:56 男
    python cli.py 1990-07-12 04:56 男 --out chart.png
    python cli.py 1990-07-12 04:56 男 --year 2026 --overlay overlay.png
    python cli.py 1990-07-12 04:56 男 --leap 下月 --twin 2          # 門派設定、雙胞胎次胎
    python cli.py 1990-07-12 04:56 男 --year 2026 --month 3 --day 15 --hour 卯   # 流月／流日／流時
"""
from __future__ import annotations

import argparse
from datetime import datetime

from periods import day_period, hour_period, month_period, overlay
from render_chart import render
from render_overlay import render_overlay
from ziwei import (GENG_VARIANTS, LATE_ZI_OPTIONS, LEAP_OPTIONS, MAIN_STARS,
                   chart_from_solar)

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
    ap.add_argument("--geng", choices=list(GENG_VARIANTS), default="陽武同相", help="庚干四化")
    ap.add_argument("--late-zi", choices=list(LATE_ZI_OPTIONS), default="隔日", help="晚子時日期")
    ap.add_argument("--leap", choices=list(LEAP_OPTIONS), default="月中", help="閏月規則（預設月中）")
    ap.add_argument("--twin", type=int, choices=range(1, 13), default=1, help="2＝同性別雙胞胎次胎（遷移宮立極）")
    ap.add_argument("--childhood", choices=["全書童限", "小限"], default="全書童限")
    ap.add_argument("--multiple-birth-palace", choices=PALACE_ORDER, default="命宮", help="第三胎起手動指定原盤立極宮位")
    ap.add_argument("--month", type=int, help="流月（農曆月，需搭配 --year）")
    ap.add_argument("--leap-month", action="store_true", help="--month 為閏月")
    ap.add_argument("--day", type=int, help="流日（農曆日，需搭配 --month）")
    ap.add_argument("--hour", choices=list(ZHI), help="流時（地支，需搭配 --day）")
    args = ap.parse_args()

    dt = datetime.strptime(f"{args.date} {args.time}", "%Y-%m-%d %H:%M")
    chart = chart_from_solar(dt, args.gender, args.late_zi == "隔日", geng=args.geng,
                             leap=args.leap, twin_order=args.twin, childhood=args.childhood, multiple_birth_palace=args.multiple_birth_palace)
    print(summarize(chart))

    if args.month:
        year = args.year or dt.year + 1
        layers = [month_period(chart, year, args.month, args.leap_month)]
        if args.day:
            dp, solar = day_period(chart, year, args.month, args.day, args.leap_month)
            layers.append(dp)
            if args.hour:
                layers.append(hour_period(chart, dp, ZHI.index(args.hour)))
            print(f"\n流日國曆 {solar}")
        for per in layers:
            hua = "、".join(f"{star}化{mk}" for star, mk in per.sihua.items())
            print(f"{per.kind} {per.label}　命宮在本命{chart.palaces[per.ming_index].name}（{ZHI[per.ming_index]}）　{hua}")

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
