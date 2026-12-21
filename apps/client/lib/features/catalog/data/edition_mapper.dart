import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';

abstract final class EditionMapper {
  static Edition decode(Map<String, dynamic> data) => Edition(
    id: data['id'] as String,
    title: data['title'] as String,
    workId: data['workId'] as String,
    category: Category.values.byName(data['category'] as String),
    label: data['label'] as String,
    subtitle: data['subtitle'] as String?,
    author: data['author'] as String?,
    externalCover: data['externalCover'] == true,
    publisher: data['publisher'] as String?,
    isbn: data['isbn'] as String?,
    isPrivate: data['isPrivate'] == true,
    editorialFormat: _format(data['editorialFormat']),
    volumeNumber: data['volumeNumber'] as String?,
    originalVolumeStart: data['originalVolumeStart'] as int?,
    originalVolumeEnd: data['originalVolumeEnd'] as int?,
    editorialFormatLabel: data['editorialFormatLabel'] as String?,
    metadataSources: (data['metadataSources'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false),
    metadataOrigin: data['metadataOrigin'] as String? ?? 'unknown',
  );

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
