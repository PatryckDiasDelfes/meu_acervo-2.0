import 'package:material_ui/material_ui.dart';

/// Barra superior do leitor.
///
/// Recebe apenas dados de apresentação e callbacks. A navegação, persistência
/// de anotações e abertura de diálogos permanecem sob responsabilidade da página.
class EpubReaderAppBar extends StatelessWidget implements PreferredSizeWidget {
  const EpubReaderAppBar({
    super.key,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.title,
    required this.selectedTextVisible,
    required this.failed,
    required this.selectionActions,
    required this.onToolSelected,
    required this.onHighlight,
    required this.onUnderline,
    required this.onCopySelection,
    required this.onAddBookmark,
    required this.onOpenSettings,
  });

  final Color backgroundColor;
  final Color foregroundColor;
  final String title;
  final bool selectedTextVisible;
  final bool failed;
  final Widget selectionActions;
  final ValueChanged<String> onToolSelected;
  final ValueChanged<int> onHighlight;
  final VoidCallback onUnderline;
  final VoidCallback onCopySelection;
  final VoidCallback onAddBookmark;
  final VoidCallback onOpenSettings;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 48);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: foregroundColor, fontWeight: FontWeight.w700),
      ),
      scrolledUnderElevation: 0,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: SizedBox(
          height: 48,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: foregroundColor.withValues(alpha: .16),
                ),
              ),
            ),
            child: IconTheme(
              data: IconThemeData(color: foregroundColor),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  if (!selectedTextVisible) ...[
                    IconButton(
                      tooltip: 'Sumário',
                      icon: const Icon(Icons.format_list_bulleted),
                      onPressed: failed
                          ? null
                          : () => onToolSelected('contents'),
                    ),
                    IconButton(
                      tooltip: 'Buscar no livro',
                      icon: const Icon(Icons.search),
                      onPressed: failed ? null : () => onToolSelected('search'),
                    ),
                    IconButton(
                      tooltip: 'Marcadores',
                      icon: const Icon(Icons.bookmarks_outlined),
                      onPressed: failed
                          ? null
                          : () => onToolSelected('bookmarks'),
                    ),
                    IconButton(
                      tooltip: 'Personalizar leitura',
                      onPressed: failed ? null : onOpenSettings,
                      icon: const Icon(Icons.text_fields),
                    ),
                  ],
                  PopupMenuButton<String>(
                    tooltip: 'Ferramentas do livro',
                    icon: const Icon(Icons.more_vert),
                    enabled: !failed,
                    onSelected: (tool) {
                      if (tool == 'add-bookmark') {
                        onAddBookmark();
                      } else {
                        onToolSelected(tool);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'add-bookmark',
                        child: _ReaderMenuLabel(
                          icon: Icons.bookmark_add_outlined,
                          label: 'Adicionar marcador',
                        ),
                      ),
                      PopupMenuItem(
                        value: 'annotations',
                        child: _ReaderMenuLabel(
                          icon: Icons.collections_bookmark_outlined,
                          label: 'Anotações e destaques',
                        ),
                      ),
                      PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'export-annotations',
                        child: _ReaderMenuLabel(
                          icon: Icons.file_download_outlined,
                          label: 'Exportar notas e destaques (.md)',
                        ),
                      ),
                    ],
                  ),
                  if (selectedTextVisible) ...[
                    selectionActions,
                    PopupMenuButton<int>(
                      tooltip: 'Cor do destaque',
                      icon: const Icon(Icons.highlight_outlined),
                      onSelected: onHighlight,
                      itemBuilder: (_) => [
                        for (final (color, label) in const <(int, String)>[
                          (0xFFFFD54F, 'Amarelo'),
                          (0xFF81C784, 'Verde'),
                          (0xFF64B5F6, 'Azul'),
                          (0xFFF06292, 'Rosa'),
                        ])
                          PopupMenuItem(
                            value: color,
                            child: ListTile(
                              leading: Icon(Icons.circle, color: Color(color)),
                              title: Text(label),
                            ),
                          ),
                      ],
                    ),
                    IconButton(
                      tooltip: 'Sublinhar trecho selecionado',
                      onPressed: onUnderline,
                      icon: const Icon(Icons.format_underlined),
                    ),
                    IconButton(
                      tooltip: 'Copiar trecho selecionado',
                      onPressed: onCopySelection,
                      icon: const Icon(Icons.copy),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReaderMenuLabel extends StatelessWidget {
  const _ReaderMenuLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        icon,
        size: 20,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 12),
      Expanded(child: Text(label)),
    ],
  );
}
