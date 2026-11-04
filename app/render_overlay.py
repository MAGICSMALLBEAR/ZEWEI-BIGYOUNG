"""三盤疊宮圖：同一張十二宮方格，同時標示本命／大限／流年（＋小限）宮位。"""
from __future__ import annotations

import os
from datetime import datetime

from PIL import Image, ImageDraw

from periods import Overlay, overlay
from render_chart import (CELL, CN_NUM, GRID_POS, MARGIN, SIZE, SIHUA_COLOR,
                          _font, _text, lunar_label)
from ziwei import MAIN_STARS, chart_from_solar

C_NATAL = "#111111"
C_DECADE = "#14508c"
C_ANNUAL = "#b3121b"
C_SMALL = "#7a7a7a"


def render_overlay(ov: Overlay, name: str = "") -> Image.Image:
    chart = ov.natal
    img = Image.new("RGB", (SIZE, SIZE), "white")
    d = ImageDraw.Draw(img)

    for r in range(4):
        for c in range(4):
            x0, y0 = MARGIN + c * CELL, MARGIN + r * CELL
            d.rectangle([x0, y0, x0 + CELL, y0 + CELL], outline="#333333", width=2)

    cx0, cy0 = MARGIN + CELL, MARGIN + CELL
    cx1, cy1 = cx0 + 2 * CELL, cy0 + 2 * CELL
    d.rectangle([cx0, cy0, cx1, cy1], fill="white", outline="#333333", width=2)

    _text(d, ((cx0 + cx1) / 2, cy0 + 56), name or "紫微斗數命盤", _font(32, bold=True))
    _text(d, ((cx0 + cx1) / 2, cy0 + 98),
          f"{chart.year_gz}年　{chart.gender}命　{chart.bureau}", _font(23), "#444444")

    rows = [
        ("西曆", f"{chart.birth_solar.isoformat()}　{chart.birth_time}"),
        ("農曆", lunar_label(chart)),
        ("", ""),
        ("流年", f"{ov.year}　{ov.annual.gz}年　虛歲 {ov.age}"),
        ("大限", f"{ov.decade.label}　{ov.decade.gz}宮"),
        ("命宮", f"流年 {_zhi(ov.annual.ming_index)}　小限 {_zhi(ov.small.ming_index)}"),
        ("斗君", f"{_zhi(ov.doujun_index)}　（流年正月 {_zhi(ov.months[1])}）"),
    ]

    y = cy0 + 156
    label_x, value_x = cx0 + 150, cx0 + 210
    for label, value in rows:
        if not label:
            y += 16
            continue
        _text(d, (label_x, y), label, _font(20), "#888888", anchor="rm")
        _text(d, (value_x, y), value, _font(23), anchor="lm")
        y += 52

    f_natal = _font(27, bold=True)
    f_period = _font(19)
    f_main = _font(27, bold=True)
    f_aux = _font(21)
    f_small = _font(17)

    for p in chart.palaces:
        c, r = GRID_POS[p.index]
        x0, y0 = MARGIN + c * CELL, MARGIN + r * CELL
        x1, y1 = x0 + CELL, y0 + CELL

        _text(d, (x1 - 12, y0 + 26), p.name + ("・身" if p.index == chart.shen_index else ""),
              f_natal, C_NATAL, anchor="rm")
        if p.decade:
            _text(d, (x0 + 10, y0 + 22), f"{p.decade[0]}-{p.decade[1]}",
                  f_small, "#999999", anchor="lm")

        # 大限／流年宮名
        _text(d, (x1 - 12, y0 + 56),
              "大限 " + ov.decade.name_at(p.index), f_period, C_DECADE, anchor="rm")
        _text(d, (x1 - 12, y0 + 82),
              "流年 " + ov.annual.name_at(p.index), f_period, C_ANNUAL, anchor="rm")

        mains = [s for s in p.stars if s in MAIN_STARS]
        auxes = [s for s in p.stars if s not in MAIN_STARS]

        yy = y0 + 130
        for s in mains:
            mark = p.sihua.get(s)
            flow = ov.annual.sihua.get(s)
            text = s
            if mark:
                text += f"（{mark}）"
            if flow:
                text += f"〔流{flow}〕"
            color = SIHUA_COLOR.get(mark) or SIHUA_COLOR.get(flow, C_NATAL)
            _text(d, ((x0 + x1) / 2, yy), text, f_main, color)
            yy += 40

        yy += 4
        for i, s in enumerate(auxes):
            mark = p.sihua.get(s)
            flow = ov.annual.sihua.get(s)
            text = s + (f"({mark})" if mark else "") + (f"[{flow}]" if flow else "")
            color = SIHUA_COLOR.get(mark) or SIHUA_COLOR.get(flow, "#333333")
            col, row = i % 2, i // 2
            _text(d, ((x0 + x1) / 2 + (-62 if col == 0 else 62), yy + row * 28),
                  text, f_aux, color)

        _text(d, (x0 + 10, y1 - 20), "小限 " + ov.small.name_at(p.index),
              f_small, C_SMALL, anchor="lm")
        _text(d, (x1 - 12, y1 - 20), p.gan + p.zhi, f_small, "#666666", anchor="rm")
        if p.index == ov.doujun_index:
            _text(d, (x0 + 10, y0 + 52), "斗君", f_period, "#b36b00", anchor="lm")

    return img


def _zhi(i: int) -> str:
    return "子丑寅卯辰巳午未申酉戌亥"[i]


def main() -> None:
    out = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "docs"))
    os.makedirs(out, exist_ok=True)
    chart = chart_from_solar(datetime(1990, 7, 12, 4, 56), "男")
    ov = overlay(chart, 2026)
    path = os.path.join(out, "overlay_2026.png")
    render_overlay(ov, "三盤疊宮").save(path)
    print(ov.describe())
    print("\n圖：", path)


if __name__ == "__main__":
    main()
