"""吳明光第 12–28 節多模型盲讀切塊與機械核對工具。

用法：
  python tools/wu_blind_chunk.py chunk 12 [--chunk-size 40] [--with-frames] [--out out.json]
  python tools/wu_blind_chunk.py verify 12 a.json [b.json ...]
  python tools/wu_blind_chunk.py --self-test
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TRANS_DIR = ROOT / "ocr" / "transcripts" / "吳明光"
OCR_DIR = ROOT / "ocr" / "wu_ocr"
ALLOWED_TAGS = ("口述", "板書", "指代", "推演", "待核")
LINE_RE = re.compile(r"^\[(\d{1,3}):([0-5]\d)\]\s*(.+)$")
PUNCT_RE = re.compile(r"[\s，。！？、：；「」『』（）(),.!?;:'\"\-]+")


def parse_timestamp(ts: str) -> int:
    m = re.fullmatch(r"(\d{1,3}):([0-5]\d)", ts.strip())
    if not m:
        raise ValueError(f"無效時間格式：{ts}")
    return int(m.group(1)) * 60 + int(m.group(2))


def format_timestamp(sec: int) -> str:
    return f"{sec // 60:02d}:{sec % 60:02d}"


def normalize_for_match(text: str) -> str:
    return PUNCT_RE.sub("", text).strip()


def parse_transcript_lines(text: str) -> list[dict]:
    """解析逐字稿 `[MM:SS] 內容` 行。"""
    lines: list[dict] = []
    for idx, raw in enumerate(text.splitlines(), 1):
        m = LINE_RE.match(raw.strip())
        if not m:
            continue
        sec = int(m.group(1)) * 60 + int(m.group(2))
        lines.append({
            "line_no": idx,
            "sec": sec,
            "time": format_timestamp(sec),
            "text": m.group(3).strip(),
        })
    return lines


def load_ocr_slides(ep: int) -> list[dict]:
    ep_dir = OCR_DIR / f"{ep:02d}"
    if not ep_dir.is_dir():
        return []
    slides: list[dict] = []
    for p in sorted(ep_dir.glob("t*.txt")):
        stem = p.stem[1:]
        if not stem.isdigit():
            continue
        txt = p.read_text(encoding="utf-8-sig", errors="replace").strip()
        if not txt:
            continue
        sec = int(stem)
        slides.append({
            "sec": sec,
            "time": format_timestamp(sec),
            "file": p.relative_to(ROOT).as_posix(),
            "text": txt,
        })
    return slides


def find_transcript(ep: int) -> Path:
    matches = sorted(TRANS_DIR.glob(f"{ep:02d}_*.txt"))
    if not matches:
        raise FileNotFoundError(f"找不到影片序號 {ep:02d} 的逐字稿：{TRANS_DIR}")
    return matches[0]


def build_chunks(lines: list[dict], slides: list[dict], chunk_size: int = 40) -> list[dict]:
    if chunk_size <= 0:
        raise ValueError("chunk_size 須為正整數")
    chunks: list[dict] = []
    for k in range(0, len(lines), chunk_size):
        part = lines[k:k + chunk_size]
        start_sec = part[0]["sec"]
        end_sec = part[-1]["sec"]
        matched_slides = [
            s for s in slides
            if start_sec - 15 <= s["sec"] <= end_sec + 5
        ]
        chunks.append({
            "chunk": len(chunks) + 1,
            "start_sec": start_sec,
            "end_sec": end_sec,
            "range": f"{format_timestamp(start_sec)}–{format_timestamp(end_sec)}",
            "lines": part,
            "ocr_slides": matched_slides,
        })
    return chunks


def extract_chunk_frames(ep: int, chunks: list[dict], out_dir: Path) -> None:
    video_dirs = list(ROOT.glob("394*"))
    if not video_dirs or not shutil.which("ffmpeg"):
        return
    videos = sorted(video_dirs[0].glob(f"{ep:02d}_*.mp4"))
    if not videos:
        return
    out_dir.mkdir(parents=True, exist_ok=True)
    src = videos[0]
    for ch in chunks:
        mid = (ch["start_sec"] + ch["end_sec"]) // 2
        dst = out_dir / f"ep{ep:02d}_chunk{ch['chunk']:02d}_{mid:04d}.png"
        subprocess.run(
            ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-ss", str(mid),
             "-i", str(src), "-frames:v", "1", "-vf", "scale=1280:720", str(dst)],
            check=True,
        )
        ch["frame"] = dst.relative_to(ROOT).as_posix()


def verify_single_model(lines: list[dict], notes: list[dict], tolerance_sec: int = 10) -> dict:
    """機械驗證一份盲讀筆記的標籤、時間碼與逐字稿原字引用。"""
    errors: list[str] = []
    warnings: list[str] = []
    pending_times: list[str] = []
    verified_windows: list[int] = []

    for idx, item in enumerate(notes, 1):
        tag = item.get("tag", "")
        ts = item.get("time", "")
        quote = item.get("quote", "")
        if tag not in ALLOWED_TAGS:
            errors.append(f"#{idx}: 非法 tag「{tag}」（允許：{'/'.join(ALLOWED_TAGS)}）")
            continue
        try:
            sec = parse_timestamp(ts)
        except ValueError as exc:
            errors.append(f"#{idx}: {exc}")
            continue
        verified_windows.append(sec // 60)
        if tag == "待核":
            pending_times.append(ts)
        if tag in ("口述", "指代"):
            norm_q = normalize_for_match(quote)
            if len(norm_q) < 4:
                warnings.append(f"#{idx} ({ts}): {tag} 缺少足夠長度的逐字稿引用 quote")
                continue
            win = [l for l in lines if sec - tolerance_sec <= l["sec"] <= sec + tolerance_sec]
            joined = normalize_for_match("".join(l["text"] for l in win))
            if norm_q not in joined:
                errors.append(f"#{idx} ({ts}): 引用「{quote}」不在該時段逐字稿中（±{tolerance_sec}s）")
    return {
        "count": len(notes),
        "errors": errors,
        "warnings": warnings,
        "pending_times": pending_times,
        "windows": sorted(set(verified_windows)),
    }


def compare_models(model_outputs: dict[str, list[dict]]) -> list[dict]:
    """依每分鐘時間窗整理多家模型的覆蓋差異與待核項目。"""
    buckets: dict[int, dict[str, list[dict]]] = {}
    for model, notes in model_outputs.items():
        for item in notes:
            try:
                sec = parse_timestamp(item.get("time", ""))
            except ValueError:
                continue
            win = sec // 60
            buckets.setdefault(win, {}).setdefault(model, []).append(item)

    models = list(model_outputs.keys())
    diffs: list[dict] = []
    for win in sorted(buckets):
        per_model = buckets[win]
        has_pending = any(
            it.get("tag") == "待核"
            for lst in per_model.values() for it in lst
        )
        missing = [m for m in models if m not in per_model]
        if len(models) > 1 and (missing or has_pending):
            diffs.append({
                "minute": f"{win:02d}:00–{win:02d}:59",
                "missing_models": missing,
                "has_pending": has_pending,
                "entries": {m: len(per_model.get(m, [])) for m in models},
            })
        elif len(models) == 1 and has_pending:
            diffs.append({
                "minute": f"{win:02d}:00–{win:02d}:59",
                "missing_models": [],
                "has_pending": True,
                "entries": {models[0]: len(per_model[models[0]])},
            })
    return diffs


def run_self_test() -> int:
    sample = (
        "[00:05] 各位同學大家好 我是明光老師\n"
        "[01:48] 主星組合不能單獨定吉凶 還要合看輔星四化與運限\n"
        "[07:24] 天機巨門坐命宮 要看右弼和擎羊\n"
    )
    lines = parse_transcript_lines(sample)
    assert len(lines) == 3 and lines[1]["sec"] == 108
    chunks = build_chunks(lines, [{"sec": 108, "time": "01:48", "file": "ocr/wu_ocr/12/t00108.txt", "text": "一、本命盤"}], chunk_size=2)
    assert len(chunks) == 2 and len(chunks[0]["ocr_slides"]) == 1

    good_a = [{"chunk": 1, "time": "01:48", "tag": "口述", "quote": "主星組合不能單獨定吉凶", "note": "合看四化"}]
    bad_b = [
        {"chunk": 1, "time": "01:48", "tag": "口述", "quote": "並無此句", "note": "幻覺"},
        {"chunk": 2, "time": "07:24", "tag": "待核", "quote": "天機巨門坐命宮", "note": "確認盤面"},
    ]
    ra = verify_single_model(lines, good_a)
    rb = verify_single_model(lines, bad_b)
    assert not ra["errors"], ra
    assert len(rb["errors"]) == 1 and rb["pending_times"] == ["07:24"], rb
    diffs = compare_models({"A": good_a, "B": bad_b})
    assert len(diffs) == 1 and diffs[0]["has_pending"] and diffs[0]["missing_models"] == ["A"], diffs

    # 真實逐字稿第 12 集抽驗（若在專案中執行）
    if TRANS_DIR.is_dir():
        real_lines = parse_transcript_lines(find_transcript(12).read_text(encoding="utf-8-sig"))
        real_slides = load_ocr_slides(12)
        real_chunks = build_chunks(real_lines, real_slides, chunk_size=40)
        assert len(real_lines) > 50 and len(real_chunks) >= 2
    print("PASS wu_blind_chunk self-test")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="吳明光課程多模型盲讀切塊與機械核對工具")
    ap.add_argument("--self-test", action="store_true", help="執行內建單元自我測試")
    sub = ap.add_subparsers(dest="cmd")

    p_chunk = sub.add_parser("chunk", help="把指定影片序號切塊並配對 OCR 影格")
    p_chunk.add_argument("ep", type=int, help="影片序號（12..14, 16..29）")
    p_chunk.add_argument("--chunk-size", type=int, default=40)
    p_chunk.add_argument("--with-frames", action="store_true")
    p_chunk.add_argument("--out", type=Path, default=None)

    p_ver = sub.add_parser("verify", help="機械核對多家模型輸出的盲讀筆記 JSON")
    p_ver.add_argument("ep", type=int)
    p_ver.add_argument("files", nargs="+", type=Path)

    args = ap.parse_args()
    if args.self_test:
        return run_self_test()
    if args.cmd == "chunk":
        tr_path = find_transcript(args.ep)
        lines = parse_transcript_lines(tr_path.read_text(encoding="utf-8-sig"))
        slides = load_ocr_slides(args.ep)
        chunks = build_chunks(lines, slides, chunk_size=args.chunk_size)
        if args.with_frames:
            extract_chunk_frames(args.ep, chunks, ROOT / "docs" / f"wu_chunk_frames_{args.ep:02d}")
        payload = {"video": args.ep, "transcript": tr_path.relative_to(ROOT).as_posix(),
                   "line_count": len(lines), "chunk_count": len(chunks), "chunks": chunks}
        text = json.dumps(payload, ensure_ascii=False, indent=2) + "\n"
        if args.out:
            args.out.parent.mkdir(parents=True, exist_ok=True)
            args.out.write_text(text, encoding="utf-8")
            print(f"Wrote {len(chunks)} chunks ({len(lines)} lines) -> {args.out}")
        else:
            print(text)
        return 0
    if args.cmd == "verify":
        lines = parse_transcript_lines(find_transcript(args.ep).read_text(encoding="utf-8-sig"))
        loaded: dict[str, list[dict]] = {}
        has_err = False
        for f in args.files:
            notes = json.loads(f.read_text(encoding="utf-8"))
            loaded[f.stem] = notes
            res = verify_single_model(lines, notes)
            print(f"[{f.name}] 條數={res['count']}  錯誤={len(res['errors'])}  警告={len(res['warnings'])}  待核={len(res['pending_times'])}")
            for e in res["errors"]:
                has_err = True
                print("  ERR ", e)
            for w in res["warnings"]:
                print("  WARN", w)
        diffs = compare_models(loaded)
        print(f"\n需人工覆聽時間窗：{len(diffs)} 個")
        for d in diffs:
            print(" ", d)
        return 1 if has_err else 0
    ap.print_help()
    return 1


if __name__ == "__main__":
    sys.exit(main())
