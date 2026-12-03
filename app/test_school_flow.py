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
                     days_in_lunar_month, solar_from_lunar, xiaoxian, year_period)
from shensha import SHENSHA_LIST, shensha_by_palace, shensha_of
from ziwei import GAN, ZHI, chart_from_solar

DATA = json.loads((Path(__file__).parent / "fixtures" / "school_flow.json").read_text(encoding="utf-8"))
fails: list[str] = []


def check(ok: bool, msg: str) -> None:
    if not ok:
        fails.append(msg)


def make_chart(inp, school, twin=1):
    y, m, d, h, mi, g = inp
    return chart_from_solar(
        datetime(y, m, d, h, mi),
        g,
        school["lateZi"] == "隔日",
        geng=school["geng"],
        leap=school["leap"],
        twin_order=twin,
        wu=school.get("wu", "貪陰右機"),
        ren=school.get("ren", "梁紫左武"),
        gui=school.get("gui", "破巨陰貪"),
        huo_ling=school.get("huoLing", "全書順行"),
        kuiyue=school.get("kuiyue", "通行午寅"),
        tianma=school.get("tianma", "年馬"),
        xiaoxian=school.get("xiaoxian", "男順女逆"),
        shensha_rule=school.get("shenshaRule", "通行順數"),
        year_switch=school.get("yearSwitch", "正月初一"),
        flow_star_level=school.get("flowStarLevel", "精簡祿羊陀"),
        brightness_school=school.get("brightnessSchool", "全書"),
        chart_mode=school.get("chartMode", "天盤"),
    )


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
            check(p.brightness == e["brightness"], f"{tag} 宮{i} 亮度 {p.brightness} ≠ {e['brightness']}")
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
    for bad in ({"leap": "隔月"}, {"geng": "不存在"}, {"wu": "錯"}, {"huo_ling": "錯"}, {"kuiyue": "錯"}):
        try:
            chart_from_solar(dt, "男", **bad)
            fails.append(f"應拒絕 {bad}")
        except ValueError:
            pass
    return 6


