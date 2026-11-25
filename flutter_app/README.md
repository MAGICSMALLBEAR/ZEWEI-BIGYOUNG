# Flutter App

**目前版本 0.51.0+54，Android APK 已打包**。Dart 引擎與 Android／iOS／Windows 介面，主畫面以十二宮命盤為中心。

[回專案首頁](../README.md) · [圖文使用手冊](../docs/使用手冊.md) · [開發與維護指南](../docs/開發與維護指南.md)

0.47.0 的盤面畫筆標註（線、螢光筆、箭頭、圈框、文字與橡皮擦，筆跡隨命盤與完整備份）見[改版紀錄](../CHANGELOG.md)。0.39.0 的 WebDAV 端對端加密與 App 啟動鎖（PIN／生物辨識）見[0.39.0 說明](../docs/隱私與資料安全強化_v0.39.0.md)。0.38.0 的加密備份、WebDAV 歷史選版、精確節氣比較、`.xlsx` 匯入、報告範本／PDF 排版、複習卡進階管理與待回驗推播見[0.38.0 操作說明](../docs/加密備份節氣與進階管理_v0.38.0.md)。

0.35.0 新增功能入口與驗證結果見[五項功能操作說明](../docs/五項功能交付與操作_2026-11-18.md)。下方截圖仍為 0.34.0。

## 先看使用方式

<img src="../docs/images/manual/01-home.png" width="280" alt="0.34.0 命盤首頁，顯示生辰、運限、十二宮與底部導覽列">

首次使用、生辰輸入、運限、合盤、AI、定盤及備份步驟統一維護在[圖文使用手冊](../docs/使用手冊.md)，此處提供開發入口。

## 執行與驗證

在此目錄執行：

```powershell
flutter pub get
flutter devices
flutter run
flutter analyze
flutter test
dart run tool/parity.dart
```

Dart 對跑會讀取上層 `app/fixtures/` 及 `knowledge/`，請保留整個專案結構。現在的本機工具鏈為 Flutter 3.50.0、Dart 3.14、JDK 17；完整配置見[開發指南](../docs/開發與維護指南.md)。

## 檔案導覽

| 位置 | 內容 |
|---|---|
| `pubspec.yaml`／`pubspec.lock` | 版本、依賴、資產與字型 |
| `lib/main.dart` | App 入口、主畫面狀態與 `part` 組裝 |
| `lib/layout_ui.dart`／`wide_layout.dart` | 手機五組導覽與桌面三欄版面 |
| `lib/*_part.dart`／`*_ui.dart` | 生辰、運限、宮位詳情、學習、分享及各功能頁 |
| `lib/ziwei.dart` 與各引擎檔 | 曆法、安星、運限、主題、四化、合盤與定盤 |
| `lib/library_data.dart` | 個人資料、完整備份、合併及本機敏感設定隔離 |
| `lib/ai_assistant*.dart`／`ai_context.dart` | 本地摘要、Gemini 多輪問答與教材脈絡 |
| `assets/` | 產生後教材、規則、城市、黃曆與字型 |
| `test/` | 功能與介面回歸；預設 `flutter test` 在此執行 |
| `tool/` | 對跑、延伸基準匯出與手冊截圖工具 |
| `android/`、`ios/`、`windows/` | 平台配置、權限及原生橋接 |
| `release/` | 本機 APK／IPA 交付資料；二進位由 Git 排除 |

## 平台交付狀態

| 平台 | 狀態 |
|---|---|
| Android | 本機 Release APK `release/ziwei-0.47.0.apk`。支援 Android 7.0 以上，targetSdk 36。v2 簽章與 0.46.0 相同，可覆蓋安裝 |
| iOS | Actions 產生未簽名 `.ipa`，最低 iOS 15；需自行簽署側載，仍待實機驗收 |
| Windows | 寬螢幕三欄、方向鍵切宮、PageUp／PageDown 換流年；完整桌面建置及原生能力仍待實機驗收 |

APK 本體未加入 Git，GitHub 可從 [build-mobile 的成功執行紀錄](https://github.com/MAGICSMALLBEAR/ZEWEI-BIGYOUNG/actions/workflows/mobile.yml) 取得有效期限內的 artifact。CI 沒配置正式金鑰會退回 debug 簽章，下載後請核對。

## Android 建置與簽章

Android 工具鏈需使用英文路徑副本，例如 `C:\ziwei_build`；先同步最新來源再執行 `flutter build apk --release`。本機正式金鑰由 `android/key.properties` 指向 keystore，兩者均不可加入 Git。

每次發版核對版本碼、簽章、APK 雜湊與資產，步驟見[Android Release APK](../docs/開發與維護指南.md#6-android-release-apk)。原生系統選檔、PDF、影片、語音與通知能力依[實機驗收清單](../docs/實機驗收清單_v0.24.0.md)檢查。

## 重製手冊圖例

```powershell
flutter test tool/capture_manual_screens.dart --reporter expanded
```

輸出到 `../docs/images/manual/`，只使用虛構資料與本機元件渲染，不呼叫 Gemini。需有產生器指定的中文字型與 Flutter 路徑，詳見[截圖維護說明](../docs/開發與維護指南.md#8-重製手冊截圖)。
