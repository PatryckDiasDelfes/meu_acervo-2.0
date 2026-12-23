import 'package:material_ui/material_ui.dart';

const bookCoverHeightFactor = 1.4;

/// Uses the app palette for missing covers in both local and connected acervos.
class BookCoverPlaceholder extends StatelessWidget {
  const BookCoverPlaceholder({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        border: Border.all(color: colors.outlineVariant),
      ),
      child: LayoutBuilder(
        builder: (context, size) {
          final fontSize = (size.maxWidth * .13).clamp(10.0, 15.0);
          final showTitle =
              size.maxWidth >= 72 &&
              size.maxHeight >=
                  MediaQuery.textScalerOf(context).scale(fontSize) * 5;
          final icon = Icon(
            Icons.menu_book_outlined,
            color: colors.onPrimaryContainer,
            size: showTitle ? 22 : (size.maxWidth * .5).clamp(12.0, 30.0),
          );
          return Center(
            child: showTitle
                ? Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        icon,
                        const SizedBox(height: 6),
                        ExcludeSemantics(
                          child: RichText(
                            textScaler: MediaQuery.textScalerOf(context),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            text: TextSpan(
                              text: title,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colors.onPrimaryContainer,
                                fontSize: fontSize,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : icon,
          );
        },
      ),
    );
  }
}
