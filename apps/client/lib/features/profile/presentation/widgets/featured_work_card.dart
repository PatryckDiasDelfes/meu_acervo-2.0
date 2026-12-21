import 'package:material_ui/material_ui.dart';

import '../../../catalog/presentation/widgets/cover_thumbnail.dart';
import '../../../social/domain/entities/social.dart';

class FeaturedWorkCard extends StatelessWidget {
  const FeaturedWorkCard(this.work, {super.key});
  final FeaturedWork work;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: switch (work.editionId) {
            final id? => CoverThumbnail(
              editionId: id,
              title: work.title,
              coverAuthor: work.author,
              coverIsbn: work.isbn,
              allowExternal: work.externalCover,
            ),
            _ => ColoredBox(
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: const Icon(Icons.menu_book_outlined),
            ),
          },
        ),
      ),
      const SizedBox(height: 6),
      Text(work.title, maxLines: 2, overflow: TextOverflow.ellipsis),
    ],
  );
}
