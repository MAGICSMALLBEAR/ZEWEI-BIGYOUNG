"""吳明光影片（投影片 OCR ＋ 逐字稿）-> knowledge/wu.json。

來源：
  ocr/wu_ocr/<集>/t<秒>.txt      投影片畫格 OCR（tools/wu_frames.py 抽幀、tools/ocr.ps1 辨識；簡體）
  ocr/transcripts/吳明光/<集>_*.txt 語音逐字稿（[mm:ss] 一行一句）

做法：
  1. 每張畫格以標題判斷主題（「紫微星入十二宮」「化祿入十二宮」「紫微破軍居丑未」），
     收「宮名：重點」行；同一主題同一欄位在多張畫格出現時取多數決（講師畫線、OCR 漏字會被少數票淘汰）。
  2. 簡轉繁（OpenCC s2t）＋ OCR 形近字校正。
  3. 以該投影片出現的時間窗，在逐字稿裡找「講到這一宮」的那一句作為時間點，
     到下一宮之前的逐字稿（同音字校正後）收為 detail，方便回頭查影片。

條目類型與簡少年一致（star_palace、sihua_palace），另加 combo_nature（雙星特點）。
講義／影片原文，僅供自用。
"""
from __future__ import annotations

import collections
import json
import re
import sys
from pathlib import Path

import opencc

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from wu_norm import norm  # noqa: E402

OCR_DIR = ROOT / "ocr" / "wu_ocr"
TRANS_DIR = ROOT / "ocr" / "transcripts" / "吳明光"
OUT = ROOT / "knowledge" / "wu.json"
CC = opencc.OpenCC("s2t")

MAIN = ["紫微", "天機", "太陽", "武曲", "天同", "廉貞", "天府", "太陰", "貪狼", "巨門", "天相", "天梁", "七殺", "破軍"]
AUX = ["左輔", "右弼", "文昌", "文曲", "天魁", "天鉞", "祿存", "天馬", "擎羊", "陀羅", "火星", "鈴星", "地空", "地劫"]
HUA = ["化祿", "化權", "化科", "化忌"]
STARS = MAIN + AUX
# 投影片欄位 -> App 宮名（ziwei.PALACE_NAMES）
PALACE = {"命": "命宮", "兄弟": "兄弟", "夫妻": "夫妻", "子女": "子女", "財帛": "財帛", "疾厄": "疾厄",
          "遷移": "遷移", "交友": "交友", "僕役": "交友", "事業": "官祿", "官祿": "官祿", "田宅": "田宅",
          "福德": "福德", "父母": "父母"}
SIX_KIN = ["兄弟", "夫妻", "子女", "父母"]   # 雙星投影片的「六親宮位」
LABEL = re.compile(r"^[^一-鿿]{0,3}(命|兄弟|夫妻|子女|財帛|疾厄|遷移|交友|僕役|事業|官祿|田宅|福德|父母|六親|特點)"
                   r"(?:宮位|宮)?\s*[:：·•\.;；]\s*(.+)$")
# OCR 形近字（簡轉繁之後）
FIX = [("爲", "為"), ("着", "著"), ("裏", "裡"), ("沈", "沉"), ("乇", "宅"), ("刂", ""), ("亻", ""), ("宀", ""), ("，", "、"), (",", "、"), ("..", "、")]
GONG = re.compile(r"(命|兄弟|夫妻|子女|財帛|疾厄|遷移|交友|事業|田宅|福德|父母|十二|對|空|六親)官")


def clean(s: str) -> str:
    s = CC.convert(s.replace(" ", "").replace("﻿", ""))
    for a, b in FIX:
        s = s.replace(a, b)
    s = GONG.sub(r"\1宮", s)
    s = s.replace("宮立", "宮位")
    return s.strip("、·• ")


def stars_in(s: str, pool: list[str]) -> list[str]:
    s = s.replace("紫薇", "紫微")
    return [x for x in pool if x in s]


def subject_of(lines: list[str]) -> tuple[str, ...] | None | bool:
    """畫格主題：('紫微',)、('化祿',)、('文昌','文曲')、('紫微','破軍')；None＝非星曜投影片；False＝看不出（沿用上一張）。"""
    head = lines[0] if lines else ""
    for l in lines[:6]:
        m = re.search(r"(.{2,6})居", l)               # 雙星：紫微破軍居丑未
        if m and len(stars_in(m.group(1), MAIN)) == 2:
            return tuple(stars_in(m.group(1), MAIN))
    if "入十二" in head or "入十二" in "".join(lines[:2]):
        t = head if "入十二" in head else lines[1]
        name = t.split("入十二")[0]
        hua = [h for h in HUA if h in name]
        if hua:
            return tuple(hua)
        found = stars_in(name, STARS)
        if found and "雙星" not in name:
            return tuple(found)
        return False
    if re.match(r"^[一二三四五六七八九十]?、", head) or "知識" in head or "案例" in head or "預告" in head:
        return None
    return False


