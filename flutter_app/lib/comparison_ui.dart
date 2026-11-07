part of 'main.dart';

extension _ComparisonFeatures on _ChartPageState {
  Future<Map<String, dynamic>?> _chooseRecord(
      List<Map<String, dynamic>> records, String title) {
    var query = '';
    return showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
              final found = records
                  .where((r) =>
                      '${recordLabel(r)} ${r['date']} ${r['relationship'] ?? ''}'
                          .toLowerCase()
                          .contains(query.toLowerCase()))
                  .toList();
              return SafeArea(
                  child: SizedBox(
                      height: MediaQuery.sizeOf(ctx).height * .7,
                      child: Column(children: [
                        Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(title,
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold))),
                        Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: TextField(
                                decoration:
                                    const InputDecoration(labelText: '搜尋姓名或生日'),
                                onChanged: (v) => update(() => query = v))),
                        if (found.isEmpty)
                          const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text('尚未儲存符合的命盤。')),
                        Expanded(
                            child: ListView.builder(
                                itemCount: found.length,
                                itemBuilder: (_, i) => ListTile(
                                    title: Text(recordLabel(found[i])),
                                    subtitle: Text(
                                        '${found[i]['date']} ${found[i]['time']} ${found[i]['gender']}'),
                                    onTap: () =>
                                        Navigator.pop(ctx, found[i])))),
                      ])));
            }));
  }

  Widget _bothCharts(zw.Chart other, String partnerName) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(),
        const Text('雙盤並排（可左右滑動）',
            style: TextStyle(fontWeight: FontWeight.bold)),
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ComparisonChart(
                  chart: _chart!,
                  name: (_activeRecord['name'] as String? ?? '').isEmpty
                      ? '我的盤'
                      : _activeRecord['name']),
              const SizedBox(width: 12),
              ComparisonChart(
                  chart: other,
                  name: partnerName.isEmpty ? '對方的盤' : partnerName),
            ])),
        const SizedBox(height: 12),
        const Text('反向：我在對方盤中的位置',
            style: TextStyle(fontWeight: FontWeight.bold)),
        Builder(builder: (_) {
          final back = ex.synastry(other, _chart!);
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    '我的${back.level}柱 ${back.gan}${back.zhi} → 對方${back.palace}宮${back.palaceStars.isEmpty ? '' : '（${back.palaceStars.join()}）'}'),
                for (final (hua, star, palace) in back.sihua)
                  Text('${back.gan}干化$hua：$star → 對方$palace宮'),
              ]);
        }),
      ]);
}
