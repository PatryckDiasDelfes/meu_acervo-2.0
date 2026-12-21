import 'package:material_ui/material_ui.dart';

import '../../../social/domain/entities/social.dart';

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
  late final List<String> selectedIds = [...widget.initialIds];

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Livros em destaque'),
    content: SizedBox(
      width: 480,
      height: 420,
      child: widget.candidates.isEmpty
          ? const Center(child: Text('Nenhum livro encontrado no seu acervo.'))
          : ListView(
              children: [
                for (final work in widget.candidates)
                  CheckboxListTile(
                    value: selectedIds.contains(work.id),
                    title: Text(work.title),
                    subtitle: work.author.isEmpty ? null : Text(work.author),
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (checked) {
                      if (checked == true && selectedIds.length >= 4) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Você pode destacar no máximo quatro livros.',
                            ),
                          ),
                        );
                        return;
                      }
                      setState(() {
                        if (checked == true) {
                          selectedIds.add(work.id);
                        } else {
                          selectedIds.remove(work.id);
                        }
                      });
                    },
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
