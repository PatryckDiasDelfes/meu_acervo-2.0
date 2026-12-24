import 'package:material_ui/material_ui.dart';

import '../../data/saved_acervo_filters.dart';

class SavedAcervoFilterMenu extends StatelessWidget {
  const SavedAcervoFilterMenu({
    super.key,
    required this.filters,
    required this.active,
    required this.busy,
    required this.onApply,
    required this.onEdit,
  });

  final Map<String, AcervoFilter> filters;
  final bool active;
  final bool busy;
  final ValueChanged<AcervoFilter> onApply;
  final Future<void> Function(String name, bool remove) onEdit;

  Future<void> _save(BuildContext context) async {
    var name = '';
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Salvar filtros atuais'),
        content: TextFormField(
          autofocus: true,
          maxLength: 48,
          decoration: const InputDecoration(labelText: 'Nome do filtro'),
          onChanged: (text) => name = text.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (name.isNotEmpty) Navigator.pop(context, name);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (result == null || !context.mounted) return;
    if (filters.containsKey(result)) {
      final replace = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Substituir filtro salvo?'),
          content: Text(result),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Substituir'),
            ),
          ],
        ),
      );
      if (replace != true || !context.mounted) return;
    }
    await onEdit(result, false);
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final entry in filters.entries)
        InputChip(
          label: Text(entry.key),
          onPressed: busy ? null : () => onApply(entry.value),
          deleteButtonTooltipMessage: 'Remover filtro ${entry.key}',
          onDeleted: busy ? null : () => onEdit(entry.key, true),
        ),
      if (active)
        TextButton.icon(
          onPressed: busy ? null : () => _save(context),
          icon: const Icon(Icons.bookmark_add_outlined),
          label: const Text('Salvar filtros'),
        ),
    ],
  );
}
