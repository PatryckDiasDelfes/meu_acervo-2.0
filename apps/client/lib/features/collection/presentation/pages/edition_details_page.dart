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

enum EditionAction { add, cover, edit, history, archive, reading, metadata }

typedef EditionChoice = ({EditionAction action, Copy copy});

class EditionDetailsPage extends StatelessWidget {
  const EditionDetailsPage(this.copies, {super.key, this.accountId});
  final String? accountId;
  final List<Copy> copies;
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
          Row(
            children: [
              SizedBox(
                width: 96,
                height: 140,
                child: CoverThumbnail(
                  editionId: edition.id,
                  allowExternal: edition.allowsExternalCover,
                  coverIsbn: edition.isbn,
                  coverAuthor: edition.author,
                  coverPublisher: edition.publisher,
                  title: edition.title,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(edition.title, style: text.headlineSmall),
                    if (edition.author != null) Text(edition.author!),
                    Text(edition.label),
                    if (edition.publisher != null) Text(edition.publisher!),
                    if (edition.isbn != null) Text('ISBN ${edition.isbn}'),
                    TextButton(
                      onPressed: () => choose(EditionAction.cover),
                      child: const Text('Alterar capa'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
            onPressed: () => choose(EditionAction.metadata),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Editar informações'),
          ),
          const Text('Alterações no catálogo são enviadas para análise.'),
          if (accountId case final owner?)
            BookReadingProfile(storageId: 'account:$owner:${edition.id}'),
          if (accountId case final owner?)
            BookReview(
              key: ValueKey('account:$owner:${edition.id}'),
              storageId: 'account:$owner:${edition.id}',
              accountId: owner,
              editionId: edition.id,
            ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Origem dos metadados'),
              subtitle: Text(switch (edition.metadataOrigin) {
                'external' when edition.metadataSources.isNotEmpty =>
                  'Fontes que retornaram dados: ${edition.metadataSources.map(_metadataSourceLabel).join(', ')}',
                'manual' => 'Cadastro preenchido manualmente.',
                _ => 'Origem não registrada para esta edição.',
              }),
            ),
          ),
          const SizedBox(height: 18),
          Text('Exemplares (${copies.length})', style: text.titleLarge),
          for (final (i, copy) in copies.indexed)
            Card(
              child: ListTile(
                title: Text('Exemplar ${i + 1}'),
                subtitle: Text(copy.shelf ?? 'Sem estante'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Mover para a lixeira',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => choose(EditionAction.archive, copy),
                    ),
                    IconButton(
                      tooltip: 'Histórico e valores',
                      icon: const Icon(Icons.history),
                      onPressed: () => choose(EditionAction.history, copy),
                    ),
                    IconButton(
                      tooltip: 'Organizar exemplar',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => choose(EditionAction.edit, copy),
                    ),
                  ],
                ),
                onTap: () => choose(EditionAction.edit, copy),
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => choose(EditionAction.reading),
            icon: const Icon(Icons.menu_book_outlined),
            label: const Text('Acompanhar leitura desta obra'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => choose(EditionAction.add),
            icon: const Icon(Icons.add),
            label: const Text('Adicionar exemplar'),
          ),
        ],
      ),
    );
  }
}
