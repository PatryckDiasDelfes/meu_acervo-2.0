import 'package:meu_acervo/core/network/acervo_api.dart';

class ExternalEdition {
  const ExternalEdition({
    required this.isbn,
    required this.title,
    this.publisher,
    this.author,
  });

  final String isbn;
  final String title;
  final String? publisher, author;

  static Future<ExternalEdition?> lookup(AcervoApi api, String isbn) async {
    final result = await api.request(
      'catalog/editions/isbn-lookup',
      query: {'isbn': isbn},
      acceptMissing: true,
    );
    if (result == null) return null;
    final data = result as Map<String, dynamic>;
    return ExternalEdition(
      isbn: data['isbn'] as String,
      title: data['title'] as String,
      author: data['author'] as String?,
      publisher: data['publisher'] as String?,
    );
  }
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
