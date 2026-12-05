"""三師說法對照（F8）：同一個盤面現象（某星／某化在某宮）並列大耕、簡少年、吳明光的說法，
自動標出吉凶傾向、共同提到的面向，以及「一致／分歧／部分一致」。

來源（都是已整理好的教材資產，不重新 OCR）：
- 大耕：flutter_app/assets/kb.json 的 star_palace（入門班逐字摘要）
- 簡少年、吳明光：flutter_app/assets/teachers.json 的 star_palace（單星）與 sihua_palace

判讀方式刻意簡單、可檢查：只看關鍵詞（下方 POSITIVE／NEGATIVE／THEMES），並把命中的詞一起輸出，
畫面上會顯示「依據哪些詞」。這不是語意理解，只是幫忙找出值得自己對照原文的地方。

輸出：flutter_app/assets/teacher_compare.json 與 mobile/teacher_compare.json（內容相同）。
用法：python tools/build_teacher_compare.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "flutter_app" / "assets"
OUTS = [ASSETS / "teacher_compare.json", ROOT / "mobile" / "teacher_compare.json"]
TEACHERS = ["大耕", "簡少年", "吳明光"]
PALACES = ["命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄", "遷移", "交友", "官祿", "田宅", "福德", "父母"]

# 先比對「否定＋正面詞」整組當負面，再拿掉，避免「不好」被算成「好」
NEGATED = ["不好", "不佳", "不順", "不和", "不穩", "不利", "不足", "不善", "不合", "不太好", "不容易", "沒有好",
           "不聚財", "不宜", "不安", "不睦", "不得", "難以", "無緣", "無助", "沒助力", "助力少", "沒有助力", "少助力",
           "無助力", "緣薄", "不照顧", "不幫忙", "幫不上", "沒幫助"]
POSITIVE = ["很好", "良好", "好運", "關係好", "感情好", "緣分好", "好處", "美好", "友好", "好人緣", "佳", "旺", "順",
            "吉", "尊貴", "富貴", "高貴", "貴氣", "富", "成功", "穩定", "穩重", "幸福", "和諧", "助力", "貴人", "聰明", "能幹",
            "發達", "受益", "名聲", "樂觀", "善良", "正直", "福", "享受", "豐", "有錢", "賺", "升職", "升官", "升遷", "晉升", "得利", "圓滿", "恩愛",
            "照顧", "支持", "幫助", "幫忙", "才華", "智慧", "認真", "負責", "大方", "熱心", "溫和", "體貼", "穩當", "長壽",
            "清高", "務實", "有成", "成就", "財運", "肯定", "寬厚", "包容"]
NEGATIVE = ["很差", "較差", "變差", "差勁", "動盪", "浮躁", "壞", "凶", "破", "損", "敗", "災", "病", "傷", "孤", "刑", "剋", "離", "散", "糾紛", "是非", "口舌",
            "壓力", "辛苦", "勞碌", "波折", "困", "失", "虧", "耗", "衝突", "爭吵", "小人", "官非", "意外", "憂", "煩",
            "勞累", "疲累", "拖累", "負擔", "反覆", "多變", "冷淡", "疏離", "分手", "離婚", "起伏", "操心", "計較", "固執", "懶",
            "霸凌", "多疑", "猜忌", "衝動", "暴躁", "孤獨", "寂寞", "欺騙", "背叛", "糾纏", "麻煩", "危險", "開刀",
            "手術", "慢性", "陰沉", "自卑", "好大喜功", "耳根軟", "愛面子", "操勞", "血光", "囉嗦", "不管不顧", "糟",
            "叛逆", "嚴厲", "強勢", "掌控", "挫折"]
THEMES = {
    "個性": ["個性", "性格", "脾氣", "自尊", "固執", "聰明", "善良", "多疑", "面子", "衝動", "內向", "外向", "樂觀", "想法", "心思", "情緒", "主觀"],
    "財務": ["財", "錢", "賺", "花費", "理財", "投資", "破財", "收入", "金錢", "存款"],
    "感情": ["感情", "婚", "配偶", "桃花", "戀", "伴侶", "異性", "另一半", "夫妻", "對象"],
    "事業": ["工作", "事業", "職", "老闆", "升", "創業", "主管", "領導", "公司", "生意"],
    "健康": ["健康", "病", "傷", "身體", "手術", "開刀", "意外", "器官", "體質", "肺", "骨", "心臟", "肝", "腎", "胃", "腸",
             "眼", "皮膚", "血", "呼吸", "頭", "神經", "腰", "牙", "婦科", "泌尿", "生殖", "內分泌"],
    "人際": ["朋友", "人際", "貴人", "小人", "同事", "合作", "合夥", "社交", "人緣"],
    "家人": ["父", "母", "兄", "弟", "姊", "妹", "子女", "家", "小孩", "孩子", "長輩", "親"],
    "名聲地位": ["名聲", "名氣", "地位", "權", "尊", "排場", "聲望"],
    "外貌": ["長相", "外貌", "氣質", "體型", "相貌", "外表"],
}


def norm_palace(p: str) -> str:
    p = p.strip()
    if p.endswith("宮") and p != "命宮":
        p = p[:-1]
    return {"僕役": "交友", "奴僕": "交友", "官祿宮": "官祿"}.get(p, p)


# 「不計較」這類否定負面詞是正面；「不求升官」這類只是描述，整組先拿掉
NEGATED_POSITIVE = ["不計較", "不與人計較", "不記仇", "不貪"]
NEUTRAL_PHRASES = ["不求升官發財", "不求升官", "年齡差距", "時差", "差距", "累積"]

# 星名先拿掉，避免「破軍」「天刑」「擎羊」被算成「破」「刑」「傷」
STAR_NAMES = ["紫微", "天機", "太陽", "武曲", "天同", "廉貞", "天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍",
              "左輔", "右弼", "文昌", "文曲", "天魁", "天鉞", "祿存", "天馬", "擎羊", "陀羅", "火星", "鈴星", "地空", "地劫",
              "天刑", "天姚", "紅鸞", "天喜", "化祿", "化權", "化科", "化忌"]
# 疾厄宮本來就在講身體部位與病症，這些詞在疾厄宮只當描述、不算凶
HEALTH_DESCRIPTIVE = ["病", "傷", "慢性", "開刀", "手術", "血光"]


def tone_of(text: str, palace: str = "") -> dict:
    rest = text
    for name in STAR_NAMES:
        rest = rest.replace(name, "　")
    if palace == "疾厄":
        for w in HEALTH_DESCRIPTIVE:
            rest = rest.replace(w, "　")
    for w in NEUTRAL_PHRASES:
        rest = rest.replace(w, "　")
    plus: list[str] = []
    for w in NEGATED_POSITIVE:
        if w in rest:
            plus.append(w)
            rest = rest.replace(w, "　")
    neg_hits: list[str] = []
    for w in sorted(NEGATED, key=len, reverse=True):
        if w in rest:
            neg_hits.append(w)
            rest = rest.replace(w, "　")
    for w in sorted(NEGATIVE, key=len, reverse=True):
        if w in rest:
            neg_hits.append(w)
            rest = rest.replace(w, "　")
    pos_hits = plus + [w for w in sorted(POSITIVE, key=len, reverse=True) if w in rest]
    score = len(pos_hits) - len(neg_hits)
    tone = "吉" if score >= 1 else "凶" if score <= -1 else "中"
    themes = [t for t, words in THEMES.items() if any(w in text for w in words)]
    return {"tone": tone, "pos": pos_hits, "neg": neg_hits, "themes": themes}


# 共同詞：兩字詞（連續漢字切出）在兩位以上老師的說法裡都出現；排除沒有內容的常用詞
STOP_BIGRAMS = {"命主", "容易", "喜歡", "比較", "可能", "一生", "自己", "個性", "代表", "表示", "時候", "有時", "因為",
                "所以", "或是", "以及", "還是", "需要", "一定", "通常", "一些", "很多", "較多", "一個", "這個", "就是",
                "也會", "會有", "具有", "有點", "不會", "沒有", "主要", "方面", "相關", "問題", "情況", "狀態", "部分"}


def bigrams(text: str) -> list[str]:
    out: list[str] = []
    run = ""
    for ch in text + "。":
        if "一" <= ch <= "鿿":
            run += ch
            continue
        out += [run[i:i + 2] for i in range(len(run) - 1)]
        run = ""
    return out


def shared_words(views: list[dict]) -> list[str]:
    sets = [set(bigrams(v["text"])) - STOP_BIGRAMS for v in views]
    seen: dict[str, int] = {}
    for s in sets:
        for w in s:
            seen[w] = seen.get(w, 0) + 1
    words = [w for w in seen if seen[w] >= 2]
    first = views[0]["text"] + "".join(v["text"] for v in views[1:])
    words.sort(key=lambda w: (-seen[w], first.find(w), w))
    return words[:6]


def verdict_of(views: list[dict]) -> str:
    """一致：至少兩位有明確吉凶且同向；分歧：同時有偏吉與偏凶；其餘（多為中性描述或只有一位有傾向）各有側重"""
    clear = [v["tone"] for v in views if v["tone"] != "中"]
    if "吉" in clear and "凶" in clear:
        return "分歧"
    if len(clear) >= 2:
        return "一致"
    return "各有側重"


def build() -> dict:
    kb = json.loads((ASSETS / "kb.json").read_text(encoding="utf-8"))["entries"]
    te = json.loads((ASSETS / "teachers.json").read_text(encoding="utf-8"))["entries"]
    by_key: dict[tuple[str, str, str], dict[str, dict]] = {}

    def add(kind: str, subject: str, palace: str, teacher: str, text: str, source: dict) -> None:
        palace = norm_palace(palace)
        if palace not in PALACES or not text.strip():
            return
        slot = by_key.setdefault((kind, subject, palace), {})
        if teacher in slot:
            if text not in slot[teacher]["texts"]:
                slot[teacher]["texts"].append(text)
        else:
            slot[teacher] = {"texts": [text], "source": source}

    for e in kb:
        if e.get("type") == "star_palace" and e.get("summary"):
            src = dict(e.get("source") or {})
            src.setdefault("teacher", "大耕")
            add("star", e["star"], e["palace"], "大耕", e["summary"], src)
    for e in te:
        stars = e.get("stars") or ([e["star"]] if e.get("star") else [])
        if e.get("teacher") not in TEACHERS or len(stars) != 1 or e.get("combo"):
            continue
        text = "；".join(e.get("text") or [])
        if e.get("type") == "star_palace":
            add("star", stars[0], e.get("palace", ""), e["teacher"], text, e.get("source") or {})
        elif e.get("type") == "sihua_palace":
            add("sihua", stars[0], e.get("palace", ""), e["teacher"], text, e.get("source") or {})

    items = []
    for (kind, subject, palace), slot in by_key.items():
        if len(slot) < 2:
            continue
        views = []
        for t in TEACHERS:
            if t not in slot:
                continue
            text = "；".join(slot[t]["texts"])
            views.append({"teacher": t, "text": text, "source": slot[t]["source"], **tone_of(text, palace)})
        theme_sets = [set(v["themes"]) for v in views]
        shared = [t for t in THEMES if all(t in s for s in theme_sets)]
        items.append({
            "key": f"{kind}|{subject}|{palace}",
            "kind": kind,
            "subject": subject,
            "palace": palace,
            "verdict": verdict_of(views),
            "sharedThemes": shared,
            "sharedWords": shared_words(views),
            "views": views,
        })
    order = {"分歧": 0, "各有側重": 1, "一致": 2}
    items.sort(key=lambda it: (it["kind"], it["subject"], PALACES.index(it["palace"])))
    counts = {k: sum(1 for it in items if it["verdict"] == k) for k in order}
    return {
        "meta": {
            "version": 1,
            "note": "三師說法對照：吉凶傾向與面向是依關鍵詞自動判讀（見 tools/build_teacher_compare.py），只用來找出值得對照原文的地方，不代表老師的完整意思。",
            "teachers": TEACHERS,
            "counts": counts,
            "keywords": {"positive": POSITIVE, "negative": NEGATIVE, "negated": NEGATED, "negatedPositive": NEGATED_POSITIVE,
                         "neutral": NEUTRAL_PHRASES, "themes": THEMES,
                         "healthDescriptive": HEALTH_DESCRIPTIVE},
        },
        "items": items,
    }


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    data = build()
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    for out in OUTS:
        out.write_text(text + "\n", encoding="utf-8")
    c = data["meta"]["counts"]
    print(f"三師對照 {len(data['items'])} 項：分歧 {c['分歧']}、各有側重 {c['各有側重']}、一致 {c['一致']}；"
          f"{len(text.encode('utf-8')) // 1024} KB")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
