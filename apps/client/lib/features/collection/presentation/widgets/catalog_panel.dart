import 'package:material_ui/material_ui.dart';

import '../../../catalog/data/external_edition.dart';
import '../../../catalog/presentation/pages/scan_page.dart';

import 'package:go_router/go_router.dart';
import 'package:meu_acervo/features/catalog/domain/entities/edition.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';
import 'package:meu_acervo/features/collection/presentation/controllers/library_controller.dart';

import 'package:meu_acervo/shared/widgets/library_notice.dart';

import 'catalog_categories.dart';

class CatalogPanel extends StatelessWidget {
  const CatalogPanel({
    super.key,
    required this.library,
    required this.query,
    required this.busy,
    required this.manual,
    required this.lookup,
    required this.cover,
    required this.correct,
    required this.register,
    required this.publish,
  });
  final LibraryController library;
  final TextEditingController query;
  final ValueNotifier<bool> busy;
  final VoidCallback manual;
  final Future<void> Function(LibraryController, String) lookup;
  final ValueChanged<Edition> cover, correct, register, publish;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: library,
    builder: (context, _) => _content(context),
  );
  Widget _content(BuildContext context) {
    void search() {
      library.query = query.text;
      library.search();
    }

    final isbn = isbnCandidate(library.query);
    final editions = library.catalog?.items ?? const <Edition>[];
    return _Panel(
      title: 'Catálogo',
      action: OutlinedButton(
        onPressed: manual,
        child: const Text('Cadastrar manualmente'),
      ),
      resultCount: editions.length,
      resultBuilder: (_, index) {
        final edition = editions[index];
        return _EditionTile(
          key: ValueKey(edition.id),
          edition: edition,
          cover: () => cover(edition),
          correction: edition.isPrivate ? null : () => correct(edition),
          open: () => context.push(
            Uri(
              path: '/leitura/capitulos',
              queryParameters: {
                'obra': edition.workId,
                'titulo': edition.title,
              },
            ).toString(),
          ),
          add: library.selected == null ? null : () => register(edition),
          publication: edition.isPrivate ? () => publish(edition) : null,
        );
      },
      footer: [
        LibraryResultsState(
          loading: library.isLoadingCatalog,
          error: library.catalogError,
          retry: () =>
              library.search(append: library.catalog?.nextOffset != null),
        ),
        if (library.catalogError == null &&
            library.catalog?.nextOffset != null &&
            !library.isLoadingCatalog)
          TextButton(
            onPressed: () => library.search(append: true),
            child: const Text('Carregar mais edições'),
          ),
      ],
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: query,
                maxLength: 200,
                decoration: InputDecoration(
                  suffixIcon: IconButton(
                    tooltip: 'Ler ISBN',
                    icon: const Icon(Icons.qr_code_scanner),
                    onPressed: () async {
                      final result = await scanBooks(context);
                      if (!context.mounted ||
                          result == null ||
                          result.isEmpty) {
                        return;
                      }
                      query.text = result.first;
                      library.query = result.first;
                      await library.search();
                      if (context.mounted &&
                          library.catalogError == null &&
                          library.catalog?.items.isEmpty == true &&
                          library.query == result.first) {
                        await lookup(library, result.first);
                      }
                    },
                  ),
                  labelText: 'Título, autor ou ISBN',
                  counterText: '',
                ),
                textInputAction: TextInputAction.search,

                onSubmitted: (_) => search(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: search, child: const Text('Buscar')),
          ],
        ),
        const SizedBox(height: 12),
        CatalogCategories(
          selected: library.searchCategory,
          change: (category) {
            library.searchCategory = category;
            search();
          },
        ),
        if (library.selected == null)
          const LibraryNotice(
            message: 'Crie um acervo para adicionar exemplares.',
          ),
        if (library.catalog?.items.isEmpty ?? false)
          const LibraryNotice(
            message:
                'Nenhuma edição encontrada. Tente outro termo ou categoria.',
          ),
        if (isbn != null &&
            library.catalog?.items.isEmpty == true &&
            !library.isLoadingCatalog &&
            library.catalogError == null)
          ListenableBuilder(
            listenable: Listenable.merge([query, busy]),
            builder: (_, _) => isbnCandidate(query.text) != isbn
                ? const SizedBox.shrink()
                : OutlinedButton(
                    onPressed: busy.value ? null : () => lookup(library, isbn),
                    child: Text(
                      busy.value
                          ? 'Consultando fontes externas…'
                          : 'Buscar ISBN nas fontes externas',
                    ),
                  ),
          ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.action,
    required this.children,
    required this.resultCount,
    required this.resultBuilder,
    required this.footer,
  });
  final String title;
  final Widget action;
  final List<Widget> children, footer;
  final int resultCount;
  final IndexedWidgetBuilder resultBuilder;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          sliver: SliverList.list(
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Text(title, style: Theme.of(context).textTheme.headlineSmall),
                  action,
                ],
              ),
              const SizedBox(height: 16),
              ...children,
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList.builder(
            itemCount: resultCount,
            itemBuilder: resultBuilder,
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          sliver: SliverList.list(children: footer),
        ),
      ],
    ),
  );
}

