"""門派設定、雙胞胎立極、流月／流日／流時、神煞雜曜：與 Flutter 版對跑。

對照資料 fixtures/school_flow.json 由 flutter_app/tool/export_school_flow.dart 產生。
用法：python test_school_flow.py
"""
from __future__ import annotations

import json
import sys
from datetime import datetime
from pathlib import Path

from periods import (day_period, hour_period, leap_month_of, month_period,
                     days_in_lunar_month, solar_from_lunar)
from shensha import SHENSHA_LIST, shensha_by_palace, shensha_of
from ziwei import GAN, ZHI, chart_from_solar

DATA = json.loads((Path(__file__).parent / "fixtures" / "school_flow.json").read_text(encoding="utf-8"))
fails: list[str] = []


def check(ok: bool, msg: str) -> None:
    if not ok:
        fails.append(msg)


def make_chart(inp, school, twin=1):
    y, m, d, h, mi, g = inp
    return chart_from_solar(datetime(y, m, d, h, mi), g, school["lateZi"] == "隔日",
                            geng=school["geng"], leap=school["leap"], twin_order=twin)


def period_json(p):
    # Python 的 sihua 是 星→化；Flutter 是 化→星
    return {"label": p.label, "gan": p.gan, "zhi": p.zhi, "ming": p.ming_index,
            "sihua": {mk: star for star, mk in p.sihua.items()}, "stars": p.stars}


def test_charts() -> int:
    for case in DATA["charts"]:
        c = make_chart(case["input"], case["school"], case["twin"])
        exp = case["chart"]
        tag = f"{case['input']} {case['school']} 胎{case['twin']}"
        got = {
            "lunar": [c.lunar.year, c.lunar.month, c.lunar.day, c.lunar.is_leap],
            "month": c.month,
            "year_gz": GAN[c.year_gan] + ZHI[c.year_zhi],
            "ming": c.ming_index, "shen": c.shen_index, "bureau": c.bureau,
            "ziwei": c.ziwei_index, "direction": c.dayun_direction,
        }
        for k, v in got.items():
            check(v == exp[k], f"{tag} {k}：{v} ≠ {exp[k]}")
        for i, (p, e) in enumerate(zip(c.palaces, exp["palaces"])):
            check(p.name == e["name"] and p.gan == e["gan"], f"{tag} 宮{i} 宮名／宮干不符")
            check(sorted(p.stars) == e["stars"], f"{tag} 宮{i} 星曜 {sorted(p.stars)} ≠ {e['stars']}")
            check(p.sihua == e["sihua"], f"{tag} 宮{i} 四化 {p.sihua} ≠ {e['sihua']}")
            check(list(p.decade) == e["decade"], f"{tag} 宮{i} 大限不符")
        check(shensha_of(c) == case["shensha"], f"{tag} 神煞雜曜不符")
    return len(DATA["charts"])


def test_flows() -> int:
    n = 0
    for case in DATA["flows"]:
        c = make_chart(case["input"], case["school"])
        year = case["year"]
        tag = f"{case['input']} {case['school']} {year}"
        check(leap_month_of(year) == case["leap_month"], f"{tag} 閏月不符")
        for mo in case["months"]:
            m, leap = mo["month"], mo["leap"]
            check(days_in_lunar_month(year, m, leap) == mo["days_in_month"], f"{tag} {m}月天數不符")
            mp = month_period(c, year, m, leap)
            check(period_json(mp) == mo["period"], f"{tag} 流月{m}{'閏' if leap else ''} {period_json(mp)} ≠ {mo['period']}")
            n += 1
            for dy in mo["days"]:
                dp, solar = day_period(c, year, m, dy["day"], leap)
                check(solar.isoformat() == dy["solar"], f"{tag} {m}月{dy['day']}日 國曆 {solar} ≠ {dy['solar']}")
                check(period_json(dp) == dy["period"], f"{tag} 流日 {m}月{dy['day']}日 不符")
                n += 1
                for hz, hp in enumerate(dy.get("hours", [])):
                    check(period_json(hour_period(c, dp, hz)) == hp, f"{tag} 流時 {m}月{dy['day']}日 {ZHI[hz]}時 不符")
                    n += 1
    return n


def test_lunar() -> int:
    for y, m, d, leap, solar in DATA["lunar_to_solar"]:
        try:
            got = solar_from_lunar(y, m, d, leap).isoformat()
        except ValueError:
            got = None
        check(got == solar, f"農曆 {y}-{'閏' if leap else ''}{m}-{d} → {got} ≠ {solar}")
    for y, lp in DATA["leap_months"].items():
        check(leap_month_of(int(y)) == lp, f"{y} 閏月 {leap_month_of(int(y))} ≠ {lp}")
    return len(DATA["lunar_to_solar"]) + len(DATA["leap_months"])


def test_shensha() -> int:
    """神煞雜曜：名稱、吉凶、意涵與位置與 Flutter 版一致。"""
    check([list(s) for s in SHENSHA_LIST] == DATA["shensha_list"], "雜曜清單（名稱／依據／吉凶／意涵）不符")
    for case in DATA["shensha_cases"]:
        y, m, d, h, mi, g = case["input"]
        c = chart_from_solar(datetime(y, m, d, h, mi), g)
        got = shensha_of(c)
        bad = {k: (got.get(k), v) for k, v in case["shensha"].items() if got.get(k) != v}
        check(not bad, f"{case['input']} 雜曜不符 {bad}")
        check(sum(len(x) for x in shensha_by_palace(c)) == len(SHENSHA_LIST), f"{case['input']} 落宮總數不符")
    return len(DATA["shensha_cases"]) + 1


def test_defaults_unchanged() -> int:
    """預設門派（閏月月中）與明確指定排出的盤完全相同。"""
    dt = datetime(1990, 7, 12, 4, 56)
    a, b = chart_from_solar(dt, "男"), chart_from_solar(dt, "男", True, leap="月中", twin_order=1)
    check([(p.name, p.stars, p.sihua) for p in a.palaces] == [(p.name, p.stars, p.sihua) for p in b.palaces],
          "預設值改變了排盤")
    leap_birth = datetime(1990, 6, 23, 10, 15)  # 閏五月初一
    check(chart_from_solar(leap_birth, "男", leap_month_as_this=False).month == 6, "舊參數 leap_month_as_this=False 應等同下月")
    for bad in ({"leap": "隔月"}, {"geng": "不存在"}):
        try:
            chart_from_solar(dt, "男", **bad)
            fails.append(f"應拒絕 {bad}")
        except ValueError:
            pass
    return 4


if __name__ == "__main__":
    total = test_charts() + test_flows() + test_lunar() + test_shensha() + test_defaults_unchanged()
    if fails:
        print(f"FAIL {len(fails)} / {total}")
        for f in fails[:30]:
            print("  ", f)
        sys.exit(1)
    print(f"PASS 門派／雙胞胎／流月流日流時／神煞雜曜 {total} 項與 Flutter 版一致")
