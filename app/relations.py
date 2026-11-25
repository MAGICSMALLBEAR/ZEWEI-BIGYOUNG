"""看一個宮位的四面：三方四正（含三合拱）、夾宮、暗合宮（簡少年 ch11-1 p14–19、ch10-1 p123–131）。

講義的順序與權重：
1. 三方四正：本宮看主星、輔星；對宮 100%；三方（三合兩宮）看有四化的主星和輔星，各 50%。
   拱＝三方四正同時拱一個宮位，會＝星曜見於三合內（大耕入門班 p034–036「坐照沖夾拱會」）。
2. 夾宮 100%：星星成對相夾才有效果；羊陀夾要被夾的宮位負面化才成立；
   四化相夾：雙祿／雙權／雙科／祿權／科權夾為吉，雙忌夾＝被夾宮有雙忌特質，雙忌夾忌＝等同三個忌。
3. 暗合宮 100%：看有四化的主星和輔星——暗祿不為人知的錢、暗權實際權力大但沒人知道、
   暗科專業圈小圈子出名、暗忌不為人知的痛苦。

疊上大限、流年時：各層四化都算，流曜（大羊、年陀、大昌、年魁…）依同類星參與夾與拱。
與 flutter_app/lib/relations.dart、mobile/relations.js 逐條對應，由 app/fixtures/expected.json 三語言對跑。
"""
from __future__ import annotations

try:
    from .ziwei import LIUHE, MAIN_STARS, Chart, flanking, opposite, sanhe
except ImportError:
    from ziwei import LIUHE, MAIN_STARS, Chart, flanking, opposite, sanhe

GOOD_STARS = ("左輔", "右弼", "文昌", "文曲", "天魁", "天鉞", "祿存", "天馬")
BAD_STARS = ("擎羊", "陀羅", "火星", "鈴星", "地空", "地劫")
# 流曜末字 → 同類本命星（鸞、喜不參與）
FLOW_KIND = {"祿": "祿存", "羊": "擎羊", "陀": "陀羅", "魁": "天魁", "鉞": "天鉞",
             "昌": "文昌", "曲": "文曲", "馬": "天馬"}
LU_STARS = ("祿存",)  # 祿存與流祿算「有祿」（講義 p60「三方四正有祿＋暗合宮有祿」）

# 成對相夾（簡少年 ch11 p11–12）：名稱、吉凶、一邊、另一邊（同類本命星）
STAR_PAIRS = (
    ("紫府夾", "吉", "紫微", "天府"),
    ("日月夾", "吉", "太陽", "太陰"),
    ("昌曲夾", "吉", "文昌", "文曲"),
    ("左右夾", "吉", "左輔", "右弼"),
    ("魁鉞夾", "吉", "天魁", "天鉞"),
    ("火鈴夾", "凶", "火星", "鈴星"),
    ("空劫夾", "凶", "地空", "地劫"),
    ("羊陀夾", "凶", "擎羊", "陀羅"),
)
# 四化相夾（簡少年 ch11 p13）：兩邊的四化（依祿權科忌排序）→ 名稱
HUA_PAIRS = {("祿", "祿"): "雙祿夾", ("權", "權"): "雙權夾", ("科", "科"): "雙科夾",
             ("祿", "權"): "祿權夾", ("權", "科"): "科權夾", ("祿", "科"): "祿科夾"}
_HUA_RANK = {"祿": 0, "權": 1, "科": 2, "忌": 3}
# 三合拱（大耕入門班 p036）：成對吉星在三方四正同時出現
GONG_PAIRS = (("左右拱", "左輔", "右弼"), ("昌曲拱", "文昌", "文曲"), ("魁鉞拱", "天魁", "天鉞"))

ANHE_MEANING = {"祿": "不為人知的錢", "權": "實際上權力很大但沒人知道",
                "科": "專業圈、小圈子出名", "忌": "不為人知的痛苦"}
# 簡少年 ch10 p126、p129 的暗合示例（本命宮名配對）
ANHE_NOTES = (
    (("疾厄", "遷移"), "疾厄暗合遷移：身體狀況受外出影響，遷移宮好則外出身體也爽快", 126),
    (("福德", "兄弟"), "福德暗合兄弟：精神狀況與手足、母親的相處有關，兄弟宮有祿則手足、母親帶來快樂", 129),
)
ROLE_WEIGHT = {"本宮": 1.0, "對宮": 1.0, "三方": 0.5}


