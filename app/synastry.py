"""合盤（太歲入卦）與定盤候選。

合盤（簡少年 ch11-26 Ch21，p105）：
  要點一 合盤順序：年→月→日→時（同年就合月、同年月就合日，以此類推）
  要點二 合盤前提：有密切互動才成立
  要點三 合盤步驟：先帶生肖再帶天干
    生肖（該柱地支）落在我盤的哪一宮 = 對方在我生命中的位置；
    天干的四化飛入我盤 = 對方帶給我的祿權科忌落在哪些宮。
定盤（同章 p113）：要點一以事件為核心推敲、要點二以父母職業輔助推敲
  -> 列出十二個時辰各自的命宮、身宮、五行局與父母宮、兄弟宮主星，讓使用者對照實際狀況挑選。
"""
from __future__ import annotations

from datetime import date, datetime, timedelta

from ziwei import GAN, MAIN_STARS, ZHI, Chart, chart_from_solar, sihua_quad

WUHU = [2, 4, 6, 8, 0, 2, 4, 6, 8, 0]   # 年干 -> 寅月月干（五虎遁）
HUA = ["祿", "權", "科", "忌"]
LEVELS = ["年", "月", "日", "時"]


def day_ganzhi(d: date) -> int:
    """日柱六十甲子序（0＝甲子）。1949-10-01 為甲子日。"""
    return (d.toordinal() - date(1949, 10, 1).toordinal()) % 60


def pillars(chart: Chart, birth: datetime, late_zi: bool = True) -> list[tuple[int, int]]:
    """命盤所用的四柱 [(干, 支)]：年月依農曆（與排盤一致）、日柱依西曆日（晚子時算隔日）、時柱五鼠遁。"""
    y = (chart.year_gan, chart.year_zhi)
    m_no = chart.lunar.month
    m = ((WUHU[chart.year_gan] + m_no - 1) % 10, (2 + m_no - 1) % 12)
    d = birth.date() + (timedelta(days=1) if late_zi and birth.hour == 23 else timedelta())
    dz = day_ganzhi(d)
    day = (dz % 10, dz % 12)
    h = ((day[0] % 5) * 2 + chart.hour_zhi) % 10, chart.hour_zhi
    return [y, m, day, h]


def synastry(me: Chart, me_birth: datetime, other: Chart, other_birth: datetime) -> dict:
    """把對方帶進我的盤。回傳 {level, gan, zhi, palace, sihua:[(化, 星, 我的宮名)]}。"""
    mine, theirs = pillars(me, me_birth), pillars(other, other_birth)
    k = next((i for i in range(4) if mine[i] != theirs[i]), 3)
    gan, zhi = theirs[k]
    palace = me.palaces[zhi]
    quad = sihua_quad(gan, me.geng, me.wu, me.ren, custom=me.custom_sihua)
    flies = []
    for hua, star in zip(HUA, quad):
        p = next((q for q in me.palaces if star in q.stars), None)
        flies.append((hua, star, p.name if p else ""))
    return {"level": LEVELS[k], "gan": GAN[gan], "zhi": ZHI[zhi], "palace": palace.name,
            "palace_stars": [s for s in palace.stars if s in MAIN_STARS], "sihua": flies}


HOUR_OF_ZHI = [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22]   # 各時辰取一個代表鐘點（子時取 00 點，不跨日）


def rectify(d: date, gender: str, geng: str | None = None) -> list[dict]:
    """十二時辰定盤候選。"""
    out = []
    for z, h in enumerate(HOUR_OF_ZHI):
        kw = {"geng": geng} if geng else {}
        c = chart_from_solar(datetime(d.year, d.month, d.day, h, 0), gender, **kw)
        by_name = {p.name: p for p in c.palaces}
        mains = lambda n: [s for s in by_name[n].stars if s in MAIN_STARS]  # noqa: E731
        out.append({"zhi": ZHI[z], "ming": ZHI[c.ming_index], "ming_stars": mains("命宮"),
                    "shen": c.palaces[c.shen_index].name, "bureau": c.bureau,
                    "parents": mains("父母"), "siblings": mains("兄弟")})
    return out


