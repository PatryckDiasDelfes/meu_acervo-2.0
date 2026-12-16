import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/reading/data/epub_meter.dart';

void main() {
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
