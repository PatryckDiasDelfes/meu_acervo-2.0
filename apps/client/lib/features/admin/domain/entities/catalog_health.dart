class CatalogHealth {
  const CatalogHealth({
    required this.works,
    required this.editions,
    required this.completeMetadata,
    required this.missingIsbn,
    required this.missingAuthor,
    required this.missingPublisher,
    required this.missingFormat,
    required this.pendingCorrections,
    required this.pendingPublications,
  });

  final int works;
  final int editions;
  final int completeMetadata;
  final int missingIsbn;
  final int missingAuthor;
  final int missingPublisher;
  final int missingFormat;
  final int pendingCorrections;
  final int pendingPublications;

  factory CatalogHealth.fromJson(Map<String, dynamic> json) => CatalogHealth(
    works: (json['works'] as num?)?.toInt() ?? 0,
    editions: (json['editions'] as num?)?.toInt() ?? 0,
    completeMetadata: (json['completeMetadata'] as num?)?.toInt() ?? 0,
    missingIsbn: (json['missingIsbn'] as num?)?.toInt() ?? 0,
    missingAuthor: (json['missingAuthor'] as num?)?.toInt() ?? 0,
    missingPublisher: (json['missingPublisher'] as num?)?.toInt() ?? 0,
    missingFormat: (json['missingFormat'] as num?)?.toInt() ?? 0,
    pendingCorrections: (json['pendingCorrections'] as num?)?.toInt() ?? 0,
    pendingPublications: (json['pendingPublications'] as num?)?.toInt() ?? 0,
  );
}
