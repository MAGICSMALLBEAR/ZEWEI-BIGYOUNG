import 'package:material_ui/material_ui.dart';
import 'ziwei.dart' as zw;

class LunarBirthdayDialog extends StatefulWidget {
  const LunarBirthdayDialog({super.key, required this.initial});
  final DateTime initial;
  @override
  State<LunarBirthdayDialog> createState() => _LunarBirthdayDialogState();
}

class _LunarBirthdayDialogState extends State<LunarBirthdayDialog> {
  late int year, month, day;
  late bool leap;
  late final TextEditingController controller;
  String? error;
  @override
  void initState() {
    super.initState();
    final l = zw.toLunar(
        widget.initial.year, widget.initial.month, widget.initial.day);
    year = l.year;
    month = l.month;
    day = l.day;
    leap = l.isLeap;
    controller = TextEditingController(text: '$year');
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void update(VoidCallback fn) => setState(() {
        fn();
        if (leap && zw.leapMonthOf(year) != month) leap = false;
        day = day.clamp(1, zw.daysInLunarMonth(year, month, leap: leap));
      });
  @override
  Widget build(BuildContext context) {
    final count = zw.daysInLunarMonth(year, month, leap: leap);
    final solar = zw.solarFromLunar(year, month, day, leap: leap);
    return AlertDialog(
        title: const Text('農曆生日輸入'),
        content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                      labelText: '農曆年（1899–2100）', errorText: error),
                  onChanged: (v) {
                    final y = int.tryParse(v);
                    if (y == null || y < 1899 || y > 2100) {
                      setState(() => error = '請輸入 1899–2100');
                    } else {
                      update(() {
                        year = y;
                        error = null;
                      });
                    }
                  }),
              Row(children: [
                Expanded(
                    child: DropdownButton<int>(
                        isExpanded: true,
                        value: month,
                        items: [
                          for (var m = 1; m <= 12; m++)
                            DropdownMenuItem(value: m, child: Text('$m 月'))
                        ],
                        onChanged: (v) => update(() => month = v!))),
                const SizedBox(width: 16),
                Expanded(
                    child: DropdownButton<int>(
                        isExpanded: true,
                        value: day,
                        items: [
                          for (var d = 1; d <= count; d++)
                            DropdownMenuItem(value: d, child: Text('$d 日'))
                        ],
                        onChanged: (v) => update(() => day = v!))),
              ]),
              CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                      '閏月${zw.leapMonthOf(year) == null ? '（本年無閏月）' : ''}'),
                  value: leap,
                  onChanged: zw.leapMonthOf(year) == month
                      ? (v) => update(() => leap = v!)
                      : null),
              Text(
                  '國曆：${solar.year}-${solar.month.toString().padLeft(2, '0')}-${solar.day.toString().padLeft(2, '0')}\n時間與出生地校正沿用目前設定。'),
            ]))),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(
              onPressed: error != null
                  ? null
                  : () {
                      if (solar.year < 1900 || solar.year > 2100) {
                        setState(() => error = '對應國曆超出 1900–2100');
                        return;
                      }
                      Navigator.pop(context, solar);
                    },
              child: const Text('套用生日'))
        ]);
  }
}
