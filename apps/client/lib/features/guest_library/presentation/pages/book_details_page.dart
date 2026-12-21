import '../../../reading/presentation/widgets/book_review.dart';

import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/reading/presentation/widgets/book_reading_profile.dart';

import '../../data/guest_library.dart';
import '../widgets/book_cover.dart';

enum CopyAction { edit, remove, add }

typedef CopyChoice = ({CopyAction action, GuestCopy copy});

class BookDetailsPage extends StatelessWidget {
  const BookDetailsPage(this.library, this.group, {super.key});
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
          Row(
            children: [
              BookCover(library, book, width: 104),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(book.title, style: styles.headlineSmall),
                    Text(book.author),
                    if (book.isbn.isNotEmpty) Text('ISBN ${book.isbn}'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton.tonalIcon(
            onPressed: () => choose(CopyAction.edit, book),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Editar informações'),
          ),
          const SizedBox(height: 12),
          BookReadingProfile(storageId: 'guest:${book.id}'),
          BookReview(storageId: 'guest:${book.id}'),
          const SizedBox(height: 24),
          Text('Exemplares (${group.length})', style: styles.titleLarge),
          for (final (i, copy) in group.indexed)
            Card(
              child: Column(
                children: [
                  ListTile(
                    title: Text('Exemplar ${i + 1}'),
                    subtitle: Text(
                      [
                        copy.location.isEmpty ? 'Sem estante' : copy.location,
                        copy.condition,
                      ].where((s) => s.isNotEmpty).join(' · '),
                    ),
                    onTap: () => choose(CopyAction.edit, copy),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Editar exemplar',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => choose(CopyAction.edit, copy),
                        ),
                        IconButton(
                          tooltip: 'Remover exemplar',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => choose(CopyAction.remove, copy),
                        ),
                      ],
                    ),
                  ),
                  if (copy.inventory.history.isNotEmpty)
                    ExpansionTile(
                      title: const Text('Histórico'),
                      children: [
                        for (final event in copy.inventory.history.reversed)
                          ListTile(title: Text(event)),
                      ],
                    ),
                ],
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => choose(CopyAction.add, book),
            icon: const Icon(Icons.add),
            label: const Text('Adicionar exemplar'),
          ),
        ],
      ),
    );
  }
}
