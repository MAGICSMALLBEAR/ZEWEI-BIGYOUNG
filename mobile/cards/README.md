# 紫微牌卡插畫

放 `main_01.webp`～`main_39.webp`（主星）、`aux_01.webp`～`aux_19.webp`（輔星）、`life_01.webp`～`life_12.webp`（長生）與 `back.webp`（牌背），共 71 張，2:3 直式（建議 1024×1536 以內，單張 300 KB 以內）。

檔名對照與繪圖提示詞見 `docs/紫微牌卡_牌面繪圖提示詞.md`。圖檔先放進專案根目錄 `art/cards/`，再執行 `python tools/sync_card_art.py` 檢查檔名並複製到 App（`flutter_app/assets/cards/`）與 PWA（`mobile/cards/`）。

缺少的牌，App 與 PWA 都會自動改用程式繪製的牌面。