def test_extended_schools() -> int:
    """擴充流派（戊干、壬干、火鈴、天馬、小限、神煞順逆）各選項應切換對應星曜與位置。"""
    d1 = datetime(1988, 8, 15, 10, 20)  # 戊辰陽女 direction=-1
    c_wu = chart_from_solar(d1, "女", wu="貪陰陽機")
    check({i: p.sihua for i, p in enumerate(c_wu.palaces) if p.sihua}
          == {0: {"太陽": "科"}, 2: {"太陰": "權", "天機": "忌"}, 3: {"貪狼": "祿"}}, "戊干 貪陰陽機 不符")
    d2 = datetime(1992, 4, 6, 7, 34)  # 壬申男
    c_ren = chart_from_solar(d2, "男", ren="梁紫府武")
    check({i: p.sihua for i, p in enumerate(c_ren.palaces) if p.sihua}
          == {1: {"武曲": "忌"}, 4: {"天梁": "祿"}, 5: {"紫微": "權"}, 11: {"天府": "科"}}, "壬干 梁紫府武 不符")
    c_hl1 = chart_from_solar(d1, "女", huo_ling="火順鈴逆")
    check({s: i for i, p in enumerate(c_hl1.palaces) for s in p.stars if s in ("火星", "鈴星")}
          == {"火星": 7, "鈴星": 5}, "火鈴 火順鈴逆 不符")
    c_hl2 = chart_from_solar(d1, "女", huo_ling="陰男陽女逆")
    check({s: i for i, p in enumerate(c_hl2.palaces) for s in p.stars if s in ("火星", "鈴星")}
          == {"火星": 9, "鈴星": 5}, "火鈴 陰男陽女逆 不符")
    d3 = datetime(1991, 9, 10, 14, 0)
    check([i for i, p in enumerate(chart_from_solar(d3, "女", tianma="月馬").palaces) if "天馬" in p.stars] == [11],
          "天馬 月馬 不符")
    c_xx = chart_from_solar(d3, "女", xiaoxian="皆順")
    check((xiaoxian(c_xx, 1995).ming_index, xiaoxian(c_xx, 1996).ming_index) == (3, 4), "小限 皆順 不符")
    so_ss = shensha_of(chart_from_solar(d1, "女", shensha_rule="陰陽順逆"))
    check({k: so_ss[k] for k in ("天才", "天壽", "三台", "八座")}
          == {"天才": 11, "天壽": 9, "三台": 7, "八座": 7}, "雜曜 陰陽順逆 不符")
    # 第三批：癸干變體／立春換年／全十流曜／中州亮度／天地人三盤
    c_gui = chart_from_solar(datetime(1993, 5, 10, 10, 0), "男", gui="破巨陽貪")
    check({mk: star for p in c_gui.palaces for star, mk in p.sihua.items()}["科"] == "太陽", "癸干 破巨陽貪 不符")
    c_before = chart_from_solar(datetime(2024, 2, 4, 10, 0), "男", year_switch="立春")
    c_after = chart_from_solar(datetime(2024, 2, 4, 20, 0), "男", year_switch="立春")
    check((c_before.year_gz, c_after.year_gz) == ("癸卯", "甲辰"), "立春換年干支不符")
    c_full_flow = chart_from_solar(d1, "女", flow_star_level="完整十流曜")
    dp_full, _ = day_period(c_full_flow, 2026, 3, 15)
    hp_full = hour_period(c_full_flow, dp_full, 2)
    check(len(dp_full.stars) == 10 and len(hp_full.stars) == 10, "完整十流曜數量不符")
    c_zz = chart_from_solar(d1, "女", brightness_school="中州")
    check(c_zz.palace_of("火星").brightness.get("火星") == "閒" and c_zz.palace_of("太陰").brightness.get("太陰") == "閒", "中州五檔亮度設定不符")
    check(c_zz.palace_of("左輔").brightness.get("左輔") is not None and c_zz.palace_of("地劫").brightness.get("地劫") is not None, "中州輔煞亮度遺漏")
    c_ky = chart_from_solar(datetime(1981, 6, 15, 10, 0), "男", kuiyue="文墨寅午", flow_star_level="完整十流曜")
    check(c_ky.palace_of("天魁").index == 2 and c_ky.palace_of("天鉞").index == 6, "辛年魁鉞 文墨寅午 不符")
    check(year_period(c_ky, 2021).stars["年魁"] == 2 and year_period(c_ky, 2021).stars["年鉞"] == 6, "辛年流年魁鉞 文墨寅午 不符")
    c_di = chart_from_solar(d1, "女", chart_mode="地盤")
    c_ren = chart_from_solar(d1, "女", chart_mode="人盤")
    check(c_di.ming_index == c_di.shen_index and c_ren.ming_index == (c_di.orig_ming_index + 2) % 12, "天地人三盤立極不符")
    from ziwei import BRIGHTNESS, star_brightness
    check(len(BRIGHTNESS) == 60, f"全書亮度表應含 60 星，實得 {len(BRIGHTNESS)}")
    for star, tbl in BRIGHTNESS.items():
        check(len(tbl) == 12 and all(ch in "廟旺得利平不陷-" for ch in tbl), f"全書亮度表格式錯誤：{star}")
    check(star_brightness("天刑", 2) == "廟" and star_brightness("天姚", 3) == "廟" and star_brightness("大耗", 0) == "旺",
          "全書雜曜亮度查詢不符")
    return 14


if __name__ == "__main__":
    total = test_charts() + test_flows() + test_lunar() + test_shensha() + test_defaults_unchanged() + test_extended_schools()
    if fails:
        print(f"FAIL {len(fails)} / {total}")
        for f in fails[:30]:
            print("  ", f)
        sys.exit(1)
    print(f"PASS 門派／雙胞胎／流月流日流時／神煞雜曜 {total} 項與 Flutter 版一致")
