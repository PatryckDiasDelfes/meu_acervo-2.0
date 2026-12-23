import 'package:material_ui/material_ui.dart';

class CatalogCoverRequestCard extends StatelessWidget {
  const CatalogCoverRequestCard({
    super.key,
    required this.status,
    this.title,
    this.edition,
    this.reason,
    this.action,
  });

  final String status;
  final String? title, edition, reason;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (label, icon, color, foreground) = switch (status) {
      'approved' => (
        'Aprovada',
        Icons.check_circle_outline,
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      'rejected' => (
        'Recusada',
        Icons.do_not_disturb_on_outlined,
        colors.errorContainer,
        colors.onErrorContainer,
      ),
      'private' => (
        'Privada',
        Icons.lock_outline,
        colors.surfaceContainerHigh,
        colors.onSurfaceVariant,
      ),
      _ => (
        'Em revisão',
        Icons.schedule_outlined,
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
    };

    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title case final name?)
                Text(name, style: theme.textTheme.titleMedium),
              if (edition case final detail? when detail.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(detail, style: theme.textTheme.bodySmall),
                ),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    avatar: Icon(icon, size: 17, color: foreground),
                    label: Text(label, style: TextStyle(color: foreground)),
                    backgroundColor: color,
                    side: BorderSide.none,
                  ),
                  ?action,
                ],
              ),
              if (reason case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: 3, bottom: 4),
                  child: Text(message, style: theme.textTheme.bodyMedium),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
