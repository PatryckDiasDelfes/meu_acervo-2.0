import 'epub_status.dart';

/// Produz a ordem canônica de exibição da biblioteca EPUB.
///
/// A data mais recente aparece primeiro; registros de armazenamento são
/// fornecidos pela camada de dados já normalizados para mapas.
List<Map<String, dynamic>> orderEpubBooks(
  Iterable<Map<String, dynamic>> books,
) {
  final ordered = books.toList()
    ..sort(
      (a, b) => (b['addedAt'] as String? ?? '').compareTo(
        a['addedAt'] as String? ?? '',
      ),
    );
  return ordered;
}

/// Aplica o filtro de situação sem alterar a coleção de origem.
List<Map<String, dynamic>> filterEpubBooks(
  Iterable<Map<String, dynamic>> books,
  EpubReadingStatus? status,
) {
  if (status == null) return books.toList(growable: false);
  return books
      .where((book) => epubStatus(book) == status)
      .toList(growable: false);
}
