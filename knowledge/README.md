# 知識庫：304 條解讀條目

從入門班與初階班講義抽出的結構化內容，讓排盤結果能直接接上「這一宮這顆星代表什麼」，
再疊上大限／流年／小限，組成運限解讀。

## 組成

| 類型 | 條數 | 內容 | 來源 |
|---|---|---|---|
| `star_palace`（主星） | 168 | 14 主星 × 12 宮的逐條解讀 | 入門班 p71–p84 |
| `star_palace`（四煞） | 48 | 擎羊／陀羅／火星／鈴星 × 12 宮 | 入門班 p86–p89 |
| `combo` | 56 | 初階班雙星組合（同宮與對宮），一組一摘要＋補充段落 | 初階班 p12–p91 |
| `star_nature` | 14 | 每顆主星的星性總述 | 星性章節＋入宮頁標籤 |
| `palace` | 12 | 十二宮意義 | 入門班 p14、p16 |
| `sihua` | 4 | 化祿／權／科／忌的本質 | 入門班 p29–p31 |
| `concept` | 2 | 殺破狼、機月同梁 | 入門班 p70 |

另有 `overlay_rules.json`：疊宮與暗合宮的規則（進階班 p7–p10、p15）。`build_patterns.py` 發佈到 App（`assets/overlay_rules.json`）與 PWA（`overlay_rules.js`），宮位面板顯示「疊宮（大耕進階班）」；Python `app/overlay_rules.py`、Dart `lib/overlay_rules.dart`、JS `ziwei.js` 的 `overlayRuleHits`／`anheRuleIndex` 三端對跑（`expected.json` 每盤連續 12 年）。

另有 `patterns.json`：34 個格局判斷式（簡少年 ch9–11、吳明光第 18 節），格式見檔內 `meta.syntax`。
另有各老師條目（App 宮位詳情「三師並列」，`python tools/build_patterns.py` 合併成 `teachers.json`）：

| 檔案 | 老師 | 內容 | 產生方式 |
|---|---|---|---|
| `jian.json` | 簡少年 | 1,005 條：星×宮 644（含雙星 263）、星性 234、宮位規則 79、四化×宮 48 | `tools/extract_jian.py`（講義 OCR）；`jian_fixes.json` 人工校正 41 條、`jian_sihua_cards.json` 四化牌卡 40 張人工謄寫 |
| `jian_practice.json` | 簡少年 | 28 條：ch11-26（Ch11–Ch24）看盤步驟、斷事要訣、雙胞胎、合盤、定盤、紫卦提示與各章實戰題目 | 逐頁看講義原圖人工謄寫（講義自述「僅保留學習提示」，完整解法在課程影音，不另補寫）；`topics` 欄位對應主題報告的「簡少年實戰提示」 |
| `wu.json` | 吳明光 | 第 3–11 集：四化×宮、六煞×宮、十四主星×宮、輔星×宮、雙星（特點＋各宮），每條附影片集數、時間點與該段逐字稿 | `tools/wu_frames.py` 抽幀 → `tools/ocr.ps1` → `tools/extract_wu.py`；`wu_fixes.json` 人工校正、`wu_manual.json` 第 9 集人工謄寫 |

另有 `wu_lectures.json`：吳明光第 12–28 節（影片檔 12–29，略過 15 安裝說明），已整理 **17 節課程、61 個分節**，每課有摘要，每分節有重點、回看時間及 OCR／逐字稿來源。
`topics` 對應主題報告（感情 20–21 節、事業 22–23、財運 24–25、健康 26、親情 27）；第 19 節化忌處理供七主題回看，第 20 節桃花也供人際主題回看。
App 在主題報告附「吳明光延伸觀看」，另有完整「課程」清單。61 個分節都有原片畫面佐證：0.9.0 抽查 16 節（33 張畫面）、0.32.0 補齊其餘 45 節（各取起點後 10 秒，`docs/video_review_0.32.0/`），確認回看時間點落在對應投影片；分節重點仍以逐字稿整理，未全片觀看或逐字聽校。案例維持課程說明，未新增自動斷事規則。
抽查結果見 [原始影片抽查](../docs/原始影片抽查_0.9.0.md)；`wu_video_review.json` 保存證據與整理稿雜湊，整理稿改動後不沿用原片抽查標記。

內容維護以 `wu_lectures_curated.json` 為主，優先於自動 OCR 候選及舊版 `wu_lectures_fixes.json`：

```powershell
python tools/extract_wu_lectures.py --report
python tools/build_patterns.py
python tools/test_lectures.py
node mobile/dom_test.mjs
```

整理稿與逐節來源見 [課程資料整理](../docs/課程資料整理_吳明光_12至28節.md)。首次重建 OCR 才需執行 `tools/wu_frames.py --outline` 與 `tools/ocr.ps1`。