def relation_layers(chart: Chart, ov=None) -> list[tuple[str, dict[str, str], dict[str, int]]]:
    """要疊的層：(名稱, 星→祿權科忌, 流曜→宮位)。本命一定有；給 overlay 時加大限、流年。"""
    natal: dict[str, str] = {}
    for p in chart.palaces:
        natal.update(p.sihua)
    out = [("本命", natal, {})]
    if ov is not None:
        out.append(("大限", dict(ov.decade.sihua), dict(ov.decade.stars)))
        out.append(("流年", dict(ov.annual.sihua), dict(ov.annual.stars)))
    return out


def _kind_of(name: str) -> str | None:
    """星名或流曜（大羊、年昌）對應的同類本命星；不參與的回傳 None。"""
    if name in GOOD_STARS or name in BAD_STARS or name in MAIN_STARS:
        return name
    if len(name) == 2 and name[0] in "大年":
        return FLOW_KIND.get(name[1])
    return None


def _stars_at(chart: Chart, layers, j: int) -> list[str]:
    """某宮的本命星（排序）＋各層流曜（依層序、名稱排序）。"""
    out = sorted(chart.palaces[j].stars)
    for _, _, flow in layers:
        out += sorted(n for n, k in flow.items() if k == j and _kind_of(n))
    return out


def _hua_at(chart: Chart, layers, j: int) -> list[list[str]]:
    """某宮各層四化：[[層, 星, 祿權科忌]]，依層序、星名排序。"""
    stars = sorted(chart.palaces[j].stars)
    return [[label, s, sh[s]] for label, sh, _ in layers for s in stars if s in sh]


def _has_lu(stars: list[str], hua: list[list[str]]) -> bool:
    return any(_kind_of(s) in LU_STARS for s in stars) or any(h[2] == "祿" for h in hua)


