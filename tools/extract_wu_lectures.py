"""吳明光第 12–28 節（檔案 12–29，略過 15 安裝說明）-> knowledge/wu_lectures.json 課程大綱。

每集：投影片依標題（「一、本命盤解讀順序」）分節，收該節投影片上的重點行與出現時間點，
供主題報告「延伸觀看」與 App「課程」清單使用（點時間點回頭看影片）。
來源：ocr/wu_ocr/<集>/t<秒>.txt（tools/wu_frames.py --outline 抽幀、tools/ocr.ps1 辨識）。
整理稿：knowledge/wu_lectures_curated.json（以影片序號為鍵，保存摘要、主題及完整分節）。
整理稿優先；未整理的集數才使用 OCR 自動候選及舊版 fixes。
"""
from __future__ import annotations

import json
import hashlib
import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from extract_wu import CC, STARS, clean  # noqa: E402

OCR_DIR = ROOT / "ocr" / "wu_ocr"
TRANS_DIR = ROOT / "ocr" / "transcripts" / "吳明光"
OUT = ROOT / "knowledge" / "wu_lectures.json"
FIXES = ROOT / "knowledge" / "wu_lectures_fixes.json"
CURATED = ROOT / "knowledge" / "wu_lectures_curated.json"
VIDEO_REVIEW = ROOT / "knowledge" / "wu_video_review.json"
EPISODES = [12, 13, 14, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29]
# 主題報告 id（knowledge/topics.json）
TOPICS = {21: ["love"], 22: ["love"], 23: ["career"], 24: ["career"], 25: ["wealth"], 26: ["wealth"],
          27: ["health"], 28: ["family"]}
GRID = set("命兄弟夫妻子女財帛疾厄遷移交友僕役官祿事業田宅福德父母宮身" + "".join(STARS) + "甲乙丙丁戊己庚辛壬癸子丑寅卯辰巳午未申酉戌亥"
           + "化祿權科忌大限流年小天地紅鸞喜姚刑咸池馬存左右昌曲魁鉞擎陀火鈴空劫"
           + "截旬蜚臺座哭蓋貴神解句龍德輔虛廟旺陷平得利不壽傷使巫廚才月官福恩光誥封寡孤辰陰煞華")
HEAD = re.compile(r"^[一二三四五六七八九十/\]{0,3}[、，,.](?=.{3,})")   # 序號常被 OCR 吃掉，只剩「、」


def fix(s: str) -> str:
    for a, b in [("鬥數", "斗數"), ("本官", "本宮"), ("他官", "他宮"), ("官位", "宮位"), ("奧祕", "奧秘"), ("結與作業", "總結與作業")]:
        s = s.replace(a, b)
    return s.replace("總總結", "總結")


def cjk(s: str) -> int:
    return sum("一" <= c <= "鿿" for c in s)


ODD = re.compile(r"[犭亻冫乚亠宀爿卩疋扌氵刂阝丨丶乛乀乁丿｜|!]|^[:：·]|歷生日|曆生日|農曆|陽男|陰女|陽女|陰男|虛歲|自化|身主|命主[:：]|鬥[:：]|斗[:：]|姓名|名[:：]|^主[:：]|文墨|圖示|"
                 r"[男女][水木金土火]|[水木金土火][二三四五六]局|鐘錶時間|真太陽時|\d{4}.{0,3}[年歲]|局$")


def is_noise(l: str) -> bool:
    if cjk(l) < 4 or ODD.search(l) or re.search(r"\d+\s*[·•\-~]\s*\d+|[A-Za-z]{3,}|微信|低價|資料", l):
        return True
    chars = [c for c in l if "一" <= c <= "鿿"]
    return sum(c in GRID for c in chars) / len(chars) > 0.7   # 命盤格子、星名堆疊


def subseq(a: str, b: str) -> bool:
    """a 的字依序出現在 b 裡（OCR 漏字的重複行）"""
    it = iter(b)
    return all(c in it for c in a)


def squash(s: str) -> str:
    return re.sub(r"[^一-鿿0-9A-Za-z]", "", s)


