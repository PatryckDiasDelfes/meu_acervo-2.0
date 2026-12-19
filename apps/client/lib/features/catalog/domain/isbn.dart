String? validIsbn(String raw) {
  final code = isbnCandidate(raw);
  if (code == null) return null;
  var sum = 0;
  for (final (i, digit) in code.split('').indexed) {
    sum +=
        (digit == 'X' ? 10 : int.parse(digit)) *
        (code.length == 10
            ? 10 - i
            : i.isEven
            ? 1
            : 3);
  }
  return sum % (code.length == 10 ? 11 : 10) == 0 ? code : null;
}

String? isbn13(String raw) {
  final code = validIsbn(raw);
  if (code == null || code.length == 13) return code;
  final base = '978${code.substring(0, 9)}';
  int sum = 0;
  for (int i = 0; i < 12; i++) {
    sum += int.parse(base[i]) * (i.isEven ? 1 : 3);
  }
  return '$base${(10 - sum % 10) % 10}';
}

String? isbn10(String raw) {
  final code = isbn13(raw);
  if (code == null || !code.startsWith('978')) return null;
  final base = code.substring(3, 12);
  int sum = 0;
  for (int i = 0; i < 9; i++) {
    sum += int.parse(base[i]) * (10 - i);
  }
  final digit = (11 - sum % 11) % 11;
  return '$base${digit == 10 ? 'X' : digit}';
}

String? isbnCandidate(String query) {
  final value = query
      .trim()
      .replaceFirst(
        RegExp(r'^ISBN(?:[-\s]?(?:10|13))?\s*:?\s*', caseSensitive: false),
        '',
      )
      .replaceAll(RegExp(r'[\s-]'), '')
      .toUpperCase();
  return RegExp(r'^(?:\d{9}[\dX]|97[89]\d{10})$').hasMatch(value)
      ? value
      : null;
}
