import 'package:material_ui/material_ui.dart';

/// Storage, authentication and editing stay in the caller. Only the visible
/// rows and nearby covers are built, even after loading additional pages.
class LibraryView extends StatelessWidget {
  const LibraryView({
    super.key,
    required this.header,
    required this.grid,
    required this.count,
    required this.title,
    required this.subtitle,
    required this.cover,
    required this.open,
    this.footer = const [],
    this.columns,
    this.menu,
  });
  final List<Widget> header, footer;
  final bool grid;
  final int count;
  final int? columns;
  final String Function(int) title, subtitle;
  final Widget Function(int, double) cover;
  final VoidCallback? Function(int) open;
  final Widget Function(int)? menu;
  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        sliver: SliverList.list(children: header),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: grid
            ? SliverLayoutBuilder(
                builder: (ctx, constraints) {
                  final n = (constraints.crossAxisExtent / 118).floor().clamp(
                    2,
                    columns ?? 6,
                  );
                  return SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: n,
                      mainAxisExtent:
                          162 + MediaQuery.textScalerOf(ctx).scale(56),
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: count,
                    itemBuilder: (_, i) => InkWell(
                      onTap: open(i),
                      child: Column(
                        children: [
                          Expanded(child: Center(child: cover(i, 92))),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title(i),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (menu != null) menu!(i),
                            ],
                          ),
                          Text(
                            subtitle(i),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              )
            : SliverList.separated(
                itemCount: count,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (ctx, i) => ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 6),
                  leading: cover(i, 40),
                  title: Text(
                    title(i),
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  subtitle: Text(subtitle(i)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: open(i),
                ),
              ),
      ),
      SliverPadding(
        padding: const EdgeInsets.only(bottom: 100),
        sliver: SliverList.list(children: footer),
      ),
    ],
  );
}
