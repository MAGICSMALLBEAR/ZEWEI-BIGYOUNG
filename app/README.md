# 紫微斗數排盤引擎（原型）

以「大耕老師講義」的星曜組合表為驗收標準的排盤實作。
純標準庫 + Pillow，無外部依賴，可離線執行。

## 快速開始

```powershell
python cli.py 1990-07-12 04:56 男
python cli.py 1990-07-12 04:56 男 --out chart.png
python cli.py 1990-07-12 04:56 男 --year 2026 --overlay overlay.png
python cli.py 1990-07-12 04:56 男 --leap 下月 --twin 2                        # 門派設定、雙胞胎次胎
python cli.py 1700-03-01 00:30 女 --twin 3 --multiple-birth-palace 夫妻 --childhood 小限  # 新增：古例與第三胎手動立極
python cli.py 1990-07-12 04:56 男 --year 2026 --month 3 --day 15 --hour 卯   # 流月／流日／流時
python kb.py           1990-07-12 04:56 男 --year 2026   # 接上知識庫的解讀
python overlay_rules.py 1990-07-12 04:56 男 --year 2026  # 疊宮＋暗合報告
python test_ziwei.py ; python test_periods.py ; python test_kb.py ; python test_overlay_rules.py
```

## 檔案

| 檔案 | 內容 |
|---|---|
| `lunar.py` | 西曆↔農曆。Meeus 朔望＋太陽視黃經＋ΔT，定朔定氣、無中氣置閏 |
| `ziwei.py` | 安星：命身宮、五行局、起紫微、十四主星、六吉六煞、天馬、紅鸞天喜、天刑天姚咸池、廟旺、星曜五行、生年四化、大限；宮位關係（三方四正、對宮、夾宮、暗合、影響權重、借對宮、宮位轉換） |
| `periods.py` | 運限：大限盤、流年盤、小限、斗君、流月、三盤疊宮、暗合宮（地支六合）；流月／流日／流時盤、農曆轉國曆（與 Flutter 版相同） |
| `palace_tools.py` | 來因宮、向心／離心自化（`python palace_tools.py 1990-07-12 04:56 男`） |
| `zeri.py` | 擇日：九種事項，依流日、流時四化落宮評分（`python zeri.py 1990-07-12 04:56 男 money 2026-11-10 30`） |
| `test_gods.py` | 命主身主、十二神（`shensha.py`）、來因宮與自化：對照 Flutter 版 `fixtures/gods.json` 與 iztro 300 張盤 `fixtures/iztro_gods.json` |
| `test_zeri.py` | 擇日：與 Flutter 版對跑（`fixtures/zeri.json`） |
| `test_school_flow.py` | 門派設定（庚干、晚子時、閏月）、雙胞胎立極、流月／流日／流時：與 Flutter 版對跑（`fixtures/school_flow.json`） |
| `kb.py` | 知識庫查詢：命盤十二宮 → 條目（宮位意義＋星×宮＋星性＋雙星組合） |
| `patterns.py` | 格局判斷式：讀 `knowledge/patterns.json`，找出命中的格局（`python patterns.py 1992-04-06 07:34 男`） |
| `yindong.py` | 三代論與引動：三層疊盤、疊忌／疊祿／煞疊煞／四化疊四化、雙忌找餘忌、主題判斷式 k/4（`python yindong.py 1991-09-29 12:00 男 2016 疾厄`） |
| `topics.py` | 主題報告：感情／事業／財運／健康／親情／人際／心靈，流年 → 大限 → 本命三步驟＋要素＋判斷式＋化忌解方（`python topics.py 1990-07-12 04:56 男 2026 wealth`） |
| `overlay_rules.py` | 疊宮規則引擎：命中講義規則、暗合宮、通用組句、文字報告 |
| `solar_time.py` | 真太陽時：均時差＋出生地經度＋日光節約（台灣 1946–1979、1945 前 UTC+9；中國 1986–1991）、時辰交界提醒 |
| `synastry.py` | 合盤（太歲入卦：年→月→日→時，先帶生肖再帶天干）、四柱、定盤十二時辰候選 |
| `render_chart.py` | 十二宮方格命盤 PNG |
| `render_overlay.py` | 三盤疊宮 PNG（本命／大限／流年／小限同格） |
| `cli.py` | 命令列介面 |
| `test_ziwei.py` | 本命盤驗證（曆法錨點／規則／端到端 105 張） |
| `test_periods.py` | 運限驗證（流年干支四化、大限、小限、斗君、疊宮） |
| `test_kb.py` | 知識庫驗證（304 條、覆蓋率、命盤接條目） |
| `test_overlay_rules.py` | 疊宮規則驗證（暗合六組、規則命中、報告結構） |
| `test_patterns.py` | 格局驗證：34 個格局各一組正反盤面（`fixtures/pattern_boards.json`，JS／Dart 對跑共用）＋講義範例盤回歸 |
| `test_yindong.py` | 引動驗證：吳明光第 26 節兩個疾厄案例（盤面反推生日）＋結構檢查 |
| `test_topics.py` | 主題報告驗證：結論規則、七主題結構、解方條件、吳明光案例 2 健康報告 |
| `test_stage8.py` | 真太陽時（講義截圖上文墨天機的鐘錶／真太陽時 5 組）、四柱、合盤規則、定盤；產出 `fixtures/stage8.json` 供 JS／Dart 對跑 |
| `test_stars.py` | 雜曜／廟旺／宮干驗證：簡少年講義範例盤（文墨天機）＋ iztro 300 張盤；宮位關係規則 |
| `fixtures/` | 外部標準答案：`jian_examples.json`（講義 24 張範例盤的五行局）、`iztro_300.json` |

