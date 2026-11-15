"""從簡少年講義 OCR（ocr/簡少年_pages.json）抽出結構化條目 -> knowledge/jian.json。

條目類型：
  star_palace   某星在某宮（主星、六吉六煞、雜曜；雙星組合 kind=combo）
  sihua_palace  化祿／權／科／忌在某宮（ch7-8）
  star_nature   星性：人物形象、事件形象、男命特性、女命特性（ch1-6 主星、ch7-8 天干四化）
  palace_rule   十二宮的「條件 → 解讀」規則（ch9-10）
每頁一條，同一星宮跨頁時合併；都附來源頁碼。講義原文，僅供自用。
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "app"))
from ziwei import MAIN_STARS, PALACE_NAMES  # noqa: E402

SRC = ROOT / "ocr" / "簡少年_pages.json"
OUT = ROOT / "knowledge" / "jian.json"

PALACE_FULL = {n: (n if n.endswith("宮") else n + "宮") for n in PALACE_NAMES}
AUX = ["左輔", "右弼", "文昌", "文曲", "天魁", "天鉞", "擎羊", "陀羅", "火星", "鈴星", "地空", "地劫",
       "祿存", "天馬", "紅鸞", "天喜", "天姚", "天刑", "咸池"]
HEAD = re.compile(r"^(.{2,6}?)在(命宮|兄弟宮|夫妻宮|子女宮|財帛宮|疾厄宮|遷移宮|交友宮|僕役宮|"
                  r"官祿宮|田宅宮|福德宮|父母宮)(/僕役宮)?\s*[:：·•.]?$")
# 宮位示意圖、裝飾、聲明等雜訊
GRID_CHARS = set("命兄弟夫妻子女財帛疾厄遷移交友僕役官祿田宅福德父母宮身一口亻邑落在示意盤田")
NOISE_PREFIX = ("四化十二宮位說明", "星星十二宮位說明", "本內容涉及", "若有體質", "講義為輔助",
                "未經授權", "簡少年", "紫微斗數課", "實戰重製版")   # 直排「授權勿拍重製」單字由長度 1 剔除
# ch1-6 章節起始頁（目錄＋章節標題頁）：頁碼 -> 主語。雜曜章節一章多星，於章內依標題行判斷
SECTIONS = [
    (81, "紫微"), (101, "天府"), (121, "天機"), (138, "太陰"), (156, "天同"), (173, "天梁"),
    (190, "七殺"), (207, "破軍"), (224, "貪狼"), (241, "廉貞"), (258, "天相"), (275, "太陽"),
    (293, "武曲"), (310, "巨門"), (327, None),
    (333, "紫微貪狼"), (351, "紫微天府"), (367, "紫微破軍"), (384, "紫微天相"), (399, "紫微七殺"),
    (414, "天機太陰"), (432, "天機天梁"), (449, "天機巨門"), (464, "太陽太陰"), (478, "太陽巨門"),
    (492, "太陽天梁"), (506, "武曲天府"), (520, "武曲天相"), (534, "武曲七殺"), (548, "武曲破軍"),
    (562, "武曲貪狼"), (576, "天同太陰"), (592, "天同巨門"), (606, "天同天梁"), (620, "廉貞天相"),
    (634, "廉貞七殺"), (649, "廉貞破軍"), (663, "廉貞天府"), (679, "廉貞貪狼"), (694, None),
    (695, "擎羊"), (711, "陀羅"), (728, "火星"), (745, "鈴星"), (762, "地空"), (779, "地劫"),
    (797, "文昌"), (813, "文曲"), (831, "左輔"), (848, "右弼"), (866, "天魁"), (883, "天鉞"),
    (899, None), (900, "*"), (1003, None),
]


def section_of(page: int) -> str | None:
    cur = None
    for start, subj in SECTIONS:
        if page >= start:
            cur = subj
    return cur


# 卡牌插圖的裝飾字（OCR 誤認的部首、殘字）
JUNK = set("犭宀匕艮彐丨亻冫氵灬巛乛丬屮")
STAR_CHARS = set("".join(MAIN_STARS + AUX))
FIELDS = {"人物形象": "人物形象", "入物形象": "人物形象", "事件形象": "事件形象",
          "男命特性": "男命", "女命特性": "女命"}


def palace_of(raw: str) -> str:
    name = raw.replace("僕役宮", "交友宮")
    name = name if name == "命宮" else name[:-1]
    assert name in PALACE_NAMES, raw
    return name


def subject_of(raw: str) -> tuple[str, list[str], str]:
    """回傳 (類型, 星曜, 顯示名)。"""
    s = raw.strip()
    if s in ("化祿", "化權", "化科", "化忌"):
        return "sihua_palace", [s], s
    if s.endswith("星") and s[:-1] in MAIN_STARS + AUX:
        s = s[:-1]
    if s in MAIN_STARS or s in AUX:
        return "star_palace", [s], s
    pair = [s[:2], s[2:]] if len(s) == 4 else []
    if pair and all(x in MAIN_STARS for x in pair):
        return "star_palace", pair, s
    return "", [], s


# 講義字型下 Windows OCR 的固定錯法（2026-11-04 抽樣對照原頁整理）
TYPO = [("咅畒", "喜歡"), ("壴歡", "喜歡"), ("討咅", "討喜"), ("亻扁", "偏"), ("冫示亮", "漂亮"), ("漂旯", "漂亮"),
        ("穩疋", "穩定"), ("認戠", "認識"), ("晩", "晚"), ("曖昩", "曖昧"), ("名聱", "名聲"), ("冫月潔", "清潔"),
        ("靈魂貫現", "靈魂實現")]
FIXES = ROOT / "knowledge" / "jian_fixes.json"
CARDS = ROOT / "knowledge" / "jian_sihua_cards.json"   # 四化牌卡人工謄寫，取代 OCR 結果
PANEL_TXT = ROOT / "ocr" / "jian_panel_txt"   # tools/reocr_jian.py 裁出的文字區 OCR
ODD = re.compile(r"[咅壴畒亻冫乚亠宀爿卩疋戠旯昩聱乄ㄠ亅戔彔扌罙昷圭宁曰匕乡阝暃丨冖~:：0-9A-Za-z]")


def typo(t: str) -> str:
    for a, b in TYPO:
        t = t.replace(a, b)
    return t


def panel_lines(book: str, page: int) -> list[str]:
    f = PANEL_TXT / book / f"p{page:04d}.txt"
    if not f.exists():
        return []
    out = []
    for ln in f.read_text(encoding="utf-8-sig").splitlines():
        t = typo(ln.replace(" ", "").replace("丶", "、").strip())
        if t and not re.search(r"在.{1,3}宮(/僕役宮)?[:：·•.]?$|形象$|特性[:：·]?$", t):
            out.append(t)
    return out


def clean(lines: list[str], subject: str) -> list[str]:
    out = []
    for ln in lines:
        t = ln.strip()
        if not t or len(t) == 1 or t == subject or t in ("落在宮", "命盤示意", subject + "星"):
            continue
        if all(ch in GRID_CHARS for ch in t):
            continue
        if t.startswith(NOISE_PREFIX):
            continue
        if re.fullmatch(r"[\W\d一丨|\-~·]+", t):
            continue
        if len(t) <= 4 and any(ch in JUNK for ch in t):
            continue
        # 卡牌標籤殘字（「紫微在○宮」被切成「微在」「星宮」）、武曲卡牌上的「衙門」、亂碼
        if len(t) <= 3 and all(ch in STAR_CHARS or ch in "在落宮星" for ch in t):
            continue
        if t == "衙門" or re.search(r"[=罒·]", t) or re.fullmatch(r"落在.宮", t):
            continue
        out.append(typo(t.replace("丶", "、")))
    return out


def main() -> None:
    pages = json.loads(SRC.read_text(encoding="utf-8"))
    entries: dict[str, dict] = {}

    def add(key: str, base: dict, text: list[str], book: str, page: int) -> None:
        if not text:
            return
        e = entries.setdefault(key, {**base, "text": [], "source": {"teacher": "簡少年", "book": book, "pages": []}})
        for t in text:
            if t not in e["text"]:
                e["text"].append(t)
        if page not in e["source"]["pages"]:
            e["source"]["pages"].append(page)

    for book, plist in pages.items():
        current_star: str | None = None       # 星性頁的主語（主星章節、天干四化）
        for pg in plist:
            if pg["chart"]:
                continue
            lines = [ln.strip() for ln in pg["text"].split("\n") if ln.strip()]
            # 1) 「某星在某宮」
            # 男女命分寫的標題（「男命太陽星在夫妻宮:」）：去掉前綴，內文標上「男命：」「女命：」
            gendered, gender = [], ""
            for ln in lines:
                g = re.match(r"^(男命|女命)(.+在.+宮.*)$", ln)
                if g and HEAD.match(g.group(2)):
                    gender = g.group(1)
                    gendered.append(g.group(2))
                elif gender and not HEAD.match(ln) and clean([ln], ""):
                    gendered.append(f"{gender}：{ln}")
                else:
                    gendered.append(ln)
            head_i = next((i for i, ln in enumerate(gendered) if HEAD.match(ln)), None)
            if head_i is not None:
                m = HEAD.match(gendered[head_i])
                kind, stars, label = subject_of(m.group(1))
                if kind:
                    palace = palace_of(m.group(2))
                    combo = len(stars) == 2
                    key = f"jian.{kind}.{'+'.join(stars)}.{palace}"
                    base = {"id": key, "teacher": "簡少年", "type": kind, "stars": stars,
                            "star": label, "palace": palace, "combo": combo}
                    body = [ln for i, ln in enumerate(gendered) if i != head_i and not HEAD.match(ln)]
                    body = [ln for ln in body if not re.fullmatch(r"(男命|女命)：.{0,3}", ln)]
                    add(key, base, clean(body, label), book, pg["p"])
                    continue
            # 2) 星性：人物形象／事件形象／男命／女命
            sec = section_of(pg["p"]) if book == "ch1-6" else "*"
            if sec is None:
                continue
            if sec != "*":
                current_star = sec
            if sec == "*":
                # 天干四化頁（廉貞化祿）優先；否則取頁內單獨成行的星名（雜曜章節）
                hua = [ln for ln in lines if re.fullmatch(r"(\S{2})化[祿權科忌]", ln) and ln[:2] in MAIN_STARS + AUX]
                bare = [ln.rstrip("星") for ln in lines if ln.rstrip("星") in MAIN_STARS + AUX and len(ln) <= 3]
                if hua:
                    current_star = hua[0]
                elif bare:
                    current_star = bare[0]
            for i, ln in enumerate(lines):
                field = next((v for k, v in FIELDS.items() if ln.startswith(k)), None)
                if field and current_star:
                    rest = ln.split(":", 1)[1] if ":" in ln else ""
                    text = clean(([rest] if rest.strip() else []) + lines[i + 1:i + 3], current_star)
                    text = [t for t in text if not any(t.startswith(k) for k in FIELDS)]
                    key = f"jian.star_nature.{current_star}.{field}"
                    add(key, {"id": key, "teacher": "簡少年", "type": "star_nature",
                              "star": current_star, "field": field}, text[:2], book, pg["p"])
            # 3) 十二宮規則（ch9-10）：標題含宮名並以冒號結尾
            if book == "ch9-10":
                title_i = next((i for i, ln in enumerate(lines)
                                if re.search(r"[:：·]$", ln) and any(p in ln for p in PALACE_NAMES + ["身宮", "暗合"])), None)
                if title_i is not None:
                    title = lines[title_i].rstrip(":：· ")
                    palace = next((p for p in PALACE_NAMES if p in title), "身宮" if "身宮" in title else "暗合宮")
                    key = f"jian.palace_rule.{pg['p']}"
                    add(key, {"id": key, "teacher": "簡少年", "type": "palace_rule", "palace": palace,
                              "title": title}, clean(lines[title_i + 1:], title), book, pg["p"])

    # 單欄星性卡（人物形象／事件形象）：整頁 OCR 只取到前兩行；文字區重新 OCR 若涵蓋原文且沒有亂碼就改用
    squash = lambda xs: re.sub(r"[、，,]", "", "".join(xs))  # noqa: E731
    for e in entries.values():
        if e["type"] != "star_nature" or e["field"] not in ("人物形象", "事件形象") or len(e["source"]["pages"]) != 1:
            continue
        new = panel_lines(e["source"]["book"], e["source"]["pages"][0])
        if new and len(squash(new)) > len(squash(e["text"])) and squash(new).startswith(squash(e["text"]))                 and not any(ODD.search(t) for t in new):
            e["text"] = new
    # 人工校正（對照原頁）
    if FIXES.exists():
        for k, v in json.loads(FIXES.read_text(encoding="utf-8")).items():
            if k in entries:   # 值可以是 text 陣列，或 {"title": …, "text": […]}
                entries[k].update(v if isinstance(v, dict) else {"text": v})
                entries[k]["proofread"] = True

    # 四化牌卡（ch7-8 p78–178）：整份以人工謄寫為準，OCR 抽到的四化星性條目全部換掉
    cards = json.loads(CARDS.read_text(encoding="utf-8"))
    for k in [k for k, e in entries.items()
              if e["type"] == "star_nature" and re.fullmatch(r"\S{2}化[祿權科忌]", e["star"])]:
        del entries[k]
    for star, faces in cards["cards"].items():
        for field, (page, *text) in faces.items():
            pages = [page] + cards["repeats"].get(star, {}).get(field, [])
            key = f"jian.star_nature.{star}.{field}"
            entries[key] = {"id": key, "teacher": "簡少年", "type": "star_nature", "star": star, "field": field,
                            "text": text, "source": {"teacher": "簡少年", "book": "ch7-8", "pages": pages},
                            "proofread": True}

    data = sorted(entries.values(), key=lambda e: e["id"])
    counts: dict[str, int] = {}
    for e in data:
        k = e["type"] + ("(雙星)" if e.get("combo") else "")
        counts[k] = counts.get(k, 0) + 1
    OUT.write_text(json.dumps({"meta": {"teacher": "簡少年", "source": "實戰紫微斗數課講義 OCR",
                                        "counts": counts}, "entries": data},
                              ensure_ascii=False, indent=1), encoding="utf-8")
    print(OUT, counts)


if __name__ == "__main__":
    main()
