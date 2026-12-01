"""來因宮、向心／離心自化。與 Flutter 版 lib/palace_tools.dart 逐條對應。

用法：python palace_tools.py 1990-07-12 04:56 男
"""
from __future__ import annotations

import sys
from datetime import datetime

try:
    from .ziwei import (GAN, MAIN_STARS, PALACE_NAMES, ZHI, Chart, anhe,
                        chart_from_solar, opposite, sihua_quad)
    from .shensha import suiqian_of
    from .periods import Period
except ImportError:
    from ziwei import (GAN, MAIN_STARS, PALACE_NAMES, ZHI, Chart, anhe,
                       chart_from_solar, opposite, sihua_quad)
    from shensha import suiqian_of
    from periods import Period

HUAS = ("祿", "權", "科", "忌")


def flying_from(chart: Chart, source: int) -> list[tuple[int, int, str, str]]:
    """以 source 宮干起四化：[(source, target, 化, 星), ...]"""
    stars = sihua_quad(GAN.index(chart.palaces[source].gan), chart.geng, chart.wu, chart.ren, custom=chart.custom_sihua)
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


# ------------------------------------------------------------ 六內六外宮分界
INTERNAL_PALACES = {"命宮", "兄弟", "財帛", "疾厄", "官祿", "田宅"}


def is_internal_palace_name(name: str) -> bool:
    return name.replace("宮", "") in INTERNAL_PALACES


# ------------------------------------------------------------ 欽天自化法象生年與歸元
def faxiang_of(chart: Chart) -> list[dict]:
    """全盤向心與離心自化之法象生年追溯與體用因果。"""
    all_self = self_hua_of(chart)
    out: list[dict] = []

    birth_map: dict[str, tuple[int, str]] = {}
    for i, p in enumerate(chart.palaces):
        for star, hua in p.sihua.items():
            birth_map[hua] = (i, star)

    for palace, hua, star, cen in all_self:
        if hua not in birth_map:
            continue
        b_palace, b_star = birth_map[hua]
        p_name = chart.palaces[palace].name
        b_name = chart.palaces[b_palace].name
        use_in = is_internal_palace_name(p_name)
        body_in = is_internal_palace_name(b_name)
        is_self = palace == b_palace

        if use_in and body_in:
            rel_type = "內用內體"
        elif use_in and not body_in:
            rel_type = "內用外體"
        elif not use_in and body_in:
            rel_type = "外用內體"
        else:
            rel_type = "外用外體"

        kind = "向心" if cen else "離心"
        if is_self:
            summary = f"【同宮自化同象法象】本宮坐生年{hua}（{b_star}）又逢{kind}自化{hua}：體用同宮、直接顯化，吉凶加倍顯露。"
        elif rel_type == "內用內體":
            summary = f"自化在六內【{p_name}】（用），法象生年{hua}在六內【{b_name}】（體·{b_star}）：事物由自身資源發動，成果亦歸自身掌控，凡事靠自己落實。"
        elif rel_type == "內用外體":
            summary = f"自化在六內【{p_name}】（用），法象生年{hua}在六外【{b_name}】（體·{b_star}）：自身所得或所受，根源來自外部人事牽引與機緣安排。"
        elif rel_type == "外用內體":
            summary = f"自化在六外【{p_name}】（用），法象生年{hua}在六內【{b_name}】（體·{b_star}）：對外顯化的人際舞台與互動，發動機與根本底氣皆在於自身實質積累。"
        else:
            summary = f"自化在六外【{p_name}】（用），法象生年{hua}在六外【{b_name}】（體·{b_star}）：外部人事環境之間的互動自轉，隨緣應對，非個人主觀意願所能獨斷。"

        out.append({
            "palace": palace,
            "palace_name": p_name,
            "self_hua": [palace, hua, star, cen],
            "birth_palace": b_palace,
            "birth_palace_name": b_name,
            "birth_star": b_star,
            "is_self_palace": is_self,
            "use_internal": use_in,
            "body_internal": body_in,
            "relation_type": rel_type,
            "summary": summary,
        })
    return out


