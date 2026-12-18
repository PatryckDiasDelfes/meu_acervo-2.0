/// A null result signals an invalid range. An empty pair is optional.
({int? start, int? end})? parseOriginalVolumes(String first, String last) {
  final startText = first.trim();
  final endText = last.trim();
  if (startText.isEmpty && endText.isEmpty) return (start: null, end: null);
  final start = int.tryParse(startText);
  final end = int.tryParse(endText);
  if (start == null ||
      end == null ||
      start < 1 ||
      end < start ||
      end > 2147483647) {
    return null;
  }
  return (start: start, end: end);
}
