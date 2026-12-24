enum LibraryListField {
  author('Autor'),
  shelf('Estante'),
  copies('Quantidade de exemplares'),
  status('Status de leitura'),
  rating('Avaliação');

  const LibraryListField(this.label);
  final String label;
}

class LibraryListAppearance {
  const LibraryListAppearance({
    this.detailed = false,
    this.fields = const {
      LibraryListField.author,
      LibraryListField.shelf,
      LibraryListField.copies,
    },
  });

  final bool detailed;
  final Set<LibraryListField> fields;

  bool get showsReading =>
      fields.contains(LibraryListField.status) ||
      fields.contains(LibraryListField.rating);

  LibraryListAppearance toggle(LibraryListField field, bool enabled) =>
      LibraryListAppearance(
        detailed: detailed,
        fields: {
          for (final choice in LibraryListField.values)
            if (choice == field ? enabled : fields.contains(choice)) choice,
        },
      );

  String caption({
    String? author,
    required Iterable<String?> shelves,
    required int copies,
    String? readingStatus,
    int? rating,
  }) {
    final authorName = author?.trim() ?? '';
    final shelfNames = fields.contains(LibraryListField.shelf)
        ? {for (final shelf in shelves) shelf?.trim() ?? ''}
        : const <String>{};
    return [
      if (fields.contains(LibraryListField.author) && authorName.isNotEmpty)
        authorName,
      if (shelfNames.isNotEmpty)
        switch (shelfNames.length) {
          1 => shelfNames.single.isEmpty ? 'Sem estante' : shelfNames.single,
          _ => 'Várias localizações',
        },
      if (fields.contains(LibraryListField.copies))
        copies == 1 ? '1 exemplar' : '$copies exemplares',
      if (fields.contains(LibraryListField.status) && readingStatus != null)
        readingStatus,
      if (fields.contains(LibraryListField.rating) && rating != null)
        switch (rating) {
          0 => 'Sem avaliação',
          1 => '1 estrela',
          _ => '$rating estrelas',
        },
    ].join(' · ');
  }
}
