import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:meu_acervo/features/reading/domain/entities/reading.dart';
import 'package:meu_acervo/features/reading/domain/repositories/reading_repository.dart';
import 'package:meu_acervo/features/reading/presentation/controllers/reading_controller.dart';

import 'reading_controller_test.mocks.dart';

@GenerateMocks([ReadingRepository])
void main() {
  test(
    'marca capítulos e recarrega progresso e paginômetro na ordem',
    () async {
      final repository = MockReadingRepository();
      final controller = ReadingController(repository)..workId = 'work';
      addTearDown(controller.dispose);
      controller.selectedDate = DateTime(2026, 11, 30);
      const day = '2026-11-30';
      const progress = ReadingProgress(volumes: [], chapters: []);
      const pages = ReadingPages(today: 42, dailyTotal: false);
      when(repository.markChapters('work', ['chapter'], true, day))
          .thenAnswer((_) async {});
      when(repository.loadProgress('work')).thenAnswer((_) async => progress);
      when(repository.loadPages(day, from: anyNamed('from'), to: anyNamed('to'))).thenAnswer((_) async => pages);

      await controller.markChapters(['chapter'], true);

      verifyInOrder([
        repository.markChapters('work', ['chapter'], true, day),
        repository.loadProgress('work'),
        repository.loadPages(day, from: null, to: null),
      ]);
      expect(controller.progress, progress);
      expect(controller.pages, pages);
      expect(controller.busy, isFalse);
    },
  );

  test('carrega o mês inteiro e navega sem perder o dia selecionado', () async {
    final repository = MockReadingRepository();
    const pages = ReadingPages(today: 0, dailyTotal: false, history: []);
    when(
      repository.loadPages(
        any,
        from: anyNamed('from'),
        to: anyNamed('to'),
      ),
    ).thenAnswer((_) async => pages);
    when(repository.checkPremium()).thenAnswer((_) async => false);
    final controller = ReadingController(repository);
    addTearDown(controller.dispose);

    await controller.initialize(meterOnly: true);
    final now = DateTime.now();
    expect(controller.historyStart, DateTime(now.year, now.month));
    expect(
      controller.historyEnd,
      DateTime(now.year, now.month + 1, 0),
    );

    await controller.changeMonth(DateTime(2026, 11));
    expect(controller.selectedDate, DateTime(2026, 11, 1));
    expect(controller.historyStart, DateTime(2026, 11, 1));
    expect(controller.historyEnd, DateTime(2026, 12, 0));
    verify(
      repository.loadPages(
        '2026-11-01',
        from: '2026-11-01',
        to: '2026-11-30',
      ),
    ).called(1);
  });

}
