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

# OCR 常見誤字（僅收錄明確無爭議者）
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
}

# 初階班組合章節後接的下一章標題（「十五、十四主星：巨門星」）或書末各章（「二十、盤面資訊取捨」起），
# 遇到就截斷，這一組後面的段落也不收
CHAPTER = re.compile(r"﻿?(?:[一二三四五六七八九十]{1,3}、十四主星[:：]|二十、盤面資訊取捨)")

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
    s = text
    for bad, good in FIXES.items():
        s = s.replace(bad, good)
    s = JUNK_TAIL.sub("", s)
    s = s.replace(",", "，").replace(";", "；")
    s = s.replace("(", "（").replace(")", "）").replace(":", "：")
    s = re.sub(r"\s+", "", s)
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
