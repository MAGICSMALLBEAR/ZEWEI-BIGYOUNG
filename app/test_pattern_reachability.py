"""《紫微斗數全書》四張格表 49 條規則幾何可達性、天文幾何不變量與雙向原文溯源測試。"""
from __future__ import annotations

import json
import sys
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))

import patterns as pat  # noqa: E402
import ziwei as zw  # noqa: E402


def _star_palace(chart: zw.Chart, star: str) -> int:
    for p in chart.palaces:
        if star in p.stars:
            return p.index
    raise AssertionError(f"盤中找不到星曜 {star}")


def _overlay_board(chart: zw.Chart, extra_stems: tuple[int, ...]) -> list[list[str]]:
    board = [list(col) for col in pat.board_of(chart, include_borrowed=True)]
    marks = ("祿", "權", "科", "忌")
    pos = {s: p.index for p in chart.palaces for s in p.stars}
    for st in extra_stems:
        q = zw.sihua_quad(st)
        for star, mark in zip(q, marks):
            if star in pos:
                idx = pos[star]
                board[idx].extend([f"化{mark}", f"{star}化{mark}"])
    return board


def main() -> None:
    enc = json.loads((ROOT / "knowledge" / "classical_encyclopedia.json").read_text(encoding="utf-8"))
    texts = json.loads((ROOT / "knowledge" / "classical_texts.json").read_text(encoding="utf-8"))
    base = pat.load_patterns()

    # 1. 四張格表 49 條編號完整性＋6 條幾何無解無死規則
    expected_tables = {
        "定富局": list(range(1, 7)),
        "定貴局": list(range(1, 28)),
        "定貧賤局": list(range(1, 9)),
        "定雜局": list(range(1, 9)),
    }
    got_tables: dict[str, list[int]] = {k: [] for k in expected_tables}
    unreachable_ids: list[str] = []
    for p in enc["patterns"]:
        ct = p.get("classicTable")
        if not ct:
            continue
        got_tables[ct["table"]].append(ct["no"])
        if ct["strictStatus"] == "unreachable":
            unreachable_ids.append(p["id"])
            assert ct.get("geometryWhy"), f"{p['id']} 缺少 geometryWhy"
            if p["id"] != "cai_yin_jia_yin":
                assert not p.get("rule") and not p.get("patternId"), f"幾何無解格 {p['id']} 不應附帶死規則"

    for tbl, expected_nos in expected_tables.items():
        assert sorted(got_tables[tbl]) == expected_nos, f"{tbl} 編號不完整：{got_tables[tbl]}"
    assert len(unreachable_ids) == 6, f"應有 6 條幾何無解證成，實際 {len(unreachable_ids)}: {unreachable_ids}"

    # 2. 古籍原文庫 3 書 39 段＋100% 雙向溯源一致性
    assert len(texts["books"]) == 3
    para_map: dict[str, dict] = {}
    for b in texts["books"]:
        for c in b["chapters"]:
            for p in c["paragraphs"]:
                para_map[p["id"]] = p
    assert len(para_map) == 39, f"古籍原文應為 39 段，實際 {len(para_map)}"

    pat_ids = {p["id"] for p in enc["patterns"]}
    assert len(pat_ids) == 114, f"classical_encyclopedia 應為 114 格，實際 {len(pat_ids)}"
    for p in enc["patterns"]:
        sref = p.get("sourceRef")
        assert sref in para_map, f"{p['id']} 的 sourceRef={sref!r} 不存在"
        assert p["id"] in para_map[sref]["patternIds"], f"{sref} 的 patternIds 缺少 {p['id']}"
    for pid_para, para in para_map.items():
        for ref_pat in para.get("patternIds", []):
            assert ref_pat in pat_ids, f"{pid_para} 的 patternIds 參照未知格局 {ref_pat}"

    # 3. 天文幾何 7 大不變量＋全規則可達性測試（涵蓋所有年干、年支、月份、時辰與男女）
    seen_base: set[str] = set()
    base_hit_by_id: dict[str, int] = {p["id"]: 0 for p in base["patterns"]}

    synth_patterns = []
    base_map = {p["id"]: p for p in base["patterns"]}
    classical_target_ids: set[str] = set()
    for cp in enc["patterns"]:
        ct = cp.get("classicTable")
        if ct and ct.get("unit") == "運限":
            continue
        r = None
        if cp.get("patternId") and cp["patternId"] in base_map:
            r = {**base_map[cp["patternId"]], "id": cp["id"], "name": cp["name"], "kind": cp["kind"], "reading": cp["plain"]}
        elif cp.get("rule"):
            r = {**cp["rule"], "id": cp["id"], "name": cp["name"], "kind": cp["kind"], "reading": cp["plain"], "source": {"teacher": "古書格局"}}
        if r is not None:
            synth_patterns.append(r)
            classical_target_ids.add(cp["id"])
    synth_dataset = {"groups": base["groups"], "patterns": synth_patterns}
    classical_hit_by_id: dict[str, int] = {pid: 0 for pid in classical_target_ids}

    mu_ku = {zw.CHOU, zw.CHEN, zw.WEI, zw.XU}
    total_charts = 0
    for y in range(1984, 1996):  # 涵蓋 12 地支與 10 天干
        for m in range(1, 13):
            for hz_idx in range(12):
                h = (hz_idx * 2) % 24
                gender = "男" if (y + m + hz_idx) % 2 == 0 else "女"
                ch = zw.chart_from_solar(datetime(y, m, 15, h, 30), gender)
                total_charts += 1

                # 天文幾何不變量 1-7
                ziwei_i = ch.ziwei_index
                tianfu_i = _star_palace(ch, "天府")
                qisha_i = _star_palace(ch, "七殺")
                wuqu_i = _star_palace(ch, "武曲")
                taiyang_i = _star_palace(ch, "太陽")
                taiyin_i = _star_palace(ch, "太陰")
                zuofu_i = _star_palace(ch, "左輔")
                youbi_i = _star_palace(ch, "右弼")
                wc_i = _star_palace(ch, "文昌")
                wq_i = _star_palace(ch, "文曲")
                lc_i = _star_palace(ch, "祿存")
                qy_i = _star_palace(ch, "擎羊")
                tl_i = _star_palace(ch, "陀羅")

                # 1. 紫微天府沿寅申軸鏡像；紫微在午時天府在戌、七殺在辰、武曲在寅
                assert (ziwei_i + tianfu_i) % 12 == 4
                if ziwei_i == zw.WU:
                    assert (tianfu_i, qisha_i, wuqu_i) == (zw.XU, zw.CHEN, zw.YIN)
                # 2. 太陽與太陰對稱：(日 + 月) % 12 == 2；僅丑未同宮；太陽在午太陰必在申
                assert (taiyang_i + taiyin_i) % 12 == 2
                assert (taiyang_i == taiyin_i) == (taiyang_i in {zw.CHOU, zw.WEI})
                if taiyang_i == zw.WU:
                    assert taiyin_i == zw.SHEN
                # 3. 左輔右弼對稱
                assert (zuofu_i + youbi_i) % 12 == 2
                # 4. 文昌文曲對稱；卯酉同宮於未丑、子午對沖於辰戌
                assert (wc_i + wq_i) % 12 == 2
                # 5. 祿存永不入四墓庫，擎羊陀羅必夾祿存
                assert lc_i not in mu_ku
                assert qy_i == (lc_i + 1) % 12 and tl_i == (lc_i - 1) % 12
                # 6. 命身同宮僅於子午時
                assert (ch.ming_index == ch.shen_index) == (ch.hour_zhi in {zw.ZI, zw.WU})
                # 7. 生年四化各僅落一顆星（本命不自帶雙化忌）
                marks = [mk for p in ch.palaces for mk in p.sihua.values()]
                assert len(marks) == 4 and set(marks) == {"祿", "權", "科", "忌"}

                # 本命盤（直接＋借星）
                for hit in pat.find_patterns(ch, data=base, include_borrowed=True):
                    base_hit_by_id[hit["id"]] += 1
                    seen_base.add(hit["id"])
                for hit in pat.find_patterns(ch, data=synth_dataset, include_borrowed=True):
                    classical_hit_by_id[hit["id"]] += 1

    # 補測疊加運限化忌（大限＋流年兩層，供「雙忌夾」「雙忌夾忌」驗證無死規則）
    for dt_s in [
        datetime(1990, 7, 12, 4, 56),
        datetime(1985, 2, 19, 23, 15),
        datetime(1978, 11, 8, 14, 10),
    ]:
        ch = zw.chart_from_solar(dt_s, "男")
        for s1 in range(10):
            for s2 in range(s1, 10):
                ov_board = _overlay_board(ch, (s1, s2))
                for hit in pat.find_patterns(ch, board=ov_board, data=base, include_borrowed=True):
                    base_hit_by_id[hit["id"]] += 1
                    seen_base.add(hit["id"])
                for hit in pat.find_patterns(ch, board=ov_board, data=synth_dataset, include_borrowed=True):
                    classical_hit_by_id[hit["id"]] += 1

    dead_base = [pid for pid, c in base_hit_by_id.items() if c == 0]
    dead_classical = [pid for pid, c in classical_hit_by_id.items() if c == 0]
    assert not dead_base, f"patterns.json 發現無法觸發規則：{dead_base}"
    assert not dead_classical, f"classical_encyclopedia.json 發現無法觸發規則：{dead_classical}"

    print(
        f"PASS test_pattern_reachability.py: {total_charts} charts, "
        f"{len(base_hit_by_id)} base rules, {len(classical_hit_by_id)} classical rules, "
        f"49 table entries (6 geometry-proven unreachable), 3 books/39 paragraphs OK"
    )


if __name__ == "__main__":
    main()
