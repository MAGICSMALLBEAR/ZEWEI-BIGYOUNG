"""三代論與引動驗證。

標準答案取自吳明光第 26 節（斷疾厄要點）的兩個案例。影片只給盤面不給生日，
出生資料是由盤面星曜反推（左輔右弼→月、昌曲空劫→時、紫微→日；同盤面的候選日排出的盤相同）：
  案例 1：陽男 土五局 命宮辛未，1964 甲辰年九月卯時（1964-10-11）。1999 己卯年 36 歲發凶
  案例 2：陰男 木三局 命身辛卯，1991 辛未年八月午時（1991-09-29）。2016 丙申年 26 歲「判斷式四條都滿足」
註：該影片的文墨天機設定天馬按月起、辛年魁鉞對調，與本引擎（按年支）不同，
    但兩案例用到的判斷都不涉及這兩顆星。
"""
from __future__ import annotations

from datetime import datetime

from patterns import board_of
from periods import overlay
from yindong import (board_tokens, disaster_palaces, layer_items, topic_check, year_overview,
                     yuji)
from ziwei import ZHI, chart_from_solar

FAILS: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        FAILS.append(msg)


def rules(t: dict) -> dict[str, bool]:
    return {r["rule"]: r["ok"] for r in t["rules"]}


# ------------------------------------------------- 案例 2：2016 四條都滿足
c2 = chart_from_solar(datetime(1991, 9, 29, 12, 0), "男")
t = topic_check(c2, 2016, "疾厄")
check(t["score"] == 4, f"案例2 2016 應 4/4，實得 {t['score']} {rules(t)}")
o = year_overview(c2, 2016)
check(o["annual_ming_on"]["大限"] == "疾厄", "案例2 流年命宮應坐大限疾厄")
check(any(y["index"] == ZHI.index("辰") and any("廉貞化忌" in d for _, d in y["rest"])
          for y in o["yuji"]), "案例2 辰宮雙忌，餘忌為流年廉貞化忌")
kinds = {(ZHI[s["index"]], s["kind"]) for s in o["stacks"]}
for want in [("申", "疊祿"), ("申", "煞疊煞"), ("申", "四化疊四化"),   # 大限疾厄：巨門雙祿、陀羅疊陀羅
             ("戌", "煞疊煞"), ("戌", "四化疊四化")]:                 # 本命疾厄：擎羊疊擎羊、四化疊四化
    check(want in kinds, f"案例2 應有 {want}")
scores = {y: topic_check(c2, y, "疾厄")["score"] for y in range(2013, 2023)}
check(max(scores, key=scores.get) == 2016 and list(scores.values()).count(4) == 1,
      f"案例2 大限內應只有 2016 達 4/4：{scores}")

# ------------------------------------------------- 案例 1：1999 三代全炸
c1 = chart_from_solar(datetime(1964, 10, 11, 6, 0), "男")
t = topic_check(c1, 1999, "疾厄")
r = rules(t)
check(r["三代論"], "案例1 1999 三代論應成立")
check(not r["命踩關鍵宮位"], "案例1 1999 流年命宮尚未踩到大限疾厄（講解原話）")
check(r["引動災宮"], "案例1 1999 流年疾厄線引動辰宮太陽雙忌")
o = year_overview(c1, 1999)
check(any(ZHI[y["index"]] == "辰" and any("文曲化忌" in d and ZHI[i] == "未" for i, d in y["rest"])
          for y in o["yuji"]), "案例1 雙忌找餘忌：流年文曲化忌在未（流年官祿）")
s98, s99 = topic_check(c1, 1998, "疾厄")["score"], topic_check(c1, 1999, "疾厄")["score"]
check(s98 < s99, f"案例1 1998（講解：沒事）分數應低於 1999：{s98} vs {s99}")
decade = {y: topic_check(c1, y, "疾厄")["score"] for y in range(1998, 2008)}
check(max(decade.values()) == s99, f"案例1 1999 應為該大限最高：{decade}")

# ------------------------------------------------- 結構
for c, y in [(c1, 1999), (c2, 2016), (chart_from_solar(datetime(1990, 7, 12, 4, 56), "男"), 2026)]:
    ov = overlay(c, y)
    natal = board_tokens(layer_items(ov, "本命"))
    check(all(sorted(a) == sorted(b) for a, b in zip(natal, board_of(c))),
          "本命層疊盤應與 patterns.board_of 相同")
    items = layer_items(ov)
    for layer in ("本命", "大限", "流年"):
        n = sum(1 for cell in items for lay, tok, _ in cell if lay == layer and tok.startswith("化"))
        check(n == 4, f"{layer}應有 4 個四化，實得 {n}")
    flows = [tok for cell in items for lay, tok, _ in cell if lay != "本命" and tok[0] in "大年"]
    check(len(flows) == 20, f"大限＋流年流曜應 20 顆，實得 {len(flows)}")
    for z in disaster_palaces(items):
        check(sum(1 for _, tok, _ in items[z] if tok == "化忌") >= 2, "災宮至少兩個化忌")
    check(all(len(y_["rest"]) >= 1 for y_ in yuji(items)), "雙忌找餘忌應找到其他忌")
    for topic in ("疾厄", "財帛", "夫妻", "官祿"):
        for direction in ("凶", "吉"):
            tc = topic_check(c, y, topic, direction)
            check(tc["score"] == sum(r["ok"] for r in tc["rules"]) and len(tc["rules"]) == 4,
                  "分數＝成立條數")
            ming = rules(tc)["命踩關鍵宮位"]
            check(ming == (ov.annual.ming_index == next(
                i for i, n in ov.decade.names.items() if n == tc["topic"])), "命踩關鍵宮位定義")

print(f"{'PASS' if not FAILS else 'FAIL'}  {len(FAILS)} problems / 2 cases")
for f in FAILS:
    print(" -", f)
