<p align="center">
  <img src="docs/images/project-cover.svg" alt="紫微斗數：從排盤到理解，留下每一次驗證" width="100%">
</p>

<p align="center">
  <strong>離線排盤 · 運限分析 · 三師教材 · AI 助教 · 事件驗證</strong><br>
  Flutter App 與 Web PWA，搭配 Python 引擎進行跨語言驗證。
</p>

<p align="center">
  <a href="docs/使用手冊.md#quickstart">開始使用</a> ·
  <a href="docs/使用手冊.md">圖文使用手冊</a> ·
  <a href="docs/開發與維護指南.md">開發與維護</a> ·
  <a href="CHANGELOG.md">版本紀錄</a> ·
  <a href="https://github.com/MAGICSMALLBEAR/ZEWEI-BIGYOUNG/releases">下載安裝檔</a>
</p>

> **目前版本 0.65.0+70**（原始碼；三平台安裝檔下一次建置時一併更新）。最新安裝檔為 0.62.0，位於 `flutter_app/release/`，包含 Android `ziwei-0.62.0.apk`、iOS 未簽章 `ziwei-0.62.0-ios-unsigned.ipa` 與 Windows `ziwei-0.62.0-windows-x64.zip`（各附 `.sha256`）。GitHub Release 最新已發布版本見 [v0.62.0](https://github.com/MAGICSMALLBEAR/ZEWEI-BIGYOUNG/releases/tag/v0.62.0)。支援 Android 7.0／iOS 15／Windows 10 以上。這是依大耕老師、簡少年與吳明光老師教材整理的私人學習專案。教材原文與影音仍屬原權利人。

0.65.0 盤面加入「祿權科忌」四化篩選與「向心長線」：向心自化可改畫成由對宮穿過中宮的長線，四化可個別隱藏（PWA `v75`）。0.64.0 新增「命盤庫共盤」：命盤庫裡同一盤型的人自動歸組並標「共盤 N」，可只看同組、從命盤選單或撥盤面板查看名單，並標出三台八座恩光天貴是否也相同（PWA `v74`）。0.63.0 在盤面上方加入「命盤選單」（盤式、截圖、命例、本命格局數、匿名顯示、快速定位今年／本月／今日）與生年、自化、神煞、左右、昌曲圖層開關，並新增「撥盤與找同盤型」：直接點年干、年支、命宮、紫微、月、時組盤，或列出 1600–2600 年間排出同一張盤的所有生辰（App／PWA `v73`）。 [撥盤說明](docs/使用手冊.md#dial)

0.62.0 為萬年曆接入 24 張水墨淡彩節氣風景圖，於月曆頂部加入「節氣風景橫幅＋15 天三候進度時間軸」，並在「24 節氣」分頁加入四季橫向時間軸、三候預覽與縮圖，提供淺深色自適應漸層與三段背景開關（App／PWA `v72`）。0.61.0 新增「他家命盤匯入」（文字與截圖 AI 辨識）、九家 AI 服務、Windows 桌面原生功能、紫微百科與驗證及萬年曆。0.60.0 改版紫微占卦，支援三種起卦並對照簡少年和大耕兩派。 [使用手冊](docs/使用手冊.md#learning)

新版（0.59.0）：多人關係圖新增祿忌流向圖與團隊組成、雙人時間軸、看盤題庫擴充到 44 種題型（可用講義範例盤出題）、影片「記一筆」自動帶入播放秒數、盤面可切換傳統直書版型。0.57.0–0.58.0：合盤與關係擴充。宮位飛入（任一宮或生年對多人、反查）、人物入盤（全家人落在你盤上的哪一宮）、雙人看盤「飛入對方」，以及關係判讀（9 種關係類型的互動判斷、官非與小人提醒、緣分判斷、合夥與同事細節、性格五軸對照）；合盤主星配對改看命宮三方星系格。0.54.0–0.56.0 加了講義書籤劃線、看盤題庫、講義範例盤練習。App 與 PWA 功能一致。[改版紀錄 →](CHANGELOG.md)

前版（0.46.0）完成八字整合（十神、藏干、大運、起運、日主強弱）與雙人看盤（流運同步、左右對調、各自換人與流年）。

前版（0.39.0）聚焦隱私與資料安全：加入 WebDAV 端對端加密同步（AES-256-GCM）、Flutter App 啟動鎖（PIN／生物辨識／背景重鎖）與 PWA IndexedDB 大容量儲存升級。[0.39.0 隱私與安全說明 →](docs/隱私與資料安全強化_v0.39.0.md)

前版（0.38.0）已加入密碼加密備份（App／PWA 互通）、WebDAV 歷史瀏覽與選版還原、VSOP87D 精確節氣交界比較、`.xlsx` 直接匯入、整合報告常用範本與長文 PDF 排版、複習卡編輯／封存／自訂排程、待回驗原生推播及大耕初階班 OCR 細修。[0.38.0 操作與驗收 →](docs/加密備份節氣與進階管理_v0.38.0.md)

前版（0.37.0）已加入跨年度回驗時間軸、自選章節報告、教材複習卡、CSV 批次匯入和疑似重複命盤整理。[0.37.0 操作 →](docs/時間軸報告與命盤資料管理_v0.37.0.md)

新增備份狀態、出生時間交界比較、命盤庫批次管理、AI 解讀快照及門派差異比較，App／PWA 均已實作。[五項功能操作與驗證結果 →](docs/五項功能交付與操作_2026-11-18.md)

## 先看畫面

<table>
  <tr>
    <td align="center"><img src="docs/images/manual/01-home.png" width="250" alt="命盤首頁：生辰摘要、運限分頁、問題捷徑與十二宮"><br><strong>一張命盤，逐層看清楚</strong><br>生辰、運限與問題捷徑集中在首頁。</td>
    <td align="center"><img src="docs/images/manual/10-ai-assistant.png" width="250" alt="AI 助教設定：自備 Gemini 金鑰、提問與上下文開關"><br><strong>帶著命盤與依據提問</strong><br>可選教材、進階分析、筆記與事件。</td>
    <td align="center"><img src="docs/images/manual/08-rectification.png" width="250" alt="定盤助手：事件勾選與外貌六親婚姻職業特徵"><br><strong>以事件累積驗證</strong><br>對照候選時辰，保留判讀與待查事項。</td>
  </tr>
</table>

圖為 v0.34.0 Flutter App 元件實際渲染，採虛構人物與事件，未連線產生 AI 回答；裝置字型與系統視窗可能不同。[查看完整操作圖解 →](docs/使用手冊.md)

## 第一次使用，從這裡開始

1. **開啟 App 或 PWA**：Android 安裝 APK；電腦可先在專案根目錄執行 `python -m http.server 8765 --directory mobile`，再開啟 `http://localhost:8765/`。
2. **建立命盤**：點生辰摘要列「修改」，核對國曆／農曆、日期、時間、性別與出生地，；App 隨選值重排，PWA 按「排盤」。
3. **儲存並選一個問題**：按「儲存／已存」或「我的 → 儲存命盤」，再從今年感情、今年財運、工作或今天宜忌開始。
4. **查看依據並備份**：切換運限、點宮位看星曜與來源；在「我的 → 命盤庫」匯出完整備份。

不知道出生時辰時，先用「分析 → 時辰不詳」；不要把暫填時間當成已確認時辰。[五分鐘入門 →](docs/使用手冊.md#quickstart)

<img src="docs/images/learning-workflow.svg" alt="使用流程：建立並儲存命盤、選擇問題與運限、對照宮星與來源、記錄事件並備份" width="100%">

## 用途與功能入口

| 想做什麼 | 從哪裡進入 | 可以看到什麼 |
|---|---|---|
| 看一生傾向或某段時間 | 首頁運限列／分析 → 本命主題 | 十二宮、主星、亮度、四化；大限、流年到流時 |
| 找感情、工作、財運等重點 | 首頁問題捷徑／主題列 | 14 個流年主題、6 個本命主題；流年／大限／流月報告 |
| 查日子與時間 | 運勢 → 運勢日曆／擇日 | 流日流時、黃曆宜忌、事項評分與理由 |
| 看飛星與宮位關係 | 分析 → 飛星／飛化總表／轉宮 | 宮干四化、飛入飛出、忌沖、來因與自化；四化追蹤在「運勢」 |
| 比較兩人或多人 | 分析 → 合盤與比對 | 關係判讀、宮位飛入、人物入盤、雙人看盤、多人關係圖 |
| 不確定出生時間 | 分析 → 時辰不詳／定盤 | 十二時辰共同部分、事件比對、12 項特徵與候選證據 |
| 學習與查資料 | 學習 → 課程／教材全文搜尋 | 講義來源、課程回看、收藏、筆記與搜尋 |
| 帶命盤問 AI | 學習 → AI 助教／複製命盤給 AI | 本地摘要、Gemini 多輪追問、整盤文字；合盤與未知時辰專用入口 |
| 長期記錄與換機 | 我的 → 命盤庫／事件日誌與年度回顧 | 分類標籤、宮位筆記、完整備份、WebDAV、年度回顧 |
| 分享與調整外觀 | 我的 → 分享命盤圖／顯示設定／門派與盤面設定 | 圖片、QR code、隱私遮罩、字型字級、盤面與門派參數 |
| 在盤面上做記號 | 盤面右下角「✎ 畫筆」 | 筆、螢光筆、箭頭、直線、方框、圓圈、文字與橡皮擦；筆跡隨命盤儲存，經典全盤分享可帶上 |
| 占卜與延伸研究 | 占卜；分析 → 反查尋盤／相似命盤比對／自訂格局規則 | 紫微占卦、70 張牌卡、條件反查與自訂規則 |

完整操作、按鈕說明與常見問題見[圖文使用手冊](docs/使用手冊.md)。程式功能完成度與實機驗收狀態分別見[功能追蹤](docs/功能實作追蹤.md)及[驗收清單](docs/實機驗收清單_v0.24.0.md)。

## 安裝與版本取得

| 平台 | 使用方式 | 目前交付與限制 |
|---|---|---|
| Android | 安裝工作區 APK 或從 GitHub Release 下載，開啟「紫微斗數」 | 本機 `ziwei-0.62.0.apk`（51.9 MiB）採用相同的正式簽章，可覆蓋安裝 0.61.0。本機打包用 `python tools/build_apk.py` |
| Web PWA | 本機伺服器，或自己的 HTTPS 靜態站點 | 第一次完整載入後可離線（`sw.js` `v75`）；本機 HTTP 的 `localhost` 可測試，手機透過一般區網 HTTP 時不保證離線安裝功能 |
| iOS | 使用工作區 `flutter_app/release/` 或 GitHub Release 的未簽章 `.ipa`，用 Sideloadly／AltStore 以自己的 Apple ID 簽章安裝 | 最新為 `ziwei-0.62.0-ios-unsigned.ipa`（31.8 MiB，最低 iOS 15，由 CI Run `#46166053952` macOS 節點建置）；免費 Apple ID 每 7 天要重簽；尚待實機驗收 |
| Windows | 解壓 `flutter_app/release/ziwei-0.62.0-windows-x64.zip`（36.3 MiB）執行 `ziwei.exe`，或執行 `python tools/build_windows.py --install --shortcut` 一鍵建置並部署桌面捷徑 | 已部署本機 `%LOCALAPPDATA%\ZiweiDesktop\ziwei.exe`；支援寬螢幕可調寬度與收合三欄、桌面快捷鍵（`Ctrl+K`/`S`/`F`/`O`/`B`/`I`、`F11`）、滑鼠拖曳捲動、系統存檔開檔與標題列深淺色同步、視窗尺寸記憶與單一實例 |

本機及已發布的安裝檔均附 `.sha256`。私人倉庫的 Release 需登入下載。 [GitHub Releases](https://github.com/MAGICSMALLBEAR/ZEWEI-BIGYOUNG/releases)

CI 的 `ziwei-android-apk` 使用除錯簽章，適合驗證全新安裝。iOS 的 `ziwei-ios-ipa` 與 Release 上的相同。 [build-mobile 工作流程](https://github.com/MAGICSMALLBEAR/ZEWEI-BIGYOUNG/actions/workflows/mobile.yml) · [安裝細節](docs/使用手冊.md#installation)

## v0.36.0 既有更新

回收桶與分類標籤復原、六類資料統一搜尋、事件與 AI 快照的回驗日期／待辦／到期畫面提醒，App 與 PWA 同步。[操作與範圍](docs/三項整理功能交付與操作_2026-11-18.md)。

### v0.35.0 既有更新

備份狀態提醒、出生時間交界比較、命盤庫批次分類／標籤／指定匯出、AI 解讀快照與事件回驗、16 項門派差異比較，並包含儲存、同步、憑證與網路可靠性修正。[今日工作日誌與 APK 證據](docs/工作日誌_2026-11-18.md)。

### v0.34.0 既有更新

- **AI 多輪追問**：在同一頁接著問；可帶進階分析、宮位筆記與事件；「新對話」清除前文。
- **合盤／時辰不詳問 AI**：合盤附雙盤與交叉飛星；未知時辰只附十二時辰比較，預設不附暫填盤教材。
- **定盤與事件日誌聯動**：勾選事件、選外貌／六親／婚姻／職業特徵；可比對鄰近時辰，套用後更新已存命盤。

延續 0.33.0 的童限／小限切換、自訂星名與亮度、1–12 胎與第三胎手動立極，以及 1600–2600 年排盤。[完整改版紀錄 →](CHANGELOG.md)

## 資料放在哪裡？何時需要網路？

排盤、運限與已載入教材在裝置內計算或讀取。**Gemini 問答會把畫面說明的命盤及勾選內容送到 Google**；WebDAV 會將使用者備份傳到自行設定的伺服器。影片、線上出生地搜尋與部分字型下載也需要連線。

完整備份包含個人命盤、設定與學習／事件紀錄，**不含 Gemini API Key 與 WebDAV 密碼**；換機後需要重新填寫。命盤連結包含生辰與排盤參數，分享前請確認內容。[備份與隱私說明 →](docs/使用手冊.md#backup)

## 給開發與維護者

<img src="docs/images/architecture.svg" alt="專案架構：Flutter、PWA、Python 三套本機引擎；共用知識資產、對跑基準與備份格式" width="100%">

| 目錄 | 角色 | 文件 |
|---|---|---|
| `flutter_app/` | Dart 引擎與 Android／iOS／Windows 介面 | [Flutter 說明](flutter_app/README.md) |
| `mobile/` | JavaScript 引擎、瀏覽器 UI 與 PWA 離線快取 | [PWA 說明](mobile/README.md) |
| `app/` | Python 引擎、命令列與 `fixtures/` 驗證基準 | [引擎說明](app/README.md) |
| `knowledge/` | 三師教材與規則原始資料 | [知識庫說明](knowledge/README.md) |
| `tools/` | 資產產生、OCR、對跑與驗證工具 | [開發與維護指南](docs/開發與維護指南.md) |
| `docs/` | 使用手冊、維護指南、工作日誌與驗收證據 | [文件索引](docs/README.md) |

0.37.0 的 APK 版本、簽章、ZIP 和 13 個內含資產已核對。Dart 105 張命盤與共用資產零差異。[新版驗證與操作](docs/時間軸報告與命盤資料管理_v0.37.0.md)

```powershell
# 專案根目錄：Python + Node
python tools/run_tests.py

# Flutter 目錄
cd flutter_app
flutter pub get
flutter analyze
flutter test
dart run tool/parity.dart
```

工具鏈、簽章、英文路徑建置、資產同步與截圖更新步驟，請見[開發與維護指南](docs/開發與維護指南.md)。

## 專案範圍

本專案用於個人教材整理、術數學習與回顧。星性推論、規則評分與 AI 回答應搭配原始資料核對；定盤符合項數並非時辰機率。教材與影音不因存放在版本庫就取得再散布授權，對外提供前需另行確認權利。
