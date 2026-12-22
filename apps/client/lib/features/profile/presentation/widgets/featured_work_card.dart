import 'package:material_ui/material_ui.dart';

import '../../../catalog/presentation/widgets/cover_thumbnail.dart';
import '../../../social/domain/entities/social.dart';

class FeaturedWorkCard extends StatelessWidget {
  const FeaturedWorkCard(this.work, {super.key});
  final FeaturedWork work;

  static SliverGridDelegate gridDelegate(BuildContext context, double width) {
    const gap = 12.0;
    final coverExtent = (width - gap) / 2;
    final titleExtent = MediaQuery.textScalerOf(context).scale(14) * 1.25 * 2;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2,
      crossAxisSpacing: gap,
      mainAxisSpacing: 14,
      mainAxisExtent: coverExtent + titleExtent + 8,
    );
  }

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
      const SizedBox(height: 8),
      Text(
        work.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(fontSize: 14, height: 1.25),
      ),
    ],
  );
}
