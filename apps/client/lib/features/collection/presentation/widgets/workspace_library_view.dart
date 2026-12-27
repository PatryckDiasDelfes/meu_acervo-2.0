import 'dart:async';

import '../controllers/library_list_appearance_controller.dart';
import 'library_list_appearance_scope.dart';

import 'package:meu_acervo/shared/widgets/book_cover_placeholder.dart';
import 'package:meu_acervo/features/reading/presentation/widgets/book_reading_filters.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/cover_thumbnail.dart';
import 'package:meu_acervo/features/collection/data/offline_library.dart';
import 'package:meu_acervo/features/collection/domain/entities/copy.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_display_controller.dart';
import 'package:meu_acervo/shared/widgets/library_book_card.dart';
import 'package:meu_acervo/shared/widgets/library_notice.dart';
import 'package:meu_acervo/shared/widgets/library_view.dart';
import 'package:meu_acervo/shared/widgets/library_screen.dart';

/// Pure presentation of the collection grid/list and its filtering controls.
/// All mutations and navigation are delegated to the owning page/controller.
class WorkspaceLibraryView {
  const WorkspaceLibraryView({
    required this.library,
    required this.store,
    required this.display,
    required this.working,
    required this.empty,
    required this.createAcervo,
    required this.scanBatch,
    required this.organize,
    required this.summary,
    required this.openDetails,
    required this.openLocal,
    required this.toggleGrid,
    required this.resizeColumns,
    this.syncNotice,
  });

  final LibraryController library;
  final OfflineLibrary? store;
  final LibraryDisplayController display;
  final bool working;
  final bool empty;
  final VoidCallback createAcervo;
  final VoidCallback? scanBatch;
  final VoidCallback? organize;
  final VoidCallback? summary;
  final ValueChanged<Edition> openDetails;
  final VoidCallback openLocal;
  final VoidCallback toggleGrid;
  final ValueChanged<int> resizeColumns;
  final Widget? syncNotice;

  Widget build() => LibraryListAppearanceScope(
    scope: 'account:${library.accountId}:',
    collection: library.selected?.id,
    builder: _buildView,
  );

