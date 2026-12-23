import 'package:material_ui/material_ui.dart';

Future<bool?> confirmRejectedMove(BuildContext context, String? conflict) =>
    showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Alteração recusada'),
        content: Text(
          '${conflict ?? 'A alteração foi recusada.'}\n'
          'Cancelar remove somente esta alteração da fila. A lista será atualizada ao sincronizar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Tentar de novo'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Cancelar alteração'),
          ),
        ],
      ),
    );
