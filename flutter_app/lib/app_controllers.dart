import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'library_data.dart';
import 'organizer.dart';
import 'ziwei.dart' as zw;

class LibraryController extends ValueNotifier<int> {
  LibraryController({required this.read, required this.write}) : super(0);
  final Future<LibraryData> Function() read;
  final Future<void> Function(LibraryData) write;
  LibraryData data = LibraryData();
  Map<String, dynamic> _committed = LibraryData().toJson();
  bool ready = false, _disposed = false;
  Future<void> _writes = Future.value();
  Future<LibraryData> load() async {
    final loaded = await read();
    if (!_disposed) {
      ready = true;
      adopt(loaded);
    }
    return loaded;
  }

  void adopt(LibraryData next) {
    data = next;
    _committed = Organizer.copy(next.toJson());
    if (!_disposed) value++;
  }

  Future<LibraryData> save(LibraryData next, {String? expectedRevision}) async {
    final snapshot =
        LibraryData.fromJson(jsonDecode(jsonEncode(next.toJson())) as Map);
    return update((current) {
      if (expectedRevision != null &&
          Organizer.canonical(current.toJson()) != expectedRevision) {
        throw StateError('本機資料已改變，請重新比對。');
      }
      return snapshot;
    });
  }

  Future<LibraryData> update(LibraryData Function(LibraryData) change) async {
    if (!ready) throw StateError('本機資料尚未成功載入，請重新開啟後重試');
    final operation = _writes.catchError((Object _) {}).then((_) async {
      final working =
          LibraryData.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map);
      final changed = change(working);
      final snapshot =
          LibraryData.fromJson(Organizer.capture(_committed, changed.toJson()));
      try {
        await write(snapshot);
      } catch (_) {
        adopt(LibraryData.fromJson(_committed));
        rethrow;
      }
      if (!_disposed) adopt(snapshot);
      return snapshot;
    });
    _writes =
        operation.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return operation;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class SettingsController extends ChangeNotifier {
  zw.School _school = const zw.School();
  zw.School get school => _school;
  set school(zw.School value) {
    _school = value;
    notifyListeners();
  }
}

class ChartView {
  const ChartView(this.chart, this.overlay, this.month, this.day, this.hour,
      this.solar, this.year, this.leap, this.flowDay);
  final zw.Chart chart;
  final zw.Overlay? overlay;
  final zw.Period? month, day, hour;
  final String solar;
  final int? year, flowDay;
  final bool leap;
}

class ChartController extends ValueNotifier<ChartView?> {
  ChartController() : super(null);
  ChartView calculate(
      DateTime birth, String gender, zw.School school, int twinOrder,
      {int? year, int? month, bool leap = false, int? day, int? hour}) {
    final chart = zw.chartFromSolar(
        birth.year, birth.month, birth.day, birth.hour, birth.minute, gender,
        school: school, twinOrder: twinOrder);
    if (year != null) {
      final maxAge = chart.palaces
          .where((p) => p.decade != null)
          .map((p) => p.decade![1])
          .reduce(math.max);
      final age = year - chart.lunar.year + 1;
      if (age < 1 || age > maxAge) year = chart.lunar.year;
    }
    final overlay = year == null ? null : zw.overlay(chart, year);
    zw.Period? mp, dp, hp;
    var solar = '';
    if (overlay != null && month != null) {
      if (leap && zw.leapMonthOf(overlay.year) != month) leap = false;
      mp = zw.monthPeriod(chart, overlay.year, month, leap: leap);
      if (day != null) {
        day =
            math.min(day, zw.daysInLunarMonth(overlay.year, month, leap: leap));
        (dp, solar) = zw.dayPeriod(chart, overlay.year, month, day, leap: leap);
        if (hour != null) hp = zw.hourPeriod(chart, dp, hour);
      }
    }
    final view = ChartView(chart, overlay, mp, dp, hp, solar, year, leap, day);
    value = view;
    return view;
  }
}
