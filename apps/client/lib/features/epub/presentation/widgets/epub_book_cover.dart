import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// Capa reutilizável de um arquivo EPUB armazenado localmente.
class EpubBookCover extends StatelessWidget {
  const EpubBookCover({super.key, required this.bytes});

  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.menu_book, color: colors.onSurfaceVariant),
      ),
    );
    final cover = bytes;
    if (cover == null || cover.isEmpty) return placeholder;
    return Image.memory(
      cover,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      cacheWidth: 360,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}
