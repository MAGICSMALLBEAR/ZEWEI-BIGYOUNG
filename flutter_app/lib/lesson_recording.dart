/// 講解錄音與同步時間軸（N10 第二步）：
/// 純資料模型、確定性狀態重現器（evaluateRecordingAt）與純 Dart Store-mode ZIP 封裝。
/// 與 PWA mobile/lesson_recording.js 以 app/fixtures/lesson_recording.json 對跑 0 差異。
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart' show Offset;

import 'annotation.dart';

/// 單段錄音最長 60 分鐘
const int maxRecordingMs = 3600000;

const Set<String> recordingEventTypes = {
  'stroke_start',
  'stroke_end',
  'erase',
  'undo',
  'layer_toggle',
  'palace_select',
  'period_change',
  'lesson_step',
  'laser',
};

int _clampMs(int v) => v.clamp(0, maxRecordingMs);

class RecordingEvent {
  const RecordingEvent({
    required this.tMs,
    required this.type,
    this.payload = const {},
  });

  final int tMs;
  final String type;
  final Map<String, dynamic> payload;

  Map<String, dynamic> toJson() => {
        't': tMs,
        'type': type,
        if (payload.isNotEmpty) ...payload,
      };

  static RecordingEvent? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final tRaw = raw['t'];
    final typeRaw = raw['type'];
    if (tRaw is! num || typeRaw is! String || !recordingEventTypes.contains(typeRaw)) return null;
    final p = <String, dynamic>{};
    for (final e in raw.entries) {
      final k = e.key.toString();
      if (k == 't' || k == 'type') continue;
      p[k] = e.value;
    }
    return RecordingEvent(tMs: _clampMs(tRaw.round()), type: typeRaw, payload: p);
  }
}

class RecordingInitialState {
  const RecordingInitialState({
    this.palace,
    this.year,
    this.month,
    this.monthLeap = false,
    this.reveal,
    this.lessonStep,
    this.hiddenLayers = const [],
    this.strokes = const [],
  });

  final int? palace;
  final int? year;
  final int? month;
  final bool monthLeap;
  final int? reveal;
  final int? lessonStep;
  final List<int> hiddenLayers;
  final List<Stroke> strokes;

  Map<String, dynamic> toJson() => {
        if (palace != null) 'palace': palace,
        if (year != null) 'year': year,
        if (month != null) 'month': month,
        if (month != null && monthLeap) 'monthLeap': true,
        if (reveal != null) 'reveal': reveal,
        if (lessonStep != null) 'lessonStep': lessonStep,
        if (hiddenLayers.isNotEmpty) 'hiddenLayers': hiddenLayers,
        if (strokes.isNotEmpty) 'strokes': [for (final s in strokes) s.toJson()],
      };

  static RecordingInitialState fromJson(Object? raw) {
    if (raw is! Map) return const RecordingInitialState();
    int? rInt(Object? v, int lo, int hi) => v is num && v.round() >= lo && v.round() <= hi ? v.round() : null;
    final month = rInt(raw['month'], 1, 12);
    final hidden = <int>{
      if (raw['hiddenLayers'] is List)
        for (final v in (raw['hiddenLayers'] as List))
          if (v is num && v.round() >= 0 && v.round() < maxLayers) v.round(),
    }.toList()
      ..sort();
    final strokes = <Stroke>[
      if (raw['strokes'] is List)
        for (final s in (raw['strokes'] as List))
          if (Stroke.fromJson(s) case final parsed?) parsed,
    ];
    return RecordingInitialState(
      palace: rInt(raw['palace'], 0, 11),
      year: rInt(raw['year'], 1600, 2600),
      month: month,
      monthLeap: month != null && raw['monthLeap'] == true,
      reveal: rInt(raw['reveal'], 0, 4),
      lessonStep: rInt(raw['lessonStep'], 0, 59),
      hiddenLayers: hidden,
      strokes: strokes,
    );
  }
}

class RecordingSession {
  const RecordingSession({
    this.v = 1,
    required this.id,
    required this.recordId,
    required this.title,
    required this.createdAt,
    required this.durationMs,
    required this.audioFile,
    required this.mimeType,
    required this.initialState,
    required this.events,
  });

