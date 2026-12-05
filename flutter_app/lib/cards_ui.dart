import 'package:material_ui/material_ui.dart';

import 'card_face.dart';
import 'cards_chart_link.dart';
import 'cards_data.dart';
import 'dark_adapt.dart';
import 'ziwei.dart' as zw;

/// 大耕老師紫微牌卡抽牌與解牌介面
class ZiweiCardsPage extends StatefulWidget {
  const ZiweiCardsPage({
    super.key,
    this.chart,
    this.overlay,
    this.monthPeriod,
    this.onLocatePalaces,
  });

  final zw.Chart? chart;
  final zw.Overlay? overlay;
  final zw.Period? monthPeriod;
  final void Function(Set<int> indices, int focusIndex, String label)?
      onLocatePalaces;

  @override
  State<ZiweiCardsPage> createState() => _ZiweiCardsPageState();
}

class _ZiweiCardsPageState extends State<ZiweiCardsPage> {
  int _spreadMode = 1; // 0: 單牌直斷, 1: 大耕三牌占, 2: 時間之流, 3: 內外雙主星
  String _selectedTopic = '工作事業';
  final TextEditingController _questionController = TextEditingController();
  /// 心裡想的數字＝洗牌次數（《超準紫微牌 1》p014、p016；可留空）
  final TextEditingController _timesController = TextEditingController();
  int _shuffledTimes = 1;
  List<DrawnCard>? _drawnCards;
  bool _isShuffling = false;

  final List<String> _topics = ['工作事業', '感情桃花', '個人理財', '是非決策', '健康心靈'];

  /// 圖卡抽牌：洗好的各組牌（牌背朝上攤開）、已抽的牌與抽到第幾張的位置
  final Map<String, List<({String id, bool upright})>> _decks = {};
  final Map<String, Set<int>> _taken = {};
  List<DrawnCard> _picked = [];

  String get _modeId => const ['single', 'classic', 'timeFlow', 'innerOuter'][_spreadMode];
  List<({String position, String deck})> get _plan => cardSpreadPlan(_modeId);
  bool get _picking => _decks.isNotEmpty && _drawnCards == null;

  /// 洗牌：依牌陣需要的各組牌各洗一次（時間之流三張都從主星牌抽，不重複）
  Future<void> _shuffle() async {
    setState(() {
      _isShuffling = true;
      _drawnCards = null;
      _picked = [];
      _decks.clear();
      _taken.clear();
    });
    await Future.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    final seed = DateTime.now().microsecondsSinceEpoch & 0xFFFFFFFF;
    final times = cardShuffleTimes(int.tryParse(_timesController.text.trim()));
    setState(() {
      _shuffledTimes = times;
      for (final (k, d) in {for (final p in _plan) p.deck}.indexed) {
        _decks[d] = cardShuffle(d, seed + k * 7919, times);
        _taken[d] = {};
      }
      _isShuffling = false;
    });
  }

  /// 點攤開的第 [index] 張牌
  void _pick(int index) {
    final pos = _plan[_picked.length];
    final c = _decks[pos.deck]![index];
    setState(() {
      _taken[pos.deck]!.add(index);
      _picked = [..._picked, DrawnCard(card: cardById(c.id), isUpright: c.upright, positionName: pos.position)];
    });
    if (_picked.length == _plan.length) {
      Future.delayed(const Duration(milliseconds: 650), () {
        if (mounted && _picked.length == _plan.length) {
          setState(() => _drawnCards = _picked);
        }
      });
    }
  }

  /// 不想一張張挑：從洗好的牌依序各取最上面一張
  Future<void> _quickDraw() async {
    await _shuffle();
    if (!mounted) return;
    for (final pos in _plan) {
      final taken = _taken[pos.deck]!;
      final next = List.generate(_decks[pos.deck]!.length, (i) => i).firstWhere((i) => !taken.contains(i));
      _pick(next);
    }
  }

  @override
  void dispose() {
    _questionController.dispose();
    _timesController.dispose();
    super.dispose();
  }

