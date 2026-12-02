"""階段 8 驗證：真太陽時、四柱、合盤（太歲入卦）、定盤候選。

外部標準答案：簡少年講義截圖（文墨天機）上同時列出的「真太陽時／鐘錶時間」與四柱。
另產出 fixtures/stage8.json（Python 結果）供 mobile/extra_test.mjs 與 flutter tool/parity.dart 對跑。
用法：python test_stage8.py [--write]
"""
from __future__ import annotations

import json
import sys
from datetime import date, datetime as D
from pathlib import Path

import solar_time as ST
import synastry as SY
import ziwei as Z

problems: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        problems.append(msg)


# 1) 真太陽時：文墨天機（未輸入經度＝東經 120°）
SOLAR = [((1983, 1, 9, 12, 15), (1983, 1, 9, 12, 8)),      # ch11-26 p105
         ((1983, 11, 24, 15, 37), (1983, 11, 24, 15, 50)),  # p106
         ((1995, 12, 7, 23, 53), (1995, 12, 8, 0, 1)),      # p112（跨日）
         ((1983, 6, 14, 16, 20), (1983, 6, 14, 16, 19)),    # fixtures/jian_true_solar.json
         ((1984, 2, 22, 9, 7), (1984, 2, 22, 8, 53))]
for clock, want in SOLAR:
    got, _ = ST.true_solar(D(*clock))
    check(got == D(*want), f"真太陽時 {clock} -> {got}，應為 {want}")

# 經度與日光節約
t, info = ST.true_solar(D(1975, 7, 1, 12, 0), *ST.place("台北"))
check(info["dst_min"] == -60 and abs(info["lon_min"] - 6.24) < 1e-9, f"台北 1975 日光節約：{info}")
t, info = ST.true_solar(D(1940, 7, 1, 12, 0), *ST.place("台北"))
check(info["dst_min"] == -60, "台灣 1945 前為 UTC+9")
t, info = ST.true_solar(D(1990, 7, 1, 12, 0), *ST.place("台北"))
check(info["dst_min"] == 0, "台灣 1990 無日光節約")
t, info = ST.true_solar(D(1988, 6, 1, 12, 0), *ST.place("北京"))
check(info["dst_min"] == -60, "中國 1988 日光節約")
check(ST.dst_status(D(1988, 6, 1, 12, 0), "中國") == "dst", "中國 1988-06 應屬夏令時")
check(ST.dst_status(D(1988, 4, 12, 12, 0), "中國") == "cn_1988_edge", "1988/4/10-16 應識別為中國夏令時分歧週")
t_no_dst, info_no_dst = ST.true_solar(D(1988, 6, 1, 12, 0), *ST.place("北京"), dst=False)
check(info_no_dst["dst_min"] == 0 and (t_no_dst - t).total_seconds() == 3600, "關閉夏令時應差 +1 小時")
t_early_dst, info_early_dst = ST.true_solar(D(1988, 4, 12, 12, 0), *ST.place("北京"), dst=True)
check(info_early_dst["dst_min"] == -60, "分歧週手動按 4/10 夏令時應扣 60 分")
# 均時差量級：二月中約 −14 分、十一月初約 +16 分
check(abs(ST.equation_of_time(D(2024, 2, 11, 4)) + 14.2) < 0.2, "均時差 2/11")
check(abs(ST.equation_of_time(D(2024, 11, 3, 4)) - 16.4) < 0.2, "均時差 11/3")
check(ST.near_hour_boundary(D(2000, 1, 1, 20, 55)) and not ST.near_hour_boundary(D(2000, 1, 1, 20, 0)),
      "時辰邊界提醒")

# 2) 四柱（截圖上的非節氣四柱：年月依農曆）
PILLARS = [((1983, 11, 24, 15, 50), "女", "癸亥癸亥丙辰丙申"),   # p106
           ((1995, 12, 8, 0, 1), "女", "乙亥丁亥癸酉壬子")]      # p112
for dt, g, want in PILLARS:
    c = Z.chart_from_solar(D(*dt), g)
    got = "".join(Z.GAN[a] + Z.ZHI[b] for a, b in SY.pillars(c, D(*dt)))
    check(got == want, f"四柱 {dt}：{got}，應為 {want}")