  final int v;
  final String id;
  final String recordId;
  final String title;
  final String createdAt;
  final int durationMs;
  final String audioFile;
  final String mimeType;
  final RecordingInitialState initialState;
  final List<RecordingEvent> events;

  Map<String, dynamic> toJson() => {
        'v': v,
        'id': id,
        'recordId': recordId,
        'title': title,
        'createdAt': createdAt,
        'durationMs': _clampMs(durationMs),
        'audioFile': audioFile,
        'mimeType': mimeType,
        'initialState': initialState.toJson(),
        'events': [for (final e in events) e.toJson()],
      };

  static RecordingSession? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final recordId = raw['recordId'];
    if (id is! String || id.trim().isEmpty || recordId is! String || recordId.trim().isEmpty) return null;
    final evs = <RecordingEvent>[
      if (raw['events'] is List)
        for (final e in (raw['events'] as List))
          if (RecordingEvent.fromJson(e) case final parsed?) parsed,
    ]..sort((a, b) => a.tMs.compareTo(b.tMs));
    return RecordingSession(
      v: raw['v'] is num ? (raw['v'] as num).round() : 1,
      id: id.trim(),
      recordId: recordId.trim(),
      title: raw['title'] is String && (raw['title'] as String).trim().isNotEmpty
          ? (raw['title'] as String).trim()
          : '講解錄音',
      createdAt: raw['createdAt'] is String ? (raw['createdAt'] as String) : '',
      durationMs: raw['durationMs'] is num ? _clampMs((raw['durationMs'] as num).round()) : 0,
      audioFile: raw['audioFile'] is String ? (raw['audioFile'] as String) : '',
      mimeType: raw['mimeType'] is String ? (raw['mimeType'] as String) : 'audio/mp4',
      initialState: RecordingInitialState.fromJson(raw['initialState']),
      events: evs,
    );
  }
}

class RecordingFrame {
  const RecordingFrame({
    required this.atMs,
    this.palace,
    this.year,
    this.month,
    this.monthLeap = false,
    this.reveal,
    this.lessonStep,
    required this.hiddenLayers,
    required this.strokes,
    this.laser,
    this.laserAlpha = 0,
  });

  final int atMs;
  final int? palace;
  final int? year;
  final int? month;
  final bool monthLeap;
  final int? reveal;
  final int? lessonStep;
  final List<int> hiddenLayers;
  final List<Stroke> strokes;
  final Stroke? laser;
  final double laserAlpha;
}

