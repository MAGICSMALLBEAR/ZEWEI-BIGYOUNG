"""來因宮、向心／離心自化。與 Flutter 版 lib/palace_tools.dart 逐條對應。

用法：python palace_tools.py 1990-07-12 04:56 男
"""
from __future__ import annotations

import sys
from datetime import datetime

try:
    from .ziwei import GAN, PALACE_NAMES, ZHI, Chart, anhe, chart_from_solar, opposite, sihua_quad
except ImportError:
    from ziwei import GAN, PALACE_NAMES, ZHI, Chart, anhe, chart_from_solar, opposite, sihua_quad

HUAS = ("祿", "權", "科", "忌")


def flying_from(chart: Chart, source: int) -> list[tuple[int, int, str, str]]:
    """以 source 宮干起四化：[(source, target, 化, 星), ...]"""
    stars = sihua_quad(GAN.index(chart.palaces[source].gan), chart.geng, chart.wu, chart.ren)
    return [(source, next(p.index for p in chart.palaces if s in p.stars), HUAS[k], s)
            for k, s in enumerate(stars)]


def laiyin_index(chart: Chart) -> int:
    """來因宮：宮干與生年天干相同的宮；子、丑不作來因（壬年取寅、辛年取卯）。"""
    g = GAN[chart.year_gan]
    for i in range(2, 12):
        if chart.palaces[i].gan == g:
            return i
    raise ValueError("找不到來因宮")


LAIYIN_MEANING = {
    "命宮": "此生為自己而來：凡事靠自己，自我意識強，一生課題在修身立己。",
    "兄弟": "為兄弟、母親與合作夥伴而來：手足、母親緣深，也重視同儕與現金周轉。",
    "夫妻": "為感情與配偶而來：一生多為伴侶操心，婚姻是重要課題。",
    "子女": "為子女與晚輩而來：重視子女、學生，也與合夥、性生活、外出有關。",
    "財帛": "為錢財而來：一生重視賺錢與理財，以財為用。",
    "疾厄": "為身體與自身狀態而來：重視健康，也代表凡事親力親為。",
    "遷移": "為外出與人際舞台而來：適合往外發展，在外的表現決定成就。",
    "交友": "為朋友、眾生而來：一生人際往來多，受朋友影響大。",
    "官祿": "為事業而來：工作與成就是人生重心，以事業為用。",
    "田宅": "為家庭與家業而來：重視家、不動產與家族責任。",
    "福德": "為精神享受與福報而來：重視興趣、心靈與因果，有祖蔭。",
    "父母": "為父母長輩而來：與父母、長官、讀書、文書緣深。",
}


def self_hua_of(chart: Chart) -> list[tuple[int, str, str, bool]]:
    """全盤自化 [(宮, 化, 星, 是否向心)]。離心＝本宮宮干化本宮星；向心＝對宮宮干化本宮星。"""
    out: list[tuple[int, str, str, bool]] = []
    for i in range(12):
        out += [(i, h, s, False) for src, t, h, s in flying_from(chart, i) if t == src]
        out += [(i, h, s, True) for _, t, h, s in flying_from(chart, (i + 6) % 12) if t == i]
    return out


# ------------------------------------------------------------ 十二宮飛化總表
HUA_ORDER = ("祿", "權", "科", "忌")


class FlyingTable:
    """全盤 12 宮宮干四化：每宮飛出與飛入／忌沖統計（含自化）。"""

    def __init__(self, chart: Chart) -> None:
        self.chart = chart
        self.out = [flying_from(chart, i) for i in range(12)]
        self.order = [(chart.ming_index - k) % 12 for k in range(12)]

    def into(self, target: int, hua: str | None = None) -> list[tuple[int, int, str, str]]:
        return [
            m
            for row in self.out
            for m in row
            if m[1] == target and (hua is None or m[2] == hua)
        ]

    def count(self, target: int, hua: str) -> int:
        return len(self.into(target, hua))

    def birth_hua(self, palace: int) -> list[str]:
        marks = set(self.chart.palaces[palace].sihua.values())
        return [h for h in HUA_ORDER if h in marks]

    def most_hit(self, hua: str) -> list[int]:
        counts = [self.count(i, hua) for i in range(12)]
        top = max(counts)
        return [] if top == 0 else [i for i in self.order if counts[i] == top]

    def clash_into(self, target: int) -> list[tuple[int, int, str, str]]:
        opp = opposite(target)
        return [m for row in self.out for m in row if m[2] == "忌" and m[1] == opp]

    def clash_count(self, target: int) -> int:
        return len(self.clash_into(target))

    def most_clashed(self) -> list[int]:
        counts = [self.clash_count(i) for i in range(12)]
        top = max(counts)
        return [] if top == 0 else [i for i in self.order if counts[i] == top]


