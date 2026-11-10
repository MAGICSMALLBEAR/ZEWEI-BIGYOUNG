# 手機版（Android / iOS）

同一份程式，用瀏覽器就能在兩支手機上開：**不用安裝、可加到主畫面、離線可用**。
引擎是 JavaScript，全部計算都在手機端完成，不上傳生日。

## 直接開

### 1. 電腦上起一個伺服器（測試用）

```powershell
cd mobile
python -m http.server 8765
```

手機連同一個 Wi-Fi，開 `http://<電腦IP>:8765/`。

### 2. 部署到網路（正式用）

把 `mobile/` 整個資料夾丟到任何靜態空間即可（GitHub Pages、Cloudflare Pages、Netlify、自家主機）。
需求只有一個：**HTTPS**（PWA 與 service worker 必要條件）。

### 3. 加到主畫面

- **Android（Chrome）**：右上選單 →「安裝應用程式」／「加到主畫面」
- **iOS（Safari）**：分享鈕 →「加入主畫面」

之後就從主畫面開啟，長得像原生 App（全螢幕、無網址列），第一次載入後可飛航模式使用。

## 檔案

| 檔案 | 內容 |
|---|---|
| `index.html` | 介面：日期／時間／性別／流年 + 十二宮 + 解讀面板 |
| `ziwei.js` | 排盤引擎（曆法、安星、大限／流年／小限／斗君、流月／流日／流時、門派設定、雙胞胎立極）— 與 Python、Flutter 版逐條對應 |
| `school_flow_test.mjs` | 門派／雙胞胎／流月流日流時對跑（`node school_flow_test.mjs`，對照 `app/fixtures/school_flow.json`） |
| `tools.js` | 四化追蹤鏈（含白話因果、化解錦囊、祿隨忌走）、反查尋盤（可分段執行）、命盤標籤與統計 — 與 Flutter 版逐條對應 |
| `tools_test.mjs` | 上面三項對跑（`node tools_test.mjs`，對照 `app/fixtures/tools.json`，由 `flutter_app/tool/export_tools.dart` 產生） |
| `zeri.js` | 擇日：九種事項，依流日、流時四化落宮評分 — 與 Flutter 版 `zeri.dart` 逐條對應 |
| `zeri_test.mjs` | 擇日對跑（對照 `app/fixtures/zeri.json`，由 `flutter_app/tool/export_zeri.dart` 產生） |
| `gods_test.mjs` | 命主身主、十二神（`shensha.js`）、來因宮與向心／離心自化（`tools.js`）：對照 Flutter 版 `app/fixtures/gods.json` 與 iztro 300 張盤 `app/fixtures/iztro_gods.json` |
| `shensha.js` / `fortune_curve.js` / `divination.js` | 神煞雜曜、一生大運走勢圖、簡少年紫微占卜 |
| `kb.js` | 知識庫 304 條（`window.KB`，由 `tools/build_kb_js.py` 產生） |
| `app.js` | 畫面邏輯：排盤、點宮位開解讀、組合比對、分享圖／匯出／匯入 |
| `share.js` | 分享圖版面（1080×1080 PNG，可下載或走系統分享） |
| `manifest.webmanifest` | PWA 設定（名稱、圖示、全螢幕） |
| `sw.js` | 離線快取 |
| `icon-180.png` / `icon-512.png` | 主畫面圖示 |
| `parity.mjs` | JS ↔ Python 對跑（105 張盤） |
| `dom_test.mjs` | 無瀏覽器 smoke test（12 宮、解讀面板、各功能面板操作） |

## 驗證

```
node parity.mjs             PASS  0 problems / 105 charts   # 與 Python 版完全一致
node school_flow_test.mjs   PASS 門派／雙胞胎／流月流日流時／神煞雜曜 21051 項
node tools_test.mjs         PASS 四化追蹤鏈／反查尋盤／標籤統計 6509 項
node gods_test.mjs          PASS 命主身主／十二神／來因宮／向心離心自化 3615 項
node zeri_test.mjs          PASS 擇日 20306 項
node dom_test.mjs           PASS  0 problems / 304 KB entries
node share_test.mjs         PASS  0 problems / 137 text ops
```

## 版面（0.23.0）

