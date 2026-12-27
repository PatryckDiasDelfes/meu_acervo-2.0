import 'package:meu_acervo/shared/domain/library_grouping.dart';

import '../../../catalog/domain/isbn.dart';
import 'inventory.dart';

class GuestCopy {
  const GuestCopy({
    required this.id,
    required this.title,
    required this.author,
    required this.location,
    this.inventory = const Inventory(),
    this.workId,
    this.localEditionId,
    this.isbn = '',
    this.publisher = '',
    this.editionLabel = '',
    this.condition = '',
    this.metadataVersion = 0,
  });

  final Inventory inventory;

  /// Canonical catalog work identity, when known. Null for legacy/manual rows.
  final String? workId;

  /// Stable local edition identity shared by copies registered together.
  final String? localEditionId;
  final String id;
  final String title;
  final String author;
  final String location;
  final String isbn, publisher, editionLabel;
  final String condition;
  final int metadataVersion;

  String get editionKey => LibraryGrouping.editionKey(
    isbn: isbn,
    title: title,
    author: author,
    editionId: id,
  );

  String get groupingKey => LibraryGrouping.guestEditionKey(
    isbn: isbn13(isbn) ?? isbn,
    localEditionId: localEditionId,
    copyId: id,
  );

  factory GuestCopy.fromJson(Map<String, dynamic> row) => GuestCopy(
    inventory: Inventory.fromJson(row['inventory'] ?? {}),
    workId: row['workId'] as String?,
    localEditionId: row['localEditionId'] as String?,
    id: row['id'] as String,
    title: row['title'] as String,
    author: row['author'] as String,
    isbn: row['isbn'] as String? ?? '',
    publisher: row['publisher'] as String? ?? '',
    editionLabel: row['editionLabel'] as String? ?? '',
    condition: row['condition'] as String? ?? '',
    metadataVersion: row['metadataVersion'] as int? ?? 0,
    location: row['location'] as String,
  );

  Map<String, dynamic> toJson() => {
    'inventory': inventory.toJson(),
    if (workId?.trim().isNotEmpty ?? false) 'workId': workId,
    if (localEditionId?.trim().isNotEmpty ?? false)
      'localEditionId': localEditionId,
    'id': id,
    'title': title,
    'author': author,
    'location': location,
    'isbn': isbn,
    if (publisher.isNotEmpty) 'publisher': publisher,
    if (editionLabel.isNotEmpty) 'editionLabel': editionLabel,
    'condition': condition,
    'metadataVersion': metadataVersion,
  };
}

const defaultGuestCollection = (id: 'snapshot', name: 'Meu Acervo');
typedef GuestCollection = ({String id, String name});