# ------------------------------------------------------------ 星曜男女陰陽（欽天四化）
STAR_YINYANG: dict[str, str] = {
    "紫微": "男（陽）",
    "天機": "男（陽）",
    "太陽": "男（陽）",
    "天同": "男（陽）",
    "廉貞": "男（陽）",
    "七殺": "男（陽）",
    "破軍": "男（陽）",
    "左輔": "男（陽）",
    "文昌": "男（陽）",
    "天梁": "男（陽）",
    "武曲": "女（陰）",
    "太陰": "女（陰）",
    "貪狼": "女（陰）",
    "巨門": "女（陰）",
    "天府": "女（陰）",
    "天相": "女（陰）",
    "右弼": "女（陰）",
    "文曲": "女（陰）",
}


def star_gender_label(star: str) -> str:
    return STAR_YINYANG.get(star, "中性")


# ------------------------------------------------------------ 生年四化 × 自化交感
def birth_self_reactions(chart: Chart) -> list[dict]:
    all_self = self_hua_of(chart)
    out: list[dict] = []
    for i in range(12):
        births = chart.palaces[i].sihua
        if not births:
            continue
        selfs = [s for s in all_self if s[0] == i]
        if not selfs:
            continue
        for b_star, b_hua in births.items():
            for sh_p, sh_hua, sh_star, centripetal in selfs:
                pair = {b_hua, sh_hua}
                if b_hua == sh_hua:
                    if centripetal:
                        kind = "同象聚氣"
                        summary = f"生年{b_hua}（{b_star}）逢對宮向心自化{sh_hua}（{sh_star}）：氣聚本宮、疊象加強，應在實質落實。"
                    else:
                        kind = f"同象{b_hua}出"
                        summary = (
                            f"生年忌（{b_star}）逢離心自化忌（{sh_star}）：為「忌出」，主消散、破耗或心態放手不執著。"
                            if b_hua == "忌"
                            else f"生年{b_hua}（{b_star}）逢離心自化{sh_hua}（{sh_star}）：為「{b_hua}出」，有資源外流、付出不留之象。"
                        )
                elif pair == {"祿", "忌"}:
                    kind = "祿忌交戰"
                    summary = (
                        f"生年{b_hua}（{b_star}）逢向心自化{sh_hua}（{sh_star}）：祿忌對沖後折衷或先成後破，須看飛忌最終落點。"
                        if centripetal
                        else f"生年{b_hua}（{b_star}）逢離心自化{sh_hua}（{sh_star}）：祿隨忌走、由有變無或雙忌破象，需防反覆耗損。"
                    )
                else:
                    kind = "雙象交感"
                    dir_lbl = "向心" if centripetal else "離心"
                    summary = f"生年{b_hua}（{b_star}）遇{dir_lbl}自化{sh_hua}（{sh_star}）：「{b_hua}×{sh_hua}」聯動，事象隨大限流年引動而顯化。"
                out.append({
                    "palace": sh_p,
                    "birth_star": b_star,
                    "birth_hua": b_hua,
                    "self_hua": (sh_p, sh_hua, sh_star, centripetal),
                    "kind": kind,
                    "summary": summary,
                })
    return out


# ------------------------------------------------------------ 同組／同象自化串聯與並聯
def self_hua_chains(chart: Chart) -> list[dict]:
    all_self = self_hua_of(chart)
    out: list[dict] = []

    def place_names(items: list[tuple[int, str, str, bool]]) -> str:
        return " ↔ ".join(
            f"{chart.palaces[p].name}({'向心' if c else '離心'}{h})"
            for p, h, _s, c in items
        )

    for h in HUA_ORDER:
        hits = [s for s in all_self if s[1] == h]
        if len(hits) >= 2:
            out.append({
                "group": f"同象{h}串聯",
                "items": hits,
                "summary": f"{len(hits)} 宮同見自化{h}（{place_names(hits)}）：同象共振，相關宮位事件容易連動發生。",
            })

    for title, a, b, note in (
        ("祿忌組", "祿", "忌", "陰陽消長、財福得失與破耗因果相連"),
        ("權科組", "權", "科", "名實相權、制度掌控與貴人解厄相依"),
    ):
        if any(s[1] == a for s in all_self) and any(s[1] == b for s in all_self):
            hits = [s for s in all_self if s[1] in (a, b)]
            out.append({
                "group": title,
                "items": hits,
                "summary": f"{title}串聯（{place_names(hits)}）：{note}",
            })
    return out


# ------------------------------------------------------------ 來因宮體用展開
def laiyin_detail(chart: Chart) -> dict:
    idx = laiyin_index(chart)
    opp = opposite(idx)
    qishu = (idx - 8) % 12
    p_name = chart.palaces[idx].name
    opp_name = chart.palaces[opp].name
    qs_name = chart.palaces[qishu].name
    order_map = {"祿": 0, "權": 1, "科": 2, "忌": 3}
    birth_stars = []
    for p in chart.palaces:
        for star, hua in p.sihua.items():
            birth_stars.append((star, hua, star_gender_label(star)))
    birth_stars.sort(key=lambda b: order_map.get(b[1], 9))
    has_opp = "、".join(f"{h}:{s}({yy})" for s, h, yy in birth_stars)
    return {
        "palace": idx,
        "palace_name": p_name,
        "meaning": LAIYIN_MEANING.get(p_name, ""),
        "opposite_palace": opp,
        "qishu_palace": qishu,
        "birth_stars": birth_stars,
        "ti_yong_summary": f"體位為「{p_name}」，對宮用位在「{opp_name}」，氣數位在「{qs_name}」；來因四化主導（{has_opp}）。",
    }


