import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meu_acervo/features/reading/data/epub_history_store.dart';
import 'package:meu_acervo/features/reading/data/epub_meter.dart';
import 'package:meu_acervo/features/reading/domain/repositories/epub_history_repository.dart';

void main() {
  test(
    'atualiza o dia selecionado e mantém o histórico isolado por conta',
    () async {
      final dir = await Directory.systemTemp.createTemp('epub-history');
      Hive.init(dir.path);
      addTearDown(() async {
        await Hive.close();
        await dir.delete(recursive: true);
      });
      final meter = await EpubMeter.open('leitor-a');
      final day = DateTime(2026, 12, 18, 12);
      await meter.record('livro', (section: 0, start: 0, end: 100), day);
      const store = EpubHistoryStore();
      final events = StreamIterator<EpubHistoryTotals>(
        store.watch('leitor-a', day: '2026-12-19'),
      );
      addTearDown(events.cancel);
      expect(await events.moveNext(), isTrue);
      expect(events.current, (daily: 0, accumulated: 1));
      await meter.record('livro', (
        section: 0,
        start: 100,
        end: 200,
      ), DateTime(2026, 12, 19, 12));
      expect(await events.moveNext(), isTrue);
      expect(events.current, (daily: 0, accumulated: 1));
      expect(await store.watch('leitor-b', day: '2026-12-19').first, (
        daily: 0,
        accumulated: 0,
      ));
    },
  );
}
