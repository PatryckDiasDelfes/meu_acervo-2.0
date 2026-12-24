import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/reading/presentation/widgets/book_reading_profile.dart';
import 'package:meu_acervo/shared/widgets/book_details_screen.dart';

import '../../../reading/presentation/widgets/book_review.dart';
import '../../data/guest_library.dart';
import '../widgets/book_cover.dart';

enum CopyAction { edit, remove, add }

typedef CopyChoice = ({CopyAction action, GuestCopy copy});

class BookDetailsPage extends StatelessWidget {
  const BookDetailsPage(this.library, this.group, {super.key, this.readingId});

  final String? readingId;
  final GuestLibrary library;
  final List<GuestCopy> group;

  Future<void> _history(BuildContext context, GuestCopy copy) =>
      showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Histórico do exemplar'),
          scrollable: true,
          content: Column(
            children: [
              for (final event in copy.inventory.history.reversed)
                ListTile(title: Text(event)),
            ],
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
    final book = group.first;
    void choose(CopyAction action, GuestCopy copy) =>
        Navigator.pop(context, (action: action, copy: copy));

    return BookDetailsScreen(
      title: book.title,
      author: book.author,
      cover: BookCover(library, book, width: 104),
      edit: () => choose(CopyAction.edit, book),
      copyCount: group.length,
      copyAt: (index) {
        final copy = group[index];
        return (
          shelf: copy.location,
          condition: copy.condition,
          actions: [
            (
              label: 'Editar exemplar',
              run: () => choose(CopyAction.edit, copy),
            ),
            (
              label: 'Adicionar exemplar',
              run: () => choose(CopyAction.add, copy),
            ),
            if (copy.inventory.history.isNotEmpty)
              (label: 'Histórico', run: () => _history(context, copy)),
            (
              label: 'Remover exemplar',
              run: () => choose(CopyAction.remove, copy),
            ),
          ],
        );
      },
      reading: BookReadingProfile(storageId: 'guest:${readingId ?? book.id}'),
      review: BookReview(storageId: 'guest:${book.id}'),
      editionDetails: [
        if (book.editionLabel.isNotEmpty) book.editionLabel,
        if (book.publisher.isNotEmpty) book.publisher,
        if (book.isbn.isNotEmpty) 'ISBN ${book.isbn}',
      ],
    );
  }
}
