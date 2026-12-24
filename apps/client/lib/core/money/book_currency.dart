enum BookCurrency {
  brl('BRL', 'Real brasileiro', r'R$', ',', '.'),
  usd('USD', 'Dólar americano', r'US$', '.', ',');

  const BookCurrency(
    this.code,
    this.label,
    this.symbol,
    this.decimal,
    this.grouping,
  );

  final String code, label, symbol, decimal, grouping;

  static BookCurrency fromCode(Object? code) =>
      code == 'USD' ? BookCurrency.usd : BookCurrency.brl;

  String format(int cents) => '$symbol ${formatNumber(cents)}';

  String formatNumber(int cents) {
    final digits = (cents.abs() ~/ 100).toString();
    final whole = digits.replaceAllMapped(
      RegExp(r'\d(?=(\d{3})+$)'),
      (match) => '${match[0]}$grouping',
    );
    final fraction = (cents.abs() % 100).toString().padLeft(2, '0');
    return '${cents < 0 ? "-" : ""}$whole$decimal$fraction';
  }

  int? parse(String input) {
    var raw = input.trim();
    if (raw.startsWith(symbol)) raw = raw.substring(symbol.length).trim();
    if (raw.isEmpty) return 0;
    // A sequência de dígitos sem separador representa centavos:
    // "8990" => R$ 89,90. Valores explícitos como "89,90" continuam
    // sendo interpretados pela parte decimal abaixo.
    if (RegExp(r'^\d+$').hasMatch(raw)) {
      if (raw.length > 10) return null;
      return int.parse(raw);
    }
    final keyboardDecimal = RegExp(
      '^\\d{1,8}${RegExp.escape(grouping)}\\d{1,2}\$',
    );
    if (keyboardDecimal.hasMatch(raw)) {
      raw = raw.replaceFirst(grouping, decimal);
    }
    final parts = raw.split(decimal);
    if (parts.length > 2 ||
        (parts.length == 2 && !RegExp(r'^\d{1,2}$').hasMatch(parts.last))) {
      return null;
    }
    final whole = parts.first;
    final group = RegExp.escape(grouping);
    if (!RegExp(r'^\d+$').hasMatch(whole) &&
        !RegExp('^\\d{1,3}(?:$group\\d{3})+\$').hasMatch(whole)) {
      return null;
    }
    final digits = whole.replaceAll(grouping, '');
    if (digits.length > 8) return null;
    return int.parse(digits) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
  }

  /// PostgreSQL numeric values are returned as decimal strings.
  String formatDatabaseValue(Object? value) {
    final match = RegExp(r'^(-?)(\d{1,10})(?:\.(\d{1,2}))?$')
        .firstMatch(value?.toString() ?? '');
    if (match == null) return '—';
    final minor =
        int.parse(match[2]!) * 100 +
        int.parse((match[3] ?? '').padRight(2, '0'));
    return format(match[1] == '-' ? -minor : minor);
  }
}

class BookMoneyTotals {
  final _amounts = <BookCurrency, int>{};

  void add(BookCurrency currency, int cents) {
    if (cents != 0) {
      _amounts.update(currency, (n) => n + cents, ifAbsent: () => cents);
    }
  }

  String get display => _amounts.isEmpty
      ? BookCurrency.brl.format(0)
      : [
          for (final currency in BookCurrency.values)
            if (_amounts[currency] case final cents?) currency.format(cents),
        ].join(' · ');
}
).hasMatch(raw)) {
      if (raw.length > 10) return null;
      return int.parse(raw);
    }
    final keyboardDecimal = RegExp(
      '^\\d{1,8}${RegExp.escape(grouping)}\\d{1,2}\$',
    );
    if (keyboardDecimal.hasMatch(raw)) {
      raw = raw.replaceFirst(grouping, decimal);
    }
    final parts = raw.split(decimal);
    if (parts.length > 2 ||
        (parts.length == 2 && !RegExp(r'^\d{1,2}$').hasMatch(parts.last))) {
      return null;
    }
    final whole = parts.first;
    final group = RegExp.escape(grouping);
    if (!RegExp(r'^\d+$').hasMatch(whole) &&
        !RegExp('^\\d{1,3}(?:$group\\d{3})+\$').hasMatch(whole)) {
      return null;
    }
    final digits = whole.replaceAll(grouping, '');
    if (digits.length > 8) return null;
    return int.parse(digits) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
  }

  /// PostgreSQL numeric values are returned as decimal strings.
  String formatDatabaseValue(Object? value) {
    final match = RegExp(r'^(-?)(\d{1,10})(?:\.(\d{1,2}))?$')
        .firstMatch(value?.toString() ?? '');
    if (match == null) return '—';
    final minor =
        int.parse(match[2]!) * 100 +
        int.parse((match[3] ?? '').padRight(2, '0'));
    return format(match[1] == '-' ? -minor : minor);
  }
}

class BookMoneyTotals {
  final _amounts = <BookCurrency, int>{};

  void add(BookCurrency currency, int cents) {
    if (cents != 0) {
      _amounts.update(currency, (n) => n + cents, ifAbsent: () => cents);
    }
  }

  String get display => _amounts.isEmpty
      ? BookCurrency.brl.format(0)
      : [
          for (final currency in BookCurrency.values)
            if (_amounts[currency] case final cents?) currency.format(cents),
        ].join(' · ');
}
