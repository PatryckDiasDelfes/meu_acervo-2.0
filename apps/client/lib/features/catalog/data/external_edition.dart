import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

import '../domain/entities/external_edition.dart';

export '../domain/entities/external_edition.dart';
export '../domain/isbn.dart' show isbnCandidate;

Future<ExternalEdition?> lookupExternalEdition(
  AcervoApi api,
  String isbn,
) async {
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

EditorialFormat? _format(Object? value) {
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
