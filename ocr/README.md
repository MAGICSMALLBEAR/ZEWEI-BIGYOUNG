# 講義 OCR：可搜尋全文

四份 PDF 共 481 頁掃描，已轉成可搜尋的文字；三本講義（273 頁）辨識品質良好，牌卡書（208 頁，直排）僅適合關鍵字檢索。

## 成果

| 輸出 | 內容 |
|---|---|
| `ocr/search.html` | **離線全文檢索頁**（雙擊即可開，不需網路） |
| `ocr/text/*.txt` | 各冊清理後全文，含 `--- pNNN ---` 頁碼標記 |
| `ocr/all.txt` | 四冊合併全文 |
| `ocr/txt/<冊>/pNNN.txt` | 原始 OCR（未清理） |
| `ocr/corpus.json` | 給程式用的結構化語料 |

統計：**481 頁 / 326,195 字**。

## 怎麼做的

```
PDF ──(內嵌 JPEG 直取)──► _pages/<冊>/pNNN.jpg   1356×1920
                              │
                              ├─ 2 倍 Lanczos 放大 → ocr/img/<冊>/pNNN.jpg（中間產物，可刪）
                              │
                              ├─ Windows 內建 OCR（zh-Hant-TW，離線）
                              │     └─ 直排頁面自動依 X 由右至左排序
                              │
                              └─ 清理：去中文字間空白、濾點線雜訊、合併斷行
                                    └─ ocr/text/*.txt → corpus.json → search.html
```

- **OCR 引擎**：Windows.Media.Ocr（系統內建，zh-Hant-TW 語言包），完全離線。
- **放大 2 倍**明顯提升小字辨識率：實測「入門班」從誤判「人門班」變成正確。
- **直排處理**：牌卡書為直排雙欄，Windows OCR 會把相鄰兩欄併成一行，程式只能依座標還原欄序，無法還原欄內交錯，故僅供檢索。

## 品質

- 三本講義正文：抽樣比對原圖，**字元正確率約 97–99%**；錯誤多為形近字（入/人、樣貌/樣貎）與標點遺漏。
- 目錄頁的點線與頁碼幾乎全滅（本來就不是內容），已在清理階段濾除。
- 牌卡書：字元大致正確，但**欄序交錯**，讀起來會跳行；關鍵字檢索仍可用。

## 已知限制

1. 沒有 OCR 錯誤自動校正（只修了極少數高頻詞，見 `tools/build_corpus.py` 的 `FIXES`）。
2. 表格與命盤圖中的文字（星曜落在格子裡）不會出現在文字流中。
3. 直排（牌卡書）需人工校對，或改用支援直排的 OCR（如 Tesseract + 切欄前處理）。
4. 頁碼是 PDF 頁序，不是書上印刷頁碼（講義印刷頁碼 = PDF 頁序 − 4）。

## 重新執行

```powershell
python tools\prep_images.py                       # 抽頁 + 放大
powershell -File tools\ocr.ps1 -InputDir ocr\img\紫微斗数课程讲义入门班 -OutputDir ocr\txt\紫微斗数课程讲义入门班
python tools\build_corpus.py                      # 清理 + 合併 + 統計
python tools\build_search_html.py                 # 產生 search.html
```

## 授權提醒

OCR 只是把同樣的內容換成另一種格式，**著作權狀態不變**：這些講義仍是課程教材，散布或商用前需取得授權（詳見 `docs/紫微斗數App_可行性評估.md` 第五節）。
