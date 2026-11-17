# Flutter 版（Android / iOS 可安裝）

同一套排盤引擎的 Dart 實作，加上原生介面。**目前版本 0.24.3：Android APK 與 iOS 未簽名 .ipa（GitHub Actions 產出）皆已產出。**

## 現況

| 項目 | 狀態 |
|---|---|
| 引擎 `lib/ziwei.dart` | ✅ 完成，與 Python／JS 版 **105 張盤完全一致** |
| 知識庫 `assets/kb.json` | ✅ 304 條 |
| 介面 `lib/main.dart` | ✅ 十二宮、點擊解讀、分享圖、主題報告、三師並列（簡少年／吳明光＋逐字稿） |
| 運限選擇／門派 `lib/ziwei.dart` | ✅ 點大限、流年切換；流月→流日→流時（大耕入門班 p021–022，盤面取最內三層）；門派設定：庚干、晚子時、閏月（0.23.0 起預設「月中」：閏月 16 日起算下個月，與 iztro 等多數排盤程式相同；舊版設定的「本月」啟動時轉換一次）；`test/school_flow_test.dart` |
| 使用者資料 `lib/library_data.dart` | ✅ `library.json` 保存命盤、設定、學習、事件、定盤判讀、合盤對象與出生地；沿用舊 `history.json`／`settings.json`，支援完整備份與合併還原 |
| 0.11.0 功能 | ✅ 姓名分類備註、農曆輸入、教材搜尋、收藏／已讀／筆記、影片時間跳播、事件定盤、雙向合盤、飛星／自化、轉宮、TXT／PDF、自訂歷史時區；原生功能待實機確認 |
| 0.12.0–0.13.0 功能 | ✅ 雙胞胎立極、大耕 70 張紫微牌卡、流日日曆與 12 時辰流時、AI 解讀助教（本地三師＋Gemini BYOK）、隱私遮罩、深色模式、多款分享版型、簡少年全息健康圖、WebDAV 同步、Windows 桌面版 |
| 0.14.0–0.17.0 功能 | ✅ 語音輸入生辰（國語／台語／英文）、宮干飛星連線與自化忌標註、四化追蹤鏈（祿／權／科／忌轉）、命盤儲存分類升級、簡少年紫微占卜、一生大運走勢圖 |
| 0.18.0 功能 | ✅ 神煞雜曜 33 顆（盤面可開關、宮位意涵、落宮一覽）、依格局反查生日、語音朗讀（Android TTS）、寬螢幕三欄排版＋鍵盤操作、命盤多標籤與同類盤統計、吳明光 61 分節秒數全量校對與逐字稿錯字校正 |
| 0.19.0 功能 | ✅ iOS 原生橋接（檔案選取／儲存、PDF、影片跳播、語音辨識、城市搜尋、時區、語音朗讀）；Windows 語音朗讀（SAPI）；PWA 與 Python 版同步門派設定、雙胞胎立極、流月／流日／流時 |
| 0.20.0 功能 | ✅ 一鍵主題式診斷報告（綜合燈號、三步推論、判斷式、化解錦囊、延伸觀看）；PWA 補齊神煞雜曜、大運走勢、紫微占卜；Python 神煞雜曜 |
| 0.21.0 功能 | ✅ PWA 補齊四化追蹤鏈、反查尋盤、命盤標籤與統計（與 Flutter 版對跑 6509 項 0 差異）；修正四化追蹤白話詞庫「交友宮」查不到的問題 |
| 0.22.0 功能 | ✅ 命主、身主；長生、博士、歲前、將前十二神（盤面可開關、宮位意涵、流年歲前將前）；來因宮；向心／離心自化；擇日（九種事項、流日＋流時評分）。十二神與命主身主和 iztro 300 張盤對照一致；三語言對跑 |
| 0.23.0 版面 | ✅ 命盤優先：生辰收成一行摘要（點「修改」展開）；功能收進底部五組導覽列（運勢、分析、占卜、學習、我的），寬螢幕左欄分組列出；運限列改成大限／流年／流月／流日／流時五個分頁，選好一層自動跳下一層；宮格運限宮名預設只顯示最內一層（設定可選兩層或不顯示）；中宮只留基本資料，點一下看命主身主、來因、斗君；四化追蹤時其他宮變淡、連線從宮格內側出發只標序號，完整步驟列在命盤下方 |
| 0.23.0 儲存與紀錄 | ✅ 生辰摘要列有「儲存／已存」鈕；命盤分類 16 個內建＋自建（設定 `customCategories`，長按刪除）；紫微占卦紀錄庫 `lib/divination_records.dart`：分類、組別、標籤、應驗結果、備註，依組別分段、篩選、應驗率，存在 `LibraryData.divinations` 並隨備份匯出；出生地搜尋可輸入英文（`placeAliases`）；飛星連線同宮合併標籤、自動避讓、從宮格內側出發 |
| 課程 `assets/lectures.json` | ✅ 第 12–28 節共 17 課、61 分節，含摘要、重點、回看時間 |
| 引擎對跑 | ✅ `dart run tool/parity.dart` → PASS 105 charts；`dart run tool/stage8.dart` → PASS 6 solar / 15 synastry |
| **Android APK** | ✅ **[`release/ziwei-0.24.3.apk`](release/ziwei-0.24.3.apk)**（0.1.0 起各版皆保留於 `release/`）；0.24.0 起 release 版讀 `android/key.properties` 的正式金鑰（沿用本機 debug keystore，SHA-256 `f6bea6…`，與 0.13–0.23 本機版同憑證，可直接覆蓋安裝）；沒有該檔時退回 debug 簽章 |
| iOS `.ipa` | ✅ GitHub Actions `build-mobile` 的 `ios` job（macos-latest）產出**未簽名** `release/ziwei-ios.ipa`；需 Sideloadly／AltStore 安裝。最低 iOS 15（Flutter 3.50 起；0.19.0–0.32.0 為 iOS 14）；手機桌面名稱「紫微斗數」；原生橋接在 `ios/Runner/AppDelegate.swift` |