- **生辰摘要列**：頂端一行顯示生日、時間、性別與出生地，點一下展開表單；按「排盤」後自動收合。
- **運限列**：大限、流年兩個分頁加「流月・日・時」入口。下排只列目前分頁的選項，選大限後自動跳到該大限的十年流年；選中的那一顆會捲到畫面中間。流年輸入框也在這一列。
- **宮格**：運限宮名預設只顯示流年一層，「門派與盤面設定」可改兩層或不顯示。
- **中宮**：只留西曆、農曆、命身宮、流年、大限與圖例，點一下看命主、身主、來因、斗君。
- **儲存**：摘要列右邊「☆ 儲存」可取名、選分類（16 個內建，可自建、✕ 刪除）、加標籤與備註；已儲存的顯示「★ 已存」，不受 100 筆紀錄上限影響。「紀錄」可依分類篩選。
- **出生地**：表單上方搜尋框可輸入中文或英文（含 Kaohsiung、Hsinchu 等舊拼法、「Taipei, Taiwan」），只剩一個城市時直接選取。
- **占卦紀錄庫**：起卦後「存入占卦紀錄」，可設分類、組別、標籤、應驗結果與備註；紀錄庫預設依組別分段，可搜尋與依分類／組別／標籤／應驗篩選，顯示應驗率。存在本機 `ziwei.divinations`。
- **閏月**：預設「月中」（閏月 1–15 日算本月、16 日起算下個月，與 iztro 等多數排盤程式相同），可在「門派與盤面設定」改本月或下月。
- **底部導覽列**：運勢（擇日、大運走勢、四化追蹤、流月流日流時）、分析（神煞、定盤、合盤、反查尋盤、標籤統計）、占卜、學習（課程）、我的（紀錄、分享圖、匯出、匯入、門派與盤面設定）。只有一項的組直接開啟。

## 進階功能（底部導覽列）

| 功能 | 內容 |
|---|---|
| 🔁 四化追蹤 | 選起點宮與祿／權／科／忌，一路追到同宮自化、閉環或第 8 步；附白話因果、受沖宮化解錦囊、祿隨忌走比對；四個生活情境一鍵帶入 |
| 🔍 反查尋盤 | 星曜落宮、星曜在地支、生年四化、格局、身宮、五行局、空宮等條件同時成立，反查 1900–2100 間的出生日期與時辰；分段掃描並顯示進度，最多 500 筆，點結果即排盤 |
| 🏷 標籤統計 | 命盤紀錄（本機最多 100 筆）可加多個標籤、依命宮主星建議標籤；依標籤篩選後，統計命宮主星、生年四化落宮、五行局、身宮等分布 |
| 📅 擇日 | 選事項（簽約、求職、考試、求財、開業、搬家、感情、出行、就醫）與 30／60／90 天，列出最適合與該避開的日子、每天最好的三個時辰與評分理由；點一天即開該日流日、流時盤 |
| ✨ 神煞 | 神煞雜曜與十二神速查；可開關宮格顯示神煞、十二神（長生／博士／歲前／將前）、向心／離心自化標記。盤心顯示命主、身主、來因宮，宮格以「因」標出來因宮 |

`parity.mjs` 比對的是：農曆日期、年干支、命宮、身宮、五行局、紫微位置、
十二宮的宮名／宮干／星曜／四化／大限，以及流年疊宮的年齡、大限、流年、小限、斗君、流月。

## 分享圖與匯出

| 按鈕 | 行為 |
|---|---|
| 分享圖 | 畫出 1080×1080 命盤 PNG：手機走系統分享（LINE、訊息、存相簿），桌機直接下載 |
| 匯出 | 生日＋流年存成 `ziwei-YYYY-MM-DD.json`，換手機或清快取後可還原 |
| 匯入 | 選 JSON，自動填回表單並重排 |

iOS 的 Safari 對 `<a download>` 支援不完整，所以手機優先走 `navigator.share`。
分享圖的版面（`share.js`）與繪製分離，沒有瀏覽器也能測。

## 要上架 App Store / Google Play

PWA 不會出現在商店。兩條路：

| 方式 | 做法 | 工作量 | 適合 |
|---|---|---|---|
| **Capacitor**（推薦） | 同一份 HTML 包成 iOS/Android 專案，產出 `.ipa` / `.aab` | 小（1–2 天設定，加上帳號與送審） | 想快速上架、程式碼不變 |
| Flutter | UI 重寫，引擎移植成 Dart | 大（數週） | 想要更順的原生動畫、更深的系統整合 |

Capacitor 起手：

```bash
npm i -g @capacitor/cli
npx cap init 紫微斗數 com.example.ziwei --web-dir=mobile
npx cap add ios && npx cap add android
npx cap sync
```

上架成本：Apple 開發者帳號 US$99/年、Google Play US$25（一次性）。

## iOS 的幾個限制（PWA 模式）

1. **不能推播**（iOS 16.4 起支援 Web Push，但需加到主畫面）。
2. **本機儲存可能被系統回收**：命盤資料建議做「匯出／匯入」，或包成 App 後改存 SQLite。
3. **不能背景計算**：所有計算都在前景完成（本程式排一張盤 < 10ms，沒問題）。
4. **Safari 對 `input[type=date]` 的樣式**與 Chrome 不同，已用系統原生控件避開。

## 重建知識庫

改完 `knowledge/base.json` 後：

```powershell
python tools\build_kb_js.py     # 重新產生 mobile/kb.js
node mobile\parity.mjs          # 引擎沒動就不用跑
```

## 授權提醒

`kb.js` 內含講義原文（`verbatim: true` 的條目）。**部署到公開網址等同散布**，
上線前必須取得授權，否則只能在自己裝置或內部網路使用。
