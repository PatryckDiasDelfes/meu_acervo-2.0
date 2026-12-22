import 'dart:typed_data';

/// Persistence-neutral input for registering or editing physical copies.
///
/// This model deliberately contains no GuestLibrary, OfflineLibrary, Hive,
/// vault, API, Flutter, or session dependency. Adapters translate it into the
/// existing visitor or authenticated storage format.
class BookRegistrationDraft {
  const BookRegistrationDraft({
    required this.title,
    required this.author,
    required this.isbn,
    required this.destinationId,
    required this.shelf,
    required this.quantity,
    required this.condition,
    required this.inventory,
    this.coverBytes,
    this.editingCopyId,
    this.operationId,
    this.metadataOrigin = 'manual',
    this.bibliographicReviewApproved = false,
  });

  final String title;
  final String author;
  final String isbn;
  final String destinationId;
  final String shelf;
  final int quantity;
  final String condition;
  final RegistrationInventory inventory;

  /// Selected image bytes are transient input; storage adapters decide how
  /// to persist them. They are not serialized into JSON by this model.
  final Uint8List? coverBytes;

  /// Non-null only when editing one existing physical copy.
  final String? editingCopyId;

  /// Stable idempotency key supplied by the application coordinator.
  final String? operationId;

  /// Examples: catalog, external, scan, manual.
  final String metadataOrigin;

  /// Explicit user approval when entered bibliographic identity differs from
  /// the selected catalog edition. This never mutates the shared edition.
  final bool bibliographicReviewApproved;

  bool get isEditing => editingCopyId != null;
}

/// Inventory values belong to a physical copy, not to its bibliographic
/// edition. Monetary values are integer cents, matching the visitor format.
class RegistrationInventory {
  const RegistrationInventory({
    this.series = '',
    this.volume = 0,
    this.total = 0,
    this.paid = 0,
    this.value = 0,
    this.date = '',
    this.source = '',
    this.history = const [],
  });

  final String series;
  final int volume;
  final int total;
  final int paid;
  final int value;
  final String date;
  final String source;
  final List<String> history;

  factory RegistrationInventory.fromJson(Map<String, dynamic> row) =>
      RegistrationInventory(
        series: row['series'] as String? ?? '',
        volume: row['volume'] as int? ?? 0,
        total: row['total'] as int? ?? 0,
        paid: row['paid'] as int? ?? 0,
        value: row['value'] as int? ?? 0,
        date: row['date'] as String? ?? '',
        source: row['source'] as String? ?? '',
        history: List<String>.unmodifiable(
          (row['history'] as List? ?? const []).cast<String>(),
        ),
      );

  Map<String, dynamic> toJson() => {
    'series': series,
    'volume': volume,
    'total': total,
    'paid': paid,
    'value': value,
    'date': date,
    'source': source,
    'history': List<String>.of(history),
  };
}