def _read(f: Path) -> list[str]:
    if not f.exists():
        return []
    return [x for x in (clean(l) for l in f.read_text(encoding="utf-8-sig").splitlines()) if x]


def frames(ep: str):
    """-> (秒, 全畫面各行, 右側文字區各行)"""
    for f in sorted((OCR_DIR / ep).glob("t*.txt")):
        combo = ROOT / "ocr" / "wu_ocr_c" / ep / ("c" + f.name[1:])   # 雙星集的文字區（tools/wu_combo_crop.py）
        yield int(f.stem[1:]), _read(f), _read(combo) if combo.exists() else _read(f.with_name("p" + f.name[1:]))


# 每集講的星（濾掉範例盤、複習頁誤判的主題）
EP_STARS = {"03": HUA, "04": ["擎羊", "陀羅", "火星", "鈴星", "地空", "地劫"],
            "05": ["紫微", "天府", "太陽", "太陰"], "06": ["七殺", "破軍", "貪狼"],
            "07": ["天機", "天同", "天梁"], "08": ["天相", "廉貞", "武曲", "巨門"],
            "09": ["左輔", "右弼", "文昌", "文曲", "天魁", "天鉞", "祿存", "天馬"]}


def allowed(ep: str, sub: tuple[str, ...]) -> bool:
    if ep in ("10", "11"):
        return len(sub) == 2 and all(s in MAIN for s in sub)
    return all(s in EP_STARS.get(ep, []) for s in sub)


def slides(ep: str):
    """-> {subject: {field: [(sec, value), ...]}}，field 為投影片欄名（命、兄弟…、六親、特點）。"""
    out: dict = collections.defaultdict(lambda: collections.defaultdict(list))
    cur = None
    for sec, lines, panel in frames(ep):
        sub = subject_of(lines)
        if sub is not False:
            cur = sub
        if not cur or not allowed(ep, cur):
            continue
        for src in (lines, panel):
            # 「命」與內容被拆成兩行：只在「命、兄弟、夫妻、子女」那張投影片上補救
            lone_ming = "命" in src and any((m := LABEL.match(x)) and m.group(1) == "兄弟" for x in src)
            items: list[list[str]] = []   # [欄位, 值]；文字區裡緊接的無標籤行是上一行的換行
            for l in src:
                m = LABEL.match(l)
                if m:
                    items.append([m.group(1), m.group(2).strip("、·•.")])
                elif src is panel and items and len(l) <= 14 and not re.search(r"[a-zA-Z0-9]", l):
                    items[-1][1] += l.strip("、·•.")
                elif (lone_ming and "、" in l and not stars_in(l, STARS) and len(l) >= 5 and "入十二" not in l
                      and sum(k in l for k in PALACE) < 2):
                    out[cur]["命"].append((sec, l.strip("、·•")))   # 「命」與內容被拆成兩行
            for f, val in items:
                if len(val) >= 2:
                    out[cur][f].append((sec, val))
    return out


def vote(obs: list[tuple[int, str]]) -> tuple[str, int, int]:
    """多數決；同票取較長。回傳 (值, 首次出現秒數, 票數)。"""
    c = collections.Counter(v for _, v in obs)
    best = max(c, key=lambda v: (c[v], len(v)))
    return best, min(s for s, _ in obs), c[best]


# ---------------------------------------------------------------- 逐字稿

def transcript(ep: str) -> list[tuple[int, str]]:
    f = next(TRANS_DIR.glob(f"{ep}_*.txt"))
    rows = []
    for l in f.read_text(encoding="utf-8").splitlines():
        m = re.match(r"\[(\d+):(\d\d)\]\s*(.*)", l)
        if m:
            rows.append((int(m.group(1)) * 60 + int(m.group(2)), norm(m.group(3))))
    return rows


def mmss(sec: int) -> str:
    return f"{sec // 60:02d}:{sec % 60:02d}"


def palace_said(text: str, field: str) -> bool:
    keys = {"命": ["命宮"], "事業": ["事業宮", "官祿宮", "事業"], "六親": ["六親"], "特點": []}.get(field, [field])
    return any(k in text for k in keys)


def align(rows, start: int, end: int, fields: list[str]) -> dict[str, tuple[int, int]]:
    """在 [start-60, end) 的逐字稿裡依序找每個欄位第一次被講到的位置 -> {field: (起始列, 結束列)}。"""
    idx = [i for i, (t, _) in enumerate(rows) if start - 60 <= t < end]
    if not idx:
        return {}
    hits: dict[str, int] = {}
    pos = idx[0]
    for f in fields:
        for i in range(pos, idx[-1] + 1):
            if palace_said(rows[i][1], f):
                hits[f] = i
                pos = i + 1
                break
    order = sorted(hits.items(), key=lambda kv: kv[1])
    spans = {}
    for k, (f, i) in enumerate(order):
        j = order[k + 1][1] if k + 1 < len(order) else min(idx[-1] + 1, i + 40)
        spans[f] = (i, j)
    return spans


