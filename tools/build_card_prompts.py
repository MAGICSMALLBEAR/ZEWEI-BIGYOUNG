"""產生 docs/紫微牌卡_牌面繪圖提示詞.md：給其他 AI 繪圖工具的 71 段牌面提示詞。

檔名、牌名、配色都讀 app/fixtures/cards_draw.json 與 cards.json（由 flutter_app/tool/export_cards_draw.dart、export_cards.dart 產生），
牌卡資料改了重跑即可，不會對錯檔名。畫面描述寫在本檔的 STAR、PAIR、AUX、LIFE。

用法：python tools/build_card_prompts.py
"""
import json
import sys
from pathlib import Path

for stream in (sys.stdout, sys.stderr):
    if hasattr(stream, 'reconfigure'):
        stream.reconfigure(encoding='utf-8', errors='replace')

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / 'docs' / '紫微牌卡_牌面繪圖提示詞.md'

STYLE_EN = (
    'Original illustration for a Zi Wei Dou Shu (Chinese purple-star astrology) oracle card. Vertical 2:3 portrait. '
    'East Asian ink-wash painting with light watercolor washes and subtle gold-leaf accents, elegant, calm and mystical, '
    'a faint starry night pattern in the sky, one clear subject in a single unified scene, soft rice-paper texture. '
    'Any people wear ancient Chinese Tang or Song dynasty clothing, faces gentle and simply rendered, figures small to medium in the frame. '
    'Keep the main subject in the upper three quarters; keep the bottom quarter simple and slightly darker (the app adds a name plate there). '
    'No text, no letters, no Chinese characters, no numbers, no signature, no watermark, no frame or border.')
STYLE_ZH = (
    '紫微斗數占卜牌卡的原創插畫，直式 2:3。東方水墨淡彩，少量金箔點綴，典雅、沉靜、帶點神祕，天空有淡淡星紋，'
    '單一完整的畫面、主體清楚，宣紙質感。人物穿唐宋古裝，臉部柔和簡潔，人物不要太大。主體放在上方四分之三；'
    '下方四分之一保持簡單、略暗（App 會在這裡放牌名）。畫面不要有任何文字、字母、中文字、數字、簽名、浮水印或邊框。')
NEG = ('text, letters, Chinese characters, calligraphy, numbers, watermark, signature, logo, frame, border, photo, 3D render, '
       'anime, cartoon, western fantasy, modern clothing, extra fingers, distorted face')

TONE_EN = {
    '木': 'deep green and jade', '火': 'crimson and warm orange', '土': 'ochre and antique gold', '金': 'silver gray and ivory',
    '水': 'deep indigo and pale blue', '空': 'misty gray and pale silver', '祿': 'emerald green and gold', '權': 'royal purple and violet',
    '科': 'azure blue and moonlight white', '忌': 'dark crimson and charcoal', '吉': 'golden amber and cream', '煞': 'dark rust and ink black',
    '雜': 'plum and rose pink', '生': 'fresh spring green and cream', '旺': 'amber orange and gold', '衰': 'muted lavender and gray',
}
TONE_ZH = {
    '木': '深綠、青玉', '火': '朱紅、暖橘', '土': '赭黃、古金', '金': '銀灰、象牙白', '水': '靛藍、淺藍', '空': '霧灰、淡銀',
    '祿': '翠綠、金', '權': '帝王紫', '科': '天藍、月白', '忌': '暗紅、炭黑', '吉': '琥珀金、米白', '煞': '鐵鏽、墨黑',
    '雜': '梅紫、玫瑰粉', '生': '嫩綠、米白', '旺': '琥珀橘、金', '衰': '灰紫、淡灰',
}
PAL_TONE = {
    '#1F4D3A': '木', '#6E1E1E': '火', '#5A4220': '土', '#3E4650': '金', '#1B2F55': '水', '#4A4A52': '空', '#1E5B3A': '祿',
    '#4B2A6B': '權', '#1D4A73': '科', '#5E1220': '忌', '#6B4E12': '吉', '#3A1F1F': '煞', '#5A2448': '雜', '#2E4A3E': '生',
    '#6B3A12': '旺', '#3B3550': '衰',
}