def episode(ep: int) -> dict:
    f = next(TRANS_DIR.glob(f"{ep:02d}_*.txt"))
    m = re.match(r"\d+_第(\d+)[节節]\s*(.+?)_\d+$", f.stem)
    lesson, title = int(m.group(1)), CC.convert(m.group(2)).replace("鬥數", "斗數")
    sections: list[dict] = []
    for t in sorted((OCR_DIR / f"{ep:02d}").glob("t*.txt")):
        sec = int(t.stem[1:])
        raw = [CC.convert(l.replace(" ", "").replace("﻿", "")) for l in t.read_text(encoding="utf-8-sig").splitlines()]
        raw = [l for l in raw if l.strip()]
        lines = [fix(x) for x in (clean(l) for l in raw) if x]
        if not lines:
            continue
        hr = next((l for l in raw[:3] if HEAD.match(l) or clean(l) in ("本節主要內容", "下節預告", "總結與作業")), None)
        head = clean(hr) if hr else None
        name = fix(clean(HEAD.sub("", hr))) if hr else None
        good = name and cjk(name) >= 4 and not ODD.search(name) and not re.search(r"\d+:\d+|阝", name)
        if good and sections and (subseq(squash(name), squash(sections[-1]["title"]))
                                  or subseq(squash(sections[-1]["title"]), squash(name))):
            if len(name) > len(sections[-1]["title"]):
                sections[-1]["title"] = name     # 同一節：取較完整的標題
        elif good:
            sections.append({"time": sec, "title": name, "points": []})
        if not sections:
            continue
        cur = sections[-1]
        # 直排誤讀：連續 3 行以上「短、沒標點」的殘行
        bare = [len(l) <= 7 and not re.search(r"[、，,:：·•>＞+()（）?？!！。]", l) for l in lines]
        drop = set()
        i = 0
        while i < len(lines):
            j = i
            while j < len(lines) and bare[j]:
                j += 1
            if j - i >= 3:
                drop.update(range(i, j))
            i = max(j, i + 1)
        lines = [l for k, l in enumerate(lines) if k not in drop]
        for l in lines:
            if l == head or is_noise(l):
                continue
            q = squash(l)
            if any(subseq(q, squash(p)) for p in cur["points"]):
                continue
            cur["points"] = [p for p in cur["points"] if not subseq(squash(p), q)] + [l]
    # 片尾的下集預告（「謝謝大家」「有書相伴」）不收
    sections = [s for s in sections if not any(re.search(r"謝謝大家|有書相伴|書相伴", p) for p in s["points"])]
    for s in sections:
        s["time"] = f"{s['time'] // 60:02d}:{s['time'] % 60:02d}"
    return {"video": ep, "lesson": lesson, "title": title, "topics": TOPICS.get(ep, []), "sections": sections}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", action="store_true", help="同時更新 docs/課程資料整理_吳明光_12至28節.md")
    args = parser.parse_args()
    fixes = json.loads(FIXES.read_text(encoding="utf-8")) if FIXES.exists() else {}
    curated = json.loads(CURATED.read_text(encoding="utf-8")) if CURATED.exists() else {"episodes": {}}
    curated_sha = hashlib.sha256(CURATED.read_bytes()).hexdigest() if CURATED.exists() else None
    video_review = json.loads(VIDEO_REVIEW.read_text(encoding="utf-8")) if VIDEO_REVIEW.exists() else {}
    reviews = {(r["video"], r["time"], r["title"]): r for r in video_review.get("reviews", [])}
    if video_review.get("meta", {}).get("curated_sha256") != curated_sha:
        reviews = {}  # 整理稿改動後，不沿用舊的原片抽查標記。
    topic_ids = {t["id"] for t in json.loads((ROOT / "knowledge" / "topics.json").read_text(encoding="utf-8"))["topics"]}
    eps = []
    for ep in EPISODES:
        if not (OCR_DIR / f"{ep:02d}").exists():
            print(ep, "尚無 OCR，略過")
            continue
        edited = curated["episodes"].get(str(ep))
        if edited:
            transcript = next(TRANS_DIR.glob(f"{ep:02d}_*.txt"))
            match = re.match(r"\d+_第(\d+)[节節]\s*(.+?)_\d+$", transcript.stem)
            if not match:
                raise ValueError(f"無法辨認課程檔名：{transcript.name}")
            stamps = re.findall(r"^\[(\d+):(\d+)\]", transcript.read_text(encoding="utf-8-sig"), re.M)
            last_second = max(int(m) * 60 + int(s) for m, s in stamps)
            if not edited.get("summary") or not edited.get("sections"):
                raise ValueError(f"第 {ep} 集整理稿缺少摘要或分節")
            if set(edited["topics"]) - topic_ids:
                raise ValueError(f"第 {ep} 集含不存在的主題")
            frames = sorted((OCR_DIR / f"{ep:02d}").glob("t*.txt"), key=lambda f: int(f.stem[1:]))
            sections = []
            previous = -1
            for section in edited["sections"]:
                if not re.fullmatch(r"\d{2,}:[0-5]\d", section["time"]):
                    raise ValueError(f"第 {ep} 集時間格式錯誤：{section['time']}")
                minute, second = map(int, section["time"].split(":"))
                start = minute * 60 + second
                if not previous <= start <= last_second:
                    raise ValueError(f"第 {ep} 集時間未依序排列或超出逐字稿：{section['time']}")
                previous = start
                if not section.get("title") or not section.get("points") or any(not p.strip() for p in section["points"]):
                    raise ValueError(f"第 {ep} 集分節缺少標題或重點")
                frame = next((f for f in reversed(frames) if int(f.stem[1:]) <= start), None)
                if frame is None:
                    raise ValueError(f"第 {ep} 集缺少 {section['time']} 以前的 OCR 來源")
                sections.append({**section, "source": {
                    "video": ep, "lesson": int(match.group(1)), "time": section["time"],
                    "frame": frame.relative_to(ROOT).as_posix(),
                    "transcript": transcript.relative_to(ROOT).as_posix(),
                }})
                review = reviews.get((ep, section["time"], section["title"]))
                if review:
                    sections[-1]["review"] = "video_frames_sampled"
                    sections[-1]["source"]["video_frames"] = [f if "/" in f else "docs/video_review_0.9.0/" + f for f in review["frames"]]
            e = {"video": ep, "lesson": int(match.group(1)),
                 "title": fix(CC.convert(match.group(2))), "topics": edited["topics"],
                 "summary": edited["summary"], "review": "text_sources", "sections": sections}
            eps.append(e)
            print(ep, f"第{e['lesson']}節", e["title"], len(sections), "節（整理稿）")
            continue
        e = episode(ep)
        fx = fixes.get(str(ep), {})
        keep = []
        for i, s in enumerate(e["sections"]):
            v = fx.get(str(i), {})
            if v is None:
                continue
            keep.append({**s, **v})
        e["sections"] = keep
        eps.append(e)
        print(ep, f"第{e['lesson']}節", e["title"], len(keep), "節")
    meta = {"teacher": "吳明光", "source": "紫微斗數易學零基礎提高營 第12–28節 投影片 OCR 與逐字稿",
            "description": curated.get("meta", {}).get("description", "課程大綱"),
            "curated_sha256": curated_sha,
            "video_sampled_sections": sum(s.get("review") == "video_frames_sampled" for e in eps for s in e["sections"]),
            "episode_count": len(eps), "section_count": sum(len(e["sections"]) for e in eps)}
    if len(eps) != len(EPISODES):
        raise ValueError(f"課程資料不完整：預期 {len(EPISODES)} 集，實得 {len(eps)} 集；保留原輸出")
    OUT.write_text(json.dumps({"meta": meta,
                               "episodes": eps}, ensure_ascii=False, indent=1), encoding="utf-8")
    if args.report:
        lines = ["# 吳明光第 12–28 節課程資料整理", "",
                 f"已整理 {len(eps)} 節課程、{meta['section_count']} 個分節。網頁版與 Flutter 共用同一份資料。", "",
                 f"內容依既有投影片 OCR 與逐字稿整理，已抽查 {meta['video_sampled_sections']} 個分節的原片畫面及字幕，其餘保留文字來源整理；未全片觀看或逐字聽校。"
                 "時間為影片回看起點；課程節數與影片檔名序號不同，影片 15 為安裝說明，未納入。", "",
                 "每課提供摘要、主題標籤及分節重點；各分節保留影片序號、時間、OCR 畫格及逐字稿路徑。"
                 "案例保留為課程說明，沒有新增自動斷事規則。", "",
                 "| 課程 | 影片 | 名稱 | 分節數 | 主題報告 |", "|---|---|---|---|---|"]
        labels = {"love": "感情", "career": "事業", "wealth": "財運", "health": "健康",
                  "family": "親情", "social": "人際", "mind": "心靈"}
        for e in eps:
            topics = "、".join(labels[t] for t in e["topics"]) or "課程清單"
            lines.append(f"| 第 {e['lesson']} 節 | {e['video']} | {e['title']} | {len(e['sections'])} | {topics} |")
        lines += ["", "## 更新方式", "", "```powershell", "python tools/extract_wu_lectures.py --report",
                  "python tools/build_patterns.py", "python tools/test_lectures.py", "node mobile/dom_test.mjs", "```", "",
                  "編輯 `knowledge/wu_lectures_curated.json` 後執行上述指令。"
                  "整理稿優先於自動 OCR 候選；資料不足時產生器會停止，保留上一份輸出。", "",
                  "此整理更新程式與 App 素材；Android 0.9.0 安裝檔與驗收結果見 `flutter_app/release/` 及原始影片抽查報告。"]
        for e in eps:
            lines += ["", f"## 第 {e['lesson']} 節：{e['title']}（影片 {e['video']}）", "", e.get("summary", "")]
            for section in e["sections"]:
                source = section.get("source", {})
                lines += ["", f"### {section['time']}　{section['title']}", ""]
                lines.extend(f"- {p}" for p in section["points"])
                if source:
                    lines += ["", f"來源：[投影片 OCR](<../{source['frame']}>)、[逐字稿](<../{source['transcript']}>)。"]
        (ROOT / "docs" / "課程資料整理_吳明光_12至28節.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