# 3) 合盤規則
a_dt, b_dt = D(1983, 11, 24, 15, 50), D(1983, 1, 9, 12, 8)
a, b = Z.chart_from_solar(a_dt, "女"), Z.chart_from_solar(b_dt, "男")
r = SY.synastry(a, a_dt, b, b_dt)
check(r["level"] == "年" and r["gan"] + r["zhi"] == "壬戌", f"不同年取年柱：{r}")
check(r["palace"] == a.palaces[Z.ZHI.index("戌")].name, "生肖戌落在我盤戌宮")
check([s for _, s, _ in r["sihua"]] == list(Z.sihua_quad(Z.GAN.index("壬"))), "對方年干四化")
# 同年 -> 月柱；同年同月 -> 日柱
c_dt = D(1983, 12, 1, 10, 0)   # 癸亥年十月（同年同月）
c = Z.chart_from_solar(c_dt, "男")
r2 = SY.synastry(a, a_dt, c, c_dt)
check(r2["level"] == "日", f"同年同月取日柱：{r2['level']}")
d_dt = D(1983, 8, 1, 10, 0)    # 癸亥年六月
r3 = SY.synastry(a, a_dt, Z.chart_from_solar(d_dt, "男"), d_dt)
check(r3["level"] == "月", f"同年不同月取月柱：{r3['level']}")

# 4) 定盤候選：十二時辰、命宮逆行一格
cands = SY.rectify(date(1990, 7, 12), "男")
check(len(cands) == 12, "十二時辰")
check(all((Z.ZHI.index(cands[i]["ming"]) - Z.ZHI.index(cands[i + 1]["ming"])) % 12 == 1 for i in range(11)),
      "時辰每進一格命宮逆行一格")

# 5) 對跑用標準答案
CASES = [(D(1990, 7, 12, 4, 56), "男"), (D(1983, 11, 24, 15, 50), "女"), (D(1995, 12, 8, 0, 1), "女"),
         (D(1984, 2, 22, 8, 53), "男"), (D(2001, 3, 3, 23, 30), "女"), (D(1975, 7, 1, 12, 0), "男")]
fixture = {"solar": [], "pillars": [], "synastry": [], "rectify": []}
for (clock, _), place in zip(CASES, ["台北", "高雄", "不校正經度（東經120°）", "香港", "北京", "台北"]):
    t, info = ST.true_solar(clock, *ST.place(place))
    fixture["solar"].append({"clock": clock.isoformat(timespec="minutes"), "place": place,
                             "true": t.isoformat(timespec="minutes"), "eot": round(info["eot_min"], 4)})
charts = [(dt, g, Z.chart_from_solar(dt, g)) for dt, g in CASES]
for dt, g, c in charts:
    fixture["pillars"].append({"dt": dt.isoformat(timespec="minutes"), "gender": g,
                               "pillars": "".join(Z.GAN[x] + Z.ZHI[y] for x, y in SY.pillars(c, dt))})
for i, (dt, g, c) in enumerate(charts):
    for dt2, g2, c2 in charts[i + 1:]:
        fixture["synastry"].append({"me": [dt.isoformat(timespec="minutes"), g], "other": [dt2.isoformat(timespec="minutes"), g2],
                                    "result": SY.synastry(c, dt, c2, dt2)})
fixture["rectify"] = {"date": "1990-07-12", "gender": "男", "result": cands}

out = Path(__file__).parent / "fixtures" / "stage8.json"
if "--write" in sys.argv:
    out.write_text(json.dumps(fixture, ensure_ascii=False, indent=1), encoding="utf-8")
elif out.exists():
    check(json.loads(out.read_text(encoding="utf-8")) == json.loads(json.dumps(fixture, ensure_ascii=False)),
          "fixtures/stage8.json 與目前結果不同（規則改過就加 --write 重產）")

print(("PASS" if not problems else "FAIL") + f"  {len(problems)} problems / {len(SOLAR)} solar / "
      f"{len(fixture['synastry'])} synastry pairs")
for p in problems:
    print(" -", p)
sys.exit(1 if problems else 0)