# ------------------------------------------------------------ 飛星四化特殊忌格
def scan_special_ji_patterns(chart: Chart) -> list[dict]:
    """掃描全盤飛星特殊忌格（逆水忌、順水忌、拆馬忌、絕命忌、糾纏忌、破庫忌、庫忌）。"""
    out: list[dict] = []
    all_flying = [flying_from(chart, i) for i in range(12)]

    # 1. 逆水忌
    sanhe_me = [
        chart.ming_index,
        (chart.ming_index - 4) % 12,
        (chart.ming_index - 8) % 12,
    ]
    for src in sanhe_me:
        opp = opposite(src)
        opp_has_birth_ji = "忌" in chart.palaces[opp].sihua.values()
        opp_has_self_ji = any(m[0] == m[1] and m[2] == "忌" for m in all_flying[opp])
        fly_to_opp_ji = [m for m in all_flying[src] if m[2] == "忌" and m[1] == opp]
        if fly_to_opp_ji and opp_has_birth_ji and not opp_has_self_ji:
            out.append({
                "name": "逆水忌",
                "is_auspicious": True,
                "source_palace": src,
                "target_palace": opp,
                "stars": [m[3] for m in fly_to_opp_ji],
                "summary": f"【逆水忌】{chart.palaces[src].name}化忌入對宮【{chart.palaces[opp].name}】，逢對宮生年忌阻擋反彈回本宮！主在逆境與異鄉暴發，絕處逢生大發橫財！",
            })

    # 2. 順水忌
    internal_four = [
        chart.ming_index,
        (chart.ming_index - 4) % 12,
        (chart.ming_index - 8) % 12,
        (chart.ming_index - 9) % 12,
    ]
    for src in internal_four:
        opp = opposite(src)
        opp_has_birth_ji = "忌" in chart.palaces[opp].sihua.values()
        opp_has_self_ji = any(m[0] == m[1] and m[2] == "忌" for m in all_flying[opp])
        fly_to_opp_ji = [m for m in all_flying[src] if m[2] == "忌" and m[1] == opp]
        if fly_to_opp_ji and not opp_has_birth_ji and opp_has_self_ji:
            out.append({
                "name": "順水忌",
                "is_auspicious": False,
                "source_palace": src,
                "target_palace": opp,
                "stars": [m[3] for m in fly_to_opp_ji],
                "summary": f"【順水忌】{chart.palaces[src].name}化忌入對宮【{chart.palaces[opp].name}】，對宮又自化忌洩出，水流直瀉無阻，主耗散外流、付出無報、為人作嫁。",
            })

    # 3. 拆馬忌
    ma_palaces = [2, 5, 8, 11]
    for p in ma_palaces:
        has_birth_ji = "忌" in chart.palaces[p].sihua.values()
        self_ji = [m for m in all_flying[p] if m[0] == m[1] and m[2] == "忌"]
        if has_birth_ji and self_ji:
            out.append({
                "name": "拆馬忌",
                "is_auspicious": False,
                "source_palace": p,
                "target_palace": p,
                "stars": [m[3] for m in self_ji],
                "summary": f"【拆馬忌】四馬地（{chart.palaces[p].zhi}·{chart.palaces[p].name}）坐生年忌又自化忌出，驛馬奔波多勞，手足/合夥易分道揚鑣，聚少離多。",
            })
    for i in range(len(ma_palaces)):
        for j in range(i + 1, len(ma_palaces)):
            p1, p2 = ma_palaces[i], ma_palaces[j]
            p1_to_p2 = any(m[2] == "忌" and m[1] == p2 for m in all_flying[p1])
            p2_to_p1 = any(m[2] == "忌" and m[1] == p1 for m in all_flying[p2])
            if p1_to_p2 and p2_to_p1:
                out.append({
                    "name": "拆馬忌（四馬互沖）",
                    "is_auspicious": False,
                    "source_palace": p1,
                    "target_palace": p2,
                    "stars": [],
                    "summary": f"【拆馬忌】四馬地【{chart.palaces[p1].name}】與【{chart.palaces[p2].name}】相互化忌對沖，驛動奔波、動盪不安之象。",
                })

    # 4. 絕命忌
    ming = chart.ming_index
    jie = (ming - 5) % 12
    fumu = (ming - 11) % 12
    xiong = (ming - 1) % 12
    jie_to_fumu = [m for m in all_flying[jie] if m[2] == "忌" and m[1] == fumu]
    if jie_to_fumu:
        out.append({
            "name": "絕命忌（父疾線）",
            "is_auspicious": False,
            "source_palace": jie,
            "target_palace": fumu,
            "stars": [m[3] for m in jie_to_fumu],
            "summary": "【絕命忌】疾厄宮化忌入父母宮，直沖對宮疾厄自身光明身體線，主病疾傷痛、手術或文書官非受創。",
        })
    ming_to_jie = [m for m in all_flying[ming] if m[2] == "忌" and m[1] == jie]
    if ming_to_jie:
        out.append({
            "name": "絕命忌（命入疾厄）",
            "is_auspicious": False,
            "source_palace": ming,
            "target_palace": jie,
            "stars": [m[3] for m in ming_to_jie],
            "summary": "【絕命忌】命宮化忌入疾厄宮直沖父母宮，心性固執、親力親為易積勞成疾。",
        })
    ming_to_xiong = [m for m in all_flying[ming] if m[2] == "忌" and m[1] == xiong]
    xiong_self_ji = [m for m in all_flying[xiong] if m[0] == m[1] and m[2] == "忌"]
    if ming_to_xiong and xiong_self_ji:
        out.append({
            "name": "絕命忌（兄友線）",
            "is_auspicious": False,
            "source_palace": ming,
            "target_palace": xiong,
            "stars": [m[3] for m in ming_to_xiong],
            "summary": "【絕命忌】命宮化忌入兄弟宮且兄弟自化忌出，衝破兄友劫數床位線，損耗現金財庫並傷及身體元氣。",
        })

    # 5. 糾纏忌
    for i in range(12):
        for j in range(i + 1, 12):
            i_to_j = [m for m in all_flying[i] if m[2] == "忌" and m[1] == j]
            j_to_i = [m for m in all_flying[j] if m[2] == "忌" and m[1] == i]
            if i_to_j and j_to_i:
                out.append({
                    "name": "糾纏忌",
                    "is_auspicious": False,
                    "source_palace": i,
                    "target_palace": j,
                    "stars": [m[3] for m in i_to_j] + [m[3] for m in j_to_i],
                    "summary": f"【糾纏忌】{chart.palaces[i].name}與{chart.palaces[j].name}互化忌入對方，彼此牽扯糾葛難解，怨偶討債或合作死結。",
                })

    # 6. 破庫忌與庫忌
    ku_palaces = [1, 4, 7, 10]
    caibo = (ming - 4) % 12
    tianzhai = (ming - 9) % 12
    for p in ku_palaces:
        if p == caibo or p == tianzhai:
            opp = opposite(p)
            opp_ji = [m for m in all_flying[p] if m[2] == "忌" and m[1] == opp]
            self_ji = [m for m in all_flying[p] if m[0] == m[1] and m[2] == "忌"]
            has_birth_ji = "忌" in chart.palaces[p].sihua.values()
            if opp_ji or self_ji:
                out.append({
                    "name": "破庫忌",
                    "is_auspicious": False,
                    "source_palace": p,
                    "target_palace": opp if opp_ji else p,
                    "stars": [m[3] for m in opp_ji] + [m[3] for m in self_ji],
                    "summary": f"【破庫忌】四庫地之{chart.palaces[p].name}（{chart.palaces[p].zhi}）化忌衝對宮或自化忌出，庫藏外洩，財留不住、家產多破耗。",
                })
            elif has_birth_ji and not self_ji:
                out.append({
                    "name": "庫忌",
                    "is_auspicious": True,
                    "source_palace": p,
                    "target_palace": p,
                    "stars": [s for s, h in chart.palaces[p].sihua.items() if h == "忌"],
                    "summary": f"【庫忌】生年忌坐四庫地之{chart.palaces[p].name}（{chart.palaces[p].zhi}）且無自化，忌入庫位守成，為人極度節儉惜金，財入庫而不輕出。",
                })
    return out