版本：`pubspec.yaml` → `0.24.3+28`；package `tw.dageng.ziwei`，minSdk 21、targetSdk 34。

安裝方式：把 `release/` 裡最新的 `ziwei-x.y.z.apk` 傳到 Android 手機（USB、雲端硬碟、LINE 都可以），
點開後允許「安裝不明來源應用程式」即可。**不需要上架、不需要開發者帳號。**

> 這是用 debug keystore 簽的 release APK，自己用沒問題；要上架才需要正式簽章。

0.9.0 已確認與 0.8.0 使用相同簽章。驗收與測試畫面見 [打包驗收](../docs/android_0.9.0_check/驗收結果.md)，課程修正見 [原始影片抽查](../docs/原始影片抽查_0.9.0.md)。

最新功能與驗收界線見 [功能追蹤](../docs/功能實作追蹤.md)、[未來功能待辦](../docs/未來功能待辦.md)及[工作日誌 2026-11-07](../docs/工作日誌_2026-11-07.md)（0.14.0–0.17.0）、[工作日誌 2026-11-09](../docs/工作日誌_2026-11-09.md)（0.18.0–0.19.0）、[工作日誌 2026-11-10](../docs/工作日誌_2026-11-10.md)（0.20.0–0.23.0）。

## 在你自己電腦上重新建置

```bash
cd flutter_app
flutter create . --platforms=android,ios --org tw.dageng --project-name ziwei
flutter pub get
flutter build apk --release   # 產出 build/app/outputs/flutter-apk/app-release.apk
```

> ⚠️ **專案路徑不能有中文**。Android Gradle Plugin 會直接擋掉（`Your project path contains non-ASCII characters`）。
> 若放在中文資料夾，複製到 `C:\ziwei_build` 這類路徑再編譯即可（這次的 APK 就是這樣產出的）。

### 專案已套用的建置設定

`flutter create` 預設產生 Gradle 7.6.3 / AGP 7.3，與機器上的 JDK 21 不相容，已調整為：

| 項目 | 值 | 原因 |
|---|---|---|
| Gradle | 8.7（指向本機快取 zip） | 支援 JDK 17/21 |
| AGP | 8.3.2 | 與 Gradle 8.7、JDK 17 相容 |
| Kotlin | 1.9.24 | 同上 |
| `compileOptions` / `kotlinOptions` | Java 17 / jvmTarget 17 | 避免 JVM-target 不一致 |
| `android.overridePathCheck` | true | 允許非 ASCII 路徑（僅在 ASCII 副本中有效） |

為降低建置負載，Gradle 使用 1536 MB heap、單 worker、不平行，Kotlin 在同一程序編譯；本次使用 JDK 17。現有平台資料已齊全，日常建置不需要重跑 `flutter create`。

## iOS：三條可行路徑

