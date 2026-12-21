import 'package:material_ui/material_ui.dart';

class EpubBookShelf extends StatelessWidget {
  const EpubBookShelf({
    super.key,
    required this.count,
    required this.grid,
    required this.filtered,
    required this.itemBuilder,
  });
  final int count;
  final bool grid, filtered;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
    sliver: count == 0
        ? SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                !filtered
                    ? 'Importe um EPUB para começar sua biblioteca digital.'
                    : 'Nenhum livro neste filtro.',
              ),
            ),
          )
        : grid
        ? SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 180,
              mainAxisExtent: 208,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: count,
            itemBuilder: itemBuilder,
          )
        : SliverList.builder(itemCount: count, itemBuilder: itemBuilder),
  );
}
