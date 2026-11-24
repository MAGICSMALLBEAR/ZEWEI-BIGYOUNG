"""功能選單一致性：App（flutter_app/lib/layout_ui.dart）與 PWA（mobile/app.js）。

  1. 五個分組順序相同；每組功能的名稱、分段與順序相同（只有一端才有的功能列在例外清單）
  2. 例外清單必須與實際只出現在一端的功能完全一致，避免例外清單過期
  3. 「找功能」口語別名兩端相同，且每個功能都有別名、沒有已不存在的功能
  4. 同一分組內分段連續、名稱不重複
  5. Flutter 測試輔助 ui_helpers.dart 的功能→分組對照與 App 選單一致
"""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FAILS: list[str] = []

# 只有一端才有的功能（理由見右側）
APP_ONLY = {
    '儲存命盤': 'PWA 在生辰表單旁儲存',
    'App 啟動鎖與隱私': '原生 PIN／生物辨識',
    '隱私遮罩': 'PWA 在分享與報告各自勾選',
    '切換深淺色': 'PWA 在顯示設定',
}
PWA_ONLY = {
    '流月・流日・流時': 'App 用運限列分頁',
    '命盤庫批次管理': 'App 在命盤庫內多選',
}


def check(cond: bool, msg: str) -> None:
    if not cond:
        FAILS.append(msg)


def base(label: str) -> str:
    return re.sub(r'（[^）]*）$', '', label).strip()


# ---------------------------------------------------------------- Dart 解析
def dart_args(src: str, start: int) -> tuple[list[str], int]:
    """從 '(' 之後讀到對應的 ')'，回傳頂層各參數原文（會處理字串與 ${} 內嵌）。"""
    args, buf, depth, i = [], [], 0, start
    while i < len(src):
        c = src[i]
        if c in "'\"":
            j = skip_string(src, i)
            buf.append(src[i:j]); i = j; continue
        if c in '([{':
            depth += 1
        elif c in ')]}':
            if depth == 0:
                args.append(''.join(buf).strip())
                return [a for a in args if a], i + 1
            depth -= 1
        elif c == ',' and depth == 0:
            args.append(''.join(buf).strip()); buf = []; i += 1; continue
        buf.append(c); i += 1
    raise ValueError('括號不成對')


def skip_string(src: str, i: int) -> int:
    q = src[i]; i += 1
    while src[i] != q:
        if src[i] == '\\':
            i += 2; continue
        if src[i] == '$' and src[i + 1] == '{':
            i += 2; depth = 1
            while depth:
                if src[i] in "'\"":
                    i = skip_string(src, i); continue
                depth += {'{': 1, '}': -1}.get(src[i], 0); i += 1
            continue
        i += 1
    return i + 1


def first_literal(arg: str) -> str | None:
    m = re.search(r"'([^']*)'", arg)
    return m.group(1) if m else None


def parse_dart() -> list[tuple[str, list[tuple[str, str | None]]]]:
    src = (ROOT / 'flutter_app/lib/layout_ui.dart').read_text(encoding='utf-8')
    a = src.index('List<_ToolGroup> _toolGroups(Kb kb) {')
    b = src.index('\n    ];\n  }', a)
    body = src[a:b]
    consts = dict(re.findall(r"(\w+) = '([^']*)'", body.split('return [')[0]))
    groups: list[tuple[str, list[tuple[str, str | None]]]] = []
    for m in re.finditer(r"_ToolGroup\('([^']+)'|_ToolItem\(", body):
        if m.group(1):
            groups.append((m.group(1), [])); continue
        args, _ = dart_args(body, m.end())
        label = next(first_literal(x) for x in args if first_literal(x) is not None)
        section = None
        for x in args:
            sm = re.match(r'section:\s*(.+)$', x, re.S)
            if sm:
                v = sm.group(1).strip()
                section = v[1:-1] if v.startswith("'") else consts[v]
        groups[-1][1].append((base(label), section))
    return groups


