import 'dart:async';

import 'package:meu_acervo/features/epub/engine/foliate_meter_session.dart';

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/reading/data/epub_meter.dart';

void main() {
  test('fechar antes de abrir o histórico preserva o trecho já lido', () async {
    final dir = await Directory.systemTemp.createTemp('late_meter');
    Hive.init(dir.path);
    addTearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });
    final delayed = Completer<EpubMeter>();
    final session = FoliateMeterSession(
      'ana',
      'hash',
      null,
      () => fail('falha'),
      history: delayed.future,
    );
    const span = (section: 2, start: 42, end: 126);
    final pending = session.record(span);
    session.dispose();
    final meter = await EpubMeter.open('ana');
    delayed.complete(meter);
    await pending;
    await meter.box.close();
    final reopened = await EpubMeter.open('ana');
    expect(reopened.total(hash: 'hash'), 1);
    expect(await reopened.record('hash', span, DateTime.now()), false);
    expect(reopened.total(hash: 'hash'), 1);
  });

  test('sincroniza dois aparelhos após falha e reabertura sem somar páginas duplicadas', () async {
    final dir = await Directory.systemTemp.createTemp('meter-sync');
    Hive.init(dir.path);
    addTearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });
    final server = <Map>[];
    Future<List> exchange(int after, List<Map> events) async {
      for (final e in events) {
        if (!server.any((s) => s['lo'] == e['lo'] && s['hi'] == e['hi'])) {
          server.add({...e, 'seq': server.length + 1});
        }
      }
      return server.skip(after).take(100).toList();
    }

    final a = await EpubMeter.open('one');
    var b = await EpubMeter.open('two');
    for (final meter in [a, b]) {
      await meter.record(
        'book',
        (section: 1, start: 0, end: 50),
        DateTime(2026),
        enqueue: true,
      );
    }
    await a.reconcile('book', exchange);
    await expectLater(
      b.reconcile('book', (after, events) async {
        await exchange(after, events);
        throw Exception();
      }),
      throwsException,
    );
    await b.box.close();
    b = await EpubMeter.open('two');
    for (int i = 1; i < 105; i++) {
      await b.record(
        'book',
        (section: 1, start: i * 50, end: i * 50 + 50),
        DateTime(2026),
        enqueue: true,
      );
    }
    await b.reconcile('book', exchange);
    await a.reconcile('book', exchange);
    expect(server.length, 105);
    for (final meter in [a, b]) {
      expect(meter.total(), 105);
      expect(
        await meter.record(
          'book',
          (section: 1, start: 15, end: 180),
          DateTime(2026),
          enqueue: true,
        ),
        false,
      );
      await meter.reconcile('book', (after, events) async {
        expect(after, 105);
        expect(events, isEmpty);
        return [];
      });
    }
  });
  testWidgets('ignora passagem rápida, segundo plano e interrupções', (
    tester,
  ) async {
    final saved = <ReadingSpan>[];
    final dwell = ReadingDwell(saved.add);
    const a = (section: 0, start: 0, end: 50),
        b = (section: 0, start: 50, end: 80);
    dwell.show(a);
    await tester.pump(const Duration(seconds: 7));
    dwell.show(b);
    await tester.pump(const Duration(seconds: 4));
    dwell.active(false);
    await tester.pump(const Duration(seconds: 30));
    expect(saved, isEmpty);
    dwell.active(true);
    await tester.pump(const Duration(seconds: 5));
    dwell.show(b);
    await tester.pump(const Duration(seconds: 3));
    expect(saved, [b]);
    dwell.show(a);
    dwell.dispose();
    await tester.pump(const Duration(seconds: 10));
    expect(saved, [b]);
  });
  test(
    'refluxo, retorno, salto e reabertura preservam histórico isolado',
    () async {
      final dir = await Directory.systemTemp.createTemp('meter');
      Hive.init(dir.path);
      addTearDown(() async {
        await Hive.close();
        await dir.delete(recursive: true);
      });
      var m = await EpubMeter.open('ana');
      final today = DateTime(2026, 12, 17, 12),
          tomorrow = DateTime(2026, 12, 18, 12);
      Future<bool> read(
        int start,
        int end, {
        int chapter = 0,
        DateTime? date,
      }) => m.record('hash', (
        section: chapter,
        start: start,
        end: end,
      ), date ?? today);
      expect(await read(0, 100), true);
      expect(await read(100, 200), true);
      expect(await read(0, 60), false);
      expect(await read(40, 180), false);
      expect(await read(0, 200), false);
      expect(await read(900, 1000, chapter: 5), true);
      expect(m.total(), 3);
      await m.box.close();
      m = await EpubMeter.open('ana');
      expect(await read(0, 100, date: tomorrow), false);
      expect(await read(190, 300, date: tomorrow), true);
      expect(m.total(day: '2026-12-17'), 3);
      expect(m.total(day: '2026-12-18'), 1);
      expect(m.total(hash: 'outro'), 0);
      expect((await EpubMeter.open('bia')).total(), 0);
    },
  );
}
