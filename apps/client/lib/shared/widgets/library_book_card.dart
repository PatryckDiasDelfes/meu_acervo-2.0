import 'package:material_ui/material_ui.dart';

double libraryListCoverWidth(bool detailed) => detailed ? 56 : 40;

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

double libraryGridCaptionHeight(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context);
  return scale.scale(14) * 1.25 * 2 + scale.scale(12) * 1.3 + 12;
}

class LibraryBookCard extends StatelessWidget {
  const LibraryBookCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.cover,
    required this.open,
    required this.grid,
    this.menu,
    this.detailed = false,
  });
  final String title, subtitle;
  final Widget cover;
  final VoidCallback? open;
  final bool grid, detailed;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final heading = Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: grid
          ? theme.textTheme.titleSmall?.copyWith(
              fontSize: 14,
              height: 1.25,
              fontWeight: FontWeight.w700,
            )
          : theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );
    final detail = Text(
      subtitle,
      maxLines: grid ? 1 : null,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodySmall?.copyWith(
        fontSize: 12,
        height: 1.3,
        color: colors.onSurfaceVariant,
      ),
    );
    final thumbnail = Semantics(
      label: 'Capa de $title',
      image: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: .32),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: .65),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: cover,
        ),
      ),
    );
    final action =
        menu ?? Icon(Icons.chevron_right, color: colors.onSurfaceVariant);
    if (!grid && detailed) {
      return InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: Row(
            children: [
              thumbnail,
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    heading,
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      detail,
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              action,
            ],
          ),
        ),
      );
    }
    if (!grid) {
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        minLeadingWidth: 40,
        horizontalTitleGap: 14,
        leading: thumbnail,
        title: heading,
        subtitle: subtitle.isEmpty ? null : detail,
        trailing: action,
        onTap: open,
      );
    }
    return Material(
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: .55)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: Center(child: thumbnail)),
              const SizedBox(height: 8),
              SizedBox(
                height: libraryGridCaptionHeight(context),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: heading,
                            ),
                          ),
                          ?menu,
                        ],
                      ),
                    ),
                    detail,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
