"""三合派與中州派星系架構深化引擎（Python 端）。
涵蓋中州派 60 星系原型解構、三方四正星曜能量權重量化、百官朝拱評估、主煞互涉特殊格局。
與 flutter_app/lib/star_system.dart 完全一致。
"""
from __future__ import annotations

try:
    from .ziwei import (MAIN_STARS, Chart, flanking, opposite, sanhe)
except ImportError:
    from ziwei import (MAIN_STARS, Chart, flanking, opposite, sanhe)

STAR_SYSTEM_ESSENCES: dict[str, tuple[str, str, str, str]] = {
    "紫微獨坐": (
        "北極帝王・至尊統領型",
        "具高貴自尊與威儀氣度，包容大度，企圖心強。若在午宮為極向離明，氣派恢宏；在子宮則力圖振作，需借外力。",
        "見輔弼魁鉞昌曲，如群臣朝拱，君臣同德，掌大權、領重任。",
        "無吉星相隨又見空劫煞忌，為孤君在野，性情孤僻猜忌，懷才不遇。",
    ),
    "紫微破軍": (
        "開疆拓土・銳意破舊型",
        "破軍為先鋒猛將，紫微為帝座親征。具極強破壞後重建之魄力，一生動盪多變，起伏劇烈。",
        "逢祿權吉化與輔弼會合，能打破既定僵局，開創新天地，位居要津。",
        "見四煞刑耗，易行險僥倖、橫暴冒進，恐遭重大挫敗或橫生枝節。",
    ),
    "紫微天府": (
        "雙帝同尊・老成制衡型",
        "北斗主星紫微與南斗主星天府齊聚，尊榮厚重，穩健中求格局，重體面、重物質防守。",
        "見祿存昌曲魁鉞，名利雙收，守成開創兼備，德高望重。",
        "紫微主進、天府主守，若無吉曜反見煞忌，內心矛盾掙扎，眼高手低。",
    ),
    "紫微貪狼": (
        "桃符之首・情智交融型",
        "文藝氣質與慾望交織，善於交際周旋，靈敏多才，擅於捕捉機遇與人情往來。",
        "見火星鈴星成火貪、鈴貪格，爆發躍升；逢祿科，才華名利雙收。",
        "逢咸池天姚羊陀空劫，易流於酒色浮華、沉溺情感或半空折翅；晚年易向佛道。",
    ),
    "紫微天相": (
        "官印相隨・出仕入閣型",
        "紫微帝座遇天相宰印，氣度溫和清貴，處事進退得宜，善策劃協調與組織。辰戌為天羅地網，多有受制之感。",
        "得輔弼財蔭夾持，能受長官賞識，位居高幕，執掌重權。",
        "逢刑忌煞夾，容易受制於人、左右為難，遭部屬背叛或公文官非受累。",
    ),
    "紫微七殺": (
        "化殺為權・將帥統御型",
        "七殺肅殺為大將，紫微帝星臨御能化敵為友、化殺為權，剛柔並濟，極具魄力與領導力。",
        "見輔弼魁鉞祿星，為將相之材，能於危難中力挽狂瀾、創下大業。",
        "四煞衝會無吉，性格過於剛烈獨斷，易有血光刑傷或商場重挫。",
    ),
    "天機獨坐": (
        "深謀遠慮・智慧機變型",
        "思維敏銳敏捷，善於策劃、分析、設計與技術，多才多藝，善隨機應變。",
        "見昌曲祿科，智謀超群，善策劃幕僚與高智商創作，名揚業界。",
        "見煞忌空劫，多思多慮、神經質、操心過度，易有精神失眠或動盪不寧。",
    ),
    "天機太陰": (
        "探花才藝・水木清秀型",
        "機敏與柔美並存，聰明內斂，心思縝密，極具才藝品味與人情世故敏銳度。",
        "得祿權昌曲，為探花格，利文化藝術、公職外務或涉外商貿。",
        "煞重無吉，感情多波折，心思過於深沉，多疑善變。",
    ),
    "天機巨門": (
        "巨機同臨・思辨論難型",
        "天機之智遇巨門之辨，思維縝密、口才極佳、論理深刻，極具研究與行銷演說天賦。在卯優於酉。",
        "逢吉星祿權，巨機同臨大富大貴，利法政、演講、商業談判。",
        "煞星同宮反主口舌是非，心神飄蕩，奔波勞碌，成敗反覆。",
    ),
    "天機天梁": (
        "神機妙算・善談兵戎型",
        "天機之謀遇天梁之老練，善謀略策劃、高瞻遠矚、能言善道、具名士風範。居辰戌為機梁善談兵。",
        "得左右昌曲會照，文職官貴，適合管理諮詢、學術研究與律政顧問。",
        "煞忌混雜，易流於空談、鑽牛角尖或孤芳自賞，知易行難。",
    ),
    "太陽獨坐": (
        "普照光明・雄心博愛型",
        "熱情洋溢、磊落無私、志向高遠，好施惠他人，具領袖開拓氣質。午宮日正當中，子宮則暗昧需磨礪。",
        "午宮得祿權魁鉞，名噪四海，富貴超群，先名後利。",
        "落陷見煞忌，勞碌奔波，為人作嫁，易患眼疾心血管疾，感情多波折。",
    ),
    "太陽太陰": (
        "日月同輝・陰陽調和型",
        "陽剛熱烈與陰柔內斂交融，具雙重性格與全方位適應力，兼具大局觀與細膩心。丑未宮交匯。",
        "日月並明或得吉化昌曲，政商兩宜，富貴綿長，利國際性事務。",
        "煞星破耗，刑剋父母，心緒矛盾不定，忽冷忽熱，婚姻多慮。",
    ),
    "太陽巨門": (
        "光明化暗・揚名海外型",
        "太陽普照破巨門之暗，化口舌為名氣，具宏大國際視野與傳播天分，利異地發跡。寅申二宮。",
        "逢化祿化權昌曲，名播異鄉，適合跨國企業、公關傳媒、法界菁英。",
        "見煞忌空劫，口舌官非不斷，與長輩主管易起衝突，先成後敗。",
    ),
    "太陽天梁": (
        "陽梁昌祿・監察明鏡型",
        "卯宮為日照雷門，正氣凜然、執法嚴明、貴顯正直，極具長者照拂風範。酉宮則日落西山晚景多照料。",
        "會文昌祿存，成「陽梁昌祿格」，考運官運亨通，公門或大型專業權威。",
        "遇煞忌，原則過強難變通，易遭小人讒言或捲入體制鬥爭。",
    ),
    "武曲天府": (
        "富庶持重・文武兼濟型",
        "武曲財帛金星配天府庫位財庫，乃大富大貴之格局基石，重信義、處事穩健周密。子午二宮。",
        "見祿存化祿昌曲，富甲一方，實業大亨或金融巨擘。",
        "見煞忌或空劫破庫，財多耗損，慳吝成癖，防官司合約波折。",
    ),
    "武曲貪狼": (
        "威鎮邊夷・大器晚成型",
        "武曲剛毅逢貪狼圓融，少年多磨礪，三十歲後漸入佳境。丑未二宮同度。",
        "逢火星鈴星成「火貪、鈴貪格」，突飛猛進橫發利市；逢祿權大富。",
        "逢擎羊陀羅化忌，防因財持刀、好賭投機致傾家蕩產。",
    ),
    "武曲天相": (
        "成印持衡・穩健幹練型",
        "武曲剛金得天相水柔化，剛柔並濟，執行力超群，擅長財務審計與行政管理。寅申二宮。",
        "逢財蔭夾印或見吉化魁鉞，位居副手核心，受主官極度信任。",
        "逢刑忌夾印或四煞沖照，受連累背黑鍋，合約詐欺受損。",
    ),
    "武曲七殺": (
        "橫戈躍馬・金戈鐵馬型",
        "雙金肅殺，個性剛毅決斷、白手起家，擅武職、開創或高技術實業。卯酉二宮。",
        "見化祿化權與火星（火煉金成器），殺伐果決，實力超群。",
        "煞忌混雜，易有血光意外、開刀或破祖離鄉，須防剛愎自用。",
    ),
    "武曲破軍": (
        "破浪前行・翻天覆地型",
        "剛星遇耗星，勇往直前、不守陳規，喜開創新模式，財富動盪大起大落。巳亥二宮。",
        "見祿星輔弼，具大刀闊斧之改革能量，商海翻騰成就驚人。",
        "無祿見煞忌空劫，東成西敗、財來財去、投機失敗或破祖離宗。",
    ),
    "武曲獨坐": (
        "將星正財・剛果果決型",
        "行事果敢堅毅，信守承諾，善於生財理財，具實業家特質。辰戌入廟為庫守。",
        "得祿馬交馳或魁鉞同會，財源廣進，開創基業。",
        "見四煞化忌，性格暴躁寡情，防財務斷流或肢體刑傷。",
    ),
    "天同太陰": (
        "水澄桂萼・溫良文雅型",
        "清秀儒雅，富同理心，享受生活，注重品味美感，人緣極佳。子宮水澄桂萼極貴，午宮較勞心。",
        "子宮逢吉化祿科，才子佳人，名利雙收，生活優裕福厚。",
        "煞重無制，沉溺安樂消極拖延，感情世界繁複多變。",
    ),
    "天同巨門": (
        "暗自圖強・勞心費神型",
        "天同求安逸遇巨門多疑慮，表面平靜內心翻湧，多思慮疑慮，凡事親力親為。丑未二宮。",
        "得化權化祿昌曲激發，專精特定技術研發，苦盡甘來。",
        "見煞忌，多感情隱痛、口舌爭執，防人際猜忌與精神隱患。",
    ),
    "天同天梁": (
        "蔭庇厚德・逢凶化吉型",
        "福星遇蔭星，一生多貴人相助，遇難呈祥，長壽有福，具長者道德關懷。寅申二宮。",
        "見昌曲魁鉞，文貴兼備，適合教育公益、文化醫療顧問。",
        "煞忌空劫混雜，多漂泊不定，易退隱隱逸或感情波折。",
    ),
    "天同獨坐": (
        "天真福相・平易樂活型",
        "性情溫和，知足常樂，富幽默感，不與人爭，具藝術品味。卯酉入廟福厚。",
        "遇吉星化祿，福祿康寧，享受人生，晚年富足。",
        "煞重易怠惰享樂，缺乏進取魄力，防被動隨波逐流。",
    ),
    "廉貞天相": (
        "端正嚴謹・公門執掌型",
        "次桃花遇印星，轉為嚴明端正之氣，重合約守信，擅長協調溝通與組織體制。子午二宮。",
        "逢財蔭夾印或左右魁鉞，政商亨通，清廉掌權，備受推崇。",
        "逢刑忌夾印或擎羊同度（刑囚夾印），多文書官非，受小人牽累陷害。",
    ),
    "廉貞七殺": (
        "雄宿朝元・威震河山型",
        "火金相剋相成，大開大闔，冒險果敢，擅統御開拓，具強烈競爭心。丑未二宮。未宮名「雄宿朝元」。",
        "未宮見吉化無煞，雄宿朝元格，富貴雙全，建功立業。",
        "逢四煞衝破（路上埋屍、廉殺逢羊），性格暴烈，易遭重大意外刑傷。",
    ),
    "廉貞破軍": (
        "赴湯蹈火・創新先鋒型",
        "極具顛覆性與開創力，不安現狀，勇於冒險破格，生活與事業常大翻新。卯酉二宮。",
        "見祿星輔弼，改革能手，能在破壞中建立龐大實業王國。",
        "見煞忌（祖業耗散），行險僥倖，暴起暴落，易涉非法爭議。",
    ),
    "廉貞天府": (
        "文武同體・沉雄持重大局型",
        "廉貞聰穎遇天府深沉厚重，謀略深邃，兼具進攻與守成，行事有度。辰戌二宮。",
        "見祿存昌曲魁鉞，名利卓著，德高威重，大企業家或高官棟樑。",
        "見煞忌空劫，多暗中權謀算計，面善心剛，內心孤獨。",
    ),
    "廉貞貪狼": (
        "絕處逢生・風流才子型",
        "雙桃花星同宮，情商極高，藝術感性與社交魅力過人，具靈性感悟。巳亥二宮。",
        "逢火鈴成暴發格；遇祿存空亡文藝精湛，可脫俗出塵入空門。",
        "見煞忌桃花重疊，沉淪聲色情感風波，多情反被多情誤。",
    ),
    "廉貞獨坐": (
        "烈火剛骨・才幹卓絕型",
        "廉潔正直，自律甚嚴，負責盡職，擅長公關社交與外交經貿。寅申宮入廟。",
        "見祿權昌曲，經商或仕途皆能成大器，獨當一面。",
        "見四煞化忌，剛烈過頭，防官非囚獄、情緒暴躁致禍。",
    ),
    "天府獨坐": (
        "南斗令星・庫藏穩健型",
        "天生具包容力與掌管能力，行事穩妥周密，重視物質保障與名譽聲威。",
        "見祿存化祿左右魁鉞，成富豪或高官，庫藏豐盈，福澤子孫。",
        "逢空劫（天府空庫）或見煞忌（天府露庫），虛有其表，巧取豪奪。",
    ),
    "太陰獨坐": (
        "月華清輝・溫婉明智型",
        "溫柔內秀，富文藝情懷，細膩周密，擅長理財、策劃與家庭照顧。亥宮為「月朗天門」大貴。",
        "亥宮太陰見祿昌曲，富貴雙全，才高志遠，儒雅風範。",
        "落陷（卯辰巳午）見煞忌，奔波漂泊，刑剋母妻，感情易受創。",
    ),
    "巨門獨坐": (
        "化暗生光・法理權威型",
        "洞察秋毫，分析透徹，口才與法律思維過人，適合研究、教學、談判。子午為「石中隱玉」。",
        "子午巨門逢祿權，石中隱玉大發富貴，才學卓絕。",
        "見四煞化忌，口舌是非多端，人際互信不足，防是非官非。",
    ),
    "天相獨坐": (
        "宰相之印・敦厚輔弼型",
        "注重誠信，氣度安詳，擅長協調人際與行政公務，為最佳幕僚副手。",
        "得財蔭夾印或左右相隨，位尊權重，受人敬愛。",
        "逢刑忌夾印或煞衝破，易受牽連受過，代人受罪。",
    ),
    "天梁獨坐": (
        "蔭星長老・清高孤拔型",
        "老成持重，具長者風範與公義心，重視名節與道德，喜庇護弱小。午宮「壽星入廟」。",
        "逢文昌祿存，陽梁昌祿大發官運，名揚學術司法公門。",
        "見煞忌孤寡，性格孤僻挑剔，難與人親近，晚景孤單。",
    ),
    "七殺獨坐": (
        "孤膽將軍・開路先鋒型",
        "勇猛剛毅，冒險求勝，敢為人先，具強大衝勁與獨立魄力。寅申子午極吉。",
        "見紫微或左右魁鉞吉化，威權萬里，開闢嶄新局面。",
        "見四煞刑耗，橫衝直撞易遭折損，防血光車禍刑傷。",
    ),
    "破軍獨坐": (
        "破浪先鋒・顛覆改革型",
        "破舊立新，敢於破壞舊體制，冒險進取，一生多重大轉折突破。子午入廟為吉。",
        "見祿星輔弼，大破大立，成為各行各業變革領袖。",
        "無祿見煞忌，狂飆妄動，先破後敗，財散人離。",
    ),
}


