import 'package:flutter_epub_viewer/flutter_epub_viewer.dart';

/// Mantém o estado de navegação e isola os comandos dirigidos à engine EPUB.
///
/// A apresentação dos diálogos continua em widgets/dialogs; este controller
/// centraliza capítulos disponíveis, pesquisa e navegação por CFI.
class EpubReaderNavigationController {
  EpubReaderNavigationController({
    required this.search,
    required this.displayCfi,
  });

  final Future<List<EpubSearchResult>> Function(String query) search;
  final void Function(String cfi) displayCfi;

  List<EpubChapter> _chapters = const [];

  List<EpubChapter> get chapters => List.unmodifiable(_chapters);

  void setChapters(List<EpubChapter> chapters) {
    _chapters = List.unmodifiable(chapters);
  }

  Future<List<EpubSearchResult>> searchBook(String query) {
    final normalized = query.trim();
    if (normalized.isEmpty) return Future.value(const <EpubSearchResult>[]);
    return search(normalized);
  }

  void navigateTo(String cfi) {
    final normalized = cfi.trim();
    if (normalized.isEmpty) return;
    displayCfi(normalized);
  }
}
