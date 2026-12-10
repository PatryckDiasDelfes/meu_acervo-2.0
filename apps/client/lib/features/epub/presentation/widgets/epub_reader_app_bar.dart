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
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'Ferramentas do livro',
          onSelected: onToolSelected,
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'contents',
              child: ListTile(
                leading: Icon(Icons.menu_book_outlined),
                title: Text('Sumário'),
                dense: true,
              ),
            ),
            PopupMenuItem(
              value: 'search',
              child: ListTile(
                leading: Icon(Icons.search),
                title: Text('Buscar no livro'),
                dense: true,
              ),
            ),
            PopupMenuItem(
              value: 'bookmarks',
              child: ListTile(
                leading: Icon(Icons.bookmarks_outlined),
                title: Text('Marcadores'),
                dense: true,
              ),
            ),
            PopupMenuItem(
              value: 'annotations',
              child: ListTile(
                leading: Icon(Icons.collections_bookmark_outlined),
                title: Text('Anotações e destaques'),
                dense: true,
              ),
            ),
            PopupMenuItem(
              value: 'export-annotations',
              child: Text('Exportar notas e destaques (.md)'),
            ),
          ],
        ),
        if (selectedTextVisible) ...[
          selectionActions,
          PopupMenuButton<int>(
            tooltip: 'Destacar trecho selecionado',
            icon: const Icon(Icons.highlight),
            onSelected: onHighlight,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 0xFFFFE082, child: Text('Amarelo')),
              PopupMenuItem(value: 0xFFA5D6A7, child: Text('Verde')),
              PopupMenuItem(value: 0xFF90CAF9, child: Text('Azul')),
              PopupMenuItem(value: 0xFFF48FB1, child: Text('Rosa')),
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
        IconButton(
          tooltip: 'Adicionar marcador',
          onPressed: failed ? null : onAddBookmark,
          icon: const Icon(Icons.bookmark_add_outlined),
        ),
        IconButton(
          tooltip: 'Personalizar leitura',
          onPressed: failed ? null : onOpenSettings,
          icon: const Icon(Icons.tune),
        ),
      ],
    );
  }
}
