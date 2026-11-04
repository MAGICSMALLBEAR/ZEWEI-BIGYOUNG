"""知識庫查詢：把命盤的每一宮接上對應的解讀條目。

用法:
    python kb.py 1990-07-12 04:56 男
    python kb.py 1990-07-12 04:56 男 --year 2026
"""
from __future__ import annotations

import argparse
import json
from datetime import datetime
from functools import lru_cache
from pathlib import Path

from ziwei import MAIN_STARS, chart_from_solar

KB_PATH = Path(__file__).resolve().parent.parent / "knowledge" / "base.json"
ZHI = "子丑寅卯辰巳午未申酉戌亥"


@lru_cache(maxsize=1)
def load() -> dict:
    return json.loads(KB_PATH.read_text(encoding="utf-8"))


@lru_cache(maxsize=1)
def _index() -> dict[str, dict]:
    return {e["id"]: e for e in load()["entries"]}


def by_id(entry_id: str) -> dict | None:
    return _index().get(entry_id)


ALIASES = {"交友": "僕役宮", "僕役": "僕役宮"}


def _full(palace: str) -> str:
    """命盤上的宮名（兄弟、夫妻…）補上「宮」；並處理交友／僕役的用詞差異。"""
    if palace in ALIASES:
        return ALIASES[palace]
    return palace if palace.endswith("宮") else palace + "宮"


def star_palace(star: str, palace: str) -> dict | None:
    return by_id(f"star.{star}.{_full(palace)}")


def star_nature(star: str) -> dict | None:
    return by_id(f"nature.{star}")


def palace_meaning(palace: str) -> dict | None:
    return by_id(f"palace.{_full(palace)}")


def sihua(name: str) -> dict | None:
    return by_id(f"sihua.{name}")


SHA_STARS = ["擎羊", "陀羅", "火星", "鈴星"]


def combos_for(stars: list[str], opposite: list[str] | None = None) -> list[dict]:
    """找出符合的雙星組合條目。

    - 同宮組合：宮內兩顆主星與條目星組完全相同
    - 對宮組合：本宮單星 A、對宮為 B（或 B+C），對應「A 獨坐對宮 B」條目
    """
    entries = load()["entries"]
    here = sorted(stars)
    opp = set(opposite or [])
    out = []
    for e in entries:
        if e["type"] != "combo":
            continue
        if e.get("kind") != "opposite":
            if len(here) == 2 and sorted(e["stars"]) == here:
                out.append(e)
        else:
            if len(here) == 1 and e.get("subject") == stars[0] \
                    and set(e.get("partners", [])) == opp and opp:
                out.append(e)
    return sorted(out, key=lambda e: e["source"]["page"])


def stats() -> dict:
    counts: dict[str, int] = {}
    for e in load()["entries"]:
        counts[e["type"]] = counts.get(e["type"], 0) + 1
    return counts


def reading_for_chart(chart) -> list[dict]:
    """每一宮：宮位意義 + 落入主星的「星×宮」與「星性」。依命宮、兄弟…順序輸出。"""
    order = ["命宮", "兄弟", "夫妻", "子女", "財帛", "疾厄",
             "遷移", "交友", "官祿", "田宅", "福德", "父母"]
    by_name = {p.name: p for p in chart.palaces}
    main_at = {p.index: [s for s in p.stars if s in MAIN_STARS]
               for p in chart.palaces}
    out = []
    for name in order:
        p = by_name[name]
        stars = []
        for s in p.stars:
            if s not in MAIN_STARS and s not in SHA_STARS:
                continue
            sp = star_palace(s, name)
            nature = star_nature(s)
            stars.append({
                "star": s,
                "kind": "main" if s in MAIN_STARS else "sha",
                "sihua": p.sihua.get(s),
                "reading": sp["summary"] if sp else None,
                "nature": nature["summary"] if nature else None,
                "tags": sp["tags"] if sp else [],
                "source": sp["source"] if sp else None,
            })
        mains = [s["star"] for s in stars if s["kind"] == "main"]
        opp_idx = (p.index + 6) % 12
        combos = combos_for(mains, main_at[opp_idx]) if mains else []
        pm = palace_meaning(name)
        out.append({
            "palace": name,
            "zhi": p.zhi,
            "gan": p.gan,
            "decade": p.decade,
            "palace_meaning": pm["summary"] if pm else None,
            "stars": stars,
            "combos": [{"title": c["title"], "summary": c["summary"],
                        "notes": c.get("notes", []),
                        "page": c["source"]["page"]} for c in combos],
        })
    return out


def format_reading(chart, year: int | None = None) -> str:
    rows = reading_for_chart(chart)
    lines = [
        f"{chart.birth_solar} {chart.birth_time}　{chart.gender}命　"
        f"{chart.year_gz}年　{chart.bureau}",
        f"命宮 {ZHI[chart.ming_index]}　身宮 {ZHI[chart.shen_index]}",
        "",
    ]
    overlay = None
    if year:
        from periods import overlay as make_overlay
        overlay = make_overlay(chart, year)
        lines.insert(1, f"流年 {year}　{overlay.annual.gz}年　虛歲 {overlay.age}　"
                        f"大限 {overlay.decade.label}")
        lines.insert(2, "")

    for r in rows:
        head = f"{r['palace']}（{r['zhi']}{r['gan']}）"
        if r["decade"]:
            head += f"　大限 {r['decade'][0]}-{r['decade'][1]}"
        if overlay:
            head += f"　流年 {overlay.annual.name_at(ZHI.index(r['zhi']))}"
        lines.append(head)
        if r["palace_meaning"]:
            lines.append(f"  宮位：{r['palace_meaning']}")
        for s in r["stars"]:
            mark = f"（{s['sihua']}）" if s["sihua"] else ""
            tag = "煞星 " if s["kind"] == "sha" else ""
            lines.append(f"  {tag}{s['star']}{mark}：{s['reading']}")
        if r["combos"]:
            c = r["combos"][0]
            more = f"（另有 {len(c['notes'])} 段補充）" if c.get("notes") else ""
            lines.append(f"  組合 {c['title']}{more}：{c['summary']}")
        if not r["stars"]:
            lines.append("  主星：空宮（借對宮看，或輔星主事）")
        lines.append("")
    return "\n".join(lines)


def main() -> None:
    ap = argparse.ArgumentParser(description="紫微斗數解讀（知識庫版）")
    ap.add_argument("date")
    ap.add_argument("time")
    ap.add_argument("gender", choices=["男", "女"])
    ap.add_argument("--year", type=int, help="加入流年／大限宮位")
    args = ap.parse_args()

    dt = datetime.strptime(f"{args.date} {args.time}", "%Y-%m-%d %H:%M")
    chart = chart_from_solar(dt, args.gender)
    print(format_reading(chart, args.year))


if __name__ == "__main__":
    main()