def identify_star_system(chart: Chart, palace_index: int) -> dict:
    palace = chart.palaces[palace_index]
    mains = [s for s in palace.stars if s in MAIN_STARS]
    is_borrowed = False
    target_mains = mains

    if not target_mains:
        opp_idx = opposite(palace_index)
        opp_mains = [s for s in chart.palaces[opp_idx].stars if s in MAIN_STARS]
        if opp_mains:
            target_mains = opp_mains
            is_borrowed = True

    if len(target_mains) >= 2:
        s1, s2 = target_mains[0], target_mains[1]
        if f"{s1}{s2}" in STAR_SYSTEM_ESSENCES:
            sys_key = f"{s1}{s2}"
        elif f"{s2}{s1}" in STAR_SYSTEM_ESSENCES:
            sys_key = f"{s2}{s1}"
        else:
            sys_key = f"{s1}{s2}"
    elif len(target_mains) == 1:
        sys_key = f"{target_mains[0]}獨坐"
    else:
        sys_key = "空宮無正曜"

    def_val = STAR_SYSTEM_ESSENCES.get(
        sys_key,
        (
            "空宮借象・靈活變化型",
            "本宮無主星坐守，對外在環境敏銳度極高，可塑性強，吉凶隨三方四正與大限流年借力而行。",
            "三方四正吉星匯聚，借對宮星曜發越，借力使力成大格局。",
            "逢煞忌空劫交射，隨波逐流，身心漂蕩，自我認同易搖擺。",
        ),
    )

    full_name = f"{''.join(target_mains)}{'獨坐' if len(target_mains) == 1 else ''}在{palace.zhi}"
    if is_borrowed:
        full_name += "（借對宮）"

    return {
        "palace_index": palace_index,
        "palace_name": palace.name,
        "system_name": full_name,
        "main_stars": target_mains,
        "is_borrowed": is_borrowed,
        "archetype": def_val[0],
        "essence": def_val[1],
        "auspicious_traits": def_val[2],
        "inauspicious_traits": def_val[3],
    }


