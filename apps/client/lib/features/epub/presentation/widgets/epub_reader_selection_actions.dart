import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Menu de ações disponíveis para um trecho selecionado no leitor.
class EpubReaderSelectionMenu extends StatelessWidget {
  const EpubReaderSelectionMenu({
    super.key,
    required this.onDictionary,
    required this.onTranslate,
    required this.onCopy,
    required this.onShare,
    required this.onUnderline,
  });

  final VoidCallback onDictionary;
  final VoidCallback onTranslate;
  final VoidCallback onCopy;
  final VoidCallback onShare;
  final VoidCallback onUnderline;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Ações do trecho selecionado',
      onSelected: (action) {
        switch (action) {
          case 'dictionary':
            onDictionary();
          case 'translate':
            onTranslate();
          case 'copy':
            onCopy();
          case 'share':
            onShare();
          case 'underline':
            onUnderline();
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'dictionary', child: Text('Consultar no Dicio')),
        PopupMenuItem(
          value: 'translate',
          child: Text('Traduzir no Google Tradutor'),
        ),
        PopupMenuItem(value: 'copy', child: Text('Copiar')),
        PopupMenuItem(value: 'share', child: Text('Compartilhar')),
        PopupMenuItem(value: 'underline', child: Text('Sublinhar')),
      ],
    );
  }
}

/// Apresenta as ações de seleção no formato adequado à plataforma.
abstract final class EpubReaderSelectionFeedback {
  static const _highlightColors = <PopupMenuEntry<int>>[
    PopupMenuItem(value: 0xFFFFE082, child: Text('Amarelo')),
    PopupMenuItem(value: 0xFFA5D6A7, child: Text('Verde')),
    PopupMenuItem(value: 0xFF90CAF9, child: Text('Azul')),
    PopupMenuItem(value: 0xFFF48FB1, child: Text('Rosa')),
  ];

  static void show({
    required BuildContext context,
    required bool isWeb,
    required Widget selectionMenu,
    required ValueChanged<int> onHighlight,
  }) {
    if (isWeb) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Expanded(
              child: Text(
                'Trecho selecionado',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            PopupMenuButton<int>(
              tooltip: 'Escolher cor do destaque',
              onSelected: onHighlight,
              itemBuilder: (_) => _highlightColors,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Text('Destacar'),
              ),
            ),
            selectionMenu,
          ],
        ),
        duration: const Duration(seconds: 10),
      ),
    );
  }
}
