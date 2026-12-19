import 'edition.dart';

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
}
