import 'package:material_ui/material_ui.dart';
import 'package:meu_acervo/features/catalog/domain/entities/category.dart';

class CatalogCategories extends StatelessWidget {
  const CatalogCategories({
    super.key,
    required this.selected,
    required this.change,
  });

  final Category? selected;
  final ValueChanged<Category?> change;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        ChoiceChip(
          label: const Text('Todos'),
          selected: selected == null,
          onSelected: (_) => change(null),
        ),
        for (final category in Category.values)
          ChoiceChip(
            label: Text(category.plural),
            selected: selected == category,
            onSelected: (_) => change(category),
          ),
      ],
    ),
  );
}
