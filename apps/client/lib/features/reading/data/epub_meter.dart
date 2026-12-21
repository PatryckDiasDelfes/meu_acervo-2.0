import 'package:meu_acervo/core/storage/app_hive.dart';

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:hive_ce/hive.dart';

typedef ReadingSpan = ({int section, int start, int end});

/// Counts stable logical content pages, not viewport pages.
///
/// Foliate uses 1,500 text units per logical location. The same fixed unit is
/// used here so changing font size, margins, orientation or device does not
/// turn a revisited passage into a new page.
class EpubMeter {
  EpubMeter(this.box);
  final Box<dynamic> box;

  static const int logicalPageCharacters = 1500;

  static int _uniquePageCount(List? ranges) {
    final pages = <int>{};
    for (var i = 0; ranges != null && i + 1 < ranges.length; i += 2) {
      final start = ranges[i] as int;
      final end = ranges[i + 1] as int;
      if (start < 0 || end <= start) continue;
      for (
        var page = start ~/ logicalPageCharacters;
        page <= (end - 1) ~/ logicalPageCharacters;
        page++
      ) {
        pages.add(page);
      }
    }
    return pages.length;
  }

  static Future<EpubMeter> open(String owner) async => EpubMeter(
    await AppHive.openBox<dynamic>(
      'meter_v1_${sha256.convert(utf8.encode(owner))}',
    ),
  );

  Future<int> record(
    String hash,
    ReadingSpan span,
    DateTime at, {
    bool enqueue = false,
  }) async {
    final key = '$hash/${span.section}';
    final previous = box.get(key) as Map?;
    final day = at.toLocal().toIso8601String().substring(0, 10);
    final result = _merge(previous, span, day);
    if (result == null) return 0;

    final (state, newPages, rangeChanged) = result;
    if ((enqueue && rangeChanged) || previous?['pending'] != null) {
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
    return newPages;
  }

  static (Map<String, dynamic>, int, bool)? _merge(
    Map? previous,
    ReadingSpan span,
    String day,
  ) {
    final saved = List<int>.from(previous?['ranges'] as List? ?? const <int>[]);
    if (span.start < 0 || span.end <= span.start || span.section < 0) {
      return null;
    }

    final pageDays = Map<String, String>.from(
      (previous?['pageDays'] as Map?)?.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          ) ??
          const <String, String>{},
    );

    // Upgrade older interval-only records without discarding their history.
    // Legacy pages are already read, even if the old daily counter undercounted
    // them; keep their aggregate separately from newly attributed pages.
    var legacyPages = previous?['legacyPages'] as int?;
    if (legacyPages == null) {
      final legacyIds = <String>{};
      for (var i = 0; i + 1 < saved.length; i += 2) {
        final first = saved[i] ~/ logicalPageCharacters;
        final last = (saved[i + 1] - 1) ~/ logicalPageCharacters;
        for (var page = first; page <= last; page++) {
          legacyIds.add(page.toString());
        }
      }
      legacyPages = legacyIds.length;
      for (final id in legacyIds) {
        pageDays.putIfAbsent(id, () => 'legacy');
      }
    }

    var newPages = 0;
    final firstPage = span.start ~/ logicalPageCharacters;
    final lastPage = (span.end - 1) ~/ logicalPageCharacters;
    for (var page = firstPage; page <= lastPage; page++) {
      final id = page.toString();
      if (!pageDays.containsKey(id)) {
        pageDays[id] = day;
        newPages++;
      }
    }

    // Merge the half-open interval with every overlapping or adjacent range.
    // This computes the union, rather than subtracting against a moving start
    // and end (which used to miscount partially overlapping intervals).
    var start = span.start;
    var end = span.end;
    final merged = <int>[];
    var inserted = false;
    for (var i = 0; i + 1 < saved.length; i += 2) {
      final currentStart = saved[i];
      final currentEnd = saved[i + 1];
      if (currentEnd < start) {
        merged
          ..add(currentStart)
          ..add(currentEnd);
      } else if (end < currentStart) {
        if (!inserted) {
          merged
            ..add(start)
            ..add(end);
          inserted = true;
        }
        merged
          ..add(currentStart)
          ..add(currentEnd);
      } else {
        if (currentStart < start) start = currentStart;
        if (currentEnd > end) end = currentEnd;
      }
    }
    if (!inserted) {
      merged
        ..add(start)
        ..add(end);
    }

    final rangeChanged =
        merged.length != saved.length ||
        List<int>.generate(
          merged.length,
          (i) => merged[i],
        ).asMap().entries.any((entry) => saved[entry.key] != entry.value);
    final days = Map<String, int>.from(previous?['days'] ?? {});
    if (newPages > 0) {
      days[day] = (days[day] ?? 0) + newPages;
    }

    final wasLegacyInitialized = previous?['legacyPages'] is int;
    if (newPages == 0 && !rangeChanged && wasLegacyInitialized) {
      return null;
    }

    return (
      <String, dynamic>{
        'ranges': merged,
        'days': days,
        'pageDays': pageDays,
        'legacyPages': legacyPages,
      },
      newPages,
      rangeChanged,
    );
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
              (e) => e['lo'] == event['lo'] && e['hi'] == event['hi'],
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
      accumulated +=
          value['legacyPages'] as int? ??
          _uniquePageCount(value['ranges'] as List?);
      final pageDays = value['pageDays'] as Map? ?? const {};
      accumulated += pageDays.values
          .where((readDay) => readDay != 'legacy')
          .length;
    }
    return (daily: daily, accumulated: accumulated);
  }

  int total({String? day, String? hash}) {
    var sum = 0;
    for (final key in box.keys) {
      if (hash != null && !key.toString().startsWith('$hash/')) continue;
      final value = box.get(key) as Map?;
      if (value == null) continue;
      if (day != null) {
        final days = value['days'] as Map? ?? const {};
        sum += days[day] as int? ?? 0;
      } else {
        sum +=
            value['legacyPages'] as int? ??
            _uniquePageCount(value['ranges'] as List?);
        final pageDays = value['pageDays'] as Map? ?? const {};
        sum += pageDays.values.where((readDay) => readDay != 'legacy').length;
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
