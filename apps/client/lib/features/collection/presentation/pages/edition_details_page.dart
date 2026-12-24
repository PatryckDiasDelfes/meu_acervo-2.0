import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/contributions/presentation/widgets/catalog_cover_requests.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/shared/widgets/book_details_header.dart';
import 'package:meu_acervo/shared/widgets/book_cover_placeholder.dart';

import '../../../reading/presentation/widgets/book_review.dart';

import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/reading/presentation/widgets/book_reading_profile.dart';
import 'package:meu_acervo/features/catalog/presentation/widgets/cover_thumbnail.dart';

import '../../domain/entities/copy.dart';

String _metadataSourceLabel(String source) => switch (source) {
  'open_library' => 'Open Library',
  'brasil_api' => 'Brasil API',
  'google_books' => 'Google Books',
  _ => source,
};

enum EditionAction { add, cover, edit, organize, history, archive, reading }

typedef EditionChoice = ({EditionAction action, Copy copy});

class EditionDetailsPage extends StatelessWidget {
  const EditionDetailsPage(this.copies, {super.key, this.accountId});
  final String? accountId;
  final List<Copy> copies;
  Widget? _coverStatus(BuildContext context, String editionId) {
    final api = context.read<AcervoApi?>();
    if (api == null) return null;
    return CatalogCoverRequests(
      key: ValueKey((accountId, editionId)),
      api: api,
      moderating: false,
      editionId: editionId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final edition = copies.first.edition;
    final text = Theme.of(context).textTheme;
    void choose(EditionAction action, [Copy? copy]) =>
        Navigator.pop(context, (action: action, copy: copy ?? copies.first));
    return Scaffold(
      appBar: AppBar(title: const Text('Detalhes do livro')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          BookDetailsHeader(
            title: edition.title,
            author: edition.author,
            cover: SizedBox(
              width: 104,
              height: 104 * bookCoverHeightFactor,
              child: CoverThumbnail(
                editionId: edition.id,
                allowExternal: edition.allowsExternalCover,
                coverIsbn: edition.isbn,
                coverAuthor: edition.author,
                coverPublisher: edition.publisher,
                title: edition.title,
              ),
            ),
            edit: () => choose(EditionAction.edit),
            editCover: () => choose(EditionAction.cover),
            coverStatus: accountId != null && !edition.isPrivate
                ? _coverStatus(context, edition.id)
                : null,
          ),
          const SizedBox(height: 12),
          if (accountId case final owner?)
            BookReadingProfile(
              storageId: 'account:$owner:${edition.id}',
              openReading: () => choose(EditionAction.reading),
            )
          else
            OutlinedButton.icon(
              onPressed: () => choose(EditionAction.reading),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('Acompanhar leitura desta obra'),
            ),
          if (accountId case final owner?)
            BookReview(
              key: ValueKey('account:$owner:${edition.id}'),
              storageId: 'account:$owner:${edition.id}',
              accountId: owner,
              editionId: edition.id,
            ),
          const SizedBox(height: 18),
          const Divider(height: 16),
          Text('Exemplares (${copies.length})', style: text.titleLarge),
          for (final (i, copy) in copies.indexed)
            Card(
              child: ListTile(
                title: Text('Exemplar ${i + 1}'),
                subtitle: Text(copy.shelf ?? 'Sem estante'),
                trailing: PopupMenuButton<EditionAction>(
                  tooltip: 'Ações do exemplar ${i + 1}',
                  icon: Icon(
                    Icons.more_horiz,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  onSelected: (action) => choose(action, copy),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: EditionAction.edit,
                      child: Text('Editar exemplar'),
                    ),
                    PopupMenuItem(
                      value: EditionAction.organize,
                      child: Text('Organizar e emprestar'),
                    ),
                    PopupMenuItem(
                      value: EditionAction.history,
                      child: Text('Histórico e valores'),
                    ),
                    PopupMenuItem(
                      value: EditionAction.archive,
                      child: Text('Mover para a lixeira'),
                    ),
                  ],
                ),
                onTap: () => choose(EditionAction.edit, copy),
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => choose(EditionAction.add),
            icon: const Icon(Icons.add),
            label: const Text('Adicionar exemplar'),
          ),
          const Divider(height: 24),
          ExpansionTile(
            title: const Text('Dados da edição'),
            children: [
              ListTile(title: Text(edition.label)),
              if (edition.publisher != null)
                ListTile(title: Text(edition.publisher!)),
              if (edition.isbn != null)
                ListTile(title: Text('ISBN ${edition.isbn}')),
              ListTile(
                title: const Text('Origem dos metadados'),
                subtitle: Text(switch (edition.metadataOrigin) {
                  'external' when edition.metadataSources.isNotEmpty =>
                    edition.metadataSources
                        .map(_metadataSourceLabel)
                        .join(', '),
                  'manual' => 'Cadastro preenchido manualmente.',
                  _ => 'Origem não registrada para esta edição.',
                }),
              ),
              const ListTile(
                title: Text(
                  'Alterações no catálogo são enviadas para análise.',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
