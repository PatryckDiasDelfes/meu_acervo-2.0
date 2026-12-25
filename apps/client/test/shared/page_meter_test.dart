import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/reading/domain/entities/reading.dart';
import 'package:meu_acervo/shared/widgets/page_meter.dart';

void main() {
  testWidgets('exibe o registro do dia com campos opcionais ausentes', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PageMeter(pages: ReadingPages(today: 7, dailyTotal: false)),
        ),
      ),
    );

    expect(find.text('7 páginas hoje'), findsOneWidget);
    expect(find.text('Meta diária opcional'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('permite selecionar um dia no histórico semanal', (tester) async {
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PageMeter(
            pages: const ReadingPages(
              today: 4,
              dailyTotal: false,
              history: [
                ReadingDayEntry(day: '2026-12-01', pages: 2),
                ReadingDayEntry(day: '2026-12-02', pages: 4),
              ],
            ),
            showHistory: true,
            selectedDay: '2026-12-01',
            onSelectDay: (day) => selected = day,
          ),
        ),
      ),
    );

    final weeklyDay = find.byTooltip('2026-12-02 · 4 páginas');
    await tester.ensureVisible(weeklyDay);
    await tester.pumpAndSettle();
    await tester.tap(weeklyDay);
    expect(selected, '2026-12-02');
    expect(tester.takeException(), isNull);
  });

  testWidgets('exibe a meta atingida e o histórico da API', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PageMeter(
            pages: ReadingPages(
              today: 12,
              goal: 10,
              dailyTotal: false,
              history: [ReadingDayEntry(day: '2026-12-02', pages: 12)],
            ),
            showHistory: true,
          ),
        ),
      ),
    );

    expect(find.text('Meta de 10 páginas alcançada!'), findsOneWidget);
    expect(find.text('Últimos 7 dias'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('exibe calendário mensal e permite navegar e selecionar dias', (
    tester,
  ) async {
    String? selected;
    DateTime? changedMonth;
    final history = List.generate(
      30,
      (index) => ReadingDayEntry(
        day: '2026-11-${(index + 1).toString().padLeft(2, '0')}',
        pages: index == 26 ? 20 : 0,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PageMeter(
            pages: ReadingPages(today: 20, dailyTotal: false, history: history),
            showHistory: true,
            calendarMonth: DateTime(2026, 11),
            selectedDay: '2026-11-27',
            onSelectDay: (day) => selected = day,
            onChangeMonth: (month) => changedMonth = month,
          ),
        ),
      ),
    );

    expect(find.text('novembro 2026'), findsOneWidget);
    final calendarDay = find.byTooltip('27 · 20 páginas');
    await tester.ensureVisible(calendarDay);
    await tester.pumpAndSettle();
    await tester.tap(calendarDay);
    expect(selected, '2026-11-27');

    final nextMonth = find.byTooltip('Próximo mês');
    await tester.ensureVisible(nextMonth);
    await tester.pumpAndSettle();
    await tester.tap(nextMonth);
    expect(changedMonth, DateTime(2026, 12));
    expect(tester.takeException(), isNull);
  });
}
