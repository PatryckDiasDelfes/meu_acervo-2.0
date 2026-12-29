import 'package:meu_acervo/core/network/acervo_api.dart';
import 'package:meu_acervo/features/contributions/presentation/widgets/catalog_cover_requests.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/shared/widgets/book_details_screen.dart';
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
  Future<void> _showCoverStatus(
    BuildContext context,
    AcervoApi api,
    String editionId,
  ) => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Capa da edição'),
      scrollable: true,
      content: CatalogCoverRequests(
        api: api,
        moderating: false,
        editionId: editionId,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Fechar'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final edition = copies.first.edition;
    final owner = accountId;
    final api = owner != null && !edition.isPrivate
        ? context.read<AcervoApi?>()
        : null;
    void choose(EditionAction action, [Copy? copy]) =>
        Navigator.pop(context, (action: action, copy: copy ?? copies.first));

    return BookDetailsScreen(
      title: edition.title,
      author: edition.author,
      cover: SizedBox(
        width: 104,
        height: 104 * bookCoverHeightFactor,
        child: CoverThumbnail(
          editionId: edition.id,
          copyId: copies.first.id,
          allowExternal: edition.allowsExternalCover,
          coverIsbn: edition.isbn,
          coverAuthor: edition.author,
          coverPublisher: edition.publisher,
          title: edition.title,
        ),
      ),
      edit: () => choose(EditionAction.edit),
      copyCount: copies.length,
      copyAt: (index) {
        final copy = copies[index];
        return (
          shelf: copy.shelf,
          condition: null,
          actions: [
            (
              label: 'Editar exemplar',
              run: () => choose(EditionAction.edit, copy),
            ),
            (
              label: 'Adicionar exemplar',
              run: () => choose(EditionAction.add, copy),
            ),
            (
              label: 'Alterar capa da edição',
              run: () => choose(EditionAction.cover, copy),
            ),
            (
              label: 'Organizar e emprestar',
              run: () => choose(EditionAction.organize, copy),
            ),
            (
              label: 'Histórico e valores',
              run: () => choose(EditionAction.history, copy),
            ),
            (
              label: 'Acompanhar leitura desta obra',
              run: () => choose(EditionAction.reading, copy),
            ),
            if (api != null)
              (
                label: 'Compartilhamento da capa',
                run: () => _showCoverStatus(context, api, edition.id),
              ),
            (
              label: 'Mover para a lixeira',
              run: () => choose(EditionAction.archive, copy),
            ),
          ],
        );
      },
      reading: owner == null
          ? const SizedBox.shrink()
          : BookReadingProfile(storageId: 'account:$owner:${edition.id}'),
      review: owner == null
          ? null
          : BookReview(
              key: ValueKey('account:$owner:${edition.id}'),
              storageId: 'account:$owner:${edition.id}',
              accountId: owner,
              editionId: edition.id,
            ),
      editionDetails: [
        if (edition.label.isNotEmpty) edition.label,
        ?edition.publisher,
        if (edition.isbn case final isbn?) 'ISBN $isbn',
        switch (edition.metadataOrigin) {
          'external' when edition.metadataSources.isNotEmpty =>
            'Origem: ${edition.metadataSources.map(_metadataSourceLabel).join(', ')}',
          'manual' => 'Cadastro preenchido manualmente.',
          _ => 'Origem não registrada para esta edição.',
        },
        'Alterações no catálogo são enviadas para análise.',
      ],
    );
  }
}
