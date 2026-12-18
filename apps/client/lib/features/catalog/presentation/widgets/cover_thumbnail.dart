import 'package:meu_acervo/core/performance/thumbnail.dart';

import 'dart:typed_data';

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
    this.allowExternal = false,
    this.coverAuthor,
    this.coverPublisher,
  });

  final bool allowExternal;
  final String editionId;
  final String title;
  final String? coverIsbn;
  final String? coverAuthor, coverPublisher;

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
            key: ValueKey((
              editionId,
              coverIsbn,
              allowExternal,
              title,
              coverAuthor,
              coverPublisher,
            )),
            future: controller.thumbnail(
              editionId,
              coverIsbn,
              allowExternal: allowExternal,
              title: title,
              author: coverAuthor ?? '',
              publisher: coverPublisher ?? '',
            ),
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
              return placeholder;
            },
          ),
        );
      },
    );
  }
}
