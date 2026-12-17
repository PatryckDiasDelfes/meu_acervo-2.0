import 'package:material_ui/material_ui.dart';

String bookSubtitle({
  required String? author,
  required int copies,
  required String? shelf,
}) => [
  if (author != null && author.trim().isNotEmpty) author.trim(),
  if (copies > 1)
    '$copies exemplares'
  else
    (shelf == null || shelf.trim().isEmpty) ? 'Sem estante' : shelf,
].join(' · ');

class LibraryBookCard extends StatelessWidget {
  const LibraryBookCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.cover,
    required this.open,
    required this.grid,
    this.menu,
  });
  final String title, subtitle;
  final Widget cover;
  final VoidCallback? open;
  final bool grid;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final heading = Text(
      title,
      maxLines: grid ? 1 : 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleMedium,
    );
    final detail = Text(
      subtitle,
      maxLines: grid ? 1 : 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall,
    );
    if (!grid) {
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(vertical: 6),
        leading: cover,
        title: heading,
        subtitle: detail,
        trailing: menu ?? const Icon(Icons.chevron_right),
        onTap: open,
      );
    }
    return InkWell(
      onTap: open,
      borderRadius: BorderRadius.circular(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: Center(child: cover)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: heading),
              ?menu,
            ],
          ),
          detail,
        ],
      ),
    );
  }
}
