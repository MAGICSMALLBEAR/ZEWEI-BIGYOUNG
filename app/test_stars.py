"""雜曜、廟旺、宮干與宮位關係驗證。

三種外部標準答案：
  1. 簡少年講義範例盤（文墨天機）：ch11-26 p113 整張盤逐星比對
  2. 簡少年講義 60 張範例盤（fixtures/jian_examples.json）：五行局、命身宮、主星與六吉六煞
     等 33 顆星落宮、主星廟旺、生年四化。逐張對照講義截圖人工核對（46 張 2026-11-15、14 張 2026-11-16；
     年份在 1900–2100 以外的紫卦隨機盤 8 張無法排，不收），
     存的是講義上印的值；與本專案預設不同的三處派別差異寫在 JIAN_SCHOOL 註解。
  3. iztro（獨立的開源實作）300 張盤的全部星曜位置與廟旺（fixtures/iztro_300.json）
另含宮位關係（三方四正、夾宮、暗合、借對宮、宮位轉換）的規則測試。
"""
from __future__ import annotations

import json
from datetime import datetime
from pathlib import Path

from ziwei import (MAIN_STARS, Chart, anhe, borrowed_stars, chart_from_solar,
                   flanking, influence, opposite, palace_name, relative_palace,
                   sanfang_sizheng, ZHI)

FIX = Path(__file__).resolve().parent / "fixtures"
FAILS: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        FAILS.append(msg)


def at(c: Chart, zhi: str):
    return c.palaces[ZHI.index(zhi)]


# ------------------------------------------------- 1. 講義範例盤 ch11-26 p113
# 文墨天機：陽男 木三局，真太陽時 1992-04-06 07:34，壬申年三月初四日辰時
c = chart_from_solar(datetime(1992, 4, 6, 7, 34), "男")
check(c.bureau == "木三局", f"p113 五行局 {c.bureau}")
check(c.palaces[c.ming_index].gan + c.palaces[c.ming_index].zhi == "壬子",
      "p113 命宮應為壬子（子丑宮干接在亥之後）")
check(at(c, "丑").gan == "癸", "p113 丑宮干應為癸")
P113 = {   # 地支: 該宮應有的星（主星＋六吉六煞＋雜曜）與亮度
    "巳": {"紫微": "旺", "七殺": "平", "天鉞": None},
    "午": {"文昌": "陷", "左輔": None, "火星": "廟"},
    "未": {"地空": None, "紅鸞": None},
    "申": {"文曲": "得", "右弼": None},
    "酉": {"廉貞": "平", "破軍": "陷", "咸池": None},
    "戌": {"陀羅": "廟"},
    "亥": {"天府": "得", "祿存": None, "天刑": None},
    "子": {"天同": "旺", "太陰": "廟", "擎羊": "陷"},
    "丑": {"武曲": "廟", "貪狼": "廟", "天喜": None},
    "寅": {"太陽": "旺", "巨門": "廟", "鈴星": "廟", "天馬": None},
    "卯": {"天相": "陷", "天魁": None, "地劫": None, "天姚": None},
    "辰": {"天機": "利", "天梁": "廟"},
}
for zhi, want in P113.items():
    p = at(c, zhi)
    for star, bright in want.items():
        check(star in p.stars, f"p113 {zhi}宮應有{star}，實得 {p.stars}")
        if bright:
            check(p.brightness.get(star) == bright,
                  f"p113 {zhi}宮{star}亮度應為{bright}，實得 {p.brightness.get(star)}")
check(at(c, "辰").sihua.get("天梁") == "祿" and at(c, "丑").sihua.get("武曲") == "忌",
      "p113 壬干四化")

# ------------------------------------------------- 2. 講義 60 張範例盤
# 講義用文墨天機排盤，與本專案預設有三處派別差異（App 的門派設定可切換的只有第 1 項）：
#   1. 庚干四化：文墨為「陽武陰同」，本專案預設「陽武同相」（大耕、吳明光）→ 用 geng 參數對齊
#   2. 辛年魁鉞：文墨為天魁寅、天鉞午；本專案與 iztro 為天魁午、天鉞寅
#   3. 天梁在巳的亮度：文墨為「得」；本專案與 iztro 為「陷」（亥宮兩者皆為陷）
JIAN_SCHOOL = {"辛年魁鉞": {"天魁": ("寅", "午"), "天鉞": ("午", "寅")},   # 星: (講義, 本專案)
               "天梁巳": ("得", "陷")}
