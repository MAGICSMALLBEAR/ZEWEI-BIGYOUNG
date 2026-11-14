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
    quad = sihua_quad(gan, me.geng, me.wu, me.ren)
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