_CROSS_FLY_PALACES = ("命宮", "夫妻", "財帛", "官祿", "福德", "交友")
_CORE_CROSS_TARGETS = {"命宮", "夫妻", "財帛", "官祿"}
_WX_CYCLE = "木火土金水"


# 命宮三方（命、財、官）星系格：17,280 張盤統計只有 7 種主星組合；殺破狼、機月同梁見大耕入門班 p70
_SYSTEM_FAMILY = {"殺破狼": "開創型", "紫府廉武相": "經營型", "機月同梁": "穩定型",
                  "巨日": "混合型", "機巨同": "混合型", "日月梁": "混合型"}


def ming_system(chart: Chart) -> dict:
    stars: list[str] = []
    for o in (0, 4, 8):
        for s in chart.palaces[(chart.ming_index + o) % 12].stars:
            if s in MAIN_STARS and s not in stars:
                stars.append(s)
    if all(s in stars for s in ("七殺", "破軍", "貪狼")):
        name = "殺破狼"
    elif all(s in ("紫微", "天府", "廉貞", "武曲", "天相") for s in stars):
        name = "紫府廉武相"
    elif all(s in ("天機", "太陰", "天同", "天梁") for s in stars):
        name = "機月同梁"
    elif "巨門" in stars and "太陽" in stars:
        name = "巨日"
    elif "巨門" in stars:
        name = "機巨同"
    elif "太陽" in stars:
        name = "日月梁"
    else:
        name = "其他"
    return {"name": name, "family": _SYSTEM_FAMILY.get(name, "混合型"), "stars": stars}


def system_match(a: dict, b: dict) -> str:
    if a["name"] == b["name"]:
        return f"同為{a['name']}，步調與價值觀接近"
    if a["family"] == b["family"] and a["family"] != "混合型":
        return f"同為{a['family']}（{a['name']}、{b['name']}），步調與價值觀接近"
    if {a["family"], b["family"]} == {"開創型", "穩定型"}:
        return f"{a['name']}配{b['name']}：一動一靜，互補也容易互相看不慣"
    return f"{a['name']}配{b['name']}：氣質不同，可以分工"


def _effective_ming_mains(chart: Chart) -> tuple[list[str], bool]:
    own = [s for s in chart.palaces[chart.ming_index].stars if s in MAIN_STARS]
    if own:
        return own, False
    opp = [s for s in chart.palaces[(chart.ming_index + 6) % 12].stars if s in MAIN_STARS]
    return opp, True