# ------------------------------------------------------------ 六內六外宮體用得失矩陣
def evaluate_internal_external_matrix(chart: Chart) -> dict:
    all_flying = [m for i in range(12) for m in flying_from(chart, i)]

    def filter_group(src_in: bool, tgt_in: bool) -> dict:
        lst = [
            m for m in all_flying
            if is_internal_palace_name(chart.palaces[m[0]].name) == src_in
            and is_internal_palace_name(chart.palaces[m[1]].name) == tgt_in
        ]
        return {
            "lu": len([m for m in lst if m[2] == "祿"]),
            "quan": len([m for m in lst if m[2] == "權"]),
            "ke": len([m for m in lst if m[2] == "科"]),
            "ji": len([m for m in lst if m[2] == "忌"]),
            "total": len(lst),
        }

    in_to_in = filter_group(True, True)
    in_to_out = filter_group(True, False)
    out_to_in = filter_group(False, True)
    out_to_out = filter_group(False, False)

    net_benefit = (out_to_in["lu"] + out_to_in["quan"]) - (in_to_out["lu"] + in_to_out["quan"])
    loss_risk = in_to_out["ji"] + out_to_in["ji"]

    if out_to_in["lu"] + out_to_in["quan"] >= 4 and out_to_in["ji"] <= 2:
        archetype = "天生受福型"
        archetype_desc = "外界貴人多助，社會與他人多方滋養，得道多助，機遇頻仍，利於合作與受惠。"
    elif in_to_in["total"] >= 14:
        archetype = "自立更生型"
        archetype_desc = "我宮內部閉環強大，自力奮鬥、不假外求，凡事靠自己打造一片天地。"
    elif in_to_out["lu"] + in_to_out["quan"] >= 5:
        archetype = "慈悲奉獻型"
        archetype_desc = "資源熱心外溢，善待身邊眾生，多為他人鋪路著想，燃燒自己照亮他人。"
    elif in_to_out["ji"] >= 4 or out_to_in["ji"] >= 4:
        archetype = "人情牽纏型"
        archetype_desc = "人情糾葛與債務牽連較多，付出易招非議，宜明辨界線、修持內心定力。"
    else:
        archetype = "中庸動態型"
        archetype_desc = "內外流動適中平衡，依大限流年時空機緣靈活應變。"

    return {
        "in_to_in": in_to_in,
        "in_to_out": in_to_out,
        "out_to_in": out_to_in,
        "out_to_out": out_to_out,
        "net_benefit": net_benefit,
        "loss_risk": loss_risk,
        "archetype": archetype,
        "archetype_desc": archetype_desc,
    }


