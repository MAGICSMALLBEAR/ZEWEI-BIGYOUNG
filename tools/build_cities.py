"""產生離線城市表（約 2,000 個）：經度＋IANA 時區＋中文名與英文名。

資料來源：
  - GeoNames cities15000（人口 1.5 萬以上城市；CC BY 4.0，https://www.geonames.org/）
    經緯度、IANA 時區、人口、國家代碼
  - GeoNames 別名中的漢字名（Wikidata 沒有時才用）
  - Wikidata（CC0）：以 GeoNames ID（P1566）查城市與國家的繁體中文名稱
    取 zh-tw → zh-hant → zh-hk → zh → zh-hans 第一個有的；簡體用 OpenCC 轉繁體（台灣用字）

挑選：台灣、香港、澳門全部；各國首都；其餘依人口由大到小補到 2,000 個。
與內建的 35 個出生地（extra.dart places）同名的台灣城市仍會收錄，但 App／PWA 會優先用內建那筆
（內建的台灣地點有 1946 年前 UTC+9 與歷年日光節約的特別處理）。

輸出（兩份內容相同）：
  flutter_app/assets/cities.json、mobile/cities.json
  {"source": …, "zones": [IANA 時區…], "cities": [[中文名, 英文名, 國家中文, 經度×100, 時區序, 國家代碼], …]}

用法：
  python tools/build_cities.py [cities15000.txt 路徑]
沒給路徑時會下載到暫存資料夾。需要網路（GeoNames、Wikidata）。
"""
from __future__ import annotations

import io
import json
import sys
import tempfile
import time
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TARGET = 2000
UA = "ziwei-cities-builder/1.0 (offline birthplace table)"
ALWAYS = {"TW", "MO"}
# 資料來源有誤或缺中文名、但常用的城市（英文名, 國家代碼）→ 中文名
OVERRIDES = {
    ("Shenzhen", "CN"): "深圳", ("Bao'an", "CN"): "寶安", ("Luohu District", "CN"): "羅湖",
    ("Changshu", "CN"): "常熟", ("Zhu Cheng City", "CN"): "諸城",
    ("Victoria", "HK"): "維多利亞城", ("Tseung Kwan O", "HK"): "將軍澳",
    ("Saitama", "JP"): "埼玉", ("Seongnam-si", "KR"): "城南", ("Anyang-si", "KR"): "安養",
    ("Uijeongbu-si", "KR"): "議政府", ("Paju", "KR"): "坡州", ("Pyeongtaek", "KR"): "平澤",
    ("Kimhae", "KR"): "金海", ("Masan", "KR"): "馬山", ("Cebu City", "PH"): "宿霧",
    ("Makassar", "ID"): "望加錫", ("Puchong", "MY"): "蒲種",
}
HK_LIMIT = 15  # 香港人口 1.5 萬以上的地點有上百個（多為屋苑），經度幾乎相同，只取前 15

try:
    import opencc  # opencc-python-reimplemented

    _s2t = opencc.OpenCC("s2twp")
except Exception:  # noqa: BLE001
    _s2t = None


def to_trad(s: str) -> str:
    return _s2t.convert(s) if _s2t else s


def fetch(url: str, data: bytes | None = None, accept: str | None = None) -> bytes:
    req = urllib.request.Request(url, data=data, headers={"User-Agent": UA, **({"Accept": accept} if accept else {})})
    for attempt in range(5):
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                return r.read()
        except Exception as e:  # noqa: BLE001
            if attempt == 4:
                raise
            print("  重試", e, file=sys.stderr)
            time.sleep(5 * (attempt + 1))
    raise RuntimeError("unreachable")


def load_geonames(path: Path | None) -> list[dict]:
    if path is None:
        tmp = Path(tempfile.gettempdir()) / "cities15000.txt"
        if not tmp.exists():
            print("下載 GeoNames cities15000.zip …")
            z = zipfile.ZipFile(io.BytesIO(fetch("https://download.geonames.org/export/dump/cities15000.zip")))
            tmp.write_bytes(z.read("cities15000.txt"))
        path = tmp
    rows = []
    for line in path.read_text(encoding="utf-8").splitlines():
        f = line.split("\t")
        if len(f) < 19:
            continue
        rows.append({
            "id": f[0], "name": f[1], "ascii": f[2], "lat": float(f[4]), "lon": float(f[5]),
            "fcode": f[7], "cc": f[8], "pop": int(f[14] or 0), "tz": f[17],
            "alts": f[3].split(",") if f[3] else [],
        })
    return rows


def pick(rows: list[dict]) -> list[dict]:
    rows = [r for r in rows if r["tz"]]
    chosen: dict[str, dict] = {}
    for r in rows:
        if r["cc"] in ALWAYS or r["fcode"] == "PPLC":
            chosen[r["id"]] = r
    for r in sorted((r for r in rows if r["cc"] == "HK"), key=lambda r: -r["pop"])[:HK_LIMIT]:
        chosen[r["id"]] = r
    rows = [r for r in rows if r["cc"] != "HK"]
    def near(a: dict, b: dict) -> bool:
        return a["cc"] == b["cc"] and abs(a["lat"] - b["lat"]) < 0.03 and abs(a["lon"] - b["lon"]) < 0.03

    def add(r: dict) -> None:
        # 同一個地點在 GeoNames 常有兩筆（例如市與縣治），留人口多的
        for k, o in list(chosen.items()):
            if k != r["id"] and near(o, r):
                if r["pop"] > o["pop"]:
                    del chosen[k]
                    chosen[r["id"]] = r
                return
        chosen[r["id"]] = r

    base = list(chosen.values())
    chosen = {}
    for r in sorted(base, key=lambda r: -r["pop"]):
        add(r)
    for r in sorted(rows, key=lambda r: -r["pop"]):
        if len(chosen) >= TARGET:
            break
        if r["id"] not in chosen:
            add(r)
    return list(chosen.values())