JIAN_STARS = set(MAIN_STARS) | {"左輔", "右弼", "文昌", "文曲", "天魁", "天鉞", "擎羊", "陀羅",
                                "火星", "鈴星", "地空", "地劫", "祿存", "天馬", "紅鸞", "天喜",
                                "天姚", "天刑", "咸池"}
jian_diffs = {"辛年魁鉞": 0, "天梁巳": 0}
JIAN = json.loads((FIX / "jian_examples.json").read_text(encoding="utf-8"))
for e in JIAN:
    tag = f"{e['v']} p{e['p']} {e['dt']}"
    ch = chart_from_solar(datetime(*e["dt"]), e["g"])
    check(ch.bureau[0] == e["ju"], f"{tag} 文墨為{e['ju']}局，引擎為{ch.bureau}")
    ch = chart_from_solar(datetime(*e["dt"]), e["g"], twin_order=e.get("twin", 1),
                          geng="陽武陰同")
    check(ZHI[ch.ming_index] == e["ming"] and ZHI[ch.shen_index] == e["shen"],
          f"{tag} 命身宮應為{e['ming']}／{e['shen']}")
    want = {s: z for z, ss in e["stars"].items() for s in ss}
    if ch.year_gan == 7:
        jian_diffs["辛年魁鉞"] += 1
        for s, (lecture, ours) in JIAN_SCHOOL["辛年魁鉞"].items():
            check(want[s] == lecture, f"{tag} 講義{s}應在{lecture}")
            want[s] = ours
    got = {s: p.zhi for p in ch.palaces for s in p.stars if s in JIAN_STARS}
    check(got == want, f"{tag} 星曜位置不符：" +
          str({s: (want.get(s), got.get(s)) for s in want.keys() | got.keys()
               if want.get(s) != got.get(s)}))
    bright = {s: p.brightness[s] for p in ch.palaces for s in p.stars
              if s in MAIN_STARS and s in p.brightness}
    lecture_bright = dict(e["bright"])
    if want.get("天梁") == "巳":
        jian_diffs["天梁巳"] += 1
        check(lecture_bright["天梁"] == JIAN_SCHOOL["天梁巳"][0], f"{tag} 講義天梁巳應為得")
        lecture_bright["天梁"] = JIAN_SCHOOL["天梁巳"][1]
    check(bright == lecture_bright, f"{tag} 主星亮度不符")
    sihua = {s: p.sihua[s] for p in ch.palaces for s in p.sihua}
    check(sihua == e["sihua"], f"{tag} 生年四化應為{e['sihua']}，實得{sihua}")
check(jian_diffs == {"辛年魁鉞": 3, "天梁巳": 6}, f"講義派別差異張數 {jian_diffs}")
for e in JIAN:
    ch_kw = chart_from_solar(datetime(*e["dt"]), e["g"], twin_order=e.get("twin", 1),
                             geng="陽武陰同", kuiyue="文墨寅午")
    if ch_kw.year_gan == 7:
        want = {s: z for z, ss in e["stars"].items() for s in ss}
        got = {s: p.zhi for p in ch_kw.palaces for s in p.stars if s in JIAN_STARS}
        check(got == want, f"{e['v']} p{e['p']} 切換文墨寅午應與講義全星相符：{got} != {want}")

# ------------------------------------------------- 3. iztro 300 張盤
iz = json.loads((FIX / "iztro_300.json").read_text(encoding="utf-8"))
for e in iz:
    y, m, d, h, mi, g = e["in"]
    ch = chart_from_solar(datetime(y, m, d, h, mi), g)
    for p in ch.palaces:
        for s in p.stars:
            if s in e["pos"]:
                check(e["pos"][s] == p.zhi, f"iztro {e['in']} {s} 應在{e['pos'][s]}，實得{p.zhi}")
            if s in p.brightness and s in e["br"]:
                check(e["br"][s] == p.brightness[s], f"iztro {e['in']} {s} 亮度不符")
    ours = {s for p in ch.palaces for s in p.stars}
    check(ours <= set(e["pos"]), f"iztro {e['in']} 沒有比對到：{ours - set(e['pos'])}")

