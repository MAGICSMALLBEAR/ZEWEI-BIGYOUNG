# Flutter 版（Android / iOS 可安裝）

同一套排盤引擎的 Dart 實作，加上原生介面。**Android 安裝檔已產出；iOS 需 macOS 或 CI。**

## 現況

| 項目 | 狀態 |
|---|---|
| 引擎 `lib/ziwei.dart` | ✅ 完成，與 Python／JS 版 **105 張盤完全一致** |
| 知識庫 `assets/kb.json` | ✅ 304 條 |
| 介面 `lib/main.dart` | ✅ 十二宮、點擊解讀、分享圖、主題報告、三師並列（簡少年／吳明光＋逐字稿） |
| 運限選擇／門派 `lib/ziwei.dart` | ✅ 點大限、流年切換；流月→流日→流時（大耕入門班 p021–022，盤面取最內三層）；門派設定：庚干、晚子時、閏月；`test/school_flow_test.dart` |
| 使用者資料 `lib/library_data.dart` | ✅ `library.json` 保存命盤、設定、學習、事件、定盤判讀、合盤對象與出生地；沿用舊 `history.json`／`settings.json`，支援完整備份與合併還原 |
| 0.11.0 功能 | ✅ 姓名分類備註、農曆輸入、教材搜尋、收藏／已讀／筆記、影片時間跳播、事件定盤、雙向合盤、飛星／自化、轉宮、TXT／PDF、自訂歷史時區；原生功能待實機確認 |
| 課程 `assets/lectures.json` | ✅ 第 12–28 節共 17 課、61 分節，含摘要、重點、回看時間；已包含於 0.9.0 APK |
| 引擎對跑 | ✅ `dart run tool/parity.dart` → PASS 105 charts；`dart run tool/stage8.dart` → PASS |
| **Android APK** | ✅ **[`release/ziwei-0.11.0.apk`](release/ziwei-0.11.0.apk)**：12 項功能已實作，38 項測試／分析／release 編譯通過。版本、教材資產與簽章核對通過，和 0.10.0 同憑證；本次未做裝置安裝驗收，未啟動模擬器 |
| iOS `.ipa` | ⏳ Windows 不支援 `flutter build ios`；需 macOS 或 GitHub Actions |

APK 資訊（`aapt dump badging` 實測）：

```
package: tw.dageng.ziwei  versionName 0.11.0  versionCode 13  compileSdk 34
minSdk 21  targetSdk 34  application-label: 紫微斗數
sha256 5ed212226cbf385da2904a5bed2ead45d45af688560348f1650d889bfbf67e30
```

安裝方式：把 `release/` 裡最新的 `ziwei-x.y.z.apk` 傳到 Android 手機（USB、雲端硬碟、LINE 都可以），
點開後允許「安裝不明來源應用程式」即可。**不需要上架、不需要開發者帳號。**

> 這是用 debug keystore 簽的 release APK，自己用沒問題；要上架才需要正式簽章。

0.9.0 已確認與 0.8.0 使用相同簽章。驗收與測試畫面見 [打包驗收](../docs/android_0.9.0_check/驗收結果.md)，課程修正見 [原始影片抽查](../docs/原始影片抽查_0.9.0.md)。

最新操作與驗收界線見 [0.11.0 功能與驗收](../docs/0.11.0_功能與驗收.md)、[功能追蹤](../docs/功能實作追蹤.md)及[工作日誌](../docs/工作日誌_2026-11-05.md)。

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
| **GitHub Actions**（最快，不用買 Mac） | 把專案推上 GitHub，跑 `.github/workflows/mobile.yml` 的 `ios` job | 產出**未簽名** `.ipa`，要用 Sideloadly／AltStore 搭配 Apple ID 安裝（免費帳號 7 天要重簽） |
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
│   └── main.dart          # 介面：表單 + 十二宮 + 解讀 + 分享
├── android/               # 已產生並調整過建置設定
├── ios/                   # 已產生；需 macOS 才能編譯
├── release/
│   └── ziwei-0.11.0.apk   # 最新 Android 安裝檔
├── assets/
│   ├── kb.json            # 304 條知識庫
│   └── expected.json      # 105 張盤的標準答案（對跑用）
└── tool/parity.dart       # 引擎對跑：dart run tool/parity.dart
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

1. 0.11.0 原生選檔、影片解碼／跳播、PDF 外觀／分享、城市服務與系統歷史時區需 Android 實機驗收。元件測試使用模擬原生通道。
2. 分享圖目前是「畫面截圖」，1080×1080 的專用版面在 `mobile/share.js`，尚未移植到 Dart。
3. 深色模式未調整（跟隨系統會偏亮）。
4. `flutter create` 會覆寫 `test/` 與部分平台檔，第一次執行前請先確認 `lib/` 不被動到。
5. 本次 12 項功能以 Android 為交付平台；PWA／Python 未同步，iOS 尚缺原生檔案、影片、PDF、地理與時區橋接。

## 授權

`assets/kb.json` 內含講義原文（`verbatim: true` 條目）。**自己裝在手機上用沒問題**；
要上架或散布前必須取得授權。