Stroke _partialStroke(Stroke s, double p) {
  if (p >= 1.0) return s;
  final t = p.clamp(0.0, 1.0);
  if ((s.kind == 'pen' || s.kind == 'hl') && s.points.length >= 2) {
    final pts = s.points;
    var total = 0.0;
    final segs = <double>[];
    for (var i = 1; i < pts.length; i++) {
      final dx = pts[i].dx - pts[i - 1].dx;
      final dy = pts[i].dy - pts[i - 1].dy;
      final d = math.sqrt(dx * dx + dy * dy);
      segs.add(d);
      total += d;
    }
    if (total <= 0) return s;
    final target = total * t;
    final out = <Offset>[pts.first];
    var acc = 0.0;
    for (var i = 0; i < segs.length; i++) {
      final d = segs[i];
      if (acc + d <= target) {
        out.add(pts[i + 1]);
        acc += d;
      } else {
        final r = d > 0 ? (target - acc) / d : 0.0;
        out.add(Offset(
          pts[i].dx + (pts[i + 1].dx - pts[i].dx) * r,
          pts[i].dy + (pts[i + 1].dy - pts[i].dy) * r,
        ));
        break;
      }
    }
    if (out.length < 2) out.add(out.first);
    return s.copyWith(points: out);
  }
  if ((s.kind == 'line' || s.kind == 'arrow' || s.kind == 'fly' || s.kind == 'rect' || s.kind == 'oval') &&
      s.points.length >= 2) {
    final a = s.points.first, b = s.points.last;
    return s.copyWith(
      points: [a, Offset(a.dx + (b.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t)],
    );
  }
  return s;
}

Stroke? _parseLaserStroke(Object? raw) {
  if (raw is! Map) return null;
  if (raw['k'] == 'laser') {
    final parsed = Stroke.fromJson({...raw, 'k': 'pen'});
    if (parsed == null) return null;
    return Stroke('laser', parsed.color, parsed.width, parsed.points, parsed.text, parsed.layer, parsed.size, parsed.bg);
  }
  return Stroke.fromJson(raw);
}

/// 依時間軸重算指定時間點 [atMs] 的盤面與筆跡狀態（確定性純函式，支援任意前後拖曳）。
RecordingFrame evaluateRecordingAt(RecordingSession session, int atMs) {
  final t = _clampMs(atMs);
  final init = session.initialState;
  var palace = init.palace;
  var year = init.year;
  var month = init.month;
  var monthLeap = init.monthLeap;
  var reveal = init.reveal;
  var lessonStep = init.lessonStep;
  final hidden = init.hiddenLayers.toSet();
  var strokes = List<Stroke>.from(init.strokes);
  final history = <List<Stroke>>[];
  final activeStarts = <String, ({int tMs, Stroke? preview})>{};
  Stroke? activeLaser;
  int? laserAt;

  void pushUndo() {
    history.add(List<Stroke>.from(strokes));
    if (history.length > 60) history.removeAt(0);
  }

  for (final ev in session.events) {
    if (ev.tMs > t) break;
    final p = ev.payload;
    switch (ev.type) {
      case 'palace_select':
        final v = p['palace'];
        palace = v is num ? v.round().clamp(0, 11) : null;
      case 'period_change':
        final y = p['year'];
        final m = p['month'];
        year = y is num ? y.round().clamp(1600, 2600) : null;
        month = year != null && m is num ? m.round().clamp(1, 12) : null;
        monthLeap = month != null && p['monthLeap'] == true;
      case 'lesson_step':
        final st = p['step'];
        lessonStep = st is num ? st.round().clamp(0, 59) : null;
        if (p.containsKey('palace')) {
          final v = p['palace'];
          palace = v is num ? v.round().clamp(0, 11) : null;
        }
        if (p.containsKey('year')) {
          final y = p['year'];
          year = y is num ? y.round().clamp(1600, 2600) : null;
        }
        if (p.containsKey('month')) {
          final m = p['month'];
          month = year != null && m is num ? m.round().clamp(1, 12) : null;
          monthLeap = month != null && p['monthLeap'] == true;
        }
        if (p.containsKey('reveal')) {
          final rv = p['reveal'];
          reveal = rv is num ? rv.round().clamp(0, 4) : null;
        }
        if (p['hidden'] is List) {
          hidden
            ..clear()
            ..addAll((p['hidden'] as List).whereType<num>().map((x) => x.round()).where((x) => x >= 0 && x < maxLayers));
        }
      case 'layer_toggle':
        final layer = p['layer'];
        if (layer is num && layer.round() >= 0 && layer.round() < maxLayers) {
          final l = layer.round();
          if (p['hidden'] == true) {
            hidden.add(l);
          } else {
            hidden.remove(l);
          }
        }
      case 'stroke_start':
        final sid = (p['strokeId'] ?? '').toString();
        final preview = Stroke.fromJson(p['stroke']);
        activeStarts[sid] = (tMs: ev.tMs, preview: preview);
      case 'stroke_end':
        final sid = (p['strokeId'] ?? '').toString();
        activeStarts.remove(sid);
        final parsed = Stroke.fromJson(p['stroke']);
        if (parsed != null) {
          pushUndo();
          strokes = [...strokes, parsed];
        }
      case 'erase':
        pushUndo();
        final idx = p['index'];
        if (idx is num && idx.round() >= 0 && idx.round() < strokes.length) {
          strokes = [...strokes]..removeAt(idx.round());
        } else if (strokes.isNotEmpty) {
          strokes = [...strokes]..removeLast();
        }
      case 'undo':
        if (history.isNotEmpty) {
          strokes = history.removeLast();
        } else if (strokes.isNotEmpty) {
          strokes = [...strokes]..removeLast();
        }
      case 'laser':
        final parsed = _parseLaserStroke(p['stroke']);
        if (parsed != null) {
          activeLaser = parsed;
          laserAt = ev.tMs;
        }
    }
  }

  // 若 t 正處於 stroke_start 與對應 stroke_end 之間，內插該筆目前進度
  if (activeStarts.isNotEmpty) {
    final matchingEnds = <String, ({int tMs, Stroke stroke})>{};
    for (final ev in session.events) {
      if (ev.tMs <= t) continue;
      if (ev.type == 'stroke_end') {
        final sid = (ev.payload['strokeId'] ?? '').toString();
        if (activeStarts.containsKey(sid) && !matchingEnds.containsKey(sid)) {
          final st = Stroke.fromJson(ev.payload['stroke']);
          if (st != null) matchingEnds[sid] = (tMs: ev.tMs, stroke: st);
        }
      }
    }
    for (final e in activeStarts.entries) {
      final endInfo = matchingEnds[e.key];
      if (endInfo != null) {
        final span = math.max(1, endInfo.tMs - e.value.tMs);
        final p = ((t - e.value.tMs) / span).clamp(0.05, 1.0);
        strokes = [...strokes, _partialStroke(endInfo.stroke, p)];
      } else if (e.value.preview != null) {
        strokes = [...strokes, e.value.preview!];
      }
    }
  }

  Stroke? shownLaser;
  var lAlpha = 0.0;
  if (activeLaser != null && laserAt != null) {
    final elapsed = t - laserAt;
    if (elapsed >= 0 && elapsed < laserHoldMs + laserFadeMs) {
      shownLaser = activeLaser;
      lAlpha = laserAlpha(elapsed);
    }
  }

  final hiddenSorted = hidden.toList()..sort();
  return RecordingFrame(
    atMs: t,
    palace: palace,
    year: year,
    month: month,
    monthLeap: monthLeap,
    reveal: reveal,
    lessonStep: lessonStep,
    hiddenLayers: hiddenSorted,
    strokes: strokes,
    laser: shownLaser,
    laserAlpha: lAlpha,
  );
}

final List<int> _crc32Table = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
  }
  return c;
});

