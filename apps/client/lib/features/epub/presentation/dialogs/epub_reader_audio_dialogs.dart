import 'package:flutter/material.dart';

/// Diálogos relacionados à configuração de leitura em voz alta.
abstract final class EpubReaderAudioDialogs {
  static Future<Map<String, dynamic>?> chooseVoice({
    required BuildContext context,
    required List<Map<String, dynamic>> voices,
    required String? selectedName,
    required String? selectedLocale,
  }) {
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Voz da leitura'),
        content: SizedBox(
          width: double.maxFinite,
          height: 360,
          child: ListView.builder(
            itemCount: voices.length,
            itemBuilder: (_, index) {
              final voice = voices[index];
              final name = voice['name'] as String;
              final locale = voice['locale'] as String;
              final active =
                  name == selectedName && locale == selectedLocale;
              return ListTile(
                title: Text(name),
                subtitle: Text(locale),
                trailing: active ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(dialogContext, voice),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
        ],
      ),
    );
  }
}
