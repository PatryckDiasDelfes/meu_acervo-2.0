import 'package:material_ui/material_ui.dart';

Future<bool> confirmRemoteEpubPosition(
  BuildContext context,
  Map<String, dynamic> location,
) async {
  final progress = location['progress'];
  final savedAt = DateTime.tryParse(
    location['positionChangedAt']?.toString() ?? '',
  );
  final summary = [
    if (progress is num && progress.isFinite)
      '${(progress.clamp(0, 1) * 100).round()}% de progresso',
    if (savedAt != null)
      'salva às ${TimeOfDay.fromDateTime(savedAt.toLocal()).format(context)}',
  ].join(' · ');
  return await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Posição mais recente na conta'),
          content: Text(
            [
              'Quer retomar a leitura no trecho salvo em outro aparelho?',
              if (summary.isNotEmpty) summary,
            ].join('\n\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Continuar neste aparelho'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Retomar posição da conta'),
            ),
          ],
        ),
      ) ??
      false;
}
