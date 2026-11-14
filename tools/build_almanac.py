"""產生農民曆宜忌資料（assets/almanac.json、mobile/almanac.json）。

宜忌表取自 lunar-javascript（6tail，MIT License，https://github.com/6tail/lunar-javascript）
的 LunarUtil.DAY_YI_JI 與 YI_JI：依「月柱干支（以節交接）＋日柱干支」查當日宜、忌，
與一般農民曆（協紀辨方書系統）相同。這裡只把資料以文字方式讀出（不執行套件程式），
簡體名稱用 OpenCC 轉成繁體，查表演算法另在 lib/almanac.dart、mobile/almanac.js 實作。

用法：
  python tools/build_almanac.py [lunar.js 路徑]
沒給路徑時用 npm pack 下載 lunar-javascript 到暫存資料夾。
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
import tarfile
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

try:
    import opencc  # opencc-python-reimplemented

    _s2t = opencc.OpenCC("s2t")
except Exception:  # noqa: BLE001
    _s2t = None

# OpenCC s2t 之後再改成台灣農民曆常見寫法
FIX = {"啓鑽": "啟攢"}
CHARS = str.maketrans({"牀": "床", "啓": "啟", "竈": "灶", "鍼": "針", "僱": "雇"})


def lunar_js(path: str | None) -> str:
    if path:
        return Path(path).read_text(encoding="utf-8")
    tmp = Path(tempfile.mkdtemp())
    subprocess.run(["npm", "pack", "lunar-javascript@1.7.8"], cwd=tmp, check=True, shell=sys.platform == "win32")
    tgz = next(tmp.glob("lunar-javascript-*.tgz"))
    with tarfile.open(tgz) as t:
        return t.extractfile("package/lunar.js").read().decode("utf-8")


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    if _s2t is None:
        sys.exit("需要 OpenCC：pip install opencc-python-reimplemented")
    src = lunar_js(sys.argv[1] if len(sys.argv) > 1 else None)
    # 清單最後一個是 {s.none}（無）
    yi_ji = re.findall(r"'\{([a-z]+\.[A-Za-z]+)\}'", re.search(r"YI_JI:\[(.*?)\]", src, re.S).group(1))
    table = re.search(r"DAY_YI_JI:'([^']*)'", src).group(1)
    chs = src[src.index("'chs': {"): src.index("'en': {")]
    msgs = dict(re.findall(r"'([a-zA-Z]+\.[A-Za-z]+)': '([^']*)'", chs))
    names = []
    for k in yi_ji:
        t = _s2t.convert(msgs[k])
        names.append(FIX.get(t, t).translate(CHARS))
    none = _s2t.convert(msgs["s.none"])
    data = {
        "source": "lunar-javascript 1.7.8 LunarUtil.DAY_YI_JI／YI_JI（6tail，MIT License）；tools/build_almanac.py 轉繁體",
        "none": none,
        "names": names,
        "table": table,
    }
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    for p in (ROOT / "flutter_app/assets/almanac.json", ROOT / "mobile/almanac.json"):
        p.write_text(text, encoding="utf-8")
    print(f"宜忌名稱 {len(names)} 個、對照表 {len(table)} 字元（{len(text.encode()) // 1024} KB）")
    print("、".join(names))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