def parse_js() -> list[tuple[str, list[tuple[str, str | None]]]]:
    src = (ROOT / 'mobile/app.js').read_text(encoding='utf-8')
    a = src.index('const TOOL_GROUPS = [')
    b = src.index('\n  ];\n', a)
    groups: list[tuple[str, list[tuple[str, str | None]]]] = []
    for line in src[a:b].split('\n'):
        g = re.match(r"\s*\['([^']+)', '[^']*', \[", line)
        if g:
            groups.append((g.group(1), []))
        for r in re.finditer(r"\['(\w+)', '([^']*)', '([^']*)'(?:, '([^']*)')?\]", line):
            groups[-1][1].append((base(r.group(2)), r.group(4)))
    return groups


def keywords(path: str, start: str) -> dict[str, str]:
    src = (ROOT / path).read_text(encoding='utf-8')
    a = src.index(start)
    b = src.index('};', a)
    return dict(re.findall(r"'([^']+)': '([^']*)',", src[a:b]))


app, pwa = parse_dart(), parse_js()
check([g for g, _ in app] == [g for g, _ in pwa], f'分組不同：App {[g for g, _ in app]} / PWA {[g for g, _ in pwa]}')

app_labels = {l for _, items in app for l, _ in items}
pwa_labels = {l for _, items in pwa for l, _ in items}
check(app_labels - pwa_labels == set(APP_ONLY), f'只在 App 的功能與例外清單不符：{sorted(app_labels - pwa_labels)}')
check(pwa_labels - app_labels == set(PWA_ONLY), f'只在 PWA 的功能與例外清單不符：{sorted(pwa_labels - app_labels)}')

for (g, ai), (_, pi) in zip(app, pwa):
    a2 = [x for x in ai if x[0] not in APP_ONLY]
    p2 = [x for x in pi if x[0] not in PWA_ONLY]
    if a2 != p2:
        for k, (x, y) in enumerate(zip(a2 + [None] * len(p2), p2 + [None] * len(a2))):
            if x != y:
                FAILS.append(f'「{g}」第 {k + 1} 項不同：App {x} / PWA {y}')
                break
    for side, items in (('App', ai), ('PWA', pi)):
        labels = [l for l, _ in items]
        check(len(labels) == len(set(labels)), f'{side}「{g}」有重複名稱')
        seen, prev = set(), object()
        for _, s in items:
            if s != prev:
                check(s not in seen, f'{side}「{g}」分段「{s}」不連續')
                seen.add(s); prev = s

kd = keywords('flutter_app/lib/tool_menu.dart', 'const toolKeywords')
kj = keywords('mobile/app.js', 'const TOOL_KEYWORDS')
check(kd == kj, f'找功能別名兩端不同：{sorted(set(kd.items()) ^ set(kj.items()))[:6]}')
everything = app_labels | pwa_labels
check(everything <= set(kd), f'這些功能沒有別名：{sorted(everything - set(kd))}')
check(set(kd) <= everything, f'別名指向已不存在的功能：{sorted(set(kd) - everything)}')

helper = (ROOT / 'flutter_app/test/ui_helpers.dart').read_text(encoding='utf-8')
hmap = dict(re.findall(r"^\s*'([^']+)': '([^']+)',", helper.split('const toolGroup = {')[1].split('};')[0], re.M))
app_group = {l: g for g, items in app for l, _ in items}
for label, g in hmap.items():
    check(app_group.get(base(label)) == g, f'ui_helpers.dart：「{label}」標在「{g}」，App 選單是「{app_group.get(base(label))}」')

total = sum(len(i) for _, i in app)
print(f"{'PASS' if not FAILS else 'FAIL'}  {len(FAILS)} problems / App {total} 項、PWA {sum(len(i) for _, i in pwa)} 項選單")
for f in FAILS:
    print(' -', f)
