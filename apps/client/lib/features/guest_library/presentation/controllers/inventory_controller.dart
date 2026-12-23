import 'package:meu_acervo/core/money/book_currency.dart';

import '../../data/inventory.dart';
import '../../data/guest_library.dart';

class InventoryEditor {
  InventoryEditor(this.original)
    : series = original.series,
      volume = original.volume,
      total = original.total,
      source = original.source,
      date = original.date,
      paid = original.paid,
      value = original.value,
      paidCurrency = original.paidCurrency,
      valueCurrency = original.valueCurrency;
  final Inventory original;
  String series, source, date;
  int volume, total, paid, value;
  BookCurrency paidCurrency, valueCurrency;
  Inventory get result => Inventory(
    series: series,
    volume: volume,
    total: total,
    source: source,
    date: date,
    paid: paid,
    value: value,
    paidCurrency: paidCurrency,
    valueCurrency: valueCurrency,
    history: original.history,
  );
  String? validate() {
    if ((volume > 0 || total > 0) && series.isEmpty) {
      return 'Informe o nome da série.';
    }
    if (series.isNotEmpty &&
        (volume < 1 ||
            volume > 10000 ||
            total > 10000 ||
            total < 0 ||
            total != 0 && volume > total)) {
      return 'Confira o volume e o total (1 a 10.000).';
    }
    return null;
  }
}

class InventoryReport {
  final paid = BookMoneyTotals();
  final value = BookMoneyTotals();
  int valued = 0;
  final missing = <String, String>{};
  InventoryReport(List<GuestCopy> copies) {
    final entries = <String, Set<int>>{};
    final limits = <String, int>{};
    for (final copy in copies) {
      final m = copy.inventory;
      paid.add(m.paidCurrency, m.paid);
      value.add(m.valueCurrency, m.value);
      if (m.value > 0) valued++;
      if (m.series.isEmpty || m.volume < 1) continue;
      final key = m.series.trim().toLowerCase();
      (entries[key] ??= {}).add(m.volume);
      final max = m.total > m.volume ? m.total : m.volume;
      if (max > (limits[key] ?? 0)) limits[key] = max;
    }
    for (final e in entries.entries) {
      final gaps = <String>[];
      int? start;
      final end = limits[e.key]!.clamp(1, 10000);
      for (int i = 1; i <= end + 1; i++) {
        if (i <= end && !e.value.contains(i)) {
          start ??= i;
        } else if (start != null) {
          gaps.add(start == i - 1 ? '$start' : '$start–${i - 1}');
          start = null;
        }
      }
      missing[e.key] = gaps.isEmpty
          ? 'Sem lacunas até o volume $end'
          : gaps.join(', ');
    }
  }
}