# ------------------------------------------------------------ 運限活盤宮干跨層飛化
def period_flying_from(chart: Chart, source: int, layers: list[tuple[str, object | None]]) -> list[dict]:
    marks = flying_from(chart, source)

    def roles_at(palace_idx: int) -> list[tuple[str, str]]:
        return [
            (
                layer,
                chart.palaces[palace_idx].name
                if period is None
                else period.names.get(palace_idx, chart.palaces[palace_idx].name),
            )
            for layer, period in layers
        ]

    return [
        {
            "mark": m,
            "source_roles": roles_at(m[0]),
            "target_roles": roles_at(m[1]),
            "clash_roles": roles_at(opposite(m[1])),
        }
        for m in marks
    ]


# ------------------------------------------------------------ 河洛共宗與暗合互照
_HELUO_ROLE_PAIRS = {
    0: (5, "一六共宗（命宮↔疾厄：身心一體、體用互通）"),
    5: (0, "一六共宗（疾厄↔命宮：身心一體、體用互通）"),
    1: (6, "二七同道（兄弟↔遷移：人脈與外出表現連動）"),
    6: (1, "二七同道（遷移↔兄弟：外緣與手足朋友互映）"),
    2: (7, "三八為朋（夫妻↔交友：伴侶與異性眾生緣牽動）"),
    7: (2, "三八為朋（交友↔夫妻：人際圈影響婚姻感情）"),
    3: (8, "四九作友（子女↔官祿：合夥投資與事業氣數共振）"),
    8: (3, "四九作友（官祿↔子女：事業擴張與晚輩合夥互應）"),
    4: (9, "五十同途（財帛↔田宅：現金流與家產庫位一線牽）"),
    9: (4, "五十同途（田宅↔財帛：資產守成與營收用度互通）"),
}


def heluo_and_anhe_of(chart: Chart, palace_index: int) -> dict:
    role_idx = PALACE_NAMES.index(chart.palaces[palace_index].name)
    heluo_info = _HELUO_ROLE_PAIRS.get(role_idx)
    heluo_partner = None if heluo_info is None else (chart.ming_index - heluo_info[0]) % 12
    heluo_links = []
    if heluo_partner is not None:
        heluo_links = [
            *(m for m in flying_from(chart, palace_index) if m[1] == heluo_partner),
            *(m for m in flying_from(chart, heluo_partner) if m[1] == palace_index),
        ]
    anhe_partner = anhe(palace_index)
    anhe_links = [
        *(m for m in flying_from(chart, palace_index) if m[1] == anhe_partner),
        *(m for m in flying_from(chart, anhe_partner) if m[1] == palace_index),
    ]
    shared_targets = []
    self_out = flying_from(chart, palace_index)
    anhe_out = flying_from(chart, anhe_partner)
    for m in self_out:
        for n in anhe_out:
            if m[1] == n[1] and (m[2] == n[2] or {m[2], n[2]} == {"祿", "忌"}):
                shared_targets.append(
                    f"與暗合宮同飛入【{chart.palaces[m[1]].name}】（本宮化{m[2]}、暗合化{n[2]}）"
                )
    if heluo_partner is not None:
        heluo_out = flying_from(chart, heluo_partner)
        for m in self_out:
            for n in heluo_out:
                if m[1] == n[1] and m[2] == n[2]:
                    shared_targets.append(
                        f"與共宗宮同化{m[2]}入【{chart.palaces[m[1]].name}】"
                    )
    return {
        "palace": palace_index,
        "heluo_partner": heluo_partner,
        "heluo_label": None if heluo_info is None else heluo_info[1],
        "heluo_links": heluo_links,
        "anhe_partner": anhe_partner,
        "anhe_links": anhe_links,
        "shared_targets": shared_targets,
    }



if __name__ == "__main__":
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(1)
    c = chart_from_solar(datetime.strptime(f"{sys.argv[1]} {sys.argv[2]}", "%Y-%m-%d %H:%M"), sys.argv[3])
    li = laiyin_index(c)
    print(f"來因宮：{c.palaces[li].name}（{c.palaces[li].gan}{ZHI[li]}）　{LAIYIN_MEANING[c.palaces[li].name]}")
    for i, h, s, cen in self_hua_of(c):
        print(f"{c.palaces[i].name}（{ZHI[i]}）　{'向心' if cen else '離心'}自化{h}：{s}")
