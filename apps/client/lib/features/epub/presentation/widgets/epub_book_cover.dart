import 'package:meu_acervo/core/performance/thumbnail.dart';

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// Capa reutilizável de um arquivo EPUB armazenado localmente.
class EpubBookCover extends StatelessWidget {
  const EpubBookCover({
    super.key,
    required this.bytes,
    this.rotation = 0,
    this.scale = 1,
    this.alignment = Alignment.center,
  });

  final Uint8List? bytes;
  final int rotation;
  final double scale;
  final Alignment alignment;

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
    return ClipRect(
      child: RotatedBox(
        quarterTurns: rotation % 4,
        child: Transform.scale(
          scale: scale.clamp(1.0, 2.5).toDouble(),
          child: SizedCover(
            (width) => Image.memory(
              cover,
              fit: BoxFit.cover,
              alignment: alignment,
              cacheWidth: width,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => placeholder,
            ),
            zoom: scale.clamp(1.0, 2.5).toDouble(),
          ),
        ),
      ),
    );
  }
}