  Widget _buildView(
    LibraryListAppearanceController? appearance,
    VoidCallback? editAppearance,
  ) {
    final items = library.collection?.items ?? const <Copy>[];
    final groups = library.displayGroups;
    Copy at(int i) => groups[i].first;
    final browse = store?.browse;

    return LibraryView(
      grid: display.grid,
      detailed: appearance?.appearance.detailed ?? false,
      columns: display.columns,
      count: groups.length,
      title: (i) => at(i).edition.title,
      subtitle: (i) {
        final copy = at(i);
        if (!display.grid && appearance != null) {
          return appearance.caption(
            readingId: copy.edition.id,
            author: copy.edition.author,
            copies: groups[i].length,
            shelves: groups[i].map((copy) => copy.shelf),
          );
        }
        return bookSubtitle(
          author: copy.edition.author,
          copies: groups[i].length,
          shelf: copy.shelf,
        );
      },
      cover: (i, width) {
        final edition = at(i).edition;
        return SizedBox(
          width: width,
          height: width * bookCoverHeightFactor,
          child: CoverThumbnail(
            editionId: edition.id,
            copyId: at(i).id,
            allowExternal: edition.allowsExternalCover,
            coverIsbn: edition.isbn,
            coverAuthor: edition.author,
            coverPublisher: edition.publisher,
            title: edition.title,
          ),
        );
      },
      open: (i) =>
          () => openDetails(at(i).edition),
      header: [
        LibraryHeader(
          status: 'Salvo neste dispositivo',
          editAppearance: editAppearance,
          collections: {for (final item in library.acervos) item.id: item.name},
          selected: library.selected?.id,
          count: browse?.count ?? items.length,
          select: (id) {
            browse?.selectShelf(null);
            browse?.selectReading(null);
            library.select(library.acervos.firstWhere((item) => item.id == id));
          },
          create: createAcervo,
          batch: scanBatch,
          organize: organize,
          summary: summary,
          empty: empty,
          searchable: !empty && library.selected != null,
          query: library.filter,
          search: (value) {
            library.filter = value;
            library.setBrowseOptions(
              shelf: browse?.shelf,
              descending: browse?.descending ?? false,
            );
            library.loadCopies();
          },
          shelves: store?.shelfNames(library.selected?.id) ?? const [],
          shelf: browse?.shelf,
          filter: (value) {
            browse?.selectShelf(value);
            library.setBrowseOptions(
              shelf: value,
              descending: browse?.descending ?? false,
            );
            library.loadCopies();
          },
          descending: browse?.descending ?? false,
          sort: () {
            unawaited(display.changeDescending(!display.descending));
            browse?.selectOrder(display.descending);
            library.setBrowseOptions(
              shelf: browse?.shelf,
              descending: display.descending,
            );
            library.loadCopies();
          },
          grid: display.grid,
          toggle: toggleGrid,
          columns: display.columns,
          resize: resizeColumns,
          messages: [
            ?syncNotice,
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () =>
                    library.setGroupBySeries(!library.groupBySeries),
                icon: Icon(
                  library.groupBySeries
                      ? Icons.menu_book_outlined
                      : Icons.collections_bookmark_outlined,
                ),
                label: Text(
                  library.groupBySeries
                      ? 'Agrupar por edição'
                      : 'Agrupar por série',
                ),
              ),
            ),
            if (browse != null &&
                store!.browseByTitle &&
                !empty &&
                library.selected != null)
              BookReadingFilters(
                key: ValueKey((library.accountId, library.selected!.id)),
                scope: 'account:${library.accountId}:',
                collectionId: library.selected!.id,
                query: library.filter,
                shelf: browse.shelf,
                onRestoreSearchAndShelf: (query, shelf) {
                  library.filter = query;
                  browse.selectShelf(shelf);
                  library.setBrowseOptions(
                    shelf: shelf,
                    descending: browse.descending,
                  );
                  library.loadCopies();
                },
                count: groups.length,
                clearSearchAndShelf: () {
                  library.filter = '';
                  browse.selectShelf(null);
                  library.setBrowseOptions(
                    shelf: null,
                    descending: browse.descending,
                  );
                  library.loadCopies();
                },
                more: library.collection?.nextOffset != null,
                onFilter: (value) {
                  browse.selectReading(value);
                  library.loadCopies();
                },
              ),
            if (library.groupBySeries)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '${library.seriesCollections.length} séries carregadas · '
                  '${library.seriesCollections.fold<int>(0, (sum, series) => sum + series.coveredOriginalVolumes.length)} volumes originais identificados · '
                  '${library.seriesCollections.fold<int>(0, (sum, series) => sum + series.gaps.length)} lacunas nos exemplares carregados',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            if (working || library.isLoadingAcervos && library.acervos.isEmpty)
              const LinearProgressIndicator(),
            if (library.collectionCategory case final Category category)
              Align(
                alignment: Alignment.centerLeft,
                child: InputChip(
                  label: Text(category.plural),
                  onDeleted: () {
                    library.collectionCategory = null;
                    library.loadCopies();
                  },
                ),
              ),
            if (library.acervoError case final message?) ...[
              LibraryNotice(message: message, retry: library.loadAcervos),
              TextButton.icon(
                onPressed: openLocal,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Abrir acervo neste dispositivo'),
              ),
            ],
          ],
        ),
      ],
      footer: [
        LibraryResultsState(
          loading: library.isLoadingCollection,
          error: library.collectionError,
          retry: () => library.loadCopies(
            append: library.collection?.nextOffset != null,
          ),
          noMatches:
              library.collection?.items.isEmpty == true &&
              !empty &&
              library.acervoError == null,
        ),
        if (library.collectionError == null &&
            library.collection?.nextOffset != null &&
            !library.isLoadingCollection)
          TextButton(
            onPressed: () => library.loadCopies(append: true),
            child: const Text('Carregar mais exemplares'),
          ),
      ],
    );
  }
}
