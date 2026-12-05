"""無障礙靜態檢查（U6）：

  1. App：每個 IconButton 都要有 tooltip（螢幕閱讀器念得出用途、長按有說明）
  2. PWA index.html：按鈕要有文字或 aria-label／title；圖片要有 alt；
     輸入框要有 <label for>、aria-label、包在 <label> 裡或有 placeholder
"""
from __future__ import annotations

import re
import sys
import unittest
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def icon_buttons_without_tooltip() -> list[str]:
    out = []
    for f in sorted((ROOT / 'flutter_app' / 'lib').rglob('*.dart')):
        s = f.read_text(encoding='utf-8')
        for m in re.finditer(r'IconButton(?:\.\w+)?\(', s):
            i, d = m.end(), 1
            while d and i < len(s):
                if s[i] == '(':
                    d += 1
                elif s[i] == ')':
                    d -= 1
                i += 1
            if 'tooltip:' not in s[m.start():i]:
                out.append(f'{f.relative_to(ROOT).as_posix()}:{s[:m.start()].count(chr(10)) + 1}')
    return out


class _Html(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.problems: list[str] = []
        self.label_for: set[str] = set()
        self.inputs: list[tuple[dict, bool, int]] = []
        self.label_depth = 0
        self.button: tuple[dict, int] | None = None
        self.button_text = ''

    def handle_starttag(self, tag, attrs):
        a = {k: (v or '') for k, v in attrs}
        line = self.getpos()[0]
        if tag == 'label':
            self.label_depth += 1
            if a.get('for'):
                self.label_for.add(a['for'])
        elif tag == 'button':
            self.button, self.button_text = (a, line), ''
        elif tag == 'img' and 'alt' not in a:
            self.problems.append(f'index.html:{line} <img> 缺 alt')
        elif tag in ('input', 'select', 'textarea') and a.get('type') not in ('hidden', 'submit', 'button', 'file'):
            self.inputs.append((a, self.label_depth > 0, line))

    def handle_endtag(self, tag):
        if tag == 'label':
            self.label_depth = max(0, self.label_depth - 1)
        elif tag == 'button' and self.button:
            a, line = self.button
            if not self.button_text.strip() and not a.get('aria-label') and not a.get('title'):
                self.problems.append(f'index.html:{line} <button id="{a.get("id", "")}"> 沒有文字也沒有 aria-label／title')
            self.button = None

    def handle_data(self, data):
        if self.button:
            self.button_text += data

    def finish(self) -> list[str]:
        for a, wrapped, line in self.inputs:
            named = wrapped or a.get('aria-label') or a.get('aria-labelledby') or a.get('placeholder') or a.get('title') \
                or (a.get('id') and a['id'] in self.label_for)
            if not named:
                self.problems.append(f'index.html:{line} <input id="{a.get("id", "")}"> 沒有標籤')
        return self.problems


def pwa_problems() -> list[str]:
    p = _Html()
    p.feed((ROOT / 'mobile' / 'index.html').read_text(encoding='utf-8'))
    return p.finish()


class A11yTest(unittest.TestCase):
    def test_app_icon_buttons_have_tooltips(self):
        self.assertEqual(icon_buttons_without_tooltip(), [])

    def test_pwa_controls_are_labelled(self):
        self.assertEqual(pwa_problems(), [])

    def test_pwa_allows_pinch_zoom(self):
        html = (ROOT / 'mobile' / 'index.html').read_text(encoding='utf-8')
        vp = re.search(r'<meta name="viewport" content="([^"]*)"', html)
        self.assertIsNotNone(vp)
        self.assertNotRegex(vp.group(1), r'user-scalable\s*=\s*(no|0)|maximum-scale\s*=\s*1(\.0)?',
                            '不能禁止手勢放大（弱視使用者需要）')


if __name__ == '__main__':
    if hasattr(sys.stdout, 'reconfigure'):
        sys.stdout.reconfigure(encoding='utf-8')
    if '--list' in sys.argv:
        print('\n'.join(icon_buttons_without_tooltip() + pwa_problems()))
        raise SystemExit(0)
    unittest.main()