# ------------------------------------------------------------ 運限活盤多層立體碰撞雷達
def scan_collision_radar(
    chart: Chart,
    decade: Period | None = None,
    annual: Period | None = None,
    monthly: Period | None = None,
) -> dict:
    items: list[dict] = []
    layers = [("本命", None)]
    if decade is not None:
        layers.append(("大限", decade))
    if annual is not None:
        layers.append(("流年", annual))
    if monthly is not None:
        layers.append(("流月", monthly))

    # 1. 各宮收集四化落點: palace -> list of (layer, hua, star)
    palace_huas: list[list[tuple[str, str, str]]] = [[] for _ in range(12)]
    for i in range(12):
        for star, hua in chart.palaces[i].sihua.items():
            palace_huas[i].append(("本命", hua, star))

    for layer, p in layers:
        if p is None:
            continue
        for star, hua in p.sihua.items():
            target_idx = next(pl.index for pl in chart.palaces if star in pl.stars)
            palace_huas[target_idx].append((layer, hua, star))

    # 檢查忌重碰撞（三忌同宮、三忌會沖、雙忌同宮、雙忌對沖）
    for i in range(12):
        jis = [x for x in palace_huas[i] if x[1] == "忌"]
        p_name = chart.palaces[i].name
        opp = opposite(i)
        opp_name = chart.palaces[opp].name
        opp_jis = [x for x in palace_huas[opp] if x[1] == "忌"]

        if len(jis) >= 3:
            items.append({
                "kind": "三忌同宮",
                "is_danger": True,
                "palaces": [i],
                "palace_names": [p_name],
                "stars": [f"{x[0]}{x[2]}化忌" for x in jis],
                "layers": list(dict.fromkeys(x[0] for x in jis)),
                "summary": f"【三忌同宮】{'、'.join(f'{x[0]}{x[2]}化忌' for x in jis)}齊聚【{p_name}】！忌重深陷，為極度凶險的重大破敗、傷病或變動應期，直沖對宮【{opp_name}】！",
            })
        elif i < opp and (len(jis) + len(opp_jis) >= 3):
            items.append({
                "kind": "三忌會沖",
                "is_danger": True,
                "palaces": [i, opp],
                "palace_names": [p_name, opp_name],
                "stars": [f"{x[0]}{x[2]}化忌" for x in jis] + [f"{x[0]}{x[2]}化忌" for x in opp_jis],
                "layers": list(dict.fromkeys([x[0] for x in jis] + [x[0] for x in opp_jis])),
                "summary": f"【三忌會沖】本宮【{p_name}】與對宮【{opp_name}】三代化忌互沖！雙線動盪，需格外防範突發災厄、官非或重大挫折。",
            })
        elif len(jis) == 2:
            items.append({
                "kind": "雙忌同宮",
                "is_danger": True,
                "palaces": [i],
                "palace_names": [p_name],
                "stars": [f"{x[0]}{x[2]}化忌" for x in jis],
                "layers": list(dict.fromkeys(x[0] for x in jis)),
                "summary": f"【雙忌同宮】{'、'.join(f'{x[0]}{x[2]}化忌' for x in jis)}匯聚於【{p_name}】，事端加倍糾結、阻滯反覆，直沖對宮【{opp_name}】。",
            })
        elif i < opp and len(jis) == 1 and len(opp_jis) == 1:
            items.append({
                "kind": "雙忌對沖",
                "is_danger": True,
                "palaces": [i, opp],
                "palace_names": [p_name, opp_name],
                "stars": [f"{jis[0][0]}{jis[0][2]}化忌", f"{opp_jis[0][0]}{opp_jis[0][2]}化忌"],
                "layers": list(dict.fromkeys([jis[0][0], opp_jis[0][0]])),
                "summary": f"【雙忌對沖】【{p_name}】（{jis[0][0]}忌）與【{opp_name}】（{opp_jis[0][0]}忌）相沖對射，形成對立撕扯與不安之象。",
            })

    # 檢查祿吉碰撞（三祿吉會、疊祿交馳、雙祿引動）
    for i in range(12):
        lus = [x for x in palace_huas[i] if x[1] == "祿"]
        p_name = chart.palaces[i].name
        opp = opposite(i)
        opp_name = chart.palaces[opp].name
        opp_lus = [x for x in palace_huas[opp] if x[1] == "祿"]

        extra_lu_stars: list[str] = []
        if "祿存" in chart.palaces[i].stars:
            extra_lu_stars.append("本命祿存")
        if decade and decade.stars.get("大祿") == i:
            extra_lu_stars.append("大限祿存")
        if annual and annual.stars.get("年祿") == i:
            extra_lu_stars.append("流年祿存")
        total_lu_count = len(lus) + len(extra_lu_stars)

        if total_lu_count >= 3:
            items.append({
                "kind": "三祿吉會",
                "is_danger": False,
                "palaces": [i],
                "palace_names": [p_name],
                "stars": [f"{x[0]}{x[2]}化祿" for x in lus] + extra_lu_stars,
                "layers": list(dict.fromkeys([x[0] for x in lus] + [s[:2] for s in extra_lu_stars])),
                "summary": f"【三祿吉會】三代祿星交馳匯聚於【{p_name}】，財祿氣盛、貴人高照，為開創收益之大吉機遇！",
            })
        elif total_lu_count >= 2:
            items.append({
                "kind": "疊祿交馳",
                "is_danger": False,
                "palaces": [i],
                "palace_names": [p_name],
                "stars": [f"{x[0]}{x[2]}化祿" for x in lus] + extra_lu_stars,
                "layers": list(dict.fromkeys([x[0] for x in lus] + [s[:2] for s in extra_lu_stars])),
                "summary": f"【疊祿交馳】多層祿星在【{p_name}】疊聚，財富與資源機遇疊加倍增。",
            })
        elif i < opp and (total_lu_count >= 1 and len(opp_lus) > 0):
            items.append({
                "kind": "雙祿引動",
                "is_danger": False,
                "palaces": [i, opp],
                "palace_names": [p_name, opp_name],
                "stars": [f"{x[0]}{x[2]}化祿" for x in lus] + [f"{x[0]}{x[2]}化祿" for x in opp_lus],
                "layers": list(dict.fromkeys([x[0] for x in lus] + [x[0] for x in opp_lus])),
                "summary": f"【雙祿引動】本宮【{p_name}】與對宮【{opp_name}】祿星相互照會，內外逢吉。",
            })

    # 檢查流煞重逢（雙羊、雙陀）
    yang_palaces: dict[str, int] = {}
    for p in chart.palaces:
        if "擎羊" in p.stars:
            yang_palaces["本命擎羊"] = p.index
    if decade and decade.stars.get("大羊") is not None:
        yang_palaces["大限擎羊"] = decade.stars["大羊"]
    if annual and annual.stars.get("年羊") is not None:
        yang_palaces["流年擎羊"] = annual.stars["年羊"]

    tuo_palaces: dict[str, int] = {}
    for p in chart.palaces:
        if "陀羅" in p.stars:
            tuo_palaces["本命陀羅"] = p.index
    if decade and decade.stars.get("大陀") is not None:
        tuo_palaces["大限陀羅"] = decade.stars["大陀"]
    if annual and annual.stars.get("年陀") is not None:
        tuo_palaces["流年陀羅"] = annual.stars["年陀"]

    for i in range(12):
        matched_yangs = [k for k, v in yang_palaces.items() if v == i]
        if len(matched_yangs) >= 2:
            items.append({
                "kind": "羊刃重逢",
                "is_danger": True,
                "palaces": [i],
                "palace_names": [chart.palaces[i].name],
                "stars": matched_yangs,
                "layers": [s[:2] for s in matched_yangs],
                "summary": f"【羊刃重逢】{'與'.join(matched_yangs)}同宮於【{chart.palaces[i].name}】！羊刃重疊凶煞倍增，防金屬利器血光、車禍開刀及心浮氣躁致災。",
            })
        matched_tuos = [k for k, v in tuo_palaces.items() if v == i]
        if len(matched_tuos) >= 2:
            items.append({
                "kind": "雙陀同宮",
                "is_danger": True,
                "palaces": [i],
                "palace_names": [chart.palaces[i].name],
                "stars": matched_tuos,
                "layers": [s[:2] for s in matched_tuos],
                "summary": f"【雙陀同宮】{'與'.join(matched_tuos)}同宮於【{chart.palaces[i].name}】！拖延阻力倍增，凡事暗中生變，防暗疾纏綿或小人算計。",
            })

    # 凶煞夾忌（羊陀夾忌、火鈴夾忌）
    for i in range(12):
        has_ji = any(x[1] == "忌" for x in palace_huas[i])
        if not has_ji:
            continue
        left = (i - 1 + 12) % 12
        right = (i + 1) % 12
        left_has_yang = left in yang_palaces.values()
        right_has_yang = right in yang_palaces.values()
        left_has_tuo = left in tuo_palaces.values()
        right_has_tuo = right in tuo_palaces.values()

        if (left_has_yang and right_has_tuo) or (left_has_tuo and right_has_yang):
            items.append({
                "kind": "羊陀夾忌",
                "is_danger": True,
                "palaces": [i, left, right],
                "palace_names": [chart.palaces[i].name, chart.palaces[left].name, chart.palaces[right].name],
                "stars": ["擎羊", "陀羅", "化忌"],
                "layers": ["本宮忌", "左鄰煞", "右鄰煞"],
                "summary": f"【羊陀夾忌】【{chart.palaces[i].name}】坐化忌，左右鄰宮被擎羊與陀羅夾制，形成「羊陀夾忌」凶格，主孤立無援、進退維谷。",
            })

        has_huo_left = "火星" in chart.palaces[left].stars
        has_huo_right = "火星" in chart.palaces[right].stars
        has_ling_left = "鈴星" in chart.palaces[left].stars
        has_ling_right = "鈴星" in chart.palaces[right].stars
        if (has_huo_left and has_ling_right) or (has_ling_left and has_huo_right):
            items.append({
                "kind": "火鈴夾忌",
                "is_danger": True,
                "palaces": [i, left, right],
                "palace_names": [chart.palaces[i].name, chart.palaces[left].name, chart.palaces[right].name],
                "stars": ["火星", "鈴星", "化忌"],
                "layers": ["本宮忌", "左火星", "右鈴星"],
                "summary": f"【火鈴夾忌】【{chart.palaces[i].name}】坐化忌，左右被火星與鈴星所夾，主突發意外、暴烈變故或火災驚擾。",
            })

    # 歲前凶煞動態引動
    if annual is not None:
        suiqian = suiqian_of(annual.zhi)
        baihu_idx = suiqian.index("白虎") if "白虎" in suiqian else -1
        if baihu_idx != -1 and baihu_idx in yang_palaces.values():
            items.append({
                "kind": "白虎逢羊",
                "is_danger": True,
                "palaces": [baihu_idx],
                "palace_names": [chart.palaces[baihu_idx].name],
                "stars": ["流年白虎", "擎羊"],
                "layers": ["流年歲前", "羊刃"],
                "summary": f"【白虎逢羊】流年白虎逢擎羊同度於【{chart.palaces[baihu_idx].name}】，古訣「白虎逢羊，血光刑傷」，需格外防範車禍血光與開刀。",
            })

        sangmen_idx = suiqian.index("喪門") if "喪門" in suiqian else -1
        diaoke_idx = suiqian.index("弔客") if "弔客" in suiqian else -1
        for p_idx in [sangmen_idx, diaoke_idx]:
            if p_idx == -1:
                continue
            p_stars = chart.palaces[p_idx].stars
            has_ku_xu = "天哭" in p_stars or "天虛" in p_stars
            has_ji = any(x[1] == "忌" for x in palace_huas[p_idx]) or any(x[1] == "忌" for x in palace_huas[opposite(p_idx)])
            if has_ku_xu and has_ji:
                items.append({
                    "kind": "喪弔哭虛",
                    "is_danger": True,
                    "palaces": [p_idx],
                    "palace_names": [chart.palaces[p_idx].name],
                    "stars": ["喪門/弔客", "天哭/天虛", "化忌"],
                    "layers": ["流年", "本命神煞", "化忌引動"],
                    "summary": f"【喪弔哭虛】流年喪門/弔客會合天哭天虛並見化忌引動於【{chart.palaces[p_idx].name}】，主家事多憂，宜多關照長輩安康。",
                })
                break

        guanfu_idx = suiqian.index("官符") if "官符" in suiqian else -1
        if guanfu_idx != -1:
            p_stars = chart.palaces[guanfu_idx].stars
            has_xing = "天刑" in p_stars
            has_ji = any(x[1] == "忌" for x in palace_huas[guanfu_idx]) or any(x[1] == "忌" for x in palace_huas[opposite(guanfu_idx)])
            if has_xing and has_ji:
                items.append({
                    "kind": "官符天刑",
                    "is_danger": True,
                    "palaces": [guanfu_idx],
                    "palace_names": [chart.palaces[guanfu_idx].name],
                    "stars": ["流年官符", "天刑", "化忌"],
                    "layers": ["流年歲前", "本命雜曜", "化忌"],
                    "summary": f"【官符天刑】流年官符逢天刑且見化忌引動於【{chart.palaces[guanfu_idx].name}】，防合約是非、官司訴訟或司法審查。",
                })

    danger_count = len([x for x in items if x["is_danger"]])
    auspicious_count = len([x for x in items if not x["is_danger"]])

    return {
        "items": items,
        "decade_label": decade.label if decade else None,
        "annual_label": annual.label if annual else None,
        "monthly_label": monthly.label if monthly else None,
        "danger_count": danger_count,
        "auspicious_count": auspicious_count,
    }


