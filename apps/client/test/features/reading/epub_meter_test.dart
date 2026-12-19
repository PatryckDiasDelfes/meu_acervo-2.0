import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:mockito/mockito.dart';
import 'package:meu_acervo/features/reading/data/epub_meter.dart';

class _MemoryBox extends Fake implements Box<dynamic> {
  final Map<dynamic, dynamic> data = {};

  @override
  String get name => 'epub-meter-test';

  @override
  Iterable<dynamic> get keys => data.keys;

  @override
  Iterable<dynamic> get values => data.values;

  @override
  dynamic get(dynamic key, {dynamic defaultValue}) => data[key] ?? defaultValue;

  @override
  Future<void> put(dynamic key, dynamic value) async {
    data[key] = value;
  }
}

void main() {
  late _MemoryBox box;
  late EpubMeter meter;
  const hash =
      'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

  setUp(() {
    box = _MemoryBox();
    meter = EpubMeter(box);
  });

  test('counts a new range once and ignores exact revisits', () async {
    expect(
      await meter.record(hash, (
        section: 0,
        start: 0,
        end: 100,
      ), DateTime.utc(2026, 12, 18)),
      isTrue,
    );
    expect(
      await meter.record(hash, (
        section: 0,
        start: 0,
        end: 100,
      ), DateTime.utc(2026, 12, 18)),
      isFalse,
    );
    expect(meter.total(hash: hash), 1);
  });

  test(
    'merges overlapping intervals without double-counting revisits',
    () async {
      await meter.record(hash, (
        section: 0,
        start: 0,
        end: 100,
      ), DateTime.utc(2026, 12, 18));
      expect(
        await meter.record(hash, (
          section: 0,
          start: 50,
          end: 150,
        ), DateTime.utc(2026, 12, 18)),
        isFalse,
      );
      expect(
        await meter.record(hash, (
          section: 0,
          start: 20,
          end: 80,
        ), DateTime.utc(2026, 12, 18)),
        isFalse,
      );
      expect(box.data['$hash/0']['ranges'], [0, 150]);
      expect(meter.total(hash: hash), 1);
    },
  );

  test(
    'acknowledges an event already present before the local cursor',
    () async {
      await meter.record(
        hash,
        (section: 0, start: 0, end: 100),
        DateTime.utc(2026, 12, 18),
        enqueue: true,
      );
      box.data['cursor:$hash'] = {'seq': 50};

      await meter.reconcile(hash, (after, pending) async {
        expect(after, 50);
        expect(pending, hasLength(1));
        return [
          {
            'seq': 20,
            'section': 0,
            'lo': 0,
            'hi': 100,
            'read_day': '2026-12-18',
          },
        ];
      });

      expect(box.data['$hash/0']['pending'], isNull);
      expect(box.data['$hash/0']['ranges'], [0, 100]);
      expect(box.data['cursor:$hash']['seq'], 50);
    },
  );

  test('rejects invalid ranges and section indexes', () async {
    expect(
      await meter.record(hash, (
        section: 0,
        start: 10,
        end: 10,
      ), DateTime.utc(2026, 12, 18)),
      isFalse,
    );
    expect(
      await meter.record(hash, (
        section: -1,
        start: 0,
        end: 10,
      ), DateTime.utc(2026, 12, 18)),
      isFalse,
    );
    expect(meter.total(hash: hash), 0);
  });

  test('isolates counts by book hash and reading day', () async {
    await meter.record(hash, (
      section: 0,
      start: 0,
      end: 100,
    ), DateTime.utc(2026, 12, 18));
    await meter.record(
      'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
      (section: 0, start: 0, end: 100),
      DateTime.utc(2026, 12, 19),
    );
    expect(meter.total(hash: hash), 1);
    expect(meter.total(day: '2026-12-18', hash: hash), 1);
    expect(meter.total(day: '2026-12-19', hash: hash), 0);
  });
}