# ------------------------------------------------- 4. 宮位關係
check(opposite(0) == 6 and opposite(9) == 3, "對宮")
check(sorted(sanfang_sizheng(0)) == [0, 4, 6, 8], "子宮三方四正為子辰午申")
check(flanking(0) == (11, 1), "子宮夾宮為亥丑")
check(anhe(2) == 11 and anhe(6) == 7, "暗合：寅亥、午未")
roles = {(j, r) for j, r, _ in influence(0)}
check({(0, "本宮"), (6, "對宮"), (4, "三方"), (8, "三方"), (11, "夾宮"), (1, "夾宮"),
       (1, "暗合")} == roles, f"影響範圍 {roles}")
check(dict((r, w) for _, r, w in influence(0))["三方"] == 0.5, "三方權重 50%")

for name, want in [("父母宮", "父母"), ("僕役", "交友"), ("交友宮", "交友"),
                   ("命", "命宮"), ("疾", "疾厄"), ("官祿宮", "官祿")]:
    check(palace_name(name) == want, f"宮名 {name} -> {palace_name(name)}")

for c in [chart_from_solar(datetime(1992, 4, 6, 7, 34), "男"),
          chart_from_solar(datetime(1983, 6, 14, 16, 19), "女")]:
    # 宮位轉換：父之疾＝以父母宮為命宮數到疾厄
    fu = c.palace("父母").index
    check(relative_palace(c, "父之疾").index == (fu - 5) % 12, "父之疾")
    check(relative_palace(c, "父母", "疾厄") is relative_palace(c, "父之疾"), "兩種寫法一致")
    check(relative_palace(c, "命宮", "財帛") is c.palace("財帛"), "命之財＝財帛宮")
    check(relative_palace(c, "夫之官").index == (c.palace("夫妻").index - 8) % 12, "夫之官")
    # 借對宮
    for p in c.palaces:
        has_main = any(s in MAIN_STARS for s in p.stars)
        b = borrowed_stars(c, p.index)
        if has_main:
            check(b == [], f"{p.zhi}宮有主星不應借星")
        else:
            check(b == c.palaces[opposite(p.index)].stars, f"{p.zhi}宮應借對宮星曜")

# ------------------------------------------------- 5. 流曜（iztro 200 張盤）
from periods import overlay  # noqa: E402

flow = json.loads((FIX / "iztro_flow_200.json").read_text(encoding="utf-8"))
for e in flow:
    y, m, d, h, mi, g = e["in"]
    ov = overlay(chart_from_solar(datetime(y, m, d, h, mi), g), e["year"])
    check(ZHI[ov.decade.zhi] == e["dz"], f"流曜 {e['in']} 大限地支不符")
    for per, key in ((ov.decade, "dec"), (ov.annual, "yr")):
        for name, idx in per.stars.items():
            check(e[key].get(name[-1]) == ZHI[idx],
                  f"流曜 {e['in']} {name} 應在{e[key].get(name[-1])}，實得{ZHI[idx]}")

# ------------------------------------------------- 6. 庚干門派
from ziwei import DEFAULT_GENG, GENG_VARIANTS, sihua_quad  # noqa: E402

check(DEFAULT_GENG == "陽武同相", "預設庚干應依大耕講義為陽武同相")
check(sihua_quad(6) == ("太陽", "武曲", "天同", "天相"), "庚干預設四化")
check(sihua_quad(6, "陽武陰同") == ("太陽", "武曲", "太陰", "天同"), "庚干另一派四化")
check(sihua_quad(0, "陽武陰同") == sihua_quad(0), "非庚干不受門派影響")
for geng, quad in GENG_VARIANTS.items():
    c = chart_from_solar(datetime(1990, 7, 12, 4, 56), "男", geng=geng)   # 庚午年
    marks = {s: mk for p in c.palaces for s, mk in p.sihua.items()}
    check(marks == dict(zip(quad, "祿權科忌")), f"{geng} 生年四化 {marks}")
    ov = overlay(c, 2030)                                                 # 庚戌流年
    check(ov.annual.sihua == dict(zip(quad, "祿權科忌")), f"{geng} 流年四化")

n = 1 + len(JIAN) + len(iz) + len(flow)
print(f"{'PASS' if not FAILS else 'FAIL'}  {len(FAILS)} problems / {n} charts")
for f in FAILS[:20]:
    print(" -", f)
