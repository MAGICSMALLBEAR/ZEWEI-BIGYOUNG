"""產生離線全文檢索頁（單一 HTML，可雙擊開啟，不需伺服器、不需網路）。"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CORPUS = ROOT / "ocr" / "corpus.json"
OUT = ROOT / "ocr" / "search.html"

TEMPLATE = r"""<!DOCTYPE html>
<html lang="zh-Hant">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>大耕講義全文檢索</title>
<style>
  :root { --ink:#1a1a1a; --muted:#777; --line:#e2e2e2; --accent:#b3121b; }
  * { box-sizing:border-box; }
  body { margin:0; font-family:"Microsoft JhengHei","PingFang TC",system-ui,sans-serif;
         color:var(--ink); background:#fafafa; }
  header { position:sticky; top:0; background:#fff; border-bottom:1px solid var(--line);
           padding:14px 20px 10px; z-index:5; }
  h1 { font-size:16px; margin:0 0 10px; font-weight:600; }
  h1 span { color:var(--muted); font-weight:400; font-size:13px; margin-left:8px; }
  .searchbar { display:flex; gap:8px; }
  #q { flex:1; padding:10px 12px; font-size:15px; border:1px solid #ccc; border-radius:6px; }
  #q:focus { outline:2px solid #9bb7d4; border-color:#9bb7d4; }
  button { padding:10px 16px; font-size:14px; border:1px solid #ccc; background:#fff;
           border-radius:6px; cursor:pointer; }
  button:hover { background:#f0f0f0; }
  .tools { display:flex; gap:14px; align-items:center; margin-top:8px; font-size:13px;
           color:var(--muted); flex-wrap:wrap; }
  select { padding:6px 8px; font-size:13px; border:1px solid #ccc; border-radius:5px; }
  main { display:grid; grid-template-columns:minmax(0,1fr) minmax(0,1.05fr); gap:20px;
         padding:18px 20px 40px; align-items:start; }
  @media (max-width:900px) { main { grid-template-columns:1fr; } }
  #meta { font-size:13px; color:var(--muted); margin-bottom:10px; }
  .hit { background:#fff; border:1px solid var(--line); border-radius:8px; padding:12px 14px;
         margin-bottom:10px; cursor:pointer; }
  .hit:hover { border-color:#9bb7d4; }
  .hit .where { font-size:12px; color:var(--accent); margin-bottom:6px; }
  .hit .snip { font-size:14px; line-height:1.75; color:#222; word-break:break-all; }
  mark { background:#ffe58a; padding:0 1px; }
  #viewer { position:sticky; top:132px; background:#fff; border:1px solid var(--line);
            border-radius:8px; padding:10px; }
  #viewer img { width:100%; display:block; border-radius:4px; }
  #viewer .cap { font-size:12px; color:var(--muted); margin:8px 2px 0; }
  .empty { color:var(--muted); font-size:14px; padding:16px 0; }
  .quick a { color:#14508c; text-decoration:none; margin-right:10px; cursor:pointer; }
</style>
</head>
<body>
<header>
  <h1>大耕講義全文檢索<span>__SUMMARY__</span></h1>
  <div class="searchbar">
    <input id="q" placeholder="關鍵字，例如：七殺 對宮、化忌、疊宮、斗君" autocomplete="off">
    <select id="book"><option value="">全部書籍</option></select>
    <button id="go">搜尋</button>
  </div>
  <div class="tools">
    <span class="quick" id="quick"></span>
  </div>
</header>
<main>
  <section>
    <div id="meta">輸入關鍵字開始搜尋。多個關鍵字以空白分隔，須同時出現在同一頁。</div>
    <div id="results"></div>
  </section>
  <aside id="viewer">
    <div class="cap" id="vcap">點選左側結果可查看原始掃描頁</div>
    <img id="vimg" alt="" style="display:none">
  </aside>
</main>
<script>
const DATA = __DATA__;
const pages = [];
for (const b of DATA.books) for (const p of b.pages) pages.push({book:b.book, page:p.page, text:p.text});
const norm = s => s.replace(/\s+/g, "");
for (const p of pages) p.n = norm(p.text);

const $ = id => document.getElementById(id);
const escHtml = s => s.replace(/[&<>]/g, c => ({"&":"&amp;","<":"&lt;",">":"&gt;"}[c]));
const escRe = s => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

function snippet(text, terms) {
  const flat = text.replace(/\n/g, " ");
  const i = flat.toLowerCase().indexOf(terms[0].toLowerCase());
  if (i < 0) return escHtml(flat.slice(0, 110)) + "…";
  const start = Math.max(0, i - 50), end = Math.min(flat.length, i + 90);
  let s = escHtml(flat.slice(start, end));
  for (const t of terms) {
    s = s.replace(new RegExp(escRe(t), "gi"), m => "<mark>" + m + "</mark>");
  }
  return (start > 0 ? "…" : "") + s + (end < flat.length ? "…" : "");
}

function search() {
  const raw = $("q").value.trim();
  const terms = raw.split(/\s+/).filter(Boolean);
  const book = $("book").value;
  const box = $("results"), meta = $("meta");
  box.innerHTML = "";
  if (!terms.length) { meta.textContent = "輸入關鍵字開始搜尋。"; return; }
  const pool = book ? pages.filter(p => p.book === book) : pages;
  const hits = pool.filter(p => terms.every(t => p.n.includes(t)));
  meta.textContent = "「" + raw + "」共 " + hits.length + " 頁符合"
                   + "（" + (book || "全部書籍") + "，" + pool.length + " 頁）";
  if (!hits.length) {
    box.innerHTML = '<div class="empty">沒有符合的頁面。試試更短的關鍵字，或換一本書。</div>';
    return;
  }
  const frag = document.createDocumentFragment();
  hits.slice(0, 300).forEach(h => {
    const div = document.createElement("div");
    div.className = "hit";
    div.innerHTML = '<div class="where">' + escHtml(h.book) + "　p"
      + String(h.page).padStart(3, "0") + '</div><div class="snip">'
      + snippet(h.text, terms) + "</div>";
    div.onclick = () => showPage(h);
    frag.appendChild(div);
  });
  box.appendChild(frag);
}

function showPage(h) {
  const img = $("vimg");
  img.src = encodeURI("../_pages/" + h.book + "/p" + String(h.page).padStart(3, "0") + ".jpg");
  img.style.display = "block";
  $("vcap").textContent = h.book + "　第 " + h.page + " 頁";
}

$("go").onclick = search;
$("q").addEventListener("keydown", e => { if (e.key === "Enter") search(); });
document.addEventListener("keydown", e => {
  if (e.key === "/" && document.activeElement !== $("q")) { e.preventDefault(); $("q").focus(); }
});

const sel = $("book");
for (const b of DATA.books) {
  const o = document.createElement("option");
  o.value = b.book; o.textContent = b.book + "（" + b.pages.length + " 頁）";
  sel.appendChild(o);
}
sel.onchange = () => { if ($("q").value.trim()) search(); };

const quick = ["七殺 對宮", "化忌", "疊宮", "斗君", "空劫", "定盤", "紫微 破軍"];
$("quick").innerHTML = quick.map(t => '<a data-t="' + t + '">' + t + "</a>").join("");
$("quick").onclick = e => {
  if (e.target.dataset.t) { $("q").value = e.target.dataset.t; search(); }
};
</script>
</body>
</html>
"""


def main() -> None:
    data = json.loads(CORPUS.read_text(encoding="utf-8"))
    pages = sum(len(b["pages"]) for b in data["books"])
    chars = sum(len(p["text"]) for b in data["books"] for p in b["pages"])
    summary = f"{pages} 頁 · {chars:,} 字 · 離線可用"
    html = TEMPLATE.replace("__SUMMARY__", summary).replace(
        "__DATA__", json.dumps(data, ensure_ascii=False))
    OUT.write_text(html, encoding="utf-8")
    print(f"{OUT}  ({OUT.stat().st_size / 1024:.0f} KB, {pages} 頁)")


if __name__ == "__main__":
    main()
