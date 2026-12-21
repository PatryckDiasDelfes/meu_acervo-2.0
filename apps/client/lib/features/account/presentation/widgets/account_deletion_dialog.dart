import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Future<bool?> confirmAccountDeletion(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (context) {
      var confirmation = '';
      return StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Excluir a conta definitivamente?'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Você perderá todo o conteúdo da conta, incluindo acervos, capas, leituras, mascote, publicações e acesso Premium. Esta ação é irreversível. Exporte seus dados antes de continuar. Se houver assinatura, cancele a renovação primeiro.',
              ),
              const SizedBox(height: 16),
              TextField(
                decoration: const InputDecoration(
                  labelText: 'Digite EXCLUIR para confirmar',
                ),
                onChanged: (value) =>
                    setDialogState(() => confirmation = value.trim()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => context.pop(false),
              child: const Text('Voltar'),
            ),
            FilledButton(
              onPressed: confirmation == 'EXCLUIR'
                  ? () => context.pop(true)
                  : null,
              child: const Text('Excluir definitivamente'),
            ),
          ],
        ),
      );
    },
  );
}
