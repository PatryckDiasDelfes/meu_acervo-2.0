import 'package:material_ui/material_ui.dart';

/// Menu compacto de ações disponíveis para um trecho selecionado.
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
    final surface = Theme.of(context).colorScheme.surface;
    return PopupMenuButton<String>(
      tooltip: 'Mais ações',
      icon: const Icon(Icons.more_horiz),
      color: surface.withValues(alpha: 0.90),
      surfaceTintColor: Colors.transparent,
      elevation: 12,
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
        PopupMenuItem(value: 'translate', child: Text('Traduzir')),
        PopupMenuItem(value: 'copy', child: Text('Copiar')),
        PopupMenuItem(value: 'share', child: Text('Compartilhar')),
        PopupMenuItem(value: 'underline', child: Text('Sublinhar')),
      ],
    );
  }
}

/// Exibe as cores como ações imediatas, sem rótulo textual "Destacar".
abstract final class EpubReaderSelectionFeedback {
  static const _highlightColors = <(int, String)>[
    (0xFFFFD54F, 'Amarelo'),
    (0xFF81C784, 'Verde'),
    (0xFF64B5F6, 'Azul'),
    (0xFFF06292, 'Rosa'),
  ];

  static void show({
    required BuildContext context,
    required bool isWeb,
    required Widget selectionMenu,
    required int preferredHighlightColor,
    required ValueChanged<int> onHighlight,
  }) {
    if (isWeb) return;

    final highlightColors = <(int, String)>[
      (preferredHighlightColor, 'Cor padrão'),
      ..._highlightColors.where((item) => item.$1 != preferredHighlightColor),
    ];
    final colors = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.surface.withValues(alpha: 0.86),
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: colors.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
        content: Row(
          mainAxisSize: MainAxisSize.max,
          children: [
            for (final (value, label) in highlightColors)
              Tooltip(
                message: label,
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 38,
                    height: 38,
                  ),
                  onPressed: () => onHighlight(value),
                  icon: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: Color(value),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.onSurface.withValues(alpha: 0.22),
                      ),
                    ),
                  ),
                ),
              ),
            const Spacer(),
            selectionMenu,
          ],
        ),
        duration: const Duration(seconds: 10),
      ),
    );
  }
}