# ------------------------------------------------------------ 六親全盤借宮立極（太極翻轉）
TAIJI_ROLE_DEFINITIONS = [
    (0, "本我（命宮）", "自我視角：觀照自身一生格局與修持"),
    (1, "母親／手足（兄弟宮）", "以兄弟宮立極：觀照母親或手足之命運、其配偶為田宅、身體為遷移"),
    (2, "配偶／伴侶（夫妻宮）", "以夫妻宮立極：觀照伴侶之一生、其工作事業為福德、財務為遷移"),
    (3, "子女／合夥（子女宮）", "以子女宮立極：觀照子女晚輩或合夥人、其事業為父母、身心為奴僕"),
    (4, "現金／財務（財帛宮）", "以財帛宮立極：觀照資金流動與營利實體、其庫位為田宅、氣數為命宮"),
    (5, "身心／肉體（疾厄宮）", "以疾厄宮立極：觀照深層體質與脾氣潛意識、其事業為兄弟、心神為田宅"),
    (6, "外出／舞台（遷移宮）", "以遷移宮立極：觀照出外機遇與海外社會舞台、其事業為夫妻、財運為福德"),
    (7, "眾生／人脈（交友宮）", "以交友宮立極：觀照朋友同事與客戶大眾、其事業為子女、財力為田宅"),
    (8, "事業／功名（官祿宮）", "以官祿宮立極：觀照工作成就與事業興衰、其資金為命宮、團隊為田宅"),
    (9, "家宅／店產（田宅宮）", "以田宅宮立極：觀照不動產、祖業、店鋪或實體公司之興衰運作"),
    (10, "精神／福德（福德宮）", "以福德宮立極：觀照心靈福分、因果造化與精神享受之本源"),
    (11, "父親／文書（父母宮）", "以父母宮立極：觀照父親、長輩長官或考運文書、其身心為命宮"),
]

