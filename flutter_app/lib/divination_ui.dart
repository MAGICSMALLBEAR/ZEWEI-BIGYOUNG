import 'dark_adapt.dart';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'divination_engine.dart';
import 'divination_records.dart';
import 'ziwei.dart' as zw;

/// 簡少年紫微占卜（紫卦速斷）頁面
class DivinationPage extends StatefulWidget {
  final zw.Chart? chart;

  /// 占卦紀錄庫；未提供時不顯示存檔與紀錄功能
  final DivinationStore? store;

  const DivinationPage({super.key, this.chart, this.store});

  @override
  State<DivinationPage> createState() => _DivinationPageState();
}

class _DivinationPageState extends State<DivinationPage> with SingleTickerProviderStateMixin {
  DivinationTopic _selectedTopic = DivinationTopic.career;
  final TextEditingController _questionCtrl = TextEditingController();
  int _chosenNumber = 7;
  bool _isCasting = false;
  DivinationResult? _result;
  Map<String, dynamic>? _savedResult;
  late AnimationController _animController;

  final List<Map<String, dynamic>> _topicList = [
    {'topic': DivinationTopic.career, 'icon': Icons.work, 'label': '事業工作'},
    {'topic': DivinationTopic.wealth, 'icon': Icons.monetization_on, 'label': '投資求財'},
    {'topic': DivinationTopic.romance, 'icon': Icons.favorite, 'label': '感情桃花'},
    {'topic': DivinationTopic.partnership, 'icon': Icons.handshake, 'label': '合夥簽約'},
    {'topic': DivinationTopic.health, 'icon': Icons.health_and_safety, 'label': '健康平安'},
    {'topic': DivinationTopic.realEstate, 'icon': Icons.home, 'label': '家宅置產'},
    {'topic': DivinationTopic.general, 'icon': Icons.balance, 'label': '綜合運勢'},
  ];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    _questionCtrl.dispose();
    super.dispose();
  }

  void _castDivination() {
    setState(() {
      _isCasting = true;
      _chosenNumber = math.Random().nextInt(12) + 1;
    });

    _animController.forward(from: 0.0).then((_) {
      final res = DivinationEngine.cast(
        topic: _selectedTopic,
        question: _questionCtrl.text,
        number: _chosenNumber,
      );

      if (mounted) {
        setState(() {
          _result = res;
          _savedResult = null;
          _isCasting = false;
        });
      }
    });
  }

  Color _getVerdictColor(DivinationVerdict verdict) {
    switch (verdict) {
      case DivinationVerdict.greatAuspicious:
        return dk(const Color(0xFF107C41)); // 翡翠深綠
      case DivinationVerdict.auspicious:
        return dk(const Color(0xFF0078D4)); // 湛藍
      case DivinationVerdict.neutral:
        return dk(const Color(0xFFB45309)); // 琥珀金
      case DivinationVerdict.inauspicious:
        return dk(const Color(0xFFD35400)); // 橘紅
      case DivinationVerdict.greatInauspicious:
        return dk(const Color(0xFFB3121B)); // 警戒深紅
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('簡少年 · 紫微占卜（紫卦）'),
        actions: [
          if (widget.store != null)
            IconButton(
              tooltip: '占卦紀錄庫',
              icon: Badge(
                isLabelVisible: widget.store!.records.isNotEmpty,
                label: Text('${widget.store!.records.length}'),
                child: const Icon(Icons.history_edu),
              ),
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => DivinationRecordsPage(store: widget.store!)));
                if (mounted) setState(() {});
              },
            ),
          IconButton(
            tooltip: '占卜心法說明',
            icon: const Icon(Icons.help_outline),
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('紫微占卜（紫卦速斷）心法'),
                  content: const SingleChildScrollView(
                    child: Text(
                      '簡少年《紫微木木》Ch8-13、Ch24 專利心法：\n\n'
                      '• 毋需八字：出門在外問事、或不知道對象出生時辰時，隨時起卦。\n'
                      '• 心誠則靈：在心中默念具體問題（如：這筆合約能否簽署？這家公司可去嗎？）。\n'
                      '• 全息太極：系統結合當下天體時空盤與心念取數立極，透過對應宮位與星曜四化，秒斷吉凶因果與具體行動方針！',
                      style: TextStyle(fontSize: 13, height: 1.6),
                    ),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('了解')),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 頂部介紹卡片
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF23232C) : Colors.purple.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: dk(Colors.purple.shade200)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: dk(Colors.purple.shade100),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.auto_awesome, color: dk(Colors.purple.shade900), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '不需生辰八字 · 即問即斷',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '鎖定當下時空磁場與心念取數，直斷事情成敗與避坑指引',
                          style: TextStyle(fontSize: 11, color: dk(Colors.black54)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 1. 問事主題選擇
            const Text('請選擇問事主題：', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _topicList.map((item) {
                final selected = _selectedTopic == item['topic'];
                return ChoiceChip(
                  avatar: Icon(item['icon'] as IconData, size: 16),
                  label: Text(item['label'] as String),
                  selected: selected,
                  onSelected: (val) {
                    if (val) {
                      setState(() {
                        _selectedTopic = item['topic'] as DivinationTopic;
                        _result = null; // 切換主題清空舊結果
                      });
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // 2. 問題描述輸入框
            TextField(
              controller: _questionCtrl,
              decoration: InputDecoration(
                labelText: '心中默念的具體問題（可選填）',
                hintText: '例如：這份新工作的發展前途如何？',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                prefixIcon: const Icon(Icons.help_center_outlined),
                isDense: true,
              ),
            ),
            const SizedBox(height: 16),

            // 3. 隨機起卦按鈕與動畫
            Center(
              child: Column(
                children: [
                  InkWell(
                    onTap: _isCasting ? null : _castDivination,
                    borderRadius: BorderRadius.circular(50),
                    child: RotationTransition(
                      turns: _animController,
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [dk(Colors.purple.shade600), dk(Colors.deepPurple.shade900)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: dk(Colors.purple).withValues(alpha: 0.4),
                              blurRadius: 16,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: Icon(
                          _isCasting ? Icons.casino : Icons.auto_awesome,
                          color: dk(Colors.amberAccent),
                          size: 42,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _isCasting ? '正在感應時空全息磁場...' : '點擊紫微靈珠 · 誠心起卦',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: _isCasting ? dk(Colors.purple) : dk(Colors.black87),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 4. 占卜結果呈現卡片
            if (_result != null) ...[
              _buildResultCard(_result!, isDark),
              if (widget.store != null) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: Icon(_savedResult == null ? Icons.bookmark_add_outlined : Icons.bookmark),
                  label: Text(_savedResult == null ? '存入占卦紀錄（分類、組別、標籤）' : '已存入占卦紀錄（點此修改）'),
                  onPressed: () async {
                    final base = _savedResult ??
                        divinationToJson(_result!,
                            topicLabel: _topicList.firstWhere(
                                (t) => t['topic'] == _result!.topic)['label'] as String);
                    final r = await DivinationSaveDialog.show(context, widget.store!, base,
                        isEdit: _savedResult != null);
                    if (r == null) return;
                    await widget.store!.upsert(r);
                    if (!context.mounted) return;
                    setState(() => _savedResult = r);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text('已存入占卦紀錄：${r['category']}'
                            '${(r['group'] as String? ?? '').isEmpty ? '' : '／${r['group']}'}')));
                  },
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(DivinationResult res, bool isDark) {
    final verdictColor = _getVerdictColor(res.verdict);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E26) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: verdictColor.withValues(alpha: 0.5), width: 1.8),
        boxShadow: [
          BoxShadow(
            color: verdictColor.withValues(alpha: 0.12),
            blurRadius: 16,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 評級徽章大字
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: verdictColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  res.verdictTitle.split(' · ').first,
                  style: TextStyle(
                    color: dk(Colors.white),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  res.verdictTitle.split(' · ').last,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: verdictColor,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 20),

          // 問題與立極宮位
          Text(
            '問事：${res.question}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            '時空立極：${zw.pn(res.focusPalaceName)}宮（${res.focusPalaceGan}${res.focusPalaceZhi}） · 取數第 ${res.numberChosen} 卦',
            style: TextStyle(fontSize: 11, color: dk(Colors.black54)),
          ),
          const SizedBox(height: 10),

          // 星曜標籤
          Wrap(
            spacing: 6,
            children: [
              for (final s in res.mainStars)
                Chip(
                  label: Text(s, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  backgroundColor: dk(Colors.amber.shade100),
                  visualDensity: VisualDensity.compact,
                ),
              for (final h in res.huaList)
                Chip(
                  label: Text(h, style: TextStyle(fontSize: 11, color: dk(Colors.white), fontWeight: FontWeight.bold)),
                  backgroundColor: h.contains('忌') ? dk(Colors.red.shade700) : dk(Colors.green.shade700),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 12),

          // 白話解卦卡片
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF282834) : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              res.plainExplanation,
              style: const TextStyle(fontSize: 12.5, height: 1.6),
            ),
          ),
          const SizedBox(height: 14),

          // 大耕與簡少年行動指南
          const Text('📋 大耕與簡少年避坑行動指南：',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          for (final advice in res.actionAdvice)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '• $advice',
                style: const TextStyle(fontSize: 12, height: 1.4),
              ),
            ),
        ],
      ),
    );
  }
}