int _crc32(Uint8List data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c = _crc32Table[(c ^ b) & 0xFF] ^ (c >>> 8);
  }
  return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

/// 純 Dart Store-mode（無壓縮）ZIP 封裝器：將多筆檔案打包成標準 `.zip`。
Uint8List buildZipArchive(Map<String, Uint8List> files) {
  final out = BytesBuilder(copy: false);
  final central = BytesBuilder(copy: false);
  var count = 0;

  void writeU16(BytesBuilder b, int v) => b.add([v & 0xFF, (v >> 8) & 0xFF]);
  void writeU32(BytesBuilder b, int v) =>
      b.add([v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF]);

  for (final entry in files.entries) {
    final cleanName = entry.key.replaceAll('\\', '/').replaceAll(RegExp(r'^/+'), '');
    if (cleanName.isEmpty || cleanName.contains('..')) continue;
    final nameBytes = Uint8List.fromList(utf8.encode(cleanName));
    final data = entry.value;
    final crc = _crc32(data);
    final localOffset = out.length;

    // Local file header
    writeU32(out, 0x04034B50);
    writeU16(out, 20); // version needed
    writeU16(out, 0x0800); // UTF-8 flag
    writeU16(out, 0); // method: store
    writeU16(out, 0); // mod time
    writeU16(out, 0x5421); // mod date
    writeU32(out, crc);
    writeU32(out, data.length);
    writeU32(out, data.length);
    writeU16(out, nameBytes.length);
    writeU16(out, 0); // extra len
    out.add(nameBytes);
    out.add(data);

    // Central directory header
    writeU32(central, 0x02014B50);
    writeU16(central, 20);
    writeU16(central, 20);
    writeU16(central, 0x0800);
    writeU16(central, 0);
    writeU16(central, 0);
    writeU16(central, 0x5421);
    writeU32(central, crc);
    writeU32(central, data.length);
    writeU32(central, data.length);
    writeU16(central, nameBytes.length);
    writeU16(central, 0);
    writeU16(central, 0);
    writeU16(central, 0);
    writeU16(central, 0);
    writeU32(central, 0);
    writeU32(central, localOffset);
    central.add(nameBytes);
    count++;
  }

  final cdBytes = central.toBytes();
  final cdOffset = out.length;
  out.add(cdBytes);

  // End of central directory record
  writeU32(out, 0x06054B50);
  writeU16(out, 0);
  writeU16(out, 0);
  writeU16(out, count);
  writeU16(out, count);
  writeU32(out, cdBytes.length);
  writeU32(out, cdOffset);
  writeU16(out, 0);
  return out.toBytes();
}