# 單星：（中文畫面, 英文主體）
STAR = {
    '紫微': ('帝王背影立於高台，紫金袍，頭頂北極星，雲中宮闕', 'a serene emperor seen from behind on a high terrace in purple and gold robes, the bright North Star above, palace roofs among clouds'),
    '天機': ('年輕男謀士研究渾天儀，旁有書卷，蜿蜒山路與風中竹林', 'a young male strategist-scholar studying an armillary sphere, scrolls beside him, a winding mountain path and bamboo swaying in the wind'),
    '太陽': ('旭日從層山與江面升起，暖光四射，壯年男子迎光張開雙臂', 'a radiant sun rising over layered mountains and a river, warm rays spreading, a small male figure, a man in his prime, opening arms generously toward the light'),
    '武曲': ('披甲將軍手按入鞘長劍，身旁一箱金幣，秋日金屬光', 'a calm male general in armor resting a hand on a sheathed sword beside a chest of gold coins, crisp autumn metallic light'),
    '天同': ('孩童在荷塘邊拿荷葉嬉戲，鴨群，春日清晨', 'a cheerful child playing with a lotus leaf by a peaceful pond, ducks swimming, soft spring morning'),
    '廉貞': ('手持玉笏的端正男官員，身後紅蓮在火中綻放', 'a dignified male official holding a jade tablet, a red lotus blooming within flames behind, firm and passionate'),
    '天府': ('糧倉寶庫米糧滿溢、寶甕成排，沉穩守護者', 'a grand granary treasury with overflowing rice and rows of treasure jars, a stately guardian, abundance and stability'),
    '太陰': ('滿月倒映靜湖，月洞門旁淡藍衣女子，銀色柔光', 'a full moon reflected on a quiet lake, an elegant lady in pale blue robes by a moon gate, gentle silver light'),
    '貪狼': ('月下狼立於桃花林中，酒杯與樂器，嫵媚而不安定', 'a wolf beneath the moon among peach blossoms, a wine cup and musical instruments nearby, charming and restless'),
    '巨門': ('巨大古門半開，門縫透出神祕光，男學者在門檻辯論', 'a massive ancient gate half open with deep shadow, mysterious light through the gap, a male scholar debating at the threshold'),
    '天相': ('桌上官印與官服，一架平衡的秤，男性忠臣端坐', 'an official seal and robes of office on a table, a balanced scale, a loyal male minister sitting with calm dignity'),
    '天梁': ('白鬍老翁在巨松下手持藥葫蘆，庇護行旅，山嵐', 'a white-bearded old male sage under a giant pine tree holding a medicine gourd, sheltering travelers, mountain mist'),
    '七殺': ('孤身男將軍持長刀立於風中懸崖，旌旗飛揚', 'a lone male general standing on a windswept cliff with a long blade, banners flying, determined solitude'),
    '破軍': ('先鋒戰船衝破巨浪，暴風雲下破舊立新', 'a vanguard warship breaking through great waves under storm clouds, breaking the old to create the new'),
}
# 雙星：各畫成一個完整的場景，表現組合的意思（對照牌卡關鍵詞）
PAIR = {
    '紫微天府': ('帝王與皇后並坐大殿，身後府庫金光，雙帝同輝', 'an emperor and an empress seated side by side in a grand hall, a golden treasury glowing behind them, twin sovereigns radiating stability'),
    '紫微貪狼': ('帝王在月下桃花宴中撫琴，舞者衣袖飛揚，風雅又藏權謀', 'an emperor playing a guqin at a moonlit peach-blossom banquet, a dancer with swirling sleeves, charming yet quietly calculating'),
    '紫微天相': ('君王將官印交給躬身的賢臣，大殿肅穆，君臣相得', 'a king handing an official seal to a bowing loyal minister in a solemn hall, harmony between ruler and minister'),
    '紫微七殺': ('帝王披甲騎白馬親征，身後大軍旌旗，威嚴肅穆', 'an emperor in armor on a white horse leading his army in person, rows of banners behind, solemn authority'),
    '紫微破軍': ('帝王立於船首指揮破浪，身後舊城牆崩落', 'an emperor standing at the bow of a ship steering it through great waves, old city walls crumbling behind, bold reform'),
    '天機太陰': ('月夜樓閣中謀士以算籌推算，賬冊攤開，湖面倒映滿月', 'a male strategist in a moonlit pavilion calculating with counting rods over open ledgers, the full moon reflected on the lake, deep quiet thought'),
    '天機巨門': ('學者手持書卷在半開的大門前侃侃而談，門內透光', 'a male scholar holding a scroll speaking eloquently before a half-open great gate, light pouring from within, expert authority'),
    '天機天梁': ('老賢者與年輕謀士在古松下對弈，山嵐繚繞', 'a white-bearded old man and a young male strategist playing weiqi under an ancient pine, mountain mist curling, wise calculation'),
    '太陽太陰': ('日月同時懸於天空兩側，下方江水一半金一半銀', 'the sun and the full moon in the sky at the same time on either side, the river below shining gold on one half and silver on the other, yin and yang in harmony'),
    '太陽巨門': ('朝陽穿過巨大城門驅散陰影，遠方有異國帆船', 'the morning sun shining through a huge city gate and dispelling the shadows, foreign sailing ships on the far horizon'),
    '太陽天梁': ('旭日下老賢者在高台講學，學子圍坐，清朗開闊', 'a white-bearded old male sage lecturing on a high terrace under the rising sun, students seated around him, clear and noble atmosphere'),
    '武曲天府': ('將軍在敞開的寶庫中清點金玉，滿堂寶光', 'a male general counting gold and jade inside an open treasure vault, the hall filled with precious light, flourishing wealth'),
    '武曲貪狼': ('晚霞下的絲路商隊，領頭商人英氣勃勃，駝鈴與零星桃花', 'a merchant caravan on the Silk Road under a sunset sky led by a spirited male trader, camels and bells, a few peach blossoms, late but great success'),
    '武曲天相': ('文武兼備的官員一手持劍一手持印，立於工坊與官署之間', 'a male official holding a sword in one hand and a seal in the other, standing between a workshop and a government hall, upright and capable'),
    '武曲七殺': ('兩名武將在風雪中拔刀開路', 'two male warriors drawing blades to cut a path through a snowstorm, swift and decisive pioneers'),
    '武曲破軍': ('將軍把舊兵器投入熔爐，鑄成新錢幣，爐火通紅', 'a male general casting old weapons into a glowing furnace and forging new coins, a turning point in fortune, a new road opened'),
    '天同太陰': ('滿月下母子在荷塘泛舟，水波溫柔', 'a mother and child drifting in a small boat on a lotus pond under the full moon, gentle ripples, tender and serene'),
    '天同巨門': ('少年男子推開沉重斑駁的舊門，門內春花盛開', 'a young man (male, short topknot, plain robe) pushing open a heavy weathered gate to find spring blossoms inside, sweetness after hardship'),
    '天同天梁': ('老人帶著孩童在溪邊松蔭下垂釣，悠閒自在', 'an old man and a child fishing in the shade of a great pine by a stream, carefree and protected'),
    '廉貞天府': ('精明的官員在井然有序的府庫裡燭下核帳', 'a sharp-minded male official reviewing accounts by steady candlelight in an orderly treasury, wealth and virtue together'),
    '廉貞貪狼': ('燈火夜宴中光彩奪目的舞者，周圍紅蓮與桃花', 'a dazzling dancer at a lantern-lit night banquet surrounded by red lotuses and peach blossoms, irresistible charm'),
    '廉貞天相': ('公堂上端正的判官審閱文書，案上天平與官印', 'an upright male magistrate reviewing documents in a courtroom, a balanced scale and an official seal on the desk, fair and dignified'),
    '廉貞七殺': ('空手攀上火光山崖的開拓者，雄心萬丈', 'a bare-handed male pioneer climbing a cliff glowing with firelight, iron will and great ambition'),
    '廉貞破軍': ('鳳凰從燃燒的戰船殘骸中飛起，浴火重生', 'a phoenix rising from the burning wreck of a warship, rebirth through fire and total transformation'),
}
EMPTY = ('霧中空亭，敞開的窗框住遠方星辰，安靜等待', 'an empty pavilion in mist, an open window framing distant stars, quiet and waiting')
AUX = {
    '化祿': ('清溪中金幣流入玉碗，豐盛流動', 'golden coins flowing in a clear stream into a jade bowl, abundance in motion'),
    '化權': ('高台上的權杖與號令旗，威儀', 'a scepter and a commanding banner on a high platform, authority and drive'),
    '化科': ('書桌上發光的卷軸與燈籠，名聲如月光', 'a glowing scroll and a lantern on a scholar desk, reputation spreading like moonlight'),
    '化忌': ('緊閉的門被紅線纏結，雨雲低垂', 'a tangled knot of red thread around a closed door, low rain clouds, obstacles and attachment'),
    '左輔': ('兩位同伴並肩扛著同一擔貨物走上山路', 'two companions walking shoulder to shoulder carrying the same load up a mountain path, loyal alliance'),
    '右弼': ('船尾的幫手默默調整船帆，讓船平穩前行', 'a quiet helper at the stern gently adjusting the sail so the boat glides smoothly, unseen support'),
    '文昌': ('毛筆、硯台與盛開的梅花，文采', 'a calligraphy brush, an ink stone and blossoming plum branches, scholarly brilliance'),
    '文曲': ('柳下撫古琴的樂師，流水潺潺，口才與藝術', 'a musician playing a guqin under a willow beside flowing water, eloquence and artistry'),
    '天魁': ('白日金光中年長男性貴人為旅人指路', 'a dignified elderly nobleman appearing in golden daylight to guide a traveler'),
    '天鉞': ('黃昏時持燈的貴婦引路', 'a graceful noble lady holding a lantern at dusk, guiding the way'),
    '擎羊': ('尖角公羊與一柄亮刃，衝突鋒利', 'a ram with sharp horns beside a bright blade, sudden conflict and sharp edges'),
    '陀羅': ('霧中緩慢轉動的沉重石磨，纏繞拖延', 'a heavy stone millstone turning slowly in fog, entanglement and delay'),
    '火星': ('劃破夜空的火流星，突發', 'a fiery meteor streaking across the night sky, a sudden blaze'),
    '鈴星': ('冒著暗火的青銅鈴，潛藏的緊繃', 'a bronze bell wrapped in dark smoldering flames, hidden tension'),
    '空劫': ('空曠天空中錢幣散入虛空、羽毛飄落，失去與超脫', 'coins scattering into an empty sky and drifting feathers, loss and detachment'),
    '祿存': ('有人看守的寶庫中一錠穩固的金元寶', 'a guarded treasure vault with a single steady gold ingot, careful savings'),
    '紅鸞天喜': ('紅鳳飛過紅燈籠與喜慶迎親隊伍', 'a red phoenix flying over red lanterns and a joyful wedding procession'),
    '天刑': ('冷光下的法劍與律令牌，嚴正紀律', 'a judge sword and a law tablet under cold light, strict discipline'),
    '陰煞': ('半透明紙屏後的陰影人形，燭火搖曳', 'a shadowy figure behind a translucent paper screen, a flickering candle'),
}
LIFE = {
    '長生': ('黎明時從土中冒出的新芽', 'a green sprout emerging from the earth at dawn'),
    '沐浴': ('溫泉霧氣中的蓮花，清新', 'a lotus bathing in a misty warm spring, fresh renewal'),
    '冠帶': ('少年男子接受加冠的成年禮', 'a young man receiving a ceremonial cap in a coming-of-age rite'),
    '臨官': ('男官員拾級而上走向宮殿赴任', 'a male official walking up palace steps to take office'),
    '帝旺': ('正午烈日下山巔的金龍', 'a golden dragon on a mountain peak under the blazing noon sun'),
    '衰': ('靜謐小徑上緩緩飄落的秋楓，行人放慢腳步', 'autumn maple leaves slowly falling along a quiet path, a traveler slowing down to rest'),
    '病': ('冷雨中的枯柳下，醫者為歇息的人把脈，藥爐冒著熱氣', 'beneath a withered willow in cold rain, a healer taking the pulse of a resting figure, a medicine stove steaming'),
    '死': ('冬日暮色中結冰的湖，萬籟俱寂，冰下透出一點蓮子微光', 'a frozen lake under winter twilight in complete stillness, a faint glow of a lotus seed beneath the ice'),
    '墓': ('古老石造庫房，門緊閉，收藏', 'an ancient stone storehouse with a closed door, keeping and storing'),
    '絕': ('雪中斷橋，一枝將開的梅', 'a broken bridge in snow with a single plum blossom about to open'),
    '胎': ('月輪般光球中發光的種子，潛能', 'a luminous seed glowing within a moon-like orb, hidden potential'),
    '養': ('巢中母鳥哺育雛鳥，溫柔照護', 'a mother bird nurturing chicks in a nest, gentle care'),
}
BACK = ('對稱的牌背：深紫夜空，中央金色八角星，外圍十二等分的同心圓，淡淡雲紋，上下左右完全對稱',
        'a symmetrical oracle card back design, deep purple night sky, a central eight-pointed golden star, concentric rings divided into twelve segments, subtle cloud patterns, perfectly symmetrical top to bottom and left to right')
