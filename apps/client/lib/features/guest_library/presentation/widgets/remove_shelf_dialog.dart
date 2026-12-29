import 'package:material_ui/material_ui.dart';

Future<bool?> confirmShelfRemoval(BuildContext context, String name) {
  return showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text('Remover estante $name?'),
      content: const Text('Os exemplares continuam no acervo, sem estante.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Remover'),
        ),
      ],
    ),
  );
}
