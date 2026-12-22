import 'package:material_ui/material_ui.dart';

import '../../../social/domain/entities/social.dart';
import 'featured_work_card.dart';

class FeaturedWorksDialog extends StatefulWidget {
  const FeaturedWorksDialog({
    super.key,
    required this.candidates,
    required this.initialIds,
  });

  final List<FeaturedWork> candidates;
  final List<String> initialIds;

  @override
  State<FeaturedWorksDialog> createState() => _FeaturedWorksDialogState();
}

class _FeaturedWorksDialogState extends State<FeaturedWorksDialog> {
  String query = '';
  late final List<String> selectedIds = [...widget.initialIds];

  void _toggle(String id) {
    if (selectedIds.contains(id)) {
      setState(() => selectedIds.remove(id));
    } else if (selectedIds.length < 4) {
      setState(() => selectedIds.add(id));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Você pode destacar no máximo quatro livros.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Livros em destaque'),
    content: SizedBox(
      width: 480,
      height: 420,
      child: Column(
        children: [
          TextField(
            decoration: const InputDecoration(
              labelText: 'Pesquisar por título, autor ou ISBN',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (value) =>
                setState(() => query = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final results = widget.candidates
                    .where(
                      (work) =>
                          '${work.title} ${work.author} ${work.isbn ?? ''}'
                              .toLowerCase()
                              .contains(query),
                    )
                    .toList();
                if (results.isEmpty) {
                  return const Center(child: Text('Nenhum livro encontrado.'));
                }
                return GridView.builder(
                  gridDelegate: FeaturedWorkCard.gridDelegate(
                    context,
                    constraints.maxWidth,
                  ),
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final work = results[index];
                    final selected = selectedIds.contains(work.id);
                    return Semantics(
                      selected: selected,
                      button: true,
                      child: InkWell(
                        onTap: () => _toggle(work.id),
                        child: Stack(
                          children: [
                            FeaturedWorkCard(work),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: Material(
                                color: Theme.of(context).colorScheme.surface,
                                shape: const CircleBorder(),
                                child: Checkbox(
                                  value: selected,
                                  onChanged: (_) => _toggle(work.id),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, selectedIds),
        child: const Text('Salvar seleção'),
      ),
    ],
  );
}
