import 'package:meu_acervo/shared/widgets/book_details_header.dart';

import '../../../reading/presentation/widgets/book_review.dart';

import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/reading/presentation/widgets/book_reading_profile.dart';

import '../../data/guest_library.dart';
import '../widgets/book_cover.dart';

enum CopyAction { edit, remove, add }

typedef CopyChoice = ({CopyAction action, GuestCopy copy});

class BookDetailsPage extends StatelessWidget {
  const BookDetailsPage(this.library, this.group, {super.key, this.readingId});
  final String? readingId;
  final GuestLibrary library;
  final List<GuestCopy> group;
  @override
  Widget build(BuildContext context) {
    final book = group.first;
    final styles = Theme.of(context).textTheme;
    void choose(CopyAction action, GuestCopy copy) =>
        Navigator.pop(context, (action: action, copy: copy));
    return Scaffold(
      appBar: AppBar(title: const Text('Detalhes do livro')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          BookDetailsHeader(
            title: book.title,
            author: book.author,
            cover: BookCover(library, book, width: 104),
            edit: () => choose(CopyAction.edit, book),
          ),
          const SizedBox(height: 12),
          BookReadingProfile(storageId: 'guest:${readingId ?? book.id}'),
          BookReview(storageId: 'guest:${book.id}'),
          const SizedBox(height: 24),
          const Divider(height: 16),
          Text('Exemplares (${group.length})', style: styles.titleLarge),
          for (final (i, copy) in group.indexed)
            Card(
              child: ListTile(
                title: Text('Exemplar ${i + 1}'),
                subtitle: Text(
                  [
                    copy.location.isEmpty ? 'Sem estante' : copy.location,
                    copy.condition,
                  ].where((s) => s.isNotEmpty).join(' · '),
                ),
                onTap: () => choose(CopyAction.edit, copy),
                trailing: PopupMenuButton<String>(
                  tooltip: 'Ações do exemplar ${i + 1}',
                  icon: Icon(
                    Icons.more_horiz,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  onSelected: (action) {
                    switch (action) {
                      case 'edit':
                        choose(CopyAction.edit, copy);
                      case 'remove':
                        choose(CopyAction.remove, copy);
                      case 'history':
                        showDialog<void>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Histórico do exemplar'),
                            scrollable: true,
                            content: Column(
                              children: [
                                for (final event
                                    in copy.inventory.history.reversed)
                                  ListTile(title: Text(event)),
                              ],
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(
                                  context,
                                  rootNavigator: true,
                                ).pop(),
                                child: const Text('Fechar'),
                              ),
                            ],
                          ),
                        );
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('Editar exemplar'),
                    ),
                    if (copy.inventory.history.isNotEmpty)
                      const PopupMenuItem(
                        value: 'history',
                        child: Text('Histórico'),
                      ),
                    const PopupMenuItem(
                      value: 'remove',
                      child: Text('Remover exemplar'),
                    ),
                  ],
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => choose(CopyAction.add, book),
            icon: const Icon(Icons.add),
            label: const Text('Adicionar exemplar'),
          ),
          if (book.isbn.isNotEmpty ||
              book.publisher.isNotEmpty ||
              book.editionLabel.isNotEmpty)
            ExpansionTile(
              title: const Text('Dados da edição'),
              children: [
                if (book.editionLabel.isNotEmpty)
                  ListTile(title: Text(book.editionLabel)),
                if (book.publisher.isNotEmpty)
                  ListTile(title: Text(book.publisher)),
                if (book.isbn.isNotEmpty)
                  ListTile(title: Text('ISBN ${book.isbn}')),
              ],
            ),
        ],
      ),
    );
  }
}
