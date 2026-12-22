import 'package:material_ui/material_ui.dart';

class BookDetailsHeader extends StatelessWidget {
  const BookDetailsHeader({
    super.key,
    required this.title,
    required this.author,
    required this.cover,
    required this.edit,
    this.editCover,
  });

  final String title;
  final String? author;
  final Widget cover;
  final VoidCallback edit;
  final VoidCallback? editCover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final thumbnail = ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: cover,
    );
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (author?.trim().isNotEmpty == true)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              author!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: .65)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final largeText =
                    MediaQuery.textScalerOf(context).scale(16) >= 24;
                if (largeText && constraints.maxWidth < 320) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [thumbnail, const SizedBox(height: 12), identity],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    thumbnail,
                    const SizedBox(width: 16),
                    Expanded(child: identity),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: edit,
              icon: const Icon(Icons.edit_outlined),
              label: const Text(
                'Editar informações',
                textAlign: TextAlign.center,
              ),
            ),
            if (editCover != null)
              Align(
                alignment: Alignment.center,
                child: TextButton.icon(
                  onPressed: editCover,
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('Alterar capa'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