  void _zoom(DrawnCard d) => showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          key: const ValueKey('cd-zoom'),
          backgroundColor: Colors.transparent,
          child: GestureDetector(
            onTap: () => Navigator.pop(ctx),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ZiweiCardFace(card: d.card, upright: d.isUpright, width: 260),
              const SizedBox(height: 8),
              Text('${d.positionName}・${d.card.name}（${d.orientationLabel}）',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );

  /// 牌陣位置列：已抽的翻面，未抽的留空位
  Widget _slots() => Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: [
          for (final (i, pos) in _plan.indexed)
            Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                width: 96,
                child: Text(pos.position.split('（').first,
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 4),
              if (i < _picked.length)
                GestureDetector(
                  key: ValueKey('cd-slot-$i'),
                  onTap: () => _zoom(_picked[i]),
                  child: FlipCardReveal(card: _picked[i].card, upright: _picked[i].isUpright, width: 96),
                )
              else
                Container(
                  key: ValueKey('cd-empty-$i'),
                  width: 96,
                  height: 144,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: dk(const Color(0xFFB39DDB)), width: 1.5),
                    color: dk(const Color(0xFFF3E5F5)).withValues(alpha: 0.4),
                  ),
                  alignment: Alignment.center,
                  child: Text(i == _picked.length ? '請抽牌' : '', style: TextStyle(fontSize: 11, color: dk(const Color(0xFF7E57C2)))),
                ),
              if (i < _picked.length)
                Text(_picked[i].orientationLabel,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _picked[i].isUpright ? dk(const Color(0xFF2E7D32)) : dk(const Color(0xFFC62828)))),
            ]),
        ],
      );

  /// 牌背朝上攤開的一組牌，點一張就抽
  Widget _spread() {
    final pos = _plan[_picked.length];
    final deck = _decks[pos.deck]!;
    final taken = _taken[pos.deck]!;
    final deckName = const {'main': '主星牌', 'aux': '輔星牌', 'life': '長生牌'}[pos.deck];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('請抽第 ${_picked.length + 1} 張（共 ${_plan.length} 張）：${pos.position}',
          key: const ValueKey('cd-prompt'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
      Text('$deckName ${deck.length} 張已洗好、牌背朝上。默念問題，憑直覺點一張。',
          style: TextStyle(fontSize: 11.5, color: dk(Colors.black54))),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [
        for (var i = 0; i < deck.length; i++)
          taken.contains(i)
              ? const SizedBox(width: 40, height: 60)
              : GestureDetector(
                  key: ValueKey('cd-pick-$i'),
                  onTap: () => _pick(i),
                  child: const ZiweiCardBack(width: 40),
                ),
      ]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('大耕老師超準紫微牌'),
        actions: [
          IconButton(
            tooltip: '重設牌卡',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                _drawnCards = null;
                _picked = [];
                _decks.clear();
                _taken.clear();
              });
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 牌卡功能導讀卡片
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [dk(const Color(0xFF2C1E4A)), dk(const Color(0xFF4A306D))],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome, color: dk(const Color(0xFFFFD54F)), size: 20),
                      const SizedBox(width: 8),
                      Text(
                        '紫微牌卡占卦心法',
                        style: TextStyle(
                          color: dk(Colors.white),
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '大耕老師：「萬物皆有感應，以隨機取數尋求對生命事件的觸動。以主星定心性局勢、以輔星論外力變化、以長生定應期數字。不嬉鬧、已知不問、一事不二問。」',
                    style: TextStyle(color: dk(const Color(0xFFE2D6F5)), fontSize: 12, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 牌陣選擇
            const Text('選擇牌陣', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final (i, label) in const ['單牌直斷', '大耕三牌占', '時間之流', '內外雙主星'].indexed)
                  ChoiceChip(
                    key: ValueKey('cd-mode-$i'),
                    label: Text('$label（${cardSpreadPlan(const ['single', 'classic', 'timeFlow', 'innerOuter'][i]).length} 張）',
                        style: const TextStyle(fontSize: 12.5)),
                    selected: _spreadMode == i,
                    onSelected: (_) => setState(() {
                      _spreadMode = i;
                      _drawnCards = null;
                      _picked = [];
                      _decks.clear();
                      _taken.clear();
                    }),
                  ),
              ],
            ),
            if (_modeId == 'innerOuter') ...[
              const SizedBox(height: 6),
              Builder(builder: (context) {
                final p = cardInnerOuterPalaces(_selectedTopic);
                return Text(
                  key: const ValueKey('cd-inner-outer-hint'),
                  '內外雙主星：同一件事用一外一內兩個宮位看。$_selectedTopic的外顯看${p.outer}宮、內心看${p.inner}宮'
                  '（${p.source}）。依序抽外顯主星、外顯輔星、內心主星、內心輔星，最後抽長生牌看狀況與數字。',
                  style: TextStyle(fontSize: 12, height: 1.4, color: dk(const Color(0xFF5E35B1))),
                );
              }),
            ],
            const SizedBox(height: 14),

            // 問題範疇與自訂問題
            Row(
              children: [
                const Text('問事主題：', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    children: _topics.map((t) {
                      final active = _selectedTopic == t;
                      return ChoiceChip(
                        label: Text(t, style: const TextStyle(fontSize: 12)),
                        selected: active,
                        onSelected: (val) {
                          if (val) setState(() => _selectedTopic = t);
                        },
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _questionController,
              decoration: InputDecoration(
                hintText: '默念您的問題（例如：下個月是否適合提離職？）',
                hintStyle: const TextStyle(fontSize: 12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('cd-times'),
              controller: _timesController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: '心裡想一個數字（就洗幾次牌，1–99，可留空）',
                labelStyle: const TextStyle(fontSize: 12),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 14),

            // 抽牌按鈕
            ElevatedButton.icon(
              key: const ValueKey('cd-shuffle'),
              onPressed: _isShuffling ? null : _shuffle,
              style: ElevatedButton.styleFrom(
                backgroundColor: dk(const Color(0xFF673AB7)),
                foregroundColor: dk(Colors.white),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: _isShuffling
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(color: dk(Colors.white), strokeWidth: 2))
                  : const Icon(Icons.style),
              label: Text(
                _isShuffling ? '洗牌中，請專注心神...' : (_decks.isEmpty ? '靜心默念三次・洗牌' : '重新洗牌'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const ValueKey('cd-quick'),
                onPressed: _isShuffling ? null : _quickDraw,
                child: const Text('不挑牌，直接抽', style: TextStyle(fontSize: 12)),
              ),
            ),
            if (_isShuffling)
              const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: _ShufflingStack()),
            if (_decks.isNotEmpty && !_isShuffling) ...[
              if (_shuffledTimes > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('依您想的數字洗了 $_shuffledTimes 次', key: const ValueKey('cd-times-done'),
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
                ),
              _slots(),
              const SizedBox(height: 12),
              if (_picking && _picked.length < _plan.length) _spread(),
            ],
            const SizedBox(height: 20),

            // 抽牌結果展示
            if (_drawnCards != null) ...[
              Row(
                children: [
                  Icon(Icons.visibility, size: 18, color: dk(const Color(0xFF673AB7))),
                  const SizedBox(width: 6),
                  Text(
                    '占卦結果（問：$_selectedTopic${_questionController.text.trim().isNotEmpty ? ' - ${_questionController.text.trim()}' : ''}）',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final card in _drawnCards!) _cardItem(card),
              const SizedBox(height: 16),
              _comprehensiveInterpretation(_drawnCards!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _cardItem(DrawnCard drawn) {
    final c = drawn.card;
    final isUp = drawn.isUpright;
    final color = isUp ? dk(const Color(0xFF2E7D32)) : dk(const Color(0xFFC62828));
    final bg = isUp ? dk(const Color(0xFFF1F8E9)) : dk(const Color(0xFFFFEBEE));

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: isUp ? dk(const Color(0xFF81C784)) : dk(const Color(0xFFE57373)), width: 1.2),
      ),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(
            key: ValueKey('cd-thumb-${c.id}'),
            onTap: () => _zoom(drawn),
            child: ZiweiCardFace(card: c, upright: isUp, width: 64),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: dk(const Color(0xFF512DA8)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    drawn.positionName,
                    style: TextStyle(color: dk(Colors.white), fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  c.name,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                if (c.number != null) ...[
                  const SizedBox(width: 6),
                  Text('〔數值: ${c.number}〕',
                      style: TextStyle(fontSize: 11, color: dk(const Color(0xFF555555)), fontWeight: FontWeight.bold)),
                ],
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: bg,
                    border: Border.all(color: color),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    drawn.orientationLabel,
                    style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                Chip(
                  label: Text(c.category, style: const TextStyle(fontSize: 10)),
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  backgroundColor: dk(const Color(0xFFEDE7F6)),
                ),
                Text('關鍵詞：${c.keywords}',
                    style: TextStyle(fontSize: 11, color: dk(const Color(0xFF666666)))),
              ],
            ),
            const Divider(height: 14),
            Text(
              drawn.activeReading,
              style: TextStyle(fontSize: 13, height: 1.45, color: dk(Colors.black87)),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: dk(const Color(0xFFFFF9C4)),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lightbulb_outline, size: 16, color: dk(const Color(0xFFF57F17))),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '建議：${c.advice}',
                      style: TextStyle(fontSize: 11.5, color: dk(const Color(0xFF4A3B00)), height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.chart != null) ...[
              const SizedBox(height: 8),
              _chartLinkBox(c),
            ],
          ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _chartLinkBox(ZiweiCard c) {
    final link = linkCardToChart(
      c,
      widget.chart!,
      overlay: widget.overlay,
      monthPeriod: widget.monthPeriod,
    );
    if (link.matches.isEmpty) {
      return Text('📍 命盤連動：${link.summary}',
          style: TextStyle(fontSize: 11.5, color: dk(Colors.black54)));
    }
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: dk(const Color(0xFFEDE7F6)),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: dk(const Color(0xFFB39DDB))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.my_location, size: 15, color: dk(const Color(0xFF4527A0))),
              const SizedBox(width: 5),
              Text('命盤連動落點',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: dk(const Color(0xFF311B92)))),
              const Spacer(),
              if (widget.onLocatePalaces != null)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  icon: const Icon(Icons.visibility, size: 14),
                  label: const Text('在盤面高亮', style: TextStyle(fontSize: 11.5)),
                  onPressed: () {
                    widget.onLocatePalaces!(
                      link.indices,
                      link.matches.first.palaceIndex,
                      c.name,
                    );
                    Navigator.of(context).pop();
                  },
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (final m in link.matches)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Wrap(
                spacing: 4,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('・${m.title}',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: dk(const Color(0xFF1A237E)))),
                  for (final tag in m.tags)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: tag.contains('忌')
                            ? dk(const Color(0xFFFFCDD2))
                            : tag.contains('祿')
                                ? dk(const Color(0xFFC8E6C9))
                                : dk(Colors.white),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(tag,
                          style: TextStyle(
                              fontSize: 10.5, color: dk(const Color(0xFF212121)))),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// 牌陣綜合解讀摘要
  Widget _comprehensiveInterpretation(List<DrawnCard> cards) {
    String summary = '';
    if (cards.length == 1) {
      final c0 = cards[0];
      summary = c0.isUpright
          ? '【單牌直斷】：${c0.card.name}呈現正位狀態，象徵局勢順遂，目前趨向正面，應把握既有優勢積極作為。'
          : '【單牌直斷】：${c0.card.name}呈現倒位狀態，象徵眼前存在阻滯或落陷，宜暫緩衝動行事，沉著防範潛在盲點。';
    } else if (cards.length == 3 && _spreadMode == 1) {
      final mainC = cards[0];
      final auxC = cards[1];
      final lifeC = cards[2];
      summary = '【大耕三牌占合論】：\n'
          '・內在主心骨：${mainC.card.name}（${mainC.orientationLabel}），反映您對$_selectedTopic的本質心態。\n'
          '・外在推動力：${auxC.card.name}（${auxC.orientationLabel}），外力給予${auxC.isUpright ? '正面助力或催化' : '干擾或需克服之考驗'}。\n'
          '・運勢時空與應期：${lifeC.card.name}（${lifeC.orientationLabel}，數值 ${lifeC.card.number ?? '-'}），象徵事件發展目前處於${lifeC.card.keywords}階段，推估應期週期與數字指引為 ${lifeC.card.number ?? '1'}。';
    } else if (cards.length == 5 && _modeId == 'innerOuter') {
      final lines = cardInnerOuterSummary(_selectedTopic, [
        for (final c in cards) (name: c.card.name, upright: c.isUpright, number: c.card.number, keywords: c.card.keywords)
      ]);
      summary = '【內外雙主星合論】：\n・${lines.join('\n・')}';
    } else if (cards.length == 3 && _spreadMode == 2) {
      summary = '【時間之流推論】：\n'
          '・過去（起因）：${cards[0].card.name}（${cards[0].orientationLabel}）\n'
          '・現在（當前局勢）：${cards[1].card.name}（${cards[1].orientationLabel}）\n'
          '・未來（走向與收尾）：${cards[2].card.name}（${cards[2].orientationLabel}）\n'
          '從過去的起因發展至當下的關鍵考驗，未來的走向關鍵取決於您能否落實牌卡的行動建議。';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: dk(const Color(0xFFF3E5F5)),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: dk(const Color(0xFFCE93D8))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.psychology, size: 18, color: dk(const Color(0xFF7B1FA2))),
              const SizedBox(width: 6),
              Text('占卦綜合指引', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: dk(const Color(0xFF4A148C)))),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            summary,
            style: TextStyle(fontSize: 12.5, height: 1.45, color: dk(const Color(0xFF2E0854))),
          ),
        ],
      ),
    );
  }
}

/// 洗牌動畫：三張牌背左右交錯
class _ShufflingStack extends StatefulWidget {
  const _ShufflingStack();

  @override
  State<_ShufflingStack> createState() => _ShufflingStackState();
}

class _ShufflingStackState extends State<_ShufflingStack> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 350))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        key: const ValueKey('cd-shuffling'),
        height: 110,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, child) => Stack(alignment: Alignment.center, children: [
            for (final k in const [-1, 0, 1])
              Transform.translate(
                offset: Offset(k * 26 * (k == 0 ? 0 : (k > 0 ? _c.value : 1 - _c.value)), 0),
                child: Transform.rotate(angle: k * 0.12, child: const ZiweiCardBack(width: 68)),
              ),
          ]),
        ),
      );
}
