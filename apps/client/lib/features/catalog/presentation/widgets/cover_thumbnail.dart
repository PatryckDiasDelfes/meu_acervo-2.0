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
    final controller = context.select((CoverPreviewsController value) => value);
    return ValueListenableBuilder<int>(
      valueListenable: controller.revisionFor(editionId),
      builder: (context, revision, _) => _ThumbnailImage(
        key: ValueKey((
          controller,
          revision,
          editionId,
          coverIsbn,
          allowExternal,
          title,
          coverAuthor,
          coverPublisher,
        )),
        title: title,
        read: () => controller.thumbnail(
          editionId,
          coverIsbn,
          allowExternal: allowExternal,
          title: title,
          author: coverAuthor ?? '',
          publisher: coverPublisher ?? '',
        ),
      ),
    );
  }
}

class _ThumbnailImage extends StatefulWidget {
  const _ThumbnailImage({super.key, required this.title, required this.read});
  final String title;
  final Future<Uint8List?> Function() read;

  @override
  State<_ThumbnailImage> createState() => _ThumbnailImageState();
}

class _ThumbnailImageState extends State<_ThumbnailImage> {
  Future<Uint8List?>? _cover;
  DateTime? _retryAfter;

  Future<Uint8List?> _readCover() {
    _retryAfter = null;
    return widget.read().then(
      (cover) {
        if (cover == null) {
          _retryAfter = DateTime.now().add(const Duration(seconds: 30));
        }
        return cover;
      },
      onError: (Object error, StackTrace stack) {
        _retryAfter = DateTime.now().add(const Duration(seconds: 4));
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_retryAfter?.isBefore(DateTime.now()) == true) _cover = null;
    final colors = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: colors.secondaryContainer,
      child: Center(
        child: Icon(LucideIcons.bookOpen, color: colors.onSecondaryContainer),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: FutureBuilder<Uint8List?>(
        future: _cover ??= _readCover(),
        builder: (context, snapshot) {
          if (snapshot.data case final cover?) {
            return SizedCover(
              (width) => Image.memory(
                cover,
                cacheWidth: width,
                fit: BoxFit.cover,
                semanticLabel: 'Capa de ${widget.title}',
                errorBuilder: (_, _, _) => placeholder,
              ),
            );
          }
          return placeholder;
        },
      ),
    );
  }
}
