"""來因宮、向心／離心自化。與 Flutter 版 lib/palace_tools.dart 逐條對應。

用法：python palace_tools.py 1990-07-12 04:56 男
"""
from __future__ import annotations

import sys
from datetime import datetime

try:
    from .ziwei import GAN, ZHI, Chart, chart_from_solar, sihua_quad
except ImportError:
    from ziwei import GAN, ZHI, Chart, chart_from_solar, sihua_quad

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


if __name__ == "__main__":
    if len(sys.argv) < 4:
        print(__doc__)
        sys.exit(1)
    c = chart_from_solar(datetime.strptime(f"{sys.argv[1]} {sys.argv[2]}", "%Y-%m-%d %H:%M"), sys.argv[3])
    li = laiyin_index(c)
    print(f"來因宮：{c.palaces[li].name}（{c.palaces[li].gan}{ZHI[li]}）　{LAIYIN_MEANING[c.palaces[li].name]}")
    for i, h, s, cen in self_hua_of(c):
        print(f"{c.palaces[i].name}（{ZHI[i]}）　{'向心' if cen else '離心'}自化{h}：{s}")
