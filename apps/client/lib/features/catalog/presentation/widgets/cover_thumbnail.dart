import 'package:meu_acervo/core/performance/thumbnail.dart';

import 'dart:typed_data';

import '../../data/book_lookup.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:meu_acervo/features/catalog/presentation/controllers/cover_previews_controller.dart';

class CoverThumbnail extends StatelessWidget {
  const CoverThumbnail({
    super.key,
    required this.editionId,
    required this.title,
    this.coverIsbn,
  });

  final String editionId;
  final String title;
  final String? coverIsbn;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<CoverPreviewsController>();
    return ValueListenableBuilder<int>(
      valueListenable: controller.revisionFor(editionId),
      builder: (context, _, _) {
        final colors = Theme.of(context).colorScheme;
        final placeholder = ColoredBox(
          color: colors.secondaryContainer,
          child: Center(
            child: Icon(
              LucideIcons.bookOpen,
              color: colors.onSecondaryContainer,
            ),
          ),
        );
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: FutureBuilder<Uint8List?>(
            future: controller.load(editionId),
            builder: (context, snapshot) {
              if (snapshot.data case final cover?) {
                return SizedCover(
                  (width) => Image.memory(
                    cover,
                    cacheWidth: width,
                    fit: BoxFit.cover,
                    semanticLabel: 'Capa de $title',
                    errorBuilder: (_, _, _) => placeholder,
                  ),
                );
              }
              final isbn = validIsbn(coverIsbn ?? '');
              if (snapshot.connectionState == ConnectionState.done &&
                  isbn != null) {
                return SizedCover(
                  (width) => Image.network(
                    'https://covers.openlibrary.org/b/isbn/$isbn-M.jpg?default=false',
                    cacheWidth: width,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => placeholder,
                  ),
                );
              }
              return placeholder;
            },
          ),
        );
      },
    );
  }
}
