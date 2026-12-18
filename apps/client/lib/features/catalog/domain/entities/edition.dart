import 'package:meu_acervo/features/catalog/domain/entities/category.dart';

enum EditorialFormat {
  standard,
  twoInOne,
  threeInOne,
  omnibus,
  remix,
  special,
  box,
  other,
}

class Edition {
  const Edition({
    required this.id,
    required this.title,
    required this.workId,
    required this.category,
    required this.label,
    this.subtitle,
    this.publisher,
    this.author,
    this.externalCover = false,
    this.isbn,
    this.isPrivate = false,
    this.editorialFormat,
    this.volumeNumber,
    this.originalVolumeStart,
    this.originalVolumeEnd,
    this.editorialFormatLabel,
    this.metadataSources = const [],
    this.metadataOrigin = 'unknown',
  });

  final String id;
  final String title;
  final String workId;
  final Category category;
  final String label;
  final String? subtitle, publisher, author;
  final bool externalCover;
  final String? isbn;
  final bool isPrivate;

  bool get allowsExternalCover => isPrivate && externalCover;
  final EditorialFormat? editorialFormat;
  final String? volumeNumber;
  final int? originalVolumeStart, originalVolumeEnd;
  final String? editorialFormatLabel;
  final List<String> metadataSources;
  final String metadataOrigin;
}
