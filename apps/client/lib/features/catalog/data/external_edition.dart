import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

class ExternalEdition {
  const ExternalEdition({
    required this.isbn,
    required this.title,
    this.subtitle,
    this.publisher,
    this.author,
    this.editorialFormat,
    this.volumeNumber,
    this.originalVolumeStart,
    this.originalVolumeEnd,
    this.metadataSources = const [],
  });

  final String isbn;
  final String title;
  final String? subtitle, publisher, author, volumeNumber;
  final EditorialFormat? editorialFormat;
  final int? originalVolumeStart, originalVolumeEnd;
  final List<String> metadataSources;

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
      subtitle: data['subtitle'] as String?,
      author: data['author'] as String?,
      publisher: data['publisher'] as String?,
      editorialFormat: _format(data['editorialFormat']),
      volumeNumber: data['volumeNumber'] as String?,
      originalVolumeStart: data['originalVolumeStart'] as int?,
      originalVolumeEnd: data['originalVolumeEnd'] as int?,
      metadataSources: (data['metadataSources'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
    );
  }

  static EditorialFormat? _format(Object? value) {
    if (value is! String) return null;
    return switch (value) {
      'standard' => EditorialFormat.standard,
      'two_in_one' => EditorialFormat.twoInOne,
      'three_in_one' => EditorialFormat.threeInOne,
      'omnibus' => EditorialFormat.omnibus,
      'remix' => EditorialFormat.remix,
      'special' => EditorialFormat.special,
      'box' => EditorialFormat.box,
      'other' => EditorialFormat.other,
      _ => null,
    };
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
