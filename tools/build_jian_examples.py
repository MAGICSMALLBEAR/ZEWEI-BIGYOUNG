"""講義範例盤練習資產：app/fixtures/jian_examples.json（60 張已逐星比對的範例盤）＋每頁題目、章節、重點宮位、同章節實戰提示。

輸出（同一份內容）：
  knowledge/jian_examples.json
  flutter_app/assets/jian_examples.json
  mobile/jian_examples.json

題目取自該頁 OCR（lecture_pages.json），OCR 錯字人工改正；頁面沒有題目的寫成「○○範例盤」並標 check: true，
等使用者對照原講義確認後再拿掉。私人自用，勿公開分享。
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "app" / "fixtures" / "jian_examples.json"
PRACTICE = ROOT / "knowledge" / "jian_practice.json"
OUT = [ROOT / "knowledge" / "jian_examples.json",
       ROOT / "flutter_app" / "assets" / "jian_examples.json",
       ROOT / "mobile" / "jian_examples.json"]

# ch11-26 章節頁碼範圍（依各章起始頁與 jian_practice.json 的頁碼）
CHAPTERS = [
    (8, "11", "Ch11 斷事要訣"), (34, "12", "Ch12 愛情實戰"), (42, "13", "Ch13 事業實戰"),
    (50, "14", "Ch14 財富實戰"), (57, "15", "Ch15 健康實戰"), (64, "16", "Ch16 親情實戰"),
    (82, "17", "Ch17 人際實戰"), (89, "18", "Ch18 覺察實戰"), (93, "19", "Ch19 雙胞胎命盤"),
    (102, "20", "Ch20 LGBT 當代解讀"), (104, "21", "Ch21 合盤教學"), (113, "22", "Ch22 定盤教學"),
    (114, "23", "Ch23 跨國判斷與真太陽時"), (122, "24", "Ch24 紫卦"), (127, "25", "Ch25 紫微風水"),
]

# (冊, 頁) → (題目, 重點宮位, 需使用者確認)
TITLES: dict[tuple[str, int], tuple[str, str, bool]] = {
    ("ch1-6", 22): ("流年大限的用途：找出容易出問題的時間點", "命宮", False),
    ("ch7-8", 12): ("本命盤天同星化祿", "命宮", False),
    ("ch11-26", 33): ("斷事要訣：先看壞再看好", "命宮", False),
    ("ch11-26", 35): ("如何從「夫妻宮」看明年愛情運", "夫妻", False),
    ("ch11-26", 36): ("正桃花何時來？", "夫妻", False),
    ("ch11-26", 37): ("感情會長久嗎？", "夫妻", False),
    ("ch11-26", 38): ("感情會被人介入嗎？", "夫妻", False),
    ("ch11-26", 39): ("感情會被人介入嗎？", "夫妻", False),
    ("ch11-26", 41): ("什麼時候可能結婚？", "夫妻", False),
    ("ch11-26", 44): ("哪一年換工作或升職加薪？", "官祿", False),
    ("ch11-26", 45): ("自媒體／創業／上班族，哪個適合我？", "官祿", False),
    ("ch11-26", 46): ("自媒體／創業／上班族，哪個適合我？", "官祿", False),
    ("ch11-26", 47): ("自媒體／創業／上班族，哪個適合我？", "官祿", False),
    ("ch11-26", 48): ("該出國工作還是在出生地工作？", "遷移", False),
    ("ch11-26", 49): ("我適合做什麼工作會賺錢？", "官祿", False),
    ("ch11-26", 53): ("哪一年會發財？", "財帛", False),
    ("ch11-26", 54): ("適合做什麼投資？", "財帛", False),
    ("ch11-26", 55): ("哪一年適合買賣房產？", "田宅", False),
    ("ch11-26", 56): ("哪一年超級大破財？", "財帛", False),
    ("ch11-26", 59): ("哪一年病重？哪一年會好？", "疾厄", False),
    ("ch11-26", 61): ("哪一年外出要多注意安全？", "遷移", False),
    ("ch11-26", 62): ("哪一年整形要注意？", "疾厄", False),
    ("ch11-26", 63): ("哪一年有機會減肥成功？", "疾厄", False),
    ("ch11-26", 67): ("各宮位對應的家人關係", "父母", False),
    ("ch11-26", 68): ("哪一年適合修復親情關係？", "父母", False),
    ("ch11-26", 70): ("家人出遊安全", "遷移", False),
    ("ch11-26", 71): ("家人的健康狀況", "父母", False),
    ("ch11-26", 72): ("家人的健康狀況", "父母", False),
    ("ch11-26", 73): ("子女的發展方向", "子女", False),
    ("ch11-26", 74): ("子女的發展方向", "子女", False),
    ("ch11-26", 75): ("子女的發展方向", "子女", False),
    ("ch11-26", 76): ("考運與讀書", "官祿", False),
    ("ch11-26", 77): ("子女的人際", "子女", False),
    ("ch11-26", 78): ("姻親關係如何掌握？", "夫妻", False),
    ("ch11-26", 79): ("姻親關係如何掌握？", "夫妻", False),
    ("ch11-26", 80): ("姻親關係如何掌握？", "夫妻", False),
    ("ch11-26", 81): ("養不同毛小孩的影響", "子女", False),
    ("ch11-26", 84): ("哪年會被朋友陷害？被朋友騙？", "交友", False),
    ("ch11-26", 85): ("流年該注意的職場人際：上司與下屬同事", "交友", False),
    ("ch11-26", 86): ("流年該注意的職場人際：上司與下屬同事", "交友", False),
    ("ch11-26", 87): ("流年該注意的職場人際：跨部門合作", "交友", False),
    ("ch11-26", 91): ("我為什麼不開心？", "福德", False),
    ("ch11-26", 94): ("「龍鳳胎」怎麼排盤？", "命宮", False),
    ("ch11-26", 95): ("「同性別」雙胞胎怎麼排盤？", "命宮", False),
    ("ch11-26", 100): ("雙胞胎：命宮是否跑回原位？", "命宮", False),
    ("ch11-26", 101): ("雙胞胎命盤怎麼排（範例盤）", "命宮", False),
    ("ch11-26", 103): ("LGBT 有哪些特例（範例盤）", "夫妻", False),
    ("ch11-26", 105): ("使用「太歲入卦」合盤的順序與步驟", "夫妻", False),
    ("ch11-26", 106): ("該復合還是分手？", "夫妻", False),
    ("ch11-26", 107): ("我們適合合夥嗎？適合合夥做什麼？", "交友", False),
    ("ch11-26", 108): ("我和其他人事物的關係（老師／教練／車）", "命宮", False),
    ("ch11-26", 109): ("我和毛小孩的關係、毛小孩的健康", "子女", False),
    ("ch11-26", 110): ("如何透過合盤判斷細節？", "夫妻", False),
    ("ch11-26", 113): ("定盤：以事件為核心、以父母職業輔助推敲", "命宮", False),
    ("ch11-26", 114): ("跨國判斷真太陽時：排盤時點選出生地、調整經度", "遷移", False),
    ("ch11-26", 116): ("我在洛杉磯留學中，命盤該怎麼判斷？", "遷移", False),
    ("ch11-26", 117): ("我在洛杉磯留學中，命盤該怎麼判斷？", "遷移", False),
    ("ch11-26", 119): ("如何判斷可能移民的跡象？", "遷移", False),
    ("ch11-26", 128): ("紫微居家風水：我的專屬財位、文昌位、貴人位、桃花位", "田宅", False),
    ("ch11-26", 131): ("紫微地氣風水：辦公座位發旺調整", "田宅", False),
}
OTHER_CHAPTERS = {"ch1-6": ("06", "Ch1–6 命盤結構與運限"), "ch7-8": ("08", "Ch7–8 四化")}


def chapter_of(book: str, page: int) -> tuple[str, str]:
    if book in OTHER_CHAPTERS:
        return OTHER_CHAPTERS[book]
    code, name = CHAPTERS[0][1], CHAPTERS[0][2]
    for start, c, n in CHAPTERS:
        if page >= start:
            code, name = c, n
    return code, name


def main() -> None:
    src = json.loads(SRC.read_text(encoding="utf-8"))
    practice = json.loads(PRACTICE.read_text(encoding="utf-8"))["entries"]
    out = []
    for e in src:
        key = (e["v"], e["p"])
        if key not in TITLES:
            raise SystemExit(f"缺少題目：{key}")
        title, focus, check = TITLES[key]
        code, chapter = chapter_of(*key)
        hints = [{"title": p["title"], "text": p["text"], "pages": p["source"]["pages"]}
                 for p in practice if p["code"].split("-")[0] == code]
        row = {
            "id": f"{e['v']}-{e['p']}", "book": e["v"], "page": e["p"], "dt": e["dt"], "gender": e["g"],
            "title": title, "code": code, "chapter": chapter, "focus": focus, "hints": hints,
        }
        if e.get("twin"):
            row["twin"] = e["twin"]
        if check:
            row["check"] = True
        out.append(row)
    if len(out) != len(TITLES):
        raise SystemExit("題目表與範例盤張數不同")
    text = json.dumps({"meta": {"note": "講義範例盤練習（私人自用，勿公開分享）。由 tools/build_jian_examples.py 產生，勿手改。",
                                "school": {"geng": "陽武陰同"}, "count": len(out)},
                       "examples": out}, ensure_ascii=False, indent=1) + "\n"
    for p in OUT:
        p.write_text(text, encoding="utf-8")
        print("寫入", p.relative_to(ROOT))


if __name__ == "__main__":
    main()
