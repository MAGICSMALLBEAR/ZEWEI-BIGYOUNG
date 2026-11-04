"""把命盤畫成傳統十二宮方格圖（PNG）。"""
from __future__ import annotations

import os
from datetime import datetime

from PIL import Image, ImageDraw, ImageFont

from ziwei import MAIN_STARS, Chart, chart_from_solar

FONT_PATH = r"C:\Windows\Fonts\msjh.ttc"
FONT_BOLD = r"C:\Windows\Fonts\msjhbd.ttc"

# 十二宮在 4x4 方格中的位置（傳統排法）
GRID_POS = {
    5: (0, 0), 6: (1, 0), 7: (2, 0), 8: (3, 0),      # 巳 午 未 申
    4: (0, 1), 9: (3, 1),                             # 辰       酉
    3: (0, 2), 10: (3, 2),                            # 卯       戌
    2: (0, 3), 1: (1, 3), 0: (2, 3), 11: (3, 3),      # 寅 丑 子 亥
}

CN_NUM = "〇一二三四五六七八九十"
MONTH_CN = ["正", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二"]
DAY_CN = (["初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十"]
          + ["十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十"]
          + ["廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"])

SIHUA_COLOR = {"祿": "#0a7d32", "權": "#14508c", "科": "#6b3fa0", "忌": "#b3121b"}

SIZE = 1320
MARGIN = 20
CELL = (SIZE - 2 * MARGIN) // 4


def _font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT_BOLD if bold else FONT_PATH, size)


def _text(d: ImageDraw.ImageDraw, xy, s: str, font, fill="#111111", anchor="mm") -> None:
    d.text(xy, s, font=font, fill=fill, anchor=anchor)


def lunar_label(chart: Chart) -> str:
    l = chart.lunar
    return (f"{l.year}年{'閏' if l.is_leap else ''}{MONTH_CN[l.month - 1]}月"
            f"{DAY_CN[l.day - 1]}")


def render(chart: Chart, name: str = "") -> Image.Image:
    img = Image.new("RGB", (SIZE, SIZE), "white")
    d = ImageDraw.Draw(img)

    for r in range(4):
        for c in range(4):
            x0, y0 = MARGIN + c * CELL, MARGIN + r * CELL
            d.rectangle([x0, y0, x0 + CELL, y0 + CELL], outline="#333333", width=2)

    # 中央資訊區（白底覆蓋格線）
    cx0, cy0 = MARGIN + CELL, MARGIN + CELL
    cx1, cy1 = cx0 + 2 * CELL, cy0 + 2 * CELL
    d.rectangle([cx0, cy0, cx1, cy1], fill="white", outline="#333333", width=2)

    _text(d, ((cx0 + cx1) / 2, cy0 + 62), name or "紫微斗數命盤", _font(34, bold=True))
    _text(d, ((cx0 + cx1) / 2, cy0 + 108),
          f"{chart.year_gz}年　{chart.gender}命　{chart.bureau}", _font(24), "#444444")

    rows = [
        ("西曆", f"{chart.birth_solar.isoformat()}　{chart.birth_time}"),
        ("農曆", lunar_label(chart)),
        ("時辰", "子丑寅卯辰巳午未申酉戌亥"[chart.hour_zhi] + "時"),
        ("命宮", "子丑寅卯辰巳午未申酉戌亥"[chart.ming_index] + "宮"),
        ("身宮", "子丑寅卯辰巳午未申酉戌亥"[chart.shen_index] + "宮"),
        ("大限", ("順行" if chart.dayun_direction > 0 else "逆行")
         + f"　起運 {chart.bureau[1]} 歲"),
    ]
    y = cy0 + 190
    label_x, value_x = cx0 + 150, cx0 + 210
    for label, value in rows:
        _text(d, (label_x, y), label, _font(21), "#888888", anchor="rm")
        _text(d, (value_x, y), value, _font(25), anchor="lm")
        y += 62

    f_name = _font(29, bold=True)
    f_main = _font(30, bold=True)
    f_aux = _font(22)
    f_small = _font(18)

    for p in chart.palaces:
        c, r = GRID_POS[p.index]
        x0, y0 = MARGIN + c * CELL, MARGIN + r * CELL
        x1, y1 = x0 + CELL, y0 + CELL

        name_s = p.name + ("・身" if p.index == chart.shen_index else "")
        _text(d, (x1 - 14, y0 + 28), name_s, f_name, anchor="rm")
        _text(d, (x1 - 14, y1 - 22), p.gan + p.zhi, f_small, "#666666", anchor="rm")
        if p.decade:
            _text(d, (x0 + 12, y0 + 24), f"{p.decade[0]}-{p.decade[1]}",
                  f_small, "#888888", anchor="lm")

        mains = [s for s in p.stars if s in MAIN_STARS]
        auxes = [s for s in p.stars if s not in MAIN_STARS]

        yy = y0 + 84
        for s in mains:
            mark = p.sihua.get(s)
            text = s + (f"（{mark}）" if mark else "")
            color = SIHUA_COLOR.get(mark, "#111111")
            _text(d, ((x0 + x1) / 2, yy), text, f_main, color)
            b = p.brightness.get(s)
            if b:
                w = d.textlength(text, font=f_main)
                _text(d, ((x0 + x1) / 2 + w / 2 + 4, yy + 4), b, f_aux, "#8a8378", anchor="lm")
            yy += 44

        yy += 6
        for i, s in enumerate(auxes):
            mark = p.sihua.get(s)
            text = s + (f"({mark})" if mark else "")
            color = SIHUA_COLOR.get(mark, "#333333")
            col, row = i % 2, i // 2
            _text(d, ((x0 + x1) / 2 + (-62 if col == 0 else 62), yy + row * 30),
                  text, f_aux, color)

    return img


def main() -> None:
    out = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "docs"))
    os.makedirs(out, exist_ok=True)
    cases = [
        (datetime(1990, 7, 12, 4, 56), "男", "sample_1990.png", "範例命盤"),
        (datetime(1985, 3, 8, 14, 20), "女", "sample_1985.png", "範例命盤"),
    ]
    for dt, gender, fname, title in cases:
        chart = chart_from_solar(dt, gender)
        path = os.path.join(out, fname)
        render(chart, title).save(path)
        print(path)


if __name__ == "__main__":
    main()