String _metadataSourceLabel(String source) => switch (source) {
  'open_library' => 'Open Library',
  'brasil_api' => 'Brasil API',
  'google_books' => 'Google Books',
  _ => source,
};

String? _editorialFormatName(Edition edition) =>
    switch (edition.editorialFormat) {
      EditorialFormat.standard => 'Volume convencional',
      EditorialFormat.twoInOne => '2 em 1',
      EditorialFormat.threeInOne => '3 em 1',
      EditorialFormat.omnibus => 'Omnibus',
      EditorialFormat.remix => 'Remix',
      EditorialFormat.special => 'Edição especial',
      EditorialFormat.box => 'Box',
      EditorialFormat.other => edition.editorialFormatLabel ?? 'Outro formato',
      null => null,
    };

class _EditionTile extends StatelessWidget {
  const _EditionTile({
    super.key,
    required this.edition,
    this.open,
    this.add,
    this.publication,
    this.cover,
    this.correction,
  });

  final Edition edition;
  final VoidCallback? open;
  final VoidCallback? add;
  final VoidCallback? publication;
  final VoidCallback? cover;
  final VoidCallback? correction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final metadata = [
      edition.category.singular,
      if (edition.isPrivate) 'Privado',
      edition.label,
      if (edition.volumeNumber != null) 'Volume ${edition.volumeNumber}',
      ?_editorialFormatName(edition),
      if (edition.originalVolumeStart != null &&
          edition.originalVolumeEnd != null)
        'Originais ${edition.originalVolumeStart}–${edition.originalVolumeEnd}',
      ?edition.publisher,
      ?edition.isbn,
      if (edition.metadataOrigin == 'external' &&
          edition.metadataSources.isNotEmpty)
        'Fontes: ${edition.metadataSources.map(_metadataSourceLabel).join(', ')}'
      else if (edition.metadataOrigin == 'manual')
        'Cadastro manual'
      else
        'Origem não registrada',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(16),
        ),
        child: ListTile(
          onTap: add ?? open,
          title: Text(edition.title),
          subtitle: Text(
            [
              if (edition.category != Category.manga &&
                  edition.subtitle?.isNotEmpty == true)
                edition.subtitle!,
              metadata,
            ].join(' · '),
          ),
          trailing:
              add == null &&
                  publication == null &&
                  cover == null &&
                  correction == null
              ? null
              : Wrap(
                  children: [
                    if (cover != null ||
                        correction != null ||
                        publication != null)
                      PopupMenuButton<VoidCallback>(
                        tooltip: 'Opções de ${edition.title}',
                        onSelected: (action) => action(),
                        itemBuilder: (_) => [
                          if (open case final callback?)
                            PopupMenuItem(
                              value: callback,
                              child: const Text('Ver capítulos'),
                            ),
                          if (cover case final callback?)
                            PopupMenuItem(
                              value: callback,
                              child: const Text('Capa privada'),
                            ),
                          if (correction case final callback?)
                            PopupMenuItem(
                              value: callback,
                              child: const Text('Sugerir correção'),
                            ),
                          if (publication case final callback?)
                            PopupMenuItem(
                              value: callback,
                              child: const Text('Solicitar publicação'),
                            ),
                        ],
                      ),
                    if (add != null)
                      IconButton(
                        tooltip: 'Adicionar ${edition.title}',
                        icon: const Icon(Icons.add),
                        onPressed: add,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