def evaluate_sanfang_weights(chart: Chart, palace_index: int) -> dict:
    p = chart.palaces[palace_index]
    opp = opposite(palace_index)
    sh = sanhe(palace_index)
    fl = flanking(palace_index)

    weights: list[tuple[int, float, str]] = [
        (palace_index, 1.0, "本宮"),
        (opp, 0.6, "對宮"),
        (sh[0], 0.4, "三合"),
        (sh[1], 0.4, "三合"),
        (fl[0], 0.3, "夾宮"),
        (fl[1], 0.3, "夾宮"),
    ]

    auspicious_base = {
        "左輔": 1.5, "右弼": 1.5,
        "天魁": 1.2, "天鉞": 1.2,
        "文昌": 1.0, "文曲": 1.0,
        "祿存": 1.6, "天馬": 0.8,
        "化祿": 1.8, "化權": 1.5, "化科": 1.2,
        "三台": 0.3, "八座": 0.3, "恩光": 0.3, "天貴": 0.3,
        "台輔": 0.3, "封誥": 0.3, "龍池": 0.2, "鳳閣": 0.2,
    }

    inauspicious_base = {
        "擎羊": 1.5, "陀羅": 1.4,
        "火星": 1.4, "鈴星": 1.4,
        "地空": 1.3, "地劫": 1.3,
        "化忌": 2.0,
        "天刑": 0.8, "天哭": 0.4, "天虛": 0.4, "孤辰": 0.4, "寡宿": 0.4,
    }

    baiguan = 0.0
    shaji = 0.0
    aus_list: list[str] = []
    inaus_list: list[str] = []

    for idx, w, role in weights:
        palace_stars = chart.palaces[idx].stars
        palace_huas = chart.palaces[idx].sihua

        for star, pts_base in auspicious_base.items():
            hit = (star in palace_stars) or (star.startswith("化") and star[1:] in palace_huas.values())
            if hit:
                pts = pts_base * w
                baiguan += pts
                aus_list.append(f"{role}{star}(+{pts:.1f})")

        for star, pts_base in inauspicious_base.items():
            hit = (star in palace_stars) or (star == "化忌" and "忌" in palace_huas.values())
            if hit:
                pts = pts_base * w
                shaji += pts
                inaus_list.append(f"{role}{star}(-{pts:.1f})")

    net = baiguan - shaji
    mains = [s for s in p.stars if s in MAIN_STARS]
    is_imperial = any(s in ("紫微", "天府", "太陽", "天相") for s in mains)

    if baiguan >= 5.5:
        baiguan_tier = "百官群聚・威權極盛"
    elif baiguan >= 3.5:
        baiguan_tier = "輔佐得力・機遇廣聚"
    elif baiguan >= 1.8:
        baiguan_tier = "良佐相隨・平穩有持"
    elif is_imperial and shaji >= 2.5:
        baiguan_tier = "孤君在野・群臣不應"
    else:
        baiguan_tier = "單打獨鬥・自力謀劃"

    if net >= 4.0 and shaji <= 2.0:
        structure_grade = "極盛貴格（吉聚福深，順風開創）"
    elif net >= 1.5:
        structure_grade = "吉多成局（根基穩固，得道多助）"
    elif shaji >= 3.5 and baiguan >= 3.0:
        structure_grade = "開拓磨礪（吉凶交戰，大起大落後大成）"
    elif net <= -2.5:
        structure_grade = "煞重破局（凶煞聚集，宜守戒燥防破耗）"
    else:
        structure_grade = "中平穩健（依流年運勢靈活發揮）"

    return {
        "palace_index": palace_index,
        "palace_name": p.name,
        "baiguan_score": round(baiguan, 2),
        "shaji_score": round(shaji, 2),
        "net_score": round(net, 2),
        "baiguan_tier": baiguan_tier,
        "structure_grade": structure_grade,
        "auspicious_stars": aus_list,
        "inauspicious_stars": inaus_list,
    }


