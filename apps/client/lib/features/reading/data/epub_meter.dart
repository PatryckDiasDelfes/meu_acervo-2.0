import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:hive_ce/hive.dart';

typedef ReadingSpan = ({int section, int start, int end});

/// One atomic Hive record per book and spine entry. End offsets are exclusive.
class EpubMeter {
  EpubMeter(this.box);
  final Box<dynamic> box;
  static Future<EpubMeter> open(String owner) async => EpubMeter(
    await Hive.openBox<dynamic>(
      'meter_v1_${sha256.convert(utf8.encode(owner))}',
    ),
  );

  Future<bool> record(
    String hash,
    ReadingSpan span,
    DateTime at, {
    bool enqueue = false,
  }) async {
    final key = '$hash/${span.section}';
    final previous = box.get(key) as Map?;
    final day = at.toLocal().toIso8601String().substring(0, 10);
    final result = _merge(previous, span, day);
    if (result == null) return false;
    final (state, count) = result;
    if (enqueue || previous?['pending'] != null) {
      state['base'] = previous?['base'] ?? previous ?? {};
      state['pending'] = [
        ...?previous?['pending'],
        {
          'section': span.section,
          'lo': span.start,
          'hi': span.end,
          'read_day': day,
        },
      ];
    }
    await box.put(key, state);
    return count;
  }

  static (Map<String, dynamic>, bool)? _merge(
    Map? previous,
    ReadingSpan span,
    String day,
  ) {
    final saved = previous?['ranges'] as List? ?? const <int>[];
    int start = span.start, end = span.end;
    if (start < 0 || end <= start || span.section < 0) return null;
    var fresh = end - start;
    // Find the first touching interval before allocating a writable copy.
    var low = 0, high = saved.length ~/ 2;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (saved[2 * mid + 1] < start) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    final i = low * 2;
    if (i < saved.length && saved[i] <= start && saved[i + 1] >= end) {
      return null;
    }
    final ranges = List<int>.from(saved);
    var j = i;
    while (j < ranges.length && ranges[j] <= end) {
      final a = ranges[j], b = ranges[j + 1];
      fresh -= (b < end ? b : end) - (a > start ? a : start);
      if (a < start) start = a;
      if (b > end) end = b;
      j += 2;
    }
    if (fresh == 0) return null;
    final count = fresh * 2 > span.end - span.start;
    ranges.replaceRange(i, j, [start, end]);
    final days = Map<String, int>.from(previous?['days'] ?? {});

    if (count) days[day] = (days[day] ?? 0) + 1;
    return (<String, dynamic>{'ranges': ranges, 'days': days}, count);
  }

  static final _busy = <String>{};
  Future<void> reconcile(
    String hash,
    Future<List> Function(int, List<Map>) exchange,
  ) async {
    final cursorKey = 'cursor:$hash';
    final lock = '${box.name}/$hash';
    if (!_busy.add(lock)) return;
    try {
      while (true) {
        final after = box.get(cursorKey)?['seq'] as int? ?? 0;
        final pending = box.keys
            .where((k) => k.toString().startsWith('$hash/'))
            .expand<Map>(
              (k) => (box.get(k)['pending'] as List? ?? const []).cast<Map>(),
            )
            .take(100)
            .toList();
        final rows = await exchange(after, pending);
        if (rows.isEmpty) return;
        final groups = <int, List<Map>>{};
        int last = after;
        for (final event in rows.cast<Map>()) {
          final next = event['seq'] as int;
          if (next <= 0) throw const FormatException('Sequência inválida');
          if (next > last) last = next;
          (groups[event['section']] ??= []).add(event);
        }
        for (final entry in groups.entries) {
          final key = '$hash/${entry.key}';
          final current = box.get(key) as Map?;
          final queue = List<Map>.from(current?['pending'] ?? []);
          Map apply(Map state, Map e) {
            final span = (
              section: entry.key,
              start: e['lo'] as int,
              end: e['hi'] as int,
            );
            return _merge(state, span, e['read_day'])?.$1 ?? state;
          }

          Map base = current?['base'] ?? current ?? {};
          for (final event in entry.value) {
            base = apply(base, event);
            queue.removeWhere(
              (e) =>
                  e['lo'] == event['lo'] &&
                  e['hi'] == event['hi'] &&
                  e['read_day'] == event['read_day'],
            );
          }
          final visible = queue.fold<Map>(base, apply);
          await box.put(key, {
            ...visible,
            if (queue.isNotEmpty) ...{'base': base, 'pending': queue},
          });
        }
        // Advance only after all section records are durable. Replay is idempotent.
        await box.put(cursorKey, {'seq': last, 'days': {}});
        if (rows.length < 100 && pending.length < 100) return;
      }
    } finally {
      _busy.remove(lock);
    }
  }

  ({int daily, int accumulated}) totals(String day) {
    var daily = 0, accumulated = 0;
    for (final value in box.values) {
      final days = value['days'] as Map;
      daily += days[day] as int? ?? 0;
      for (final count in days.values) {
        accumulated += count as int;
      }
    }
    return (daily: daily, accumulated: accumulated);
  }

  int total({String? day, String? hash}) {
    var sum = 0;
    for (final key in box.keys) {
      if (hash != null && !key.toString().startsWith('$hash/')) continue;
      final days = box.get(key)['days'] as Map;
      if (day != null) {
        sum += days[day] as int? ?? 0;
      } else {
        for (final n in days.values) {
          sum += n as int;
        }
      }
    }
    return sum;
  }
}

class ReadingDwell {
  ReadingDwell(this.commit);
  final void Function(ReadingSpan) commit;
  Timer? _timer;
  ReadingSpan? _span;
  bool _active = true;
  void show(ReadingSpan? next) {
    if (next == _span) return;
    _span = next;
    _arm();
  }

  void active(bool value) {
    if (_active == value) return;
    _active = value;
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    final span = _span;
    if (_active && span != null) {
      _timer = Timer(const Duration(seconds: 8), () => commit(span));
    }
  }

  void dispose() => _timer?.cancel();
}
