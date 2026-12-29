import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../../../catalog/data/book_lookup.dart';
import '../../../catalog/presentation/widgets/cover_options.dart';
import '../../../catalog/presentation/widgets/manual_cover_actions.dart';
import '../../data/guest_library.dart';
import '../controllers/form_cover.dart';
import 'book_cover.dart';

class BookFormCoverSection extends StatelessWidget {
  const BookFormCoverSection({
    super.key,
    required this.library,
    required this.original,
    required this.cover,
    required this.expanded,
    required this.loading,
    required this.code,
    required this.title,
    required this.author,
    required this.publisher,
    required this.pick,
    required this.choose,
    required this.photograph,
    this.currentCover,
    this.removePersonalCover,
    this.editor = false,
  });

  final GuestLibrary library;
  final GuestCopy? original;
  final FormCover cover;
  final bool expanded, loading;
  final TextEditingController code, title, author, publisher;
  final Future<void> Function({bool camera}) pick;
  final void Function(Uint8List bytes, {bool photo}) choose;
  final VoidCallback photograph;
  final Widget? currentCover;
  final Future<void> Function()? removePersonalCover;
  final bool editor;

  Future<void> _confirmRemoval(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Remover capa pessoal?'),
        content: const Text(
          'O exemplar voltará a usar a capa disponível da edição.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await removePersonalCover!();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Não foi possível remover a capa pessoal.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = <Widget>[
      Center(
        child: cover.preview == null && currentCover != null
            ? currentCover!
            : BookCover(
                library,
                (cover.code == isbn13(original?.isbn ?? "")
                        ? original
                        : null) ??
                    const GuestCopy(
                      id: '',
                      title: '',
                      author: '',
                      location: '',
                    ),
                width: 88,
                preview: cover.preview,
              ),
      ),
      OutlinedButton.icon(
        onPressed: loading ? null : pick,
        icon: const Icon(Icons.photo_library_outlined),
        label: const Text('Alterar capa'),
      ),
      if (removePersonalCover != null)
        TextButton(
          onPressed: loading ? null : () => _confirmRemoval(context),
          child: const Text('Remover capa pessoal'),
        ),
      ManualCoverActions(
        maxBytes: 2000000,
        enabled: !loading,
        select: choose,
        identity: () => (
          isbn: code.text,
          title: title.text,
          author: author.text,
          publisher: publisher.text,
        ),
      ),
      if (!kIsWeb &&
          [
            TargetPlatform.android,
            TargetPlatform.iOS,
          ].contains(defaultTargetPlatform))
        TextButton.icon(
          onPressed: loading ? null : () => pick(camera: true),
          icon: const Icon(Icons.camera_alt_outlined),
          label: const Text('Fotografar capa'),
        ),
      ListenableBuilder(
        listenable: Listenable.merge([code, title, author, publisher]),
        builder: (context, _) {
          final (isbn, bookTitle, bookAuthor, bookPublisher) = (
            code.text,
            title.text,
            author.text,
            publisher.text,
          );
          return CoverOptions(
            key: ValueKey(cover.code),
            isbn: isbn,
            selectManual: choose,
            title: bookTitle,
            author: bookAuthor,
            publisher: bookPublisher,
            select: (bytes) {
              if ((code.text, title.text, author.text, publisher.text) ==
                  (isbn, bookTitle, bookAuthor, bookPublisher)) {
                choose(bytes, photo: false);
              }
            },
          );
        },
      ),
      if (!kIsWeb &&
          original == null &&
          [
            TargetPlatform.android,
            TargetPlatform.iOS,
          ].contains(defaultTargetPlatform))
        TextButton.icon(
          onPressed: loading ? null : photograph,
          icon: const Icon(Icons.camera_alt_outlined),
          label: const Text('Ler texto da capa'),
        ),
    ];
    if (editor) return Column(children: content);
    return ExpansionTile(
      title: const Text('Capa do livro'),
      leading: const Icon(Icons.image_outlined),
      initiallyExpanded: expanded,
      maintainState: true,
      children: content,
    );
  }
}