def sparql(query: str) -> list[dict]:
    body = urllib.parse.urlencode({"query": query, "format": "json"}).encode()
    raw = fetch("https://query.wikidata.org/sparql", data=body, accept="application/sparql-results+json")
    return json.loads(raw)["results"]["bindings"]


LANGS = ["zh-tw", "zh-hant", "zh-hk", "zh", "zh-hans", "zh-cn"]


def best_label(b: dict) -> str:
    for lang in LANGS:
        k = lang.replace("-", "_")
        if k in b:
            v = b[k]["value"]
            return v if lang in ("zh-tw", "zh-hant", "zh-hk") else to_trad(v)
    return ""


def label_select(var: str) -> str:
    out = []
    for lang in LANGS:
        k = lang.replace("-", "_")
        out.append(f'OPTIONAL {{ {var} rdfs:label ?{k} FILTER(LANG(?{k}) = "{lang}") }}')
    return "\n".join(out)


def chinese_names(ids: list[str]) -> dict[str, str]:
    names: dict[str, str] = {}
    for i in range(0, len(ids), 150):
        batch = ids[i:i + 150]
        values = " ".join(f'"{g}"' for g in batch)
        q = f"""SELECT ?gid {' '.join('?' + l.replace('-', '_') for l in LANGS)} WHERE {{
  VALUES ?gid {{ {values} }}
  ?item wdt:P1566 ?gid .
  {label_select('?item')}
}}"""
        for b in sparql(q):
            gid = b["gid"]["value"]
            n = best_label(b)
            if n and gid not in names:
                names[gid] = n
        print(f"  Wikidata 城市名稱 {min(i + 150, len(ids))}/{len(ids)}")
        time.sleep(1)
    return names


def country_names(codes: list[str]) -> dict[str, str]:
    values = " ".join(f'"{c}"' for c in codes)
    q = f"""SELECT ?cc {' '.join('?' + l.replace('-', '_') for l in LANGS)} WHERE {{
  VALUES ?cc {{ {values} }}
  ?item wdt:P297 ?cc .
  {label_select('?item')}
}}"""
    out = {}
    for b in sparql(q):
        n = best_label(b)
        if n:
            out.setdefault(b["cc"]["value"], n)
    # 慣用寫法
    out.update({"TW": "台灣", "HK": "香港", "MO": "澳門", "CN": "中國", "US": "美國", "GB": "英國", "KR": "南韓"})
    return out


def han_name(alts: list[str]) -> tuple[str, int]:
    """GeoNames 別名裡的漢字名：轉繁體後取出現最多次的，同次數取短的；回傳（名稱, 次數）"""
    import re
    from collections import Counter
    han = re.compile(r"^[一-鿿]{2,8}$")
    cands = Counter(to_trad(a).replace("臺", "台") for a in alts if han.match(a))
    if not cands:
        return "", 0
    return sorted(cands.items(), key=lambda kv: (-kv[1], len(kv[0])))[0]


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    src = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    rows = pick(load_geonames(src))
    print(f"挑出 {len(rows)} 個城市；OpenCC {'可用' if _s2t else '未安裝（簡體名稱不轉換）'}")
    zh = chinese_names([r["id"] for r in rows])
    countries = country_names(sorted({r["cc"] for r in rows}))
    zones = sorted({r["tz"] for r in rows})
    zone_index = {z: i for i, z in enumerate(zones)}
    out_rows = []
    for r in sorted(rows, key=lambda r: (r["cc"] not in ALWAYS, -r["pop"])):
        # GeoNames 別名中出現兩次以上的漢字名最可靠（Wikidata 偶有連到行政區的情形，例如深圳→寶安）
        han, count = han_name(r["alts"])
        name = han if count >= 2 else (zh.get(r["id"], "").strip() or han)
        for suffix in ("主城區",):
            if name.endswith(suffix) and len(name) > len(suffix) + 1:
                name = name[: -len(suffix)]
        if name in ("台北市",):
            name = "台北"
        if name.endswith("市") and len(name) > 2 and r["cc"] in ("TW", "CN", "JP", "HK", "MO"):
            name = name[:-1]
        name = OVERRIDES.get((r["name"], r["cc"]), name).replace("臺", "台")
        if r["cc"] == "KR":
            for suffix in ("廣域市", "特別市", "特別自治市", "市"):
                if name.endswith(suffix) and len(name) > len(suffix) + 1:
                    name = name[: -len(suffix)]
                    break
        en = r["name"]
        out_rows.append([name or en, en, countries.get(r["cc"], r["cc"]), round(r["lon"] * 100), zone_index[r["tz"]], r["cc"]])
    # 同國同名（例如兩個 Springfield）加英文區分
    seen: dict[tuple[str, str], int] = {}
    for row in out_rows:
        seen[(row[0], row[5])] = seen.get((row[0], row[5]), 0) + 1
    for row in out_rows:
        if seen[(row[0], row[5])] > 1 and row[0] != row[1]:
            row[0] = f"{row[0]}（{row[1]}）"
    data = {
        "source": "GeoNames cities15000（CC BY 4.0）＋ Wikidata 中文名（CC0）；tools/build_cities.py 產生",
        "zones": zones,
        "cities": out_rows,
    }
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    for p in (ROOT / "flutter_app/assets/cities.json", ROOT / "mobile/cities.json"):
        p.write_text(text, encoding="utf-8")
    missing = sum(1 for r in out_rows if r[0] == r[1])
    print(f"寫入 {len(out_rows)} 個城市、{len(zones)} 個時區（{len(text.encode()) // 1024} KB）；沒有中文名、用英文的 {missing} 個")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
