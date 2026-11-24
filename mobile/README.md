# Web PWA

紫微斗數的 JavaScript／瀏覽器版本，原始碼功能對應 **v0.47.0**，離線快取為依部署路徑隔離的 **`v51`**。[0.47.0 改版紀錄](../CHANGELOG.md) · [0.39.0 隱私與儲存升級](../docs/隱私與資料安全強化_v0.39.0.md) · [0.38.0 操作](../docs/加密備份節氣與進階管理_v0.38.0.md)。

回收桶／復原、統一搜尋、待回驗清單與提醒，見[三項功能操作](../docs/三項整理功能交付與操作_2026-11-18.md)。

備份狀態、時辰比較、批次管理、AI 快照與門派比較入口，見[五項功能操作說明](../docs/五項功能交付與操作_2026-11-18.md)。

[回專案首頁](../README.md) · [圖文使用手冊](../docs/使用手冊.md) · [開發與維護指南](../docs/開發與維護指南.md)

## 啟動

從專案根目錄：

```powershell
python -m http.server 8765 --directory mobile
```

電腦開 `http://localhost:8765/`。手機與電腦同 Wi-Fi 時，可用電腦區網 IP 做前景操作測試；完整 PWA 安裝與 service worker 需要 HTTPS 或瀏覽器認可的安全來源，普通區網 HTTP 不能用來確認離線能力。

初次完整載入並完成快取後，可測離線開啟。Android 瀏覽器可用「安裝應用程式／加到主畫面」；iPhone Safari 使用分享選單的「加入主畫面」。清除網站資料前先匯出完整備份。

## 操作與資料

使用流程統一維護在[圖文使用手冊](../docs/使用手冊.md)。頁面上方核對生辰、選運限；底部按運勢、分析、占卜、學習、我的分組。App 與 PWA 可透過完整 JSON 備份互通命盤、設定、學習及事件紀錄。

盤面「✎ 畫筆」可畫線、螢光筆、箭頭、直線、方框、圓圈、文字與橡皮擦；筆跡存在該張命盤的 `annotations`，未存檔的盤會先留在畫面，儲存後才寫入，換盤不會帶到其他紀錄。

排盤與 AI 送出內容預覽在瀏覽器本機執行。Gemini 發問會傳送命盤及選定脈絡。PWA 透過 JSON 備份與 Flutter App 互通資料，WebDAV 同步入口位於 Flutter App。

## 模組導覽

| 位置 | 內容 |
|---|---|
| `index.html`／`app.js` | 版面、表單、導覽、功能面板與互動 |
| `ziwei.js` | 曆法、安星、門派與運限 |
| `extra.js`／`tools.js`／`flying.js` | 延伸分析、四化追蹤、飛星與工具 |
| `learn.js`／`ai_context.js`／`chart_text.js`／`unknown_hour.js` | 學習、Gemini 問答、整盤文字與十二時辰比較 |
| `annotate.js`／`app.js`／`share.js` | 盤面畫筆標註：比例座標筆跡、SVG 筆跡層、橡皮擦判定與經典全盤附筆跡；筆跡存命盤紀錄 `annotations` |
| `storage.js`／`library_store.js` | 部署路徑隔離的 IndexedDB 大容量持久化、自動遷移溢出與 `localStorage` 交易復原 |
| `backup_crypto.js`／`backup.js`／`prefs.js` | AES-256-GCM 密碼加密備份、完整備份、設定、顯示與別名 |
| `xlsx_reader.js`／`chart_import.js`／`research.js`／`research_ui.js` | `.xlsx`／CSV 匯入、整合報告範本、複習卡進階管理與時間軸 |
| `calendar.js`／`daily.js`／`zeri.js`／`fortune_curve.js` | 日曆、提醒資料、擇日與大運走勢 |
| `cards.js`／`divination.js`／`health.js` | 牌卡、占卦與全息健康 |
| `kb.js`／`teachers.js`／`topics.js`／其他產生資產 | 知識庫與規則資料，由根目錄工具產生 |
| `manifest.webmanifest`／`sw.js` | PWA 安裝描述與離線快取 |
| `*_test.mjs`／`parity.mjs` | 模組、DOM 與跨語言對跑 |

不要只複製 `index.html`；本機或自管站點需保留它引用的所有模組、JSON、圖示與 service worker 資產。教材原文與影音權利仍屬原權利人，不能因能部署靜態網站就視為可公開散布。

## 測試

從專案根目錄執行全部 Python／Node 測試：

```powershell
python tools/run_tests.py
```

只跑瀏覽器端測試：

```powershell
python tools/run_tests.py node
```

真瀏覽器快取與更新檢查：

```powershell
node tools/pwa_browser_check/check.mjs
```

引擎與延伸模組對跑讀取 `app/fixtures/`。0.34.0 發版時 Python 16 組、Node 28 組全部通過；功能新增後請以實際最新結果為準。

## 更新與維護

PWA 程式或離線資產變更時，同步 `sw.js` 的 `CACHE` 與 `ASSETS`，並驗證新舊快取切換及「有新版本」提示。純文件／手冊圖片變更不需更動 App 快取。

教材改動先編輯 `knowledge/`，再使用對應 `tools/build_*.py` 產生資產，詳見[開發指南](../docs/開發與維護指南.md)。選檔、下載與系統分享依實際瀏覽器驗收。
