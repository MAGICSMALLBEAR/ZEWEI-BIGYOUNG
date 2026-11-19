"""建立知識庫 base.json：168 條「主星×宮位」＋ 32 條基礎條目 = 200 條。

168 條由 OCR 抽出（tools/extract_by_boxes.py），此處只做清理與校對；
其餘 32 條（星性 14、宮位 12、四化 4、概念 2）依講義內容改寫。
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "knowledge" / "raw_star_palaces.json"
OUT = ROOT / "knowledge" / "base.json"

BOOK = "入門班"

# OCR 常見誤字與原圖核對補字（僅收錄已對照原掃描頁確認、明確無爭議者）
FIXES = {
    "姊妺": "姊妹",
    "姐妺": "姐妹",
    "妺": "妹",
    "貎": "貌",
    "囗": "口",
    "巾生": "眾生",
    "冫又": "缺乏",
    "一10": "",
    "﻿": "",          # 頁首 BOM 混入內文
    "持糹賣": "持續",       # 入門班 p88 火星官祿宮，依原圖
    "坐人": "坐入",         # 人／入形近（初階班多處「坐入」）
    "擎羊進人": "擎羊進入",
    # 初階班 OCR 形近字（以下均對照 _pages/紫微斗数课程讲义初阶班/ 原始掃描頁驗證）
    "化氣為因": "化氣為囚",               # p46、p47 廉貞獨坐對宮貪狼
    "如果因牢被破開": "如果囚牢被破開",     # p48 廉貞獨坐對宮貪狼
    "禁箍起來": "禁錮起來",               # p48 廉貞獨坐對宮貪狼
    "細患，六個組合": "細想，六個組合",     # p48 廉貞獨坐對宮貪狼
    "除非遇到過多、己": "除非遇到過多煞、忌",  # p32 武曲獨坐對宮貪狼
    # 初階班 OCR 漏字／截斷補回（依原始掃描頁逐字核對）
    "不夠有責任跟擔，": "不夠有責任跟擔當，",  # p18 天機獨坐對宮太陰
    "以及具有而這樣的組合": "以及具有不差的能力。而這樣的組合",  # p14 紫微、貪狼
    "星組合對宮空宮不能借星評析一以紫貪為紫微貪狼": "雙星組合對宮空宮不能借星評析－以紫貪為例。紫微貪狼",  # p14 紫微、貪狼
    "特別容易另外天機星": "特別容易有脊椎問題。另外天機星",  # p20 天機獨坐對宮天梁
    "火星跟擎羊基本可以調整此一組合相對缺乏鬥爭心的情況，人生中總會有想": (
        "火星跟擎羊基本可以調整此一組合相對缺乏鬥爭心的情況，人生中總會有想要奮力一搏賭一下的時期出現，"
        "但是成不成功就要看運限是否有好的安排了。"
        "而這樣的組合坐入了辰、戌，邏輯、思緒、規劃、經驗的特質進入了穩定的四庫地，"
        "若沒有過多煞、忌，滿足了高級智囊、顧問、幕僚、高階管理人的特質。"
        "要知道善談兵除了光說不練喜歡打高空之外，同時也是因為這樣的人若條件具足本來就不需要落地做操作。"
    ),  # p23 天機、天梁（原 OCR 截斷並漏末段）
    "典籍之中的說法有雙解：，是不能發於少年時；，是不會發於少年。": "典籍之中的說法有雙解：一，是不能發於少年時；二，是不會發於少年。",  # p35 武曲、貪狼
    "若能成格，則發展穩妥符合四庫地的穩定發展藏納，否": "若能成格，則發展穩妥符合四庫地的穩定發展藏納，否則易有風險。",  # p36 武曲、貪狼
    "在感情上面較容易有牽但是這一組": "在感情上面較容易有牽扯不清的問題。但是這一組",  # p40 天同獨坐對宮太陰
    "都會增加天同的動力，但是也一樣會破壞": (
        "都會增加天同的動力，但是也一樣會破壞天同的赤子之心。"
        "雙福星同宮坐入寅、申位，形成「福蔭同宮格」，主遇難呈祥。"
        "四馬地的變動性質非常直觀地投射在此一特質之上：所謂遇難呈祥，非常高的機率是要有先有波折後方能呈祥。"
    ),  # p43 天同、天梁（原 OCR 截斷並漏末段）
    "七殺、破軍、貪狼都可以說是人的各種對於慾望的表現。破軍：追求慾望的夢想七殺：慾望追求的堅持": (
        "七殺、破軍、貪狼都可以說是人的各種對於慾望的表現。"
        "貪狼：慾望的根源；破軍：追求慾望的夢想；七殺：慾望追求的堅持。"
    ),  # p47 廉貞獨坐對宮貪狼
    "可以與凡人有所不如果說": "可以與凡人有所不同。如果說",  # p68 貪狼獨坐對宮紫微
    "文昌會讓個性上增添許多在「申」位": "文昌會讓個性上增添許多規則，更顯拘謹。在「申」位",  # p73 巨門、太陽
    "需要注意骨骼、四肢保健，特別容易有脊": "需要注意骨骼、四肢保健，特別容易有脊椎問題。",  # p81 天梁獨坐對宮天機
    # 初階班 OCR 換段漏句號補回（依原始掃描頁核對）
    "完整面貌紫微星": "完整面貌。紫微星",                    # p12
    "具備了一個天相這樣的組合": "具備了一個天相。這樣的組合",  # p13
    "不能借對宮的星曜這時候": "不能借對宮的星曜。這時候",      # p14
    "不會有陀羅古書上面": "不會有陀羅。古書上面",              # p14
    "較不能專心事業的問題最後是文昌": "較不能專心事業的問題。最後是文昌",  # p15
    "等相關的知識而這樣的組合": "等相關的知識。而這樣的組合",  # p19
    "新鮮感以及情趣而這樣的組合": "新鮮感以及情趣。而這樣的組合",  # p19
    "造成糾結或者爆衝的星曜不論對面": "造成糾結或者爆衝的星曜。不論對面",  # p22
    "造成想法反覆的跡象同時，坐入": "造成想法反覆的跡象。同時，坐入",  # p26
    "有不願意奮鬥的問題若是女性": "有不願意奮鬥的問題。若是女性",  # p28
    "不錯的事業成就另外武曲": "不錯的事業成就。另外武曲",      # p32
    "跟錢相關的問題四庫地坐入": "跟錢相關的問題。四庫地坐入",  # p32
    "被破壞的風險很高典籍之中": "被破壞的風險很高。典籍之中",  # p35
    "持盈保泰的正式成格好格局泰半": "持盈保泰的正式成格。好格局泰半",  # p36
    "人際之上就容易出問題而坐入": "人際之上就容易出問題。而坐入",  # p36、p91
    "也會有相對應的風險踏實跟有計畫": "也會有相對應的風險。踏實跟有計畫",  # p37
    "總體來說相當不錯不像皆會化權": "總體來說相當不錯。不像皆會化權",  # p37
    "帶來的一些小缺點而這樣的組合": "帶來的一些小缺點。而這樣的組合",  # p40
    "強大的能量磁場廉貞、貪狼": "強大的能量磁場。廉貞、貪狼",  # p47
    "一念天使，一念魔鬼與貪狼": "一念天使，一念魔鬼。與貪狼",  # p47
    "官非的紛擾細想，六個組合": "官非的紛擾。細想，六個組合",  # p48
    "最後卻無法圓滿坐入子、午位": "最後卻無法圓滿。坐入子、午位",  # p49
    "往往會讓感情太複雜而這樣的組合": "往往會讓感情太複雜。而這樣的組合",  # p61
    "成就可期這樣的特徵": "成就可期。這樣的特徵",              # p61
    "特別遇到煞、忌時更明顯而太陰的": "特別遇到煞、忌時更明顯。而太陰的",  # p62
    "所以可以表裡如一除非": "所以可以表裡如一，除非",          # p62
    "從事遊走灰色地帶坐入四馬地": "從事遊走灰色地帶。坐入四馬地",  # p71
    "有感情上的困擾而巨門為主的": "有感情上的困擾。而巨門為主的",  # p72
    "此一組合的實際目標這樣的組合": "此一組合的實際目標。這樣的組合",  # p78
    "讓人覺得強勢有威嚴對宮的太陽": "讓人覺得強勢有威嚴。對宮的太陽",  # p81
    "沒有絕對的好壞坐入子、午位": "沒有絕對的好壞。坐入子、午位",  # p82
    "桃花氾濫伴隨的風險其實，此一組合": "桃花氾濫伴隨的風險。其實，此一組合",  # p82
    "時空環境客觀判斷堅持的內心": "時空環境客觀判斷。堅持的內心",  # p86
}

# 初階班組合章節後接的下一章標題（「十五、十四主星：巨門星」；或 OCR 漏章標題而接上的天府／破軍開章）
# 或書末各章（「二十、盤面資訊取捨」起），遇到就截斷，這一組後面的段落也不收
CHAPTER = re.compile(
    r"﻿?(?:[一二三四五六七八九十]{1,3}、十四主星[:：]|二十、盤面資訊取捨|典籍之中明定的帝星有兩個星曜|破軍星[,，]化氣為耗)"
)

JUNK_TAIL = re.compile(r"(上考[亠一10以主月]*|上主月考|亠1一|一10)+$")

# p88 的 OCR 漏掉「命宮」整列、且「發炎」掉字，依原圖補回
SHA_OVERRIDES = {
    ("火星", "命宮"): "個性熱情很吸引人、衝動、火爆。",
    ("火星", "疾厄宮"): "注意發炎反應。",
}

SHA_TAGS = {
    "擎羊": ["當機立斷", "果決", "堅決"],
    "陀羅": ["糾結", "拖延"],
    "火星": ["火爆", "熱情", "衝動"],
    "鈴星": ["冷靜", "謀略"],
}

STAR_TAGS = {
    "紫微": ["官祿主", "化氣為尊", "陰土", "愛面子", "耳根軟", "好大喜功"],
    "天機": ["兄弟主", "化氣為善", "陰木", "聰明", "邏輯好", "善良善變"],
    "太陽": ["官祿主", "化氣為貴", "陽火", "制定規則", "燃燒自己照亮別人"],
    "武曲": ["財帛主", "化氣為財", "陰金", "正財", "孤寡", "努力打拼"],
    "天同": ["福德主", "陽水", "樂觀", "好吃好享受", "不在乎煞星"],
    "廉貞": ["官祿主", "化氣為囚", "陰火", "約束自律", "機靈", "外交官"],
    "天府": ["官祿主", "化氣為權", "陽土", "財庫", "務實", "把煞星拿來用"],
    "太陰": ["田宅主", "化氣為富", "陰水", "母親", "安全感", "行動緩慢"],
    "貪狼": ["化氣為桃花", "陰水陽木", "博學", "探索世界宗教", "解厄"],
    "巨門": ["化氣為暗", "陰水", "口舌", "博學", "蒐集", "敦厚溫良"],
    "天相": ["官祿主", "化氣為印", "陽水", "秩序", "媒人", "法律"],
    "天梁": ["福德主", "化氣為蔭", "陽土", "老人", "神明庇佑", "樂於助人"],
    "七殺": ["化氣為權殺", "陰火陽金", "堅持", "獨來獨往", "堅忍不拔"],
    "破軍": ["化氣為耗", "陰水陰金", "開創者", "有創意", "大破大立"],
}

STAR_NATURE = {
    "紫微": ("帝星。核心是「被尊重」：自尊高、要場面、愛聽好話，容易耳根軟、"
             "好大喜功。需要團隊（天府、左輔、右弼、天魁、天鉞）才撐得起格局，"
             "單星獨坐易孤高。"),
    "天機": ("智多星。腦筋快、邏輯強、思慮多，但善變、易焦慮，點子多而持續力弱；"
             "適合企劃、技術、顧問這類靠腦的工作。"),
    "太陽": ("熱情、有正義感、愛主導、要地位，喜歡照自己的規矩做事；付出型但容易"
             "強勢、得理不饒人。旺落差別大：落陷則光華內斂，付出多而回報少。"),
    "武曲": ("財星。務實、執行力強、重正財與專業技能；個性直、不善修飾，帶孤寡味，"
             "感情與人際需要刻意經營。"),
    "天同": ("福星。溫和、樂觀、有赤子之心，重享受與情緒價值；企圖心較弱、容易"
             "懶散，遇煞星反而被激出動力。"),
    "廉貞": ("聰明機靈、反應快、有魅力、重原則與自律；一旦失控則偏執，容易牽扯"
             "桃色與官非糾紛。"),
    "天府": ("庫星。穩重務實、善規劃、重掌控與安全感；保守、愛面子，喜歡把資源"
             "（連煞星）收為己用。"),
    "太陰": ("溫柔細膩、重感情與安全感、善照顧人；內心急、行動慢，情緒與金錢都偏"
             "保守累積。"),
    "貪狼": ("慾望強、好奇心重、多才多藝、善交際；博而不精、易沉迷，遇火鈴成"
             "「火貪」「鈴貪」反而爆發。"),
    "巨門": ("口才與研究能力強、愛蒐集與鑽研，但內心缺安全感、關係易疏離，口舌"
             "是非多；適合以口、以專業為業。"),
    "天相": ("重秩序、講協調、擅長折衝與服務，是天然的輔佐與調和角色；怕得罪人、"
             "易受環境牽動。"),
    "天梁": ("老成、有長輩緣、愛照顧人、帶宗教與醫療緣分；喜歡說教、愛管事，"
             "容易勞心。"),
    "七殺": ("獨立、果決、能扛、堅持到底；孤軍作戰、不喜受管，遇桃花星則人緣轉好。"),
    "破軍": ("破舊立新、敢衝、創意與藝術性強；耗損大、變動多，先破後成才見格局。"),
}

STAR_PAGE_NATURE = {  # 星性章節起頁（印刷頁 +4）
    "紫微": 38, "天機": 39, "太陽": 40, "武曲": 43, "天同": 44, "廉貞": 45,
    "天府": 46, "太陰": 47, "貪狼": 50, "巨門": 51, "天相": 52, "天梁": 53,
    "七殺": 54, "破軍": 55,
}

PALACES = [
    ("命宮", "自我核心：價值觀、性格、長相，也是十二宮的樞紐。"),
    ("兄弟宮", "母親、同性別手足、平輩互動；也是資源共享的宮位。"),
    ("夫妻宮", "感情態度與喜歡的類型；看親密關係的模式。"),
    ("子女宮", "子女緣、教養態度、性生活與創造力。"),
    ("財帛宮", "理財態度、賺錢與花錢的方式。"),
    ("疾厄宮", "身體、長相、使用身體的態度；講義以「長相」為主。"),
    ("遷移宮", "在外展現的模樣與內心想法；與命宮互為表裡。"),
    ("僕役宮", "交友、部屬、朋友圈；也看人際資源。"),
    ("官祿宮", "生活重心：上班看工作、學生看學業、家管看家庭。"),
    ("田宅宮", "家庭環境、不動產、居住品質。"),
    ("福德宮", "精神狀態、靈魂、祖上、運氣與來財方式。"),
    ("父母宮", "父親、長輩、上司、公家機關。"),
]

SIHUA = [
    ("化祿", "增加、好處。事情變多、資源變多，也代表「想要更多」。"),
    ("化權", "擁有、掌握、加重，兼有「雙」的意思；控制慾與責任同時放大。"),
    ("化科", "名聲、發生、出名、曝光；把事情攤在檯面上。"),
    ("化忌", "空缺、需求、問題、煩悶；一切從「化忌」開始，是推力也是執著。"),
]

CONCEPTS = [
    ("殺破狼", "七殺、破軍、貪狼三顆綁在一起，代表原始慾望與開創動能："
               "敢衝、敢變、追求體驗；代價是波動大、難安定。"),
    ("機月同梁", "天機、太陰、天同、天梁，代表社會穩定的力量："
                 "企劃、家庭、教育、法律；適合體制內、幕僚與專業服務。"),
]


def clean(text: str) -> str:
    s = text.replace("﻿", "")
    s = JUNK_TAIL.sub("", s)
    s = s.replace(",", "，").replace(";", "；").replace("?", "？")
    s = s.replace("(", "（").replace(")", "）").replace(":", "：")
    s = re.sub(r"\s+", "", s)
    for bad, good in FIXES.items():
        s = s.replace(bad, good)
    if s and s[-1] not in "。！？":
        s += "。"
    return s


def chunks(text: str, size: int = 160) -> list[str]:
    """接回的長段落依句號重新分段（每段至少約 size 字），摘要與補充段落都不會斷在句子中間。"""
    out: list[str] = []
    for sent in re.findall(r".+?(?:[。！？]」?|$)", text):
        if not sent:
            continue
        if out and len(out[-1]) < size:
            out[-1] += sent
        else:
            out.append(sent)
    return out


def main() -> None:
    raw = json.loads(RAW.read_text(encoding="utf-8"))
    entries: list[dict] = []

    for star, v in raw["stars"].items():
        for palace, text in v["palaces"].items():
            entries.append({
                "id": f"star.{star}.{palace}",
                "type": "star_palace",
                "category": "main",
                "star": star,
                "palace": palace,
                "tags": STAR_TAGS[star],
                "summary": clean(text),
                "source": {"book": BOOK, "page": v["page"]},
                "verbatim": True,
            })

    # 四煞入十二宮（p86–p89）
    for star, v in raw.get("sha", {}).items():
        palaces = dict(v["palaces"])
        for (s2, pal), text in SHA_OVERRIDES.items():
            if s2 == star and pal not in palaces:
                palaces[pal] = text
        for palace, text in palaces.items():
            text = SHA_OVERRIDES.get((star, palace), text)
            entries.append({
                "id": f"star.{star}.{palace}",
                "type": "star_palace",
                "category": "aux",
                "star": star,
                "palace": palace,
                "tags": SHA_TAGS.get(star, []),
                "summary": clean(text),
                "source": {"book": BOOK, "page": v["page"]},
                "verbatim": True,
            })

    # 初階班雙星組合：同一組合的多個段落合併成一條（摘要＋補充段落）
    combos = json.loads((ROOT / "knowledge" / "raw_combos.json").read_text(encoding="utf-8"))
    seen_bases: dict[str, int] = {}
    groups: dict[tuple, dict] = {}
    order: list[tuple] = []
    closed: set[tuple] = set()
    for c in combos:
        title = c["title"]
        kind = "opposite" if ("對宮" in title or "獨坐" in title) else "same_palace"
        if kind == "opposite":
            key = ("opposite", c["stars"][0], tuple(sorted(c["stars"][1:])))
        else:
            key = ("same_palace", tuple(sorted(c["stars"][:2])))
        if key not in groups:
            groups[key] = {"kind": kind, "stars": c["stars"], "title": title,
                           "pages": [], "paras": []}
            order.append(key)
        g = groups[key]
        if key in closed:
            continue
        text = c["text"]
        cut = CHAPTER.search(text)
        if cut:
            text = text[:cut.start()]
            closed.add(key)
            if not text.strip():
                continue
        g["pages"].append(c["page"])
        # OCR 段落常在換行、換頁處斷在句子中間：前一段不是句末標點結尾就接回去，不硬補句號
        if g.get("open"):
            g["raw"][-1] += text
        else:
            g.setdefault("raw", []).append(text)
        g["open"] = not re.search(r"[。！？」）)]\s*$", text.strip())
        g["paras"] = [c for t in g["raw"] for c in chunks(clean(t))]

    for key in order:
        g = groups[key]
        stars = g["stars"]
        a, b = sorted(stars[:2]) if len(stars) >= 2 else (stars[0], "")
        eid = f"combo.{a}.{b}"
        if eid in seen_bases:
            seen_bases[eid] += 1
            eid = f"{eid}.{seen_bases[eid]}"
        else:
            seen_bases[eid] = 1
        item = {
            "id": eid,
            "type": "combo",
            "kind": g["kind"],
            "stars": stars,
            "title": g["title"],
            "summary": g["paras"][0],
            "notes": g["paras"][1:],
            "paragraphs": len(g["paras"]),
            "source": {"book": "初階班", "page": g["pages"][0],
                       "pages": sorted(set(g["pages"]))},
            "verbatim": True,
        }
        if g["kind"] == "opposite":
            item["subject"] = stars[0]
            item["partners"] = stars[1:]
        entries.append(item)

    for star, (summary, ) in ((s, (t,)) for s, t in STAR_NATURE.items()):
        entries.append({
            "id": f"nature.{star}",
            "type": "star_nature",
            "star": star,
            "tags": STAR_TAGS[star],
            "summary": summary,
            "source": {"book": BOOK, "page": STAR_PAGE_NATURE[star],
                       "also": f"入宮章節 p{raw['stars'][star]['page']} 標籤"},
            "verbatim": False,
        })

    for palace, summary in PALACES:
        entries.append({
            "id": f"palace.{palace}",
            "type": "palace",
            "palace": palace,
            "tags": [],
            "summary": summary,
            "source": {"book": BOOK, "page": 16},
            "verbatim": False,
        })

    for name, summary in SIHUA:
        entries.append({
            "id": f"sihua.{name}",
            "type": "sihua",
            "tags": [],
            "summary": summary,
            "source": {"book": BOOK, "page": 29},
            "verbatim": False,
        })

    for name, summary in CONCEPTS:
        entries.append({
            "id": f"concept.{name}",
            "type": "concept",
            "tags": [],
            "summary": summary,
            "source": {"book": BOOK, "page": 70},
            "verbatim": False,
        })

    doc = {
        "meta": {
            "version": 1,
            "built": "2026-11-02",
            "source": "大耕老師紫微斗數講義（入門班）",
            "counts": {},
            "note": "star_palace 條目為講義原文（verbatim），散布前需取得授權；"
                    "其餘為依講義內容改寫。",
        },
        "entries": entries,
    }

    counts: dict[str, int] = {}
    for e in entries:
        counts[e["type"]] = counts.get(e["type"], 0) + 1
    doc["meta"]["counts"] = counts
    doc["meta"]["total"] = len(entries)

    # 驗證
    ids = [e["id"] for e in entries]
    assert len(ids) == len(set(ids)), "id 重複"
    pairs = {(e["star"], e["palace"]) for e in entries if e["type"] == "star_palace"}
    missing = [(s, p) for s in STAR_TAGS for p, _ in PALACES if (s, p) not in pairs]
    assert not missing, f"缺少 {missing}"

    OUT.write_text(json.dumps(doc, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{OUT}  共 {len(entries)} 條  {counts}")


if __name__ == "__main__":
    main()