def synastry_deep(me: Chart, me_birth: datetime, other: Chart, other_birth: datetime,
                  target_year: int | None = None) -> dict:
    """合盤進階：雙向宮干交叉飛星＋忌沖、主星五行配對、大限同步對照。"""
    from periods import decade_of
    from ziwei import star_element

    year = target_year or datetime.now().year

    def cross_fly(src: Chart, dst: Chart, label: str, highlights: list[str]) -> list[dict]:
        rows = []
        for pname in _CROSS_FLY_PALACES:
            p = next(x for x in src.palaces if x.name == pname)
            g_idx = GAN.index(p.gan)
            quad = sihua_quad(g_idx, src.geng, src.wu, src.ren, src.gui, src.custom_sihua)
            items = []
            for hua, star in zip(HUA, quad):
                ti = next((q.index for q in dst.palaces if star in q.stars), -1)
                to_p = dst.palaces[ti].name if ti >= 0 else ""
                clash = dst.palaces[(ti + 6) % 12].name if (hua == "忌" and ti >= 0) else ""
                core_hit = to_p in _CORE_CROSS_TARGETS or (clash in _CORE_CROSS_TARGETS)
                if core_hit and hua in ("祿", "忌"):
                    highlights.append(
                        f"{label} {pname}({p.gan}) 化{hua}({star})→{to_p}" + (f"（沖{clash}）" if clash else "")
                    )
                items.append({"hua": hua, "star": star, "to_palace": to_p, "clash_palace": clash})
            rows.append({"from_palace": pname, "gan": p.gan, "items": items})
        return rows

    a_hl, b_hl = [], []
    a_to_b = cross_fly(me, other, "我方", a_hl)
    b_to_a = cross_fly(other, me, "對方", b_hl)

    me_stars, me_b = _effective_ming_mains(me)
    ot_stars, ot_b = _effective_ming_mains(other)
    m_sys, o_sys = ming_system(me), ming_system(other)
    mg, og = m_sys["name"], o_sys["name"]
    e1 = star_element(me_stars[0]) if me_stars else ""
    e2 = star_element(ot_stars[0]) if ot_stars else ""
    i1, i2 = (_WX_CYCLE.find(e1) if e1 else -1), (_WX_CYCLE.find(e2) if e2 else -1)
    wx_rel, bonus = "中性", 0
    if i1 >= 0 and i2 >= 0:
        if i1 == i2:
            wx_rel, bonus = f"同氣({e1})", 5
        elif (i1 + 1) % 5 == i2 or (i2 + 1) % 5 == i1:
            wx_rel, bonus = f"五行相生({e1}・{e2})", 8
        else:
            wx_rel, bonus = f"五行相剋({e1}・{e2})", -4
    group_desc = system_match(m_sys, o_sys)

    def dec_side(src: Chart, dst: Chart, other_label: str) -> dict:
        age = year - src.lunar.year + 1
        decs = sorted((p for p in src.palaces if p.decade), key=lambda p: p.decade[0])
        hit = next((p for p in decs if p.decade[0] <= age <= p.decade[1]), None)
        dec = decade_of(src, age if hit else (decs[0].decade[0] if age < decs[0].decade[0] else decs[-1].decade[0]))
        hits = []
        by_hua = {h: s for s, h in dec.sihua.items()}
        for hua in HUA:
            star = by_hua[hua]
            ti = next((q.index for q in dst.palaces if star in q.stars), -1)
            if ti < 0:
                continue
            to_p = dst.palaces[ti].name
            clash = dst.palaces[(ti + 6) % 12].name if hua == "忌" else ""
            if to_p in _CORE_CROSS_TARGETS or clash in _CORE_CROSS_TARGETS or hua in ("祿", "忌"):
                hits.append(f"化{hua}({star})→{other_label}{to_p}" + (f"沖{clash}" if clash else ""))
        return {
            "age": age, "decade_label": dec.label, "palace": src.palaces[dec.zhi].name,
            "gan_zhi": GAN[dec.gan] + ZHI[dec.zhi], "cross_hits": hits,
        }

    m_dec, o_dec = dec_side(me, other, "對方"), dec_side(other, me, "我方")
    dec_note = (f"{year} 年雙方同走「本命{m_dec['palace']}」大限，課題與步調高度重疊"
                if m_dec["palace"] == o_dec["palace"]
                else f"{year} 年我方走{m_dec['palace']}（{m_dec['gan_zhi']}）、對方走{o_dec['palace']}（{o_dec['gan_zhi']}）")

    net_cross = 0
    for row in (*a_to_b, *b_to_a):
        for it in row["items"]:
            if it["to_palace"] in _CORE_CROSS_TARGETS:
                net_cross += {"祿": 2, "科": 1, "忌": -3}.get(it["hua"], 0)
            if it["clash_palace"] in _CORE_CROSS_TARGETS:
                net_cross -= 2
    comp = 64 + bonus + net_cross
    for s in (synastry(me, me_birth, other, other_birth), synastry(other, other_birth, me, me_birth)):
        for hua, _, pal in s["sihua"]:
            if pal in _CORE_CROSS_TARGETS:
                comp += {"祿": 3, "科": 2, "忌": -4}.get(hua, 0)

    return {
        "a_to_b": a_to_b, "b_to_a": b_to_a,
        "a_cross_highlights": a_hl, "b_cross_highlights": b_hl,
        "star_match": {
            "me_stars": me_stars, "other_stars": ot_stars,
            "me_borrowed": me_b, "other_borrowed": ot_b,
            "me_group": mg, "other_group": og,
            "wuxing_relation": wx_rel, "summary": f"{wx_rel}；{group_desc}", "bonus": bonus,
        },
        "decade_sync": {"year": year, "me": m_dec, "other": o_dec, "note": dec_note},
        "composite_score": max(20, min(99, comp)),
    }
