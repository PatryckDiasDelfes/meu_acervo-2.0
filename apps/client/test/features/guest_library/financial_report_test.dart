import 'package:flutter_test/flutter_test.dart';
import 'package:meu_acervo/core/money/book_currency.dart';
import 'package:meu_acervo/features/guest_library/data/guest_library.dart';
import 'package:meu_acervo/features/guest_library/data/inventory.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/financial_report_controller.dart';
import 'package:meu_acervo/features/guest_library/presentation/controllers/inventory_controller.dart';

void main() {
  test(
    'filtra acervo, estante e datas e separa moedas e valores ausentes',
    () async {
      const books = [
        GuestCopy(
          id: 'a',
          title: 'A',
          author: '',
          location: 'Sala',
          inventory: Inventory(paid: 1000, date: '2026-12-15'),
        ),
        GuestCopy(
          id: 'b',
          title: 'B',
          author: '',
          location: 'Sala',
          inventory: Inventory(
            paid: 2200,
            paidCurrency: BookCurrency.usd,
            value: 4000,
            valueCurrency: BookCurrency.usd,
            date: '2026-12-31',
          ),
        ),
        GuestCopy(
          id: 'c',
          title: 'C',
          author: '',
          location: 'Sala',
          inventory: Inventory(value: 100, date: '2027-01-01'),
        ),
        GuestCopy(
          id: 'd',
          title: 'D',
          author: '',
          location: '',
          inventory: Inventory(date: '2026-12-05'),
        ),
      ];
      final controller = FinancialReportController(
        books,
        selected: 'a',
        load: (_) async => [books.first],
      );
      expect(controller.report.withoutPaid, 2);
      expect(controller.report.withoutValue, 2);
      controller
        ..shelf = 'Sala'
        ..start = DateTime(2026, 12)
        ..end = DateTime(2027);
      final filtered = controller.report;
      expect(filtered.count, 2);
      expect(filtered.totals.paid.display, r'R$ 10,00 · US$ 22.00');
      expect(filtered.totals.value.display, r'US$ 40.00');
      expect(filtered.withoutValue, 1);

      await controller.select('b');
      expect(controller.selected, 'b');
      expect(controller.shelf, isNull);
      expect(controller.report.count, 1);
    },
  );

  test('metadados de série não alteram os totais financeiros do relatório', () {
    final original = [
      GuestCopy(
        id: 'copy-1',
        title: 'Volume 1',
        author: '',
        location: 'Estante A',
        inventory: const Inventory(
          series: 'Coleção antiga',
          volume: 1,
          total: 3,
          paid: 2590,
          value: 4000,
        ),
      ),
      GuestCopy(
        id: 'copy-2',
        title: 'Volume 2',
        author: '',
        location: 'Estante A',
        inventory: const Inventory(
          series: 'Coleção antiga',
          volume: 2,
          total: 3,
          paid: 3190,
          value: 4500,
        ),
      ),
    ];
    final changedMetadata = [
      for (final copy in original)
        GuestCopy(
          id: copy.id,
          title: copy.title,
          author: copy.author,
          location: copy.location,
          inventory: Inventory(
            series: 'Coleção revisada',
            volume: copy.id == 'copy-1' ? 3 : 1,
            total: 4,
            paid: copy.inventory.paid,
            value: copy.inventory.value,
            paidCurrency: copy.inventory.paidCurrency,
            valueCurrency: copy.inventory.valueCurrency,
            date: copy.inventory.date,
            source: copy.inventory.source,
            history: copy.inventory.history,
          ),
        ),
    ];

    final before = InventoryReport(original);
    final after = InventoryReport(changedMetadata);

    expect(after.paid.display, before.paid.display);
    expect(after.value.display, before.value.display);
    expect(after.valued, before.valued);
    expect(after.missing['coleção revisada'], '2, 4');
  });
}