STYLE_ANCHORS = ['back', 'main_01', 'main_08', 'aux_04', 'life_01']
DECK_ZH = {'main': '主星', 'aux': '輔星', 'life': '長生'}
STAR_ELEMENT = {'紫微': '土', '天機': '木', '太陽': '火', '武曲': '金', '天同': '水', '廉貞': '火', '天府': '土',
                '太陰': '水', '貪狼': '木', '巨門': '水', '天相': '水', '天梁': '土', '七殺': '金', '破軍': '水'}


def subject(cid):
    deck, key = cid.split('.')
    if deck == 'main':
        if key == '空宮':
            return EMPTY
        return PAIR[key] if len(key) == 4 else STAR[key]
    return AUX[key] if deck == 'aux' else LIFE[key]


def colors(cid, tone):
    """主色；雙星另以第二顆星的五行當點綴色"""
    key = cid.split('.')[1]
    if cid.startswith('main.') and len(key) == 4:
        second = STAR_ELEMENT[key[2:]]
        if second != tone:
            return f'{TONE_ZH[tone]}，點綴{TONE_ZH[second]}', f'{TONE_EN[tone]}, with accents of {TONE_EN[second]}'
    return TONE_ZH[tone], TONE_EN[tone]


def main():
    data = json.loads((ROOT / 'app/fixtures/cards_draw.json').read_text(encoding='utf-8'))
    cards = {c['id']: c for c in json.loads((ROOT / 'app/fixtures/cards.json').read_text(encoding='utf-8'))}
    missing = [f['id'] for f in data['faces'] if f['id'] not in cards]
    if missing:
        raise SystemExit('cards.json 缺少：' + '、'.join(missing))
    rows, blocks = [], []
    for f in data['faces']:
        c = cards[f['id']]
        tone = PAL_TONE[f['palette'][0]]
        zh, en = subject(f['id'])
        czh, cen = colors(f['id'], tone)
        name = ''.join(f['title'])
        star = '★ ' if f['art'] in STYLE_ANCHORS else ''
        rows.append(f"| {star}`{f['art']}` | {name} | {DECK_ZH[c['deck']]}・{c['category']} | {zh} | {czh} | {c['keywords']} |")
        blocks.append(f"### {star}`{f['art']}`　{name}\n\n"
                      f"**畫面**：{zh}（牌卡關鍵詞：{c['keywords']}）\n\n"
                      f"**英文完整提示詞**（一次貼上）：\n\n```text\n{STYLE_EN} Subject: {en}. Dominant colors: {cen}.\n```\n\n"
                      f"**對話式**（已先送過共用風格時，只送這句）：\n\n```text\n畫一張新的牌：{zh}。主色：{czh}。\n```\n")
    rows.append(f"| ★ `back` | 牌背 | — | {BACK[0]} | 深紫、古金 | — |")
    blocks.append(f"### ★ `back`　牌背\n\n**畫面**：{BACK[0]}\n\n"
                  f"**英文完整提示詞**（一次貼上）：\n\n```text\n{STYLE_EN} Subject: {BACK[1]}. Dominant colors: deep purple and antique gold.\n```\n\n"
                  f"**對話式**（已先送過共用風格時，只送這句）：\n\n```text\n畫牌背：{BACK[0]}。主色：深紫、古金。\n```\n")

    doc = f"""# 紫微牌卡・牌面繪圖提示詞

給其他 AI 繪圖工具用（例如 ChatGPT、Gemini、Midjourney、Stable Diffusion）。共 {len(data['art'])} 張：主星 39、輔星 19、長生 12 與牌背 1。
本文件由 `python tools/build_card_prompts.py` 依牌卡資料產生；要改畫面描述，改那支程式再重跑，不要直接改本檔。

App 與 PWA 已經可以用程式繪製的牌面抽牌；插畫是加分項，可以分批補。放進來的牌會自動改用插畫，缺的照舊用程式牌面。

## 一、統一規格

| 項目 | 規定 |
|---|---|
| 尺寸 | 直式 2:3，建議 1024×1536（工具不支援時，產生 2:3 後再裁切；整理工具會縮到 1024×1536 以內） |
| 文字 | **圖上不要有任何文字、數字或簽名**。牌名、組別與長生數字由 App 疊在牌面下方，AI 畫中文字常出錯 |
| 構圖 | 單一完整的畫面，主體放在上方四分之三；下方約 1/4 保持簡單、偏暗，留給名牌 |
| 風格 | 東方水墨淡彩，少量金箔點綴，星空紋理；人物穿唐宋古裝、臉部簡潔。71 張用同一段風格提示詞，畫風才會一致 |
| 原創 | 只畫自己的原創畫面，**不要上傳或模仿《超準紫微牌》出版牌卡的圖**當參考；牌義文字已在 App 裡 |
| 倒位 | 不用另畫，App 會把整張轉 180 度 |

## 二、怎麼做

### 1. 先定畫風（標 ★ 的 5 張）

先畫牌背 `back`、紫微 `main_01`、太陰 `main_08`、化忌 `aux_04`、長生 `life_01`。這 5 張涵蓋人物、風景、輔星與牌背，喜歡了再畫其餘 66 張。之後每次都拿其中一張當「風格參考圖」，整套才會像同一副牌。

### 2. 依工具選用法

| 工具 | 用法 |
|---|---|
| ChatGPT | 在**同一個對話**裡畫完整套。第一則貼「中文共用風格」並說「接下來每張都照這個風格、直式 1024×1536」，之後每張只貼該牌的「對話式」那一句。畫風跑掉時，上傳一張滿意的作品說「照這張的畫風」 |
| Gemini | 同 ChatGPT；比例跑掉時在句尾加「直式 2:3」 |
| Midjourney | 用「英文完整提示詞」，句尾加 `--ar 2:3 --no text, letters, calligraphy, frame`；定好畫風後加 `--sref` 接那張參考圖的網址 |
| Stable Diffusion | 用「英文完整提示詞」，尺寸 832×1248 或 1024×1536，負面提示詞填下面那段；可用參考圖（IP-Adapter）固定畫風 |

負面提示詞（工具有這個欄位時）：

```text
{NEG}
```

中文共用風格（中文工具或對話式用法的第一則）：

```text
{STYLE_ZH}
```

英文共用風格（已包含在每段英文完整提示詞裡）：

```text
{STYLE_EN}
```

### 3. 存檔與放進 App

1. 下載後用對照表的檔名存檔（例如 `main_01.png`），放進專案根目錄的 `art/cards/`。可以是 `.webp`、`.png` 或 `.jpg`。
2. 在專案根目錄執行 `python tools/sync_card_art.py`。工具會檢查檔名與 2:3 比例，轉成 WebP（單張 400 KB 以內），複製到 App（`flutter_app/assets/cards/`）與 PWA（`mobile/cards/`），並列出還缺哪幾張。只想看缺哪幾張時加 `--check`。
3. App 需要重新打包才會帶上新圖；PWA 重新整理即可。

### 4. 檢查每張圖

- 圖上沒有任何字（AI 常偷偷在角落、卷軸或牌匾上寫字，有就重畫或請它「去掉所有文字」）。
- 下方四分之一夠簡單，牌名疊上去看得清楚。
- 人物手指、臉部沒有走樣；整套色調、筆觸一致。

## 三、對照表

★ 為先定畫風的 5 張。雙星的主色以第一顆星的五行為主，第二顆星不同五行時當點綴色。

| 檔名 | 牌名 | 組別 | 畫面 | 主色 | 牌卡關鍵詞 |
|---|---|---|---|---|---|
{chr(10).join(rows)}

## 四、逐張提示詞

{chr(10).join(blocks)}"""
    OUT.write_bytes(doc.encode('utf-8'))
    print(f'已產生 {OUT.relative_to(ROOT)}：{len(blocks)} 張')


if __name__ == '__main__':
    main()
