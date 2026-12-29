import 'package:meu_acervo/core/money/book_currency.dart';

class Inventory {
  const Inventory({
    this.series = '',
    this.volume = 0,
    this.total = 0,
    this.paid = 0,
    this.value = 0,
    this.paidCurrency = BookCurrency.brl,
    this.valueCurrency = BookCurrency.brl,
    this.date = '',
    this.source = '',
    this.history = const [],
  });
  final String series, date, source;
  final int volume, total, paid, value;
  final List<String> history;
  final BookCurrency paidCurrency, valueCurrency;
  factory Inventory.fromJson(Map<String, dynamic> row) => Inventory(
    series: row['series'] ?? '',
    volume: row['volume'] ?? 0,
    total: row['total'] ?? 0,
    paid: row['paid'] ?? 0,
    value: row['value'] ?? 0,
    paidCurrency: BookCurrency.fromCode(row['paidCurrency']),
    valueCurrency: BookCurrency.fromCode(row['valueCurrency']),
    date: row['date'] ?? '',
    source: row['source'] ?? '',
    history: List<String>.from(row['history'] ?? []),
  );
  Map<String, dynamic> toJson() => {
    'series': series,
    'volume': volume,
    'total': total,
    'paid': paid,
    'value': value,
    'paidCurrency': paidCurrency.code,
    'valueCurrency': valueCurrency.code,
    'date': date,
    'source': source,
    'history': history,
  };
  Inventory record(String event) => Inventory(
    series: series,
    volume: volume,
    total: total,
    paid: paid,
    value: value,
    paidCurrency: paidCurrency,
    valueCurrency: valueCurrency,
    date: date,
    source: source,
    history: [
      ...history,
      '${DateTime.now().toIso8601String().substring(0, 16).replaceFirst("T", " ")} · $event',
    ],
  );
}