# ---------------------------------------------------------------- 條目

EP_TITLE: dict[str, str] = {}


def build_episode(ep: str) -> list[dict]:
    rows = transcript(ep)
    manual = ROOT / "knowledge" / "wu_manual.json"
    man = json.loads(manual.read_text(encoding="utf-8")).get(ep) if manual.exists() else None
    if man:   # 人工謄寫的投影片（OCR 不穩的集數）
        data = {tuple(k.split("+")): {f: [(sec, val)] * 99 for f, (sec, val) in fs.items()} for k, fs in man.items()}
    else:
        data = slides(ep)
    entries = []
    # 依主題首次出現時間排序，主題的時間窗＝本主題首張畫格 ~ 下一主題首張畫格
    firsts = sorted((min(s for obs in fs.values() for s, _ in obs), sub) for sub, fs in data.items() if fs)
    for k, (t0, sub) in enumerate(firsts):
        t1 = firsts[k + 1][0] if k + 1 < len(firsts) else 10 ** 6
        fields = data[sub]
        order = [f for f in ["特點", "命", "兄弟", "夫妻", "子女", "六親", "財帛", "疾厄", "遷移", "交友", "僕役",
                             "事業", "官祿", "田宅", "福德", "父母"] if f in fields]
        spans = align(rows, t0, t1, order)
        for f in order:
            val, sec, votes = vote(fields[f])
            span = spans.get(f)
            t = rows[span[0]][0] if span else sec
            detail = "".join(r[1] + ("" if r[1].endswith(("。", "？", "！")) else "，") for r in rows[span[0]:span[1]]) \
                if span else ""
            src = {"teacher": "吳明光", "video": int(ep), "time": mmss(t)}
            base = {"teacher": "吳明光", "text": [val], "votes": votes, "source": src}
            if detail:
                base["detail"] = detail.rstrip("，") + "。"
            name = "".join(sub)
            if f == "特點":
                entries.append({"id": f"wu.combo_nature.{name}", "type": "combo_nature", "stars": sorted(sub),
                                "field": "特點", **base})
                continue
            palaces = SIX_KIN if f == "六親" else [PALACE[f]]
            for p in palaces:
                if sub[0] in HUA:
                    e = {"id": f"wu.sihua_palace.{name}.{p}", "type": "sihua_palace", "stars": [sub[0]],
                         "star": sub[0], "palace": p}
                elif len(sub) == 2 and all(s in MAIN for s in sub):
                    e = {"id": f"wu.star_palace.{name}.{p}", "type": "star_palace", "stars": sorted(sub),
                         "palace": p, "combo": True}
                else:
                    # 成對講的輔星（文昌文曲、左輔右弼…）：每顆星各掛一條，標題註明原投影片主題
                    for s in sub:
                        entries.append({"id": f"wu.star_palace.{s}.{p}", "type": "star_palace", "stars": [s],
                                        "star": s, "palace": p, "combo": False,
                                        **({"topic": name} if len(sub) > 1 else {}), **base})
                    continue
                if f == "六親":
                    e["topic"] = "六親宮位"
                entries.append({**e, **base})
    return entries


def main(argv: list[str]) -> None:
    eps = argv or sorted(p.name for p in OCR_DIR.iterdir() if p.is_dir())
    entries = []
    for ep in eps:
        es = build_episode(ep)
        print(ep, len(es), "條")
        entries += es
    # 同 id 重複（同一主題在後段複習時又出現）：保留票數高者
    best: dict[str, dict] = {}
    for e in entries:
        if e["id"] not in best or e["votes"] > best[e["id"]]["votes"]:
            best[e["id"]] = e
    # 人工校正（對照影片畫面）
    fixes = ROOT / "knowledge" / "wu_fixes.json"
    if fixes.exists():
        for k, v in json.loads(fixes.read_text(encoding="utf-8")).items():
            if k in best:
                best[k]["text"] = v
                best[k]["proofread"] = True
    entries = sorted(best.values(), key=lambda e: (e["source"]["video"], e["source"]["time"]))
    counts = collections.Counter(e["type"] for e in entries)
    OUT.write_text(json.dumps({"meta": {"teacher": "吳明光", "source": "紫微斗數易學零基礎提高營 影片投影片 OCR＋逐字稿",
                                        "counts": counts}, "entries": entries},
                              ensure_ascii=False, indent=1), encoding="utf-8")
    print("wu.json", len(entries), dict(counts))


if __name__ == "__main__":
    main(sys.argv[1:])
