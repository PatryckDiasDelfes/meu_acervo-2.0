class Inventory {
  const Inventory({
    this.series = '',
    this.volume = 0,
    this.total = 0,
    this.paid = 0,
    this.value = 0,
    this.date = '',
    this.source = '',
    this.history = const [],
  });
  final String series, date, source;
  final int volume, total, paid, value;
  final List<String> history;
  factory Inventory.fromJson(Map<String, dynamic> row) => Inventory(
    series: row['series'] ?? '',
    volume: row['volume'] ?? 0,
    total: row['total'] ?? 0,
    paid: row['paid'] ?? 0,
    value: row['value'] ?? 0,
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
    date: date,
    source: source,
    history: [
      ...history,
      '${DateTime.now().toIso8601String().substring(0, 16).replaceFirst("T", " ")} · $event',
    ],
  );
}

String reais(int cents) =>
    'R\$ ${cents < 0 ? "-" : ""}${cents.abs() ~/ 100},${(cents.abs() % 100).toString().padLeft(2, "0")}';
int? cents(String input) {
  final raw = input.trim();
  if (raw.isEmpty) return 0;
  if (!RegExp(r'^\d{1,8}([,.]\d{1,2})?$').hasMatch(raw)) return null;
  final parts = raw.replaceAll(',', '.').split('.');
  return int.parse(parts.first) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
}
