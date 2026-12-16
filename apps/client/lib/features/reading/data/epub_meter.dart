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

  Future<bool> record(String hash, ReadingSpan span, DateTime at) async {
    final key = '$hash/${span.section}';
    final previous = box.get(key) as Map?;
    final ranges = List<int>.from(previous?['ranges'] ?? []);
    int start = span.start, end = span.end;
    if (start < 0 || end <= start || span.section < 0) return false;
    var fresh = end - start;
    var i = 0;
    while (i < ranges.length && ranges[i + 1] < start) {
      i += 2;
    }
    var j = i;
    while (j < ranges.length && ranges[j] <= end) {
      final a = ranges[j], b = ranges[j + 1];
      fresh -= (b < end ? b : end) - (a > start ? a : start);
      if (a < start) start = a;
      if (b > end) end = b;
      j += 2;
    }
    if (fresh == 0) return false;
    final count = fresh * 2 > span.end - span.start;
    ranges.replaceRange(i, j, [start, end]);
    final days = Map<String, int>.from(previous?['days'] ?? {});
    final day = at.toLocal().toIso8601String().substring(0, 10);
    if (count) days[day] = (days[day] ?? 0) + 1;
    await box.put(key, {'ranges': ranges, 'days': days});
    return count;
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
