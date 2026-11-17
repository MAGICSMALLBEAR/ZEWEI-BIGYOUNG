# 紫微斗數排盤與三師解讀（私人自用）

依大耕老師、簡少年、吳明光三位老師的講義與課程整理的紫微斗數 App：離線排盤、運限疊盤、格局與主題報告、三師說法並列、課程與講義原文。只供自己使用，不上架、不公開分享。

- 目前版本：見 [`flutter_app/pubspec.yaml`](flutter_app/pubspec.yaml) 的 `version`（**0.33.0+35**）；改版紀錄在 [CHANGELOG.md](CHANGELOG.md)。
- 安裝檔：[`flutter_app/release/`](flutter_app/release/) 只放最新一版 Android APK（目前為 `ziwei-0.33.0.apk`）；iOS 由 GitHub Actions 產出未簽名 .ipa。
- 本版（0.33.0）包含：AI 助教附整張命盤、命盤庫標記「時辰不詳」，以及童限切換、自訂博士／歲前／將前與亮度名稱、第三胎起手動立極、1600–2600 年排盤（見[規格與驗證](docs/四項功能擴充規劃_2026-11-17.md)）；PWA 快取 `ziwei-v34`。

## 專案結構

| 資料夾 | 內容 |
|---|---|
| [`flutter_app/`](flutter_app/) | 主力 App（Android／iOS／Windows）。`lib/main.dart` 是主畫面，功能拆在 `*_part.dart` 與各 `*_ui.dart` |
| [`mobile/`](mobile/) | Web PWA：純 HTML／JS，離線可用；功能與 App 齊平，備份格式互通 |
| [`app/`](app/) | Python 排盤引擎與命令列工具，當作三語言對跑的基準；`app/fixtures/` 放對照資料（含 `expected.json`） |
| [`knowledge/`](knowledge/) | 三師知識庫原始 JSON（星曜、格局、主題、本命主題、課程大綱） |
| [`tools/`](tools/) | 建知識庫、OCR、產生對照基準、跑全部測試的腳本 |
| [`docs/`](docs/) | 工作日誌、功能追蹤、待辦、實機驗收清單、審視報告 |
| `ocr/`、`_pages/` | 講義 OCR 文字與頁面圖（中間產物，大部分不進版控） |

教材原檔（PDF、影片）不進版控，放在專案根目錄供工具讀取。

## 測試

```powershell
python tools/run_tests.py                    # Python 引擎＋PWA（Node）全部測試，含三語言對跑
cd flutter_app; flutter analyze; flutter test # Flutter
cd flutter_app; dart run tool/parity.dart     # Dart 對跑 105 張盤
node tools/pwa_browser_check/check.mjs       # PWA 真瀏覽器檢查（延遲載入、新版提示；需 Edge 或 Chrome）
```

改了排盤或主題引擎，先跑 `python tools/make_parity_cases.py` 重新產生 `app/fixtures/expected.json`，再跑上面三套。

GitHub Actions：`test.yml` 跑三套測試；`mobile.yml` 在 `flutter_app/` 有變動時建 Android APK 與 iOS .ipa。

## 建置 Android APK

工具鏈：Flutter 3.50.0、Android Gradle Plugin 9.3.1、Gradle 9.5.0、Kotlin 2.4.20（AGP 內建）、JDK 17。Windows 上 `flutter pub get` 會提醒開啟「開發人員模式」（外掛 symlink），只影響 Windows 桌面版建置，測試與 APK 建置不受影響。

Android Gradle Plugin 不接受中文路徑，要在英文路徑的副本建置：

1. 把 `flutter_app` 的 `lib`、`assets`、`android`、`test`、`tool`、`pubspec.*` 同步到 `C:\ziwei_build`。
2. 在 `C:\ziwei_build` 執行 `flutter build apk --release`。
3. 把 `build\app\outputs\flutter-apk\app-release.apk` 複製回 `flutter_app/release/ziwei-<版本>.apk`，舊版移出專案。

簽章金鑰在 `flutter_app/android/key.properties`（不進版控）；同一把金鑰簽的新版可以直接覆蓋安裝。

## PWA

`mobile/` 直接用任何靜態伺服器開 `index.html` 即可。改版時記得調高 `mobile/sw.js` 的 `CACHE` 版號，已安裝的使用者才會收到「有新版本」提示。

## 文件

- [功能實作追蹤](docs/功能實作追蹤.md)：每項功能的實作與驗收重點
- [未來功能待辦](docs/未來功能待辦.md)：還沒做的與規劃
- [實機驗收清單](docs/實機驗收清單_v0.24.0.md)：要在真手機上測的項目與順序
- [全面審視報告](docs/專案全面審視報告_2026-11-11.md)
- 工作日誌：`docs/工作日誌_YYYY-MM-DD.md`