_TAIJI_MEANINGS = {
    "命宮": "【立極核心】此對象之本質、性格與自我認同",
    "兄弟": "此對象之手足同儕、親密合作夥伴與現金庫位",
    "夫妻": "此對象之感情姻緣、配偶伴侶與異性相處",
    "子女": "此對象之子女晚輩、下屬學生與合夥投資",
    "財帛": "此對象之現金收入、財務運作與賺錢能力",
    "疾厄": "此對象之身體健康、體質病厄與脾氣深層",
    "遷移": "此對象之外出機遇、社會人脈與外在表現",
    "交友": "此對象之人際圈、同事朋友與眾生對待",
    "官祿": "此對象之工作事業、職位功名與行動氣數",
    "田宅": "此對象之家庭房產、家族不動產與資產總庫",
    "福德": "此對象之精神生活、興趣嗜好與因果福報",
    "父母": "此對象之長輩長官、父母文書與法律名分",
}


def rotate_taiji(chart: Chart, base_index: int) -> dict:
    role_def = next(
        (r for r in TAIJI_ROLE_DEFINITIONS if r[0] == (chart.ming_index - base_index + 12) % 12),
        (0, "自訂宮位", "以指定宮位立極"),
    )

    palaces: list[dict] = []
    for i in range(12):
        original = chart.palaces[i]
        taiji_name_idx = (base_index - i + 12) % 12
        taiji_name = PALACE_NAMES[taiji_name_idx]
        meaning = _TAIJI_MEANINGS.get(taiji_name, "")

        palaces.append({
            "index": i,
            "original_name": original.name,
            "taiji_name": taiji_name,
            "gan": original.gan,
            "zhi": original.zhi,
            "main_stars": [s for s in original.stars if s in MAIN_STARS],
            "sihua_marks": original.sihua,
            "relative_meaning": meaning,
        })

    return {
        "base_index": base_index,
        "base_original_name": chart.palaces[base_index].name,
        "role_label": role_def[1],
        "role_description": role_def[2],
        "palaces": palaces,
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
