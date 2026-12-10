import 'package:material_ui/material_ui.dart';

/// Diálogos reutilizáveis para nomear e remover perfis/temas de leitura.
abstract final class EpubReaderProfileDialogs {
  static Future<String?> askName({
    required BuildContext context,
    String initialValue = '',
    bool isProfile = false,
  }) {
    var name = initialValue;
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isProfile
              ? initialValue.isEmpty
                    ? 'Novo perfil de leitura'
                    : 'Renomear perfil de leitura'
              : initialValue.isEmpty
              ? 'Novo tema'
              : 'Renomear tema',
        ),
        content: TextFormField(
          initialValue: initialValue,
          onChanged: (value) => name = value,
          autofocus: true,
          maxLength: 32,
          decoration: InputDecoration(
            labelText: isProfile ? 'Nome do perfil' : 'Nome do tema',
          ),
          onFieldSubmitted: (value) => Navigator.pop(dialogContext, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, name),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }

  static Future<bool> confirmDelete({
    required BuildContext context,
    required String name,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir perfil?'),
        content: Text('O perfil "$name" será removido.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }
}