## 驗證現況

```
test_ziwei.py           PASS  0 problems / 105 charts
test_periods.py         PASS  0 problems
test_kb.py              PASS  0 problems / 304 entries / 105 charts
test_overlay_rules.py   PASS  0 problems / 3 stack rules / 5 anhe rules
test_stars.py           PASS  0 problems / 525 charts
test_patterns.py        PASS  0 problems / 34 patterns
test_yindong.py         PASS  0 problems / 2 cases
test_topics.py          PASS  0 problems / 7 topics
test_stage8.py          PASS  0 problems / 5 solar / 15 synastry pairs
test_gods.py            PASS 命主身主／十二神／來因宮／向心離心自化 3615 項
test_zeri.py            PASS 擇日 20306 項
```

- 春節 19 組、閏月初一 9 組全中
- 入門班「紫微星入十二宮」表：12 個紫微位置同宮星全部吻合
- 初階班雙星組合：7 組規則、每組 3 種對宮組合全部重現
- 105 張真實盤：主星數、天府鏡射、四化、大限順序與方向、命身宮
- 2026 丙午年：流年命宮午、四化為天同祿／天機權／文昌科／廉貞忌
- 知識庫 304 條：14 主星 × 12 宮＋4 煞 × 12 宮全覆蓋，56 組雙星組合（一組一摘要）
- 暗合宮：六組配對與進階班 p10 的例子完全一致
- 簡少年講義 ch11-26 p113 範例盤（文墨天機）：命宮干支、全部星曜位置與廟旺逐一吻合
- 簡少年講義 24 張範例盤的五行局全部吻合
- iztro（獨立開源實作）2,920 張盤：全部星曜位置與廟旺 0 差異（另存 300 張為測試）

### 2026-11-03 修正的兩個既有錯誤

這兩個錯誤三份引擎（Python／JS／Dart）都有，所以原本的對跑測試抓不到；改用外部標準答案才發現。

| 錯誤 | 影響 | 修正 |
|---|---|---|
| 子、丑兩宮的宮干倒推（甲年丑宮算成乙丑，應為丁丑） | 命宮在子丑的盤（約 1/6）五行局、紫微位置、整張盤都錯 | 五虎遁自寅起，寅卯…亥子丑順排 |
| 紅鸞多加 3 格 | 所有盤的紅鸞、天喜位置都錯 | 卯宮起子年，逆數至生年支 |

## 運限規則

| 項目 | 規則 | 來源 |
|---|---|---|
| 大限 | 起運＝五行局數，每宮 10 年；陽男陰女順行、陰男陽女逆行 | 本命盤 |
| 流年 | 流年命宮＝流年地支所在宮；四化依流年天干 | 通則 |
| 小限 | 寅午戌起辰、申子辰起戌、巳酉丑起未、亥卯未起丑；男順女逆 | 通則 |
| 斗君 | 講義版：本命寅宮之宮名 → 流年盤同名宮起正月，順行 | 入門班 p15 |
| 斗君（古法） | 流年命宮起正月逆數至生月，再起子時順數至生時 | 《全書》系，`rule="classic"` |
| 流月 | 自斗君起，順行十二宮 | 入門班 p15 |
| 流曜 | 大限用大限宮干支、流年用流年干支：祿羊陀、魁鉞、昌曲依天干；馬、鸞喜依地支。標為「大祿」「年羊」… | 文墨天機標示；iztro 2,920 張盤對照一致 |
| 庚干四化 | 預設 **陽武同相**（太陽祿、武曲權、天同科、天相忌）；可切換 **陽武陰同**（`chart_from_solar(..., geng=)`） | 大耕初階班 p75–76「本門根據驗證採用天相化忌的版本」；吳明光同；簡少年兩版皆列 |

## 已知待校項目

1. 火星／鈴星起例（門派差異）→ `HUOXING_START` / `LINGXING_START`
2. ~~庚干四化~~ → 已做成設定 `GENG_VARIANTS`，預設依大耕講義（2026-11-03）
3. ~~閏月處理~~ → 已做成 `leap` 參數（本月／下月／月中），0.23.0 起預設「月中」，與 iztro 1764 張盤（含 313 張閏月生）命宮、局數、大限 0 差異
4. ~~真太陽時、日光節約~~ → 已做（2026-11-04，`solar_time.py`）；早子／晚子時（目前晚子時＝隔日，可關閉）
5. 小限順逆、斗君取法各派不同 → 已做成 `rule` 參數，需與老師版本對齊
6. 邊界日精度：正式版建議用官方萬年曆資料做 1900–2100 全量回歸

## 設計原則

- **規則全部資料表化**，方便逐條與老師版本比對、做成門派設定。
- **測試拿講義當標準答案**，不靠「看起來對」。
- 排盤與解讀分離：本模組只回答「哪顆星在哪個宮」，不涉及解讀文字。