def scan_zhongzhou_patterns(chart: Chart) -> list[dict]:
    patterns: list[dict] = []

    # 1. 天相生死夾局
    for i in range(12):
        p = chart.palaces[i]
        if "天相" not in p.stars:
            continue

        left = (i - 1 + 12) % 12
        right = (i + 1) % 12
        p_left = chart.palaces[left]
        p_right = chart.palaces[right]

        has_left_ji = ("忌" in p_left.sihua.values()) or ("擎羊" in p_left.stars)
        has_right_ji = ("忌" in p_right.sihua.values()) or ("擎羊" in p_right.stars)
        has_left_lu = ("祿" in p_left.sihua.values()) or ("祿存" in p_left.stars)
        has_right_lu = ("祿" in p_right.sihua.values()) or ("祿存" in p_right.stars)
        has_tianliang = ("天梁" in p_left.stars) or ("天梁" in p_right.stars)

        left_xing = ("天梁" in p_left.stars) or ("天刑" in p_left.stars)
        right_xing = ("天梁" in p_right.stars) or ("天刑" in p_right.stars)

        if (has_left_ji and right_xing) or (has_right_ji and left_xing):
            patterns.append({
                "name": "刑忌夾印格",
                "is_auspicious": False,
                "palaces": [i, left, right],
                "palace_names": [p.name, p_left.name, p_right.name],
                "stars": ["天相", "化忌/擎羊", "天梁/天刑"],
                "summary": f"【刑忌夾印】天相在【{p.name}】被左右刑星與忌煞所夾，主公文過失、受人搆陷、合約官司是非破耗。",
            })

        if has_tianliang and (has_left_lu or has_right_lu):
            patterns.append({
                "name": "財蔭夾印格",
                "is_auspicious": True,
                "palaces": [i, left, right],
                "palace_names": [p.name, p_left.name, p_right.name],
                "stars": ["天相", "祿存/化祿", "天梁"],
                "summary": f"【財蔭夾印】天相在【{p.name}】被化祿/祿存與天梁左右吉夾，主承接祖業長輩庇蔭，貴人扶持掌印重權。",
            })

    # 2. 火貪格與鈴貪格
    for i in range(12):
        p = chart.palaces[i]
        if "貪狼" not in p.stars:
            continue
        opp = opposite(i)
        opp_stars = chart.palaces[opp].stars
        sh = sanhe(i)
        sanhe_stars = chart.palaces[sh[0]].stars + chart.palaces[sh[1]].stars
        all_encounter = p.stars + opp_stars + sanhe_stars

        has_huo = "火星" in all_encounter
        has_ling = "鈴星" in all_encounter
        has_kong_jie = ("地空" in p.stars) or ("地劫" in p.stars)

        if has_huo and not has_kong_jie:
            patterns.append({
                "name": "火貪格",
                "is_auspicious": True,
                "palaces": [i],
                "palace_names": [p.name],
                "stars": ["貪狼", "火星"],
                "summary": f"【火貪格】貪狼會火星於【{p.name}】三方四正無空劫破壞，主突發暴發、開拓建功，文武雙全速發橫財。",
            })
        if has_ling and not has_kong_jie:
            patterns.append({
                "name": "鈴貪格",
                "is_auspicious": True,
                "palaces": [i],
                "palace_names": [p.name],
                "stars": ["貪狼", "鈴星"],
                "summary": f"【鈴貪格】貪狼會鈴星於【{p.name}】三方四正無空劫，主運勢長虹暗發、沉潛後突飛猛進。",
            })

    # 3. 火羊格與鈴陀格
    for i in range(12):
        p = chart.palaces[i]
        has_huo = "火星" in p.stars
        has_yang = "擎羊" in p.stars
        has_ling = "鈴星" in p.stars
        has_tuo = "陀羅" in p.stars

        if has_huo and has_yang:
            patterns.append({
                "name": "火羊格（火金鑄劍）",
                "is_auspicious": True,
                "palaces": [i],
                "palace_names": [p.name],
                "stars": ["火星", "擎羊"],
                "summary": f"【火羊格】火星遇擎羊同宮於【{p.name}】，剛金得烈火鍛鍊成神兵，主性格剛毅果斷，武職或極限開創大器。",
            })
        if has_ling and has_tuo:
            patterns.append({
                "name": "鈴陀格（暗金琢磨）",
                "is_auspicious": True,
                "palaces": [i],
                "palace_names": [p.name],
                "stars": ["鈴星", "陀羅"],
                "summary": f"【鈴陀格】鈴星與陀羅同宮於【{p.name}】，磨礪心性、心思縝密極深，善深層技術、專注攻堅。",
            })

    # 4. 祿馬交馳格
    for i in range(12):
        p = chart.palaces[i]
        has_lu = ("祿存" in p.stars) or ("祿" in p.sihua.values())
        has_ma = "天馬" in p.stars
        opp = opposite(i)
        opp_lu = ("祿存" in chart.palaces[opp].stars) or ("祿" in chart.palaces[opp].sihua.values())
        opp_ma = "天馬" in chart.palaces[opp].stars

        if (has_lu and has_ma) or (has_lu and opp_ma) or (has_ma and opp_lu):
            patterns.append({
                "name": "祿馬交馳格",
                "is_auspicious": True,
                "palaces": [i, opp],
                "palace_names": [p.name, chart.palaces[opp].name],
                "stars": ["祿存/化祿", "天馬"],
                "summary": f"【祿馬交馳】祿星與天馬在【{p.name}】與【{chart.palaces[opp].name}】交會，主奔波中大發橫財、動中求財越動越旺。",
            })

    return patterns
