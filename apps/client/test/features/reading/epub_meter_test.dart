import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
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

  test('counts one stable logical page and ignores exact revisits', () async {
    expect(
      await meter.record(hash, (
        section: 0,
        start: 0,
        end: 1000,
      ), DateTime(2026, 12, 18)),
      1,
    );
    expect(
      await meter.record(hash, (
        section: 0,
        start: 0,
        end: 1000,
      ), DateTime(2026, 12, 18)),
      0,
    );
    expect(meter.total(hash: hash), 1);
  });

  test(
    'partial overlaps in the same logical page are never counted twice',
    () async {
      expect(
        await meter.record(hash, (
          section: 0,
          start: 0,
          end: 1000,
        ), DateTime(2026, 12, 18)),
        1,
      );
      expect(
        await meter.record(hash, (
          section: 0,
          start: 500,
          end: 1500,
        ), DateTime(2026, 12, 18)),
        0,
      );
      expect(
        await meter.record(hash, (
          section: 0,
          start: 1500,
          end: 2000,
        ), DateTime(2026, 12, 18)),
        1,
      );
      expect(box.data['$hash/0']['ranges'], [0, 2000]);
      expect(meter.total(hash: hash), 2);
    },
  );

  test('disjoint spans in the same logical page count only once', () async {
    expect(
      await meter.record(hash, (
        section: 0,
        start: 0,
        end: 100,
      ), DateTime(2026, 12, 18)),
      1,
    );
    expect(
      await meter.record(hash, (
        section: 0,
        start: 1200,
        end: 1300,
      ), DateTime(2026, 12, 19)),
      0,
    );
    expect(meter.total(hash: hash), 1);
    expect(meter.total(day: '2026-12-19', hash: hash), 0);
  });

  test('pages in different sections are distinct', () async {
    await meter.record(hash, (
      section: 0,
      start: 0,
      end: 100,
    ), DateTime(2026, 12, 18));
    await meter.record(hash, (
      section: 1,
      start: 0,
      end: 100,
    ), DateTime(2026, 12, 18));
    expect(meter.total(hash: hash), 2);
  });

  test(
    'legacy interval history contributes to totals before upgrade',
    () async {
      box.data['$hash/0'] = {
        'ranges': [0, 3000],
        'days': {'2026-12-18': 1},
      };
      expect(meter.total(hash: hash), 2);
      expect(meter.totals('2026-12-18').accumulated, 2);
    },
  );

  test(
    'legacy interval history is preserved and upgraded without duplicates',
    () async {
      box.data['$hash/0'] = {
        'ranges': [0, 3000],
        'days': {'2026-12-18': 1},
      };

      expect(
        await meter.record(hash, (
          section: 0,
          start: 100,
          end: 200,
        ), DateTime(2026, 12, 19)),
        0,
      );
      expect(meter.total(hash: hash), 2);
      expect(meter.total(day: '2026-12-18', hash: hash), 1);
      expect(box.data['$hash/0']['legacyPages'], 2);
    },
  );

  test(
    'interval union merges partial overlaps across multiple saved ranges',
    () async {
      await meter.record(hash, (
        section: 0,
        start: 0,
        end: 100,
      ), DateTime(2026, 12, 18));
      await meter.record(hash, (
        section: 0,
        start: 200,
        end: 300,
      ), DateTime(2026, 12, 18));
      await meter.record(hash, (
        section: 0,
        start: 50,
        end: 250,
      ), DateTime(2026, 12, 18));
      expect(box.data['$hash/0']['ranges'], [0, 300]);
      expect(meter.total(hash: hash), 1);
    },
  );

  test(
    'acknowledges an event already present before the local cursor',
    () async {
      await meter.record(
        hash,
        (section: 0, start: 0, end: 100),
        DateTime(2026, 12, 18),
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
      expect(meter.total(hash: hash), 1);
    },
  );

  test('rejects invalid ranges and section indexes', () async {
    expect(
      await meter.record(hash, (
        section: 0,
        start: 10,
        end: 10,
      ), DateTime(2026, 12, 18)),
      0,
    );
    expect(
      await meter.record(hash, (
        section: -1,
        start: 0,
        end: 10,
      ), DateTime(2026, 12, 18)),
      0,
    );
    expect(meter.total(hash: hash), 0);
  });

  test('isolates counts by book hash and reading day', () async {
    await meter.record(hash, (
      section: 0,
      start: 0,
      end: 100,
    ), DateTime(2026, 12, 18));
    await meter.record(
      'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
      (section: 0, start: 0, end: 100),
      DateTime(2026, 12, 19),
    );
    expect(meter.total(hash: hash), 1);
    expect(meter.total(day: '2026-12-18', hash: hash), 1);
    expect(meter.total(day: '2026-12-19', hash: hash), 0);
  });
}