簡少年校對（2026-11-04）：`tools/reocr_jian.py` 只裁講義右側文字區重新 OCR、與條目比對（`docs/jian_proof.tsv`）。
星×宮 906 條比對後剩下的差異都是新 OCR 端的錯字；固定錯法（喜歡→咅畒、偏→亻扁、穩定→穩疋…）寫成 `extract_jian.py` 的 `TYPO` 表；
另修掉星性卡只取前兩行的截斷，與中央「落在各宮」誤收。

另有 `topics.json`：七個主題報告的宮位與要素定義、結論對照規則，以及簡少年與吳明光並列的化忌解方。
修改後執行 `python tools/build_patterns.py` 發佈到手機端（`mobile/patterns.js`、`mobile/topics.js` 與 `flutter_app/assets/` 下同名 JSON），
並在 `app/fixtures/pattern_boards.json` 為新格局補一組正反盤面。

## 條目格式

```jsonc
// 星 × 宮
{ "id": "star.七殺.命宮", "type": "star_palace", "category": "main",
  "star": "七殺", "palace": "命宮",
  "tags": ["化氣為權殺", "陰火陽金", "堅持"],
  "summary": "為了目標能夠堅忍前行，不擅長溝通。",
  "source": { "book": "入門班", "page": 83 }, "verbatim": true }

// 雙星組合（同宮）
{ "id": "combo.天梁.太陽", "type": "combo", "kind": "same_palace",
  "stars": ["太陽", "天梁"], "title": "太陽、天梁",
  "summary": "太陽有燃燒自己照亮他人的特質，但希望制定規則…",
  "notes": ["…補充段落…"], "paragraphs": 3,
  "source": { "book": "初階班", "page": 30, "pages": [30, 31] }, "verbatim": true }

// 雙星組合（對宮）：subject 是本宮那顆，partners 是對宮的星
{ "id": "combo.七殺.天府", "type": "combo", "kind": "opposite",
  "subject": "七殺", "partners": ["廉貞", "天府"], … }
```

## 疊宮規則

```jsonc
// knowledge/overlay_rules.json
{ "layers": [ { "layer": "本命", "role": "地基", … }, … ],
  "anhe":   [ { "pair": ["命宮", "僕役宮"], "reading": "…", "source": {…} } ],
  "stack":  [ { "when": { "annual": "財帛", "natal": "夫妻" },
                "stars": ["貪狼", "武曲"], "reading": "…" } ] }
```

`when` 比對同一格上的三層宮名；`stars` 是選填條件（該格主星需有交集）。

## 怎麼用

```powershell
cd app
python kb.py 1990-07-12 04:56 男 --year 2026        # 十二宮解讀（含煞星、組合）
python overlay_rules.py 1990-07-12 04:56 男 --year 2026   # 三盤疊宮＋暗合報告
python test_kb.py ; python test_overlay_rules.py
```

程式端：

```python
import kb, overlay_rules as orl
kb.star_palace("七殺", "命宮")
kb.combos_for(["七殺"], ["廉貞", "天府"])      # 對宮組合
kb.reading_for_chart(chart)                    # 12 宮結構化結果

ov = periods.overlay(chart, 2026)
orl.match_stack(ov)      # 命中的疊宮規則
orl.match_anhe(ov)       # 六組暗合宮
orl.report(ov)           # 完整文字報告
```

## 抽取方式（可重跑）

```
PDF → 2 倍放大 → Windows OCR（含座標）
    ├─ tools/extract_by_boxes.py   以「宮名」為錨點切星×宮（一列一宮）
    └─ tools/extract_combos.py     以「組合標題」切段，再切成段落級條目
         └─ tools/build_kb.py      校字、補標點、併入總述 → base.json（304 條）
```

用座標而非句號切段，是因為 OCR 常漏句末標點。組合章節裡夾著命盤示意圖，
以「標題 → 下一標題」為界，並用「下一章那顆星出現頻率」砍掉誤收的章節導言。

## 已知限制

1. **組合已合併**：一組一條，共 56 組。OCR 段落常斷在句子中間，`build_kb.py` 先接回再依句號分段（每段約 160 字以上），`summary` 為首段、其餘放 `notes`；誤收的下一章導言與書末各章已截除（2026-11-16）。
2. **OCR 校字**：除高頻詞外，2026-11-16 掃描罕用字、人／入形近與頁首 BOM 並修正；入門班星×宮抽樣 36 條對原圖零差異。初階班長段落仍可能殘留少數形近字。
3. **疊宮規則 6 條**：進階班 p7、p9、p15 有寫明意義的示例全收；其餘頁面只把「疊宮」列為考量因素、沒有寫意義，靠通用模板組句。
4. **暗合宮只收 5 組示例**：第六組（福德↔田宅）講義沒有舉例，不另補。
5. **宮名用詞**：講義作「僕役宮」，排盤程式作「交友」，程式已做別名對應。

## 授權

`verbatim: true` 的條目（星×宮、組合）是講義原文，**散布或商用前必須取得授權**；
`verbatim: false` 的總述雖為改寫，仍屬衍生內容。詳見 `docs/紫微斗數App_可行性評估.md` 第五節。