def palace_relations(chart: Chart, i: int, layers=None) -> dict:
    layers = layers or relation_layers(chart)
    opp = opposite(i)
    s1, s2 = sanhe(i)
    left, right = flanking(i)
    k = LIUHE[i]
    tally = {"祿": 0.0, "權": 0.0, "科": 0.0, "忌": 0.0, "吉": 0.0, "煞": 0.0}

    # 1. 三方四正
    szz = []
    for role, j in (("本宮", i), ("對宮", opp), ("三方", s1), ("三方", s2)):
        stars = _stars_at(chart, layers, j)
        hua = _hua_at(chart, layers, j)
        w = ROLE_WEIGHT[role]
        good = [s for s in stars if _kind_of(s) in GOOD_STARS]
        bad = [s for s in stars if _kind_of(s) in BAD_STARS]
        tally["吉"] += w * len(good)
        tally["煞"] += w * len(bad)
        for h in hua:
            tally[h[2]] += w
        szz.append({"role": role, "index": j, "weight": w,
                    "main": [s for s in stars if s in MAIN_STARS],
                    "good": good, "bad": bad, "hua": hua})

    # 三合拱：成對吉星、祿馬、同一層的祿權科在三方四正同時出現（兩顆都坐本宮是同宮，不算拱）
    gong = []
    where = [(s, x["index"]) for x in szz for s in x["main"] + x["good"] + x["bad"]]
    for name, a, b in GONG_PAIRS:
        ma = [[s, j] for s, j in where if _kind_of(s) == a]
        mb = [[s, j] for s, j in where if _kind_of(s) == b]
        if ma and mb and not all(j == i for _, j in ma + mb):
            gong.append([name, "吉", ma + mb])
    lu = [[s, j] for s, j in where if _kind_of(s) in LU_STARS]
    lu += [[f"{h[0]}{h[1]}化祿", x["index"]] for x in szz for h in x["hua"] if h[2] == "祿"]
    ma_ = [[s, j] for s, j in where if _kind_of(s) == "天馬"]
    if lu and ma_ and not all(j == i for _, j in lu + ma_):
        gong.append(["祿馬拱", "吉", lu + ma_])
    for label, sh, _ in layers:
        hits = [[f"{label}{h[1]}化{h[2]}", x["index"]] for x in szz for h in x["hua"]
                if h[0] == label and h[2] in "祿權科"]
        if {m[0][-1] for m in hits} == {"祿", "權", "科"}:
            gong.append([f"三奇拱（{label}）", "吉", hits])
    chong = [[s, x["index"]] for x in szz if x["role"] != "本宮" for s in x["bad"]]
    chong += [[f"{h[0]}{h[1]}化忌", x["index"]] for x in szz if x["role"] != "本宮"
              for h in x["hua"] if h[2] == "忌"]
    if chong:
        gong.append(["煞忌沖", "凶", chong])

    # 2. 夾宮：成對才算
    self_stars = szz[0]["main"] + szz[0]["good"] + szz[0]["bad"]
    self_ji = any(h[2] == "忌" for h in szz[0]["hua"])
    self_bad = self_ji or bool(szz[0]["bad"])
    ls, rs = _stars_at(chart, layers, left), _stars_at(chart, layers, right)
    flank = []
    for name, kind, a, b in STAR_PAIRS:
        la = [s for s in ls if _kind_of(s) == a]
        lb = [s for s in ls if _kind_of(s) == b]
        ra = [s for s in rs if _kind_of(s) == a]
        rb = [s for s in rs if _kind_of(s) == b]
        if la and rb:
            pair = [la[0], rb[0]]
        elif lb and ra:
            pair = [ra[0], lb[0]]
        else:
            continue
        ok = True
        if name in ("羊陀夾", "火鈴夾") and self_ji:
            name += "忌"
        elif name == "羊陀夾":
            ok = self_bad
        flank.append([name, kind if ok else "中", pair, ok])
        if ok:
            tally["吉" if kind == "吉" else "煞"] += 1.0
    lh, rh = _hua_at(chart, layers, left), _hua_at(chart, layers, right)
    used: list[tuple[str, int]] = []
    seen = set()
    for x in sorted(lh, key=lambda h: _HUA_RANK[h[2]]):
        for y in sorted(rh, key=lambda h: _HUA_RANK[h[2]]):
            if x[2] == "忌" and y[2] == "忌":
                name, kind = ("雙忌夾忌" if self_ji else "雙忌夾"), "凶"
            else:
                name, kind = HUA_PAIRS.get(tuple(sorted((x[2], y[2]), key=_HUA_RANK.get))), "吉"
                if name is None:
                    continue
            if name in seen:
                continue
            seen.add(name)
            flank.append([name, kind, [f"{x[0]}{x[1]}化{x[2]}", f"{y[0]}{y[1]}化{y[2]}"], True])
            for side, h in ((left, x), (right, y)):
                key = (f"{h[0]}{h[1]}{h[2]}", side)
                if key not in used:
                    used.append(key)
                    tally[h[2]] += 1.0

    # 3. 暗合宮：看有四化的主星和輔星；祿存與流祿也算暗祿
    ks = _stars_at(chart, layers, k)
    an = [[h[0], h[1], h[2]] for h in _hua_at(chart, layers, k)]
    label_of = {"大": "大限", "年": "流年"}
    an += [["本命" if s in LU_STARS else label_of[s[0]], s, "祿"] for s in ks if _kind_of(s) in LU_STARS]
    for h in an:
        tally[h[2]] += 1.0
    an_marks = {h[2] for h in an}
    combos = []
    if "祿" in an_marks and any(_has_lu(x["main"] + x["good"], x["hua"]) for x in szz):
        combos.append(["明祿暗祿", "吉"])
    if "忌" in an_marks and _has_lu(self_stars, szz[0]["hua"]):
        combos.append(["明祿暗忌", "凶"])
    if "祿" in an_marks and any(h[2] == "科" for h in szz[0]["hua"]):
        combos.append(["明科暗祿", "吉"])
    names = {chart.palaces[i].name, chart.palaces[k].name}
    notes = [[text, page] for pair, text, page in ANHE_NOTES if set(pair) == names]

    return {
        "index": i,
        "layers": [label for label, _, _ in layers],
        "szz": szz,
        "gong": gong,
        "flank": {"index": [left, right], "pairs": flank},
        "anhe": {"index": k, "hua": an, "combos": combos, "notes": notes},
        "tally": tally,
    }
