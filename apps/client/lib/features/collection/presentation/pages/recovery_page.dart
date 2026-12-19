import '../../../guest_library/data/backup_files.dart';

import 'package:material_ui/material_ui.dart';

import '../../../guest_library/data/guest_library.dart';
import '../../../guest_library/data/inventory.dart';

class RecoveryPage extends StatelessWidget {
  const RecoveryPage(this.rows, {super.key});
  final List<Map<String, dynamic>> rows;
  Future<void> export(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Exportar cópia legível?'),
        content: const Text(
          'O arquivo JSON inclui títulos, autores e valores. Guarde-o em local privado. Para recuperar, use Colecionador no acervo do dispositivo. Não inclui capas nem operações pendentes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Exportar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final copies = [
        for (final c in rows)
          GuestCopy(
            id: c['id'],
            title: c['edition']['title'],
            author: c['edition']['author'] ?? '',
            isbn: c['edition']['isbn'] ?? '',
            location: c['shelf'] ?? '',
            condition: c['inventory']?['condition'] ?? '',
            inventory: Inventory.fromJson(c['inventory'] ?? {}),
          ),
      ];
      final message = await saveBackupFiles('recuperacao-acervo', copies);
      if (context.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível preparar os dados da cópia de recuperação.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Cópia de recuperação')),
    body: SafeArea(
      child: Column(
        children: [
          ListTile(
            title: Text('${rows.length} exemplares'),
            subtitle: const Text(
              'Cópia salva neste dispositivo. Ela pode conter dados anteriores à última sincronização.',
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: rows.length,
              itemBuilder: (_, i) => ListTile(
                title: Text(rows[i]['edition']['title']),
                subtitle: Text(rows[i]['shelf'] ?? 'Sem estante'),
              ),
            ),
          ),
          FilledButton(
            onPressed: rows.isEmpty ? null : () => export(context),
            child: const Text('Exportar JSON para recuperação'),
          ),
        ],
      ),
    ),
  );
}
