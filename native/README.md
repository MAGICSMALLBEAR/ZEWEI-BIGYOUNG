# 原生殼（Capacitor）：Android / iOS

`mobile/` 是可直接用的 PWA；這個資料夾是把它包成商店 App 的殼。
同一份 HTML，Android 與 iOS 各包一個原生專案。

## 現況

| 步驟 | 狀態 |
|---|---|
| 專案骨架（`package.json`、`capacitor.config.json`） | ✅ 已建立 |
| 網頁資產同步到 `www/` | ✅ 已同步（8 個檔案、216 KB） |
| `npm install` + `cap add` + `cap sync` | ⏳ 需要網路（此機器連不到 npm registry） |
| 產出 `.apk` / `.aab` | ⏳ 需要 JDK 17 + Android SDK |
| 產出 `.ipa` | ⏳ 需要 macOS + Xcode 15 + CocoaPods（Windows 無法編譯 iOS） |

## 在有網路的機器上，三步完成

```powershell
# 1. 同步網頁資產
powershell -ExecutionPolicy Bypass -File tools\pack_native.ps1 -SyncOnly

# 2. 安裝相依並建立原生專案（需要網路）
cd native
npm install
npx cap add android
npx cap add ios

# 3. 之後每次改網頁，只要重新同步
npx cap sync
```

或一支腳本做完：`powershell -File tools\pack_native.ps1`

## 開專案

```powershell
npx cap open android     # Android Studio（JDK 17 + Android SDK）
npx cap open ios         # Xcode（僅 macOS）
```

- Android 產出：`Android Studio → Build → Generate Signed Bundle / APK`
- iOS 產出：`Xcode → Product → Archive → Distribute App`

## 上架要準備

| 項目 | 內容 |
|---|---|
| Apple | 開發者帳號 US$99/年、App Store Connect 建 App、隱私權政策網址 |
| Google | 開發者帳號 US$25 一次性、Play Console 建 App、資料安全表單 |
| 共同 | 圖示與截圖、App 名稱（不可用「大耕」「紫微攻略」等他人品牌） |
| 內容 | 命理類 App 需標示「僅供參考，不構成醫療／法律／投資建議」 |

## 原生殼能多做什麼

PWA 做不到、包殼後可以：

- 存 SQLite（命盤不因系統回收而消失）
- 本機通知／推播（提醒流年、生日）
- 內購（訂閱解鎖進階解讀）
- 分享圖片直接寫入相簿（`@capacitor/filesystem` + `@capacitor/share`）

## 注意

- `www/` 是產物，改東西請改 `mobile/`，再跑同步。
- `sw.js` 在原生殼裡不需要（資產已在本機），但留著不影響。
- `server.androidScheme: "https"` 是為了讓 `navigator.clipboard`、`share` 等 API 正常運作。
