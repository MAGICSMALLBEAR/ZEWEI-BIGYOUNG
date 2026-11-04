"""抽初階班「雙星組合」章節。

版型：`Ⅳ·紫微、天相` 這類標題領起數段散文，中間夾著命盤示意圖（OCR 會讀成零散
星名，需濾除）。輸出為「段落級」條目，每段附上起始頁碼。
"""
from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TXT = ROOT / "ocr" / "txt" / "紫微斗数课程讲义初阶班"
OUT = ROOT / "knowledge" / "raw_combos.json"

STARS = ("紫微|天機|太陽|武曲|天同|廉貞|天府|太陰|貪狼|巨門|天相|天梁|七殺|破軍")
ALL_STARS = STARS.split("|")
S = f"(?:{STARS})"

H_PAIR = re.compile(rf"^({S})[、,]({S})$")
H_OPP = re.compile(rf"^({S})獨坐對宮({S})({S})?$")
H_VS = re.compile(rf"^({S})對宮為({S})({S})?$")


def clean_line(l: str) -> str:
    return re.sub(r"\s+", "", l)


def strip_lead(l: str) -> str:
    return re.sub(r"^[^\u4e00-\u9fff]+", "", l.lstrip("\ufeff"))


def is_noise(l: str) -> bool:
    if not l:
        return True
    if re.fullmatch(r"[口~\-—\d\s.·|/\\“”]+", l):
        return True
    if len(l) <= 8 and not re.search(r"[。，、；：！？]", l):
        return True
    return bool(re.fullmatch(rf"[{STARS}位宮年月日0-9]+", l))


def split_paragraphs(sents: list[tuple[int, str]], lo: int = 90,
                     hi: int = 190) -> list[tuple[int, str]]:
    """把句子串成 lo–hi 字的段落，回傳 (起始頁, 文字)。"""
    paras: list[tuple[int, str]] = []
    buf, start = "", 0
    for page, s in sents:
        if not buf:
            start = page
        if len(buf) + len(s) > hi and len(buf) >= lo:
            paras.append((start, buf))
            buf, start = s, page
        else:
            buf += s
    if buf:
        if paras and len(buf) < lo // 2:
            p0, t0 = paras[-1]
            paras[-1] = (p0, t0 + buf)
        else:
            paras.append((start, buf))
    return paras


def trim_to_combo(paras: list[tuple[int, str]], stars: list[str],
                  next_star: str | None) -> list[tuple[int, str]]:
    """砍掉誤收的下一章導言：某段完全不提本組合、卻反覆提到下一章那顆星。"""
    out: list[tuple[int, str]] = []
    for page, p in paras:
        cur = sum(p.count(s) for s in stars)
        nxt = p.count(next_star) if next_star else 0
        if out and cur == 0 and nxt >= 2:
            break
        out.append((page, p))
    return out


def main() -> None:
    sections: list[dict] = []
    cur: dict | None = None

    for f in sorted(TXT.glob("p*.txt")):
        page = int(f.stem[1:])
        if page <= 5:              # 目錄
            continue
        raw = f.read_text(encoding="utf-8", errors="ignore")
        for raw_line in raw.splitlines():
            l = clean_line(raw_line)
            if not l:
                continue
            hl = re.sub(r"[^\u4e00-\u9fff]+$", "", strip_lead(l))
            m = None
            for pat in (H_OPP, H_VS, H_PAIR):
                mm = pat.match(hl)
                if mm:
                    m = mm
                    break
            if m:
                stars = [g for g in m.groups() if g]
                # 同一組合跨頁時，頁首會再出現一次標題：視為續篇而非新章節
                if sections and sorted(stars) == sorted(sections[-1]["stars"]) \
                        and page - sections[-1]["page"] <= 2:
                    cur = sections[-1]
                else:
                    cur = {"stars": stars, "title": hl, "page": page, "sents": []}
                    sections.append(cur)
                continue
            if cur is None or is_noise(l):
                continue
            for sent in re.split(r"(?<=[。！？])", l):
                if sent:
                    cur["sents"].append((page, sent))

    entries = []
    for idx, s in enumerate(sections):
        nxt = None
        for later in sections[idx + 1:]:
            if later["stars"][0] not in s["stars"]:
                nxt = later["stars"][0]
                break
        paras = split_paragraphs(s["sents"])
        paras = trim_to_combo(paras, s["stars"], nxt)
        total = 0
        for i, (page, text) in enumerate(paras, 1):
            if total + len(text) > 1400:
                break
            total += len(text)
            entries.append({
                "stars": s["stars"],
                "title": s["title"],
                "seq": i,
                "text": text,
                "page": page,
            })

    OUT.parent.mkdir(exist_ok=True)
    OUT.write_text(json.dumps(entries, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"章節 {len(sections)} 個、段落條目 {len(entries)} 條、"
          f"共 {sum(len(e['text']) for e in entries):,} 字")


if __name__ == "__main__":
    main()