| 方式 | 做法 | 限制 |
|---|---|---|
| **GitHub Actions**（✅ 已在用） | push `flutter_app/**` 自動觸發 `.github/workflows/mobile.yml`，到 Actions 頁下載 `ziwei-ios-ipa` artifact | 產出**未簽名** `.ipa`，要用 Sideloadly／AltStore 搭配 Apple ID 安裝（免費帳號 7 天要重簽） |
| 借一台 Mac | `flutter build ios` → Xcode `Product → Archive` → 匯出 `.ipa` | 需要 macOS + Xcode 15 + CocoaPods |
| 雲端 Mac | MacStadium、MacInCloud 等租用 | 按小時計費 |

Windows 上**不可能**產出 `.ipa`：Flutter 在 Windows 版根本沒有 `flutter build ios` 這個子命令（實測：`Could not find a subcommand named "ios"`），而且 iOS 編譯必須用 Apple 的 toolchain。

## 專案結構

```
flutter_app/
├── pubspec.yaml           # 依賴：share_plus、path_provider
├── analysis_options.yaml  # flutter_lints
├── lib/
│   ├── ziwei.dart         # 排盤引擎（純 Dart，零依賴）
│   ├── kb.dart            # 知識庫載入與查詢
│   ├── main.dart          # 主介面：表單 + 十二宮 + 解讀 + 分享
│   ├── *_engine.dart 等   # 占卜、大運走勢、四化追蹤等純 Dart 計算
│   └── *_ui.dart          # 各功能頁面（共 40 餘檔）
├── android/               # 已產生並調整過建置設定
├── ios/                   # AppDelegate.swift 原生橋接；需 macOS（或 GitHub Actions）編譯
├── release/
│   ├── ziwei-0.24.1.apk   # 最新 Android 安裝檔
│   └── ziwei-ios.ipa      # 未簽名 iOS 安裝檔（CI 產出）
├── assets/
│   ├── kb.json            # 304 條知識庫
│   ├── lectures.json      # 吳明光課程分節
│   ├── patterns.json / topics.json / teachers.json
│   └── expected.json      # 105 張盤的標準答案（對跑用）
├── test/                  # flutter test
├── windows/runner/        # tts_channel.cpp：Windows SAPI 語音朗讀
└── tool/                  # parity.dart、stage8.dart、test_*.dart（純 Dart 測試）、
                           # export_school_flow.dart（產生 Python／JS 對跑資料）
```

`lib/ziwei.dart` 不 import 任何 Flutter 套件，所以**不需要 Flutter 就能驗證**：

```bash
dart run tool/parity.dart
# PASS  0 problems / 105 charts
```

這比「看起來會動」可靠：105 張盤的農曆、命宮、身宮、五行局、紫微位置、十二宮星曜／四化／大限，
以及流年疊宮的年齡、大限、流年、小限、斗君、流月，全部與 Python 版逐項比對。

## 介面

- 上方：日期、時間、性別、流年（可直接改年份）
- 中間：十二宮方格（本命宮名、星曜四化上色、流年／大限層、大限歲數）
- 點任一宮 → 底部面板：宮位意義 → 各星說明 → 雙星組合（可展開補充段落，附講義頁碼）
- 右上：分享（截圖成 PNG，走系統分享面板）

## 已知限制

1. 原生選檔、影片跳播、PDF 外觀／分享、城市服務、系統歷史時區、語音辨識、語音朗讀需 Android 實機驗收；元件測試使用模擬原生通道。
2. iOS 原生橋接（0.19.0）在 Windows 上無法編譯，由 GitHub Actions 的 `ios` job 編譯（0.19.0、0.20.0 皆通過）；.ipa 尚無安裝實測紀錄。
3. Windows 執行檔需在系統開啟「開發人員模式」才能 `flutter build windows`；語音朗讀的 C++ 程式已用 MSVC 單獨編譯並實際朗讀測試。
4. PWA（`mobile/`）與 Python（`app/`）已同步核心排盤（含門派、雙胞胎、流月／流日／流時），PWA 另有神煞雜曜、大運走勢、紫微占卜（0.20.0）與四化追蹤鏈、反查尋盤、標籤統計（0.21.0）；0.22.0 的命主身主、十二神、來因宮、向心離心自化、擇日三端同步。Python 版只有計算，沒有這些介面功能。
5. `flutter create` 會覆寫 `test/` 與部分平台檔，第一次執行前請先確認 `lib/` 不被動到。

## 授權

`assets/kb.json` 內含講義原文（`verbatim: true` 條目）。**自己裝在手機上用沒問題**；
要上架或散布前必須取得授權。
