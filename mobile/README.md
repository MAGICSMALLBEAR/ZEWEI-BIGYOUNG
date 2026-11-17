# Web PWA

紫微斗數的 JavaScript／瀏覽器版本，對應目前 **v0.34.0** 功能；離線快取版本為 **`ziwei-v35`**。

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

排盤在瀏覽器本機計算。Gemini 發問會傳送命盤及選定上下文；WebDAV 依上傳／下載操作傳送備份，且受瀏覽器 CORS 規則影響。這些需要連線，不能描述為全部功能都不傳送資料。

## 模組導覽

| 位置 | 內容 |
|---|---|
| `index.html`／`app.js` | 版面、表單、導覽、功能面板與互動 |
| `ziwei.js` | 曆法、安星、門派與運限 |
| `extra.js`／`tools.js`／`flying.js` | 延伸分析、四化追蹤、飛星與工具 |
| `learn.js`／`ai_context.js`／`chart_text.js`／`unknown_hour.js` | 學習、Gemini 問答、整盤文字與十二時辰比較 |
| `backup.js`／`prefs.js` | 完整備份、設定、顯示與別名 |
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

教材改動先編輯 `knowledge/`，再使用對應 `tools/build_*.py` 產生資產；詳見[開發指南](../docs/開發與維護指南.md)。平台選檔、下載、系統分享與 WebDAV 行為可能不同，需依實際瀏覽器驗收。
